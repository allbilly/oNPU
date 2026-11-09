# task-8 SCOPE REPORT — NPU-side SwiGLU+quantize to merge the fused-FFN and down submits

Owner: npu-fuse. Date 2026-11-10. Work tree `/home/orangepi/tg-exp-npufuse`
(read-only reference material under `ref/`); no hardware was run by this task.

## VERDICT

**NO-GO for the stated lever under the project's bit-exact gate.**

* The **mechanism** is real and already proven on this box: a DPU-only task can be
  chained between two CNA matmul tasks inside **one ioctl** with no host
  intervention, and a DPU-only task that only moves/converts data is bit-exact.
* But **SwiGLU+quantize cannot be done on the NPU bit-identically to the shipped
  CPU path**, for two independent, register-level reasons (dynamic per-token
  scale; no IEEE fp32 DPU arithmetic), and the vendor's own runtime — which has
  both a graph compiler and the full register map — never does it for this model
  class. Details and citations below.
* Expected wall saving **if exactness were dropped**: theoretical ceiling
  **1.1–1.4 ms/token** (0.969 ms submit merge + 0.720 ms CPU pack − 0.28–0.56 ms
  added NPU task time), but that design changes the quantization scheme and
  re-introduces the same host round trip unless the activation scale is made
  static. Under the current rules: **0.00 ms, do not spend hardware time.**

## 1. What the RK3588 DPU post-processing hardware actually exposes

Register map: `ref/npu/ops_rknn/registers.xml` (nouveau RK3588 register DB,
1179 lines); block descriptions in `ref/npu/docs/rk3588_trm.md`; userspace
struct in `ref/npu/include/npu_dpu.h`; NVDLA LUT programming notes in
`ref/npu/ops_rknn/act/lut.md`; RK3588 LUT dumps in `ref/npu/ops_rknn/act/{sigmoid2,silu2}`.

The DPU is an NVDLA-style "single data processor" with these stages, all present
in the register map:

| Stage | Registers (offsets) | Capability |
|---|---|---|
| BS (bias/scale) | `BS_CFG` 0x4040, `BS_ALU_CFG` 0x4044, `BS_MUL_CFG` 0x4048, `BS_RELUX_CMP_VALUE` 0x404C, `BS_OW_CFG/OP` 0x4050/0x4054 | add bias, multiply by scale, ReLU/ReLUX |
| BN (next bias/scale) | `BN_CFG` 0x4060, `BN_ALU_CFG` 0x4064, `BN_MUL_CFG` 0x4068, `BN_RELUX_CMP_VALUE` 0x406C | second pass of the same |
| EW (elementwise) | `EW_CFG` 0x4070 (EW_ALU_ALGO[19:16], EW_BINARY_EN, EW_EQUAL_EN, EW_DATA_MODE, EW_LUT_BYPASS, EW_OP_CVT_BYPASS, EW_CVT_ROUND/TYPE), `EW_OP_VALUE_0..7` 0x4090–0x40AC, `EW_CVT_OFFSET_VALUE` 0x4074, `EW_CVT_SCALE_VALUE` 0x4078 (16-bit scale + 6-bit shift + 10-bit truncate), `EW_RELUX_CMP_VALUE` 0x407C | two-operand elementwise op against the RDMA-fed EW operand, plus a fixed-point input converter |
| LUT | `LUT_ACCESS_CFG/DATA` 0x4100/0x4104 (10-bit address, **16-bit data**), `LUT_CFG` 0x4108, `LUT_INFO` 0x410C, `LUT_{LE,LO}_{START,END}` 0x4110–0x411C, `LUT_{LE,LO}_SLOPE_{SCALE,SHIFT}` 0x4120–0x412C | two-table (NVDLA X/Y: 65 + 257 entries; RK3588 instantiation dumps 1024/1026 entries), linear interpolation, linear out-of-range slopes; used to mimic sigmoid/tanh/GELU/SiLU |
| Output converter | `OUT_CVT_OFFSET/SCALE/SHIFT` 0x4080/0x4084/0x4088 (`OUT_CVT_SCALE[15:0]`, `FP32TOFP16_EN` bit16, `CVT_ROUND` bit30), `SURFACE_ADD` 0x40C0 | scalar (not per-channel) output scale/shift/offset, int8/int16/fp16 output conversion |
| DPU_RDMA | `SRC_BASE_ADDR` 0x5018, `BS_BASE_ADDR` 0x5020, `BN_BASE_ADDR` 0x502C, `ERDMA` `EW_BASE_ADDR` 0x5038 + `EW_SURF_STRIDE` 0x5040, `FEATURE_MODE_CFG` 0x5044 | streams the input cube, the BS/BN per-channel operands and the EW operand from DRAM into the DPU |
| PPU (separate block) | domain at 0x6000/0x7000, `PPU_DST_BASE_ADDR` 0x6070 | pooling (avg/max/min) reductions; results go to memory |

TRM §36.3.3 (`ref/npu/docs/rk3588_trm.md:459`): *"Data Processing Unit mainly
process the single data calculate, such as leaky_relu, relu, relux, sigmoid,
tanh…etc. It also provides function: softmax, transpose, data format conversion"*.
So **sigmoid/tanh/SiLU via LUT and a two-input elementwise multiply are
hardware-supported in principle.**

What is *not* available anywhere in the register map or TRM:

* an IEEE-754 **binary32 arithmetic** datapath. TRM §36.3.2
  (`rk3588_trm.md:454`) lists the NPU compute types as **"int4, int8, int16,
  fp16, bfloat16 and tf16"**. The only fp32 handling is `FP32TOFP16_EN`
  (0x4084 bit16) format conversion.
* any reduction result being written back into a converter/scale **register**.
  All reduce-capable blocks (PPU pool, DPU) write results to memory
  (`PPU_DST_BASE_ADDR 0x6070`, `DPU_DST_BASE_ADDR 0x4020`).

## 2. Can a PC chain run CNA → DPU → CNA inside one submit without the host?

**Yes for the mechanism.** Evidence:

* The driver supports multi-task PC jobs: `rknpu_job_subcore_commit_pc`
  (`/home/orangepi/rknpu-driver-fix-20260818/drivers/rknpu/rknpu_job.c:272`)
  writes `RKNPU_OFFSET_PC_DATA_ADDR`/`PC_DATA_AMOUNT`, `PC_TASK_CONTROL`
  (task count), then starts the chain with `PC_OP_EN`
  (`rknpu_job.c:363-372`). RK3588 config has `max_submit_number = 4095`
  (`rknpu_drv.c:196`) so all tasks in a job go to a core in one batch, ordered
  by the PC tail words in each task's command buffer.
* The register list is fetched from system memory at dispatch: TRM §36.3.5
  (`rk3588_trm.md:475-477`) "Register File Fetch Unit fetch register
  configuration from external system memory through AXI interface".
* This repo already contains hardware-proven chained DPU→CNA submits:
  `dpu-layout-pipeline-v2` (staged probe at
  `/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/dpu-layout-pipeline-v2/probe.py`)
  chains a captured 69-word **DPU-only** task (`enable_mask 0x18` = DPU+DPU_RDMA,
  from RKLLM submission 1974 task 28639) with a captured FP16 CNA matmul task
  (`enable_mask 0xd` = CNA+CORE+DPU) on one core; consumers are bit-identical to
  the CPU-pack control (`control_candidate_bitwise_equal: true`,
  `packed_equal: true`, `relative_rms ≤ 2e-7`) — results in
  `dpu-layout-pipeline-v2/results/probe.json`.
* A normal INT8 matmul task already runs CNA→DPU inside one task
  (`enable_mask 0xd`; `_matmul_body`/`int8_body` program both blocks, see
  `tinygrad/runtime/ops_rockchip.py:57-94` and
  `tinygrad/runtime/support/rockchip_int8.py:130-162`).
* The submit-merging machinery needed to absorb a third group already exists in
  this tree: `build_merged_submit` / `ONPU_MERGE_SUBMITS` in
  `tinygrad/llm/kernels/rockchip_replay.py:86-150` patches each plan's PC tail
  into a jump to the next plan's command body and submits one ioctl.

Two caveats: (a) a task-level CNA→DPU chain shares the on-chip accumulator, but
a **DPU→CNA** hand-off across tasks goes through **DRAM** (DPU WDMA write, next
task RDMA/CNA read) — it is not an on-chip producer/consumer link; (b) the
chained-DPU-task probe shows the extra task is not free (see §4 cost).

## 3. The concrete obstacles (why NO-GO under the bit-exact gate)

### O1 — FATAL: the activation quantize scale is data-dependent, and DPU scale fields are static command values

The shipped decode FFN pack (`CPU:rockchip_int8_swiglu_pack`,
`tinygrad/llm/kernels/rockchip_gelu_ffn.py:286-460`, kernel name emitted at
`:320`) does, per output element, **after** the activation is computed:

```
float largest = max over the K-group of |value|;      // gelu_ffn.py:374
float scale   = largest/127.0f; if(scale<1e-8f)scale=1e-8f;   // :376
float inverse = 1.0f/scale;                            // :378
code = round_nearest_even(value*inverse), clamp ±127   // INT8 payload for ffn_down
```

The same dynamic reduction exists in the plain quantizer
(`tinygrad/llm/kernels/rockchip_int8.py:74-118`) and the scale is written into
the down matmul's activation payload header and later used by
`dequantize_tiles` on the down GEMM output. For ChatGLM3-6B decode the down
projection has 4 K-groups, so there are **4 independent dynamic scales per
layer** (`rockchip_gelu_ffn.py` `_program` loops over `depths=(4096,4096,4096,1408)`).

Every DPU scale/LUT field is a **pre-programmed register value**:
`OUT_CVT_SCALE` 0x4084 is 16 bits, `EW_CVT_SCALE_VALUE` 0x4078 is 16-bit
scale + shift, and the LUT is 16-bit table data written through
`LUT_ACCESS_CFG/DATA` at job setup. These are committed before the job starts
(§2: register file fetched from memory at dispatch). Nothing in the hardware can
take the freshly computed activation, reduce its max-abs, and load that into a
CVT/LUT scale **within the same job**. The PPU can reduce, but its result goes
to memory (0x6070), so the value would have to be read and programmed by the
host = a new submit — exactly the boundary the design wants to delete, only now
with two boundaries instead of one.

Consequence: **any design that preserves the shipped dynamic quantizer gains
nothing**; only a change to static/calibrated activation scales removes the host
round trip, and that changes the numerics (the project's bit-exact gate is
defined against the dynamic-scale CPU path). This is independent of whether the
DPU can do the arithmetic.

### O2 — FATAL for bit-exactness: the DPU has no IEEE binary32 arithmetic; activation is a 16-bit LUT approximation

The required activation arithmetic is binary32 with a specific rounding order
(`tinygrad/llm/kernels/rockchip_gelu_ffn.py:156-158`):

```
float4 exponent = g * -1.4426950216293335f;
float4 sigmoid  = 1.0f/(1.0f + rockchip_exp2_vector(exponent));  // fp32 add + fp32 div
float4 value    = (g*sigmoid)*u;                                  // two fp32 multiplies
```

where `rockchip_exp2_vector` is the tree's exact fp32 Horner polynomial plus
power-of-two scaling (`tinygrad/llm/kernels/rockchip_cpu.py:576-577`, `:643-647`),
and int8 rounding is round-to-nearest-even (`frintn`/`fcvtns`,
`rockchip_int8.py:22-35`). `g`/`u` themselves come from two fp32 dequant
multiplies `(float(raw)*sa)*sw[col]`.

The DPU's only nonlinear path is the LUT: 16-bit entries, FP16-rounded input,
linear interpolation, plus linear out-of-range slopes (`act/lut.md:46-56`;
RK3588 dumps in `ref/npu/ops_rknn/act/sigmoid2` / `silu2`, analysed in
`act/README.md:10-30` and simulated in `act/silu.py:hardware_silu`). Documented
accuracy of that path: **≈3e-3 to 1.3e-2 absolute error** for smooth saturating
activations (`act/README.md:28-30`). It cannot reproduce the fp32 expression
bit-for-bit, and the fp16 input rounding of the LUT argument alone breaks
equality.

Quantified (CPU-only probe, no hardware:
`/home/orangepi/tg-exp-npufuse/scripts/probe_dpu_swiglu_exactness.py`, results in
`scripts/dpu_swiglu_exactness_result.json`): with the *captured* RK3588 SiLU LUT,
the DPU's EW multiply generously given exact fp32, and best-case LUT asymptote
slopes — i.e. strictly better than any buildable DPU task — **0.5–6.0 % of the
13696 down-GEMM activation int8 codes differ per layer** on synthetic
zero-mean rows (σ=1..6, depth = ChatGLM3-6B intermediate). The shipping
quantizer's own scale is derived from the single largest element, so a real DPU
value would also change the scale itself, which perturbs many more codes. Output
cannot be bit-identical ⇒ the merged submit would have to be validated as a
numerics change.

### O3 — No vendor recipe does DPU arithmetic; every field would be reverse-engineered from scratch

Scan of **all 3751 tasks / 2657 submissions** in the full RKLLM W8A8 register
capture (`/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/rkllm-w8a8-register-capture-v2/captures`):

* `EW_CFG 0x4070 = 0x383` in all 3721 DPU tasks → *all* EW/LUT/ReLU/converter
  stages bypassed (`0x383` sets EW_BYPASS, EW_OP_BYPASS, EW_LUT_BYPASS,
  EW_OP_CVT_BYPASS, EW_RELU_BYPASS).
* `BS_CFG = BN_CFG = 0x53` in all 3721 tasks → bias/scale/ReLU stages bypassed.
* LUT registers 0x4100–0x412C: **nonzero in 0 tasks**. `EW_OP_VALUE_0..7`:
  nonzero in 0 tasks.
* `OUT_CVT_SCALE 0x4084 = 1` (raw int32 output; only the output writer is used)
  in 2825 of the 3721 DPU tasks; `= 0x10001` (`FP32TOFP16_EN`) in the 896 DPU-only
  tasks, which are **pure format conversions** (`dpu-conversion-task-recipe-v1`
  at `.../dpu-conversion-28639-recipe-v1.json`, 69 words, enable_mask 0x18).
* ChatGLM3-6B target captures are the same: decoded task table
  `.../rkllm-target-chatglm3-deep8-20261106-v1/results/decoded/w8a8-decode-2/decode-s2463-t12-table.md`
  shows the SDK task for m=1,n=1536,k=4096 with `BS_CFG=0x53`, `BN_CFG=0x53`,
  `EW_CFG=0x383`, `OUT_CVT_SCALE=1`, all LUT words 0 — i.e. **identical
  structure to our own `int8_body`**, and no NPU activation, for the exact model
  we are benchmarking.

So the vendor's own LLM runtime keeps SwiGLU + dynamic quantize on the CPU and
pays the same FFN/down submit split; only its *CNN* path uses LUT activations
(those LUT dumps exist). If NPU-side SwiGLU+quantize were profitable on RK3588,
the graph compiler that emits LUT sigmoid/SiLU for CNNs would emit it for the
LLM. It does not — consistent with O1/O2.

Additionally, the FFN GEMM writes **raw two's-complement int32 accumulators**;
the vendor DPU-only task is a FP32→FP16 converter, so it cannot be reused as
"dequant" for the raw int32 output. An int32→fixed-point DPU-only datapath is
not demonstrated anywhere on the box.

### O4 — Cost: the middle DPU task is not free, and it moves ~124 KB/layer

The FFN raw output for one layer is 27392 int32 = 110 KB; the quantized down
payload is 13696 B (+ the up operand another 110 KB read if not fused). Even if
all arithmetic were available, the DPU-only task reads/writes ~124–234 KB per
layer over AXI/DRAM. At the machine's ~32 GB/s asymptote that is 4–7 µs of pure
traffic, plus task overhead. oNPU's own hardware-proven chain probe measured the
added chained DPU-only task cost: groups=16 → +5.75 µs/task for a 32 KB FP16
layout task (`dpu-layout-pipeline-v2/results/probe.json`, candidate 32 tasks
1.971 ms vs control 16 tasks 1.879 ms); groups=1 → +14.7 µs. Scaling to the
~124 KB swiglu task: **≈10–20 µs/layer ⇒ 0.28–0.56 ms/token**, i.e. 30–60 % of
the 0.97 ms submit saving is eaten by the added NPU task before any exactness
question.

## 4. Expected wall saving (arithmetic, measured inputs)

Measured inputs: 28 FFN→down boundaries/token; submit fixed cost **34.6 µs**
(per-ioctl fit `ms_per_call = 0.034573 + MB/32.03 GB/s` from 988 token deltas,
`oNPU/progress.md` §0.3, hardware-confirmed by `probe_merged_submit.py`: 23–36 µs
saved per merged pair); CPU pack label `CPU:rockchip_int8_swiglu_pack`
**0.720 ms/token** (28 calls, shipped-stack profile
`oNPU/analysis/arms_stack_fix/20261110-004435/summary.json`); current decode
**113 submits/token** (`progress.md` §0.3), so the merge is exactly 28 submits.

If exactness were ignored and the full design worked:
`0.969 (28 × 34.6 µs) + 0.720 (CPU pack) − 0.28..0.56 (added DPU task)`
= **1.13–1.41 ms/token** ceiling ⇒ 198.0 → 196.6–196.9 ms ⇒ ratio vs RKLLM
197.4 ms = **1.0025–1.004** (a +0.25–0.4 % win, roughly doubling the current
0.4–0.6 ms gap in our favour).

But that ceiling requires (a) static/calibrated activation quantization instead
of the shipped dynamic one (numerics change, quality re-validation, violates the
bit-exact gate), and (b) a DPU task performing fixed-point 16-bit
swish×up+quantize whose register semantics have zero vendor usage. A hybrid that
keeps the dynamic quantizer but moves only the activation to the NPU gains at
best `0.969 − 0.28..0.56 (NPU task) − ~0.2..0.3 (CPU quantize still needed)`
≈ **0.1–0.5 ms**, and still is not bit-exact.

**Under the project's bit-exact mandate the deliverable saving is 0.00 ms.**

## 5. Structural corollary for the Lead

Every one of the remaining 113 submit boundaries is separated by CPU work that
contains a **data-dependent reduction or nonlinearity**:

* qkv → attn_out: CPU attention (softmax reduction);
* attn_out → FFN: dequant + residual add + RMSNorm (reduction) + dynamic quantize;
* FFN → down: SwiGLU + dynamic quantize (this task);
* down → next qkv: dequant + residual add + RMSNorm + dynamic quantize.

All of them hit the same two blockers (O1 dynamic scale, O2 no fp32 on NPU).
So **113 submits/token (≈3.9 ms/token of fixed cost) is the structural floor for
the bit-exact CPU-assisted architecture**; there is no exact submit-merge lever
left on the NPU side. Remaining shippable gains are CPU-side (host labels
total ≈5.05 ms: attention 1.366, pack 0.720, copies 0.881, quantize 0.499,
E_1024_4 0.388, rmsnorm 0.387, …).

## 6. Effort estimate if someone later relaxes exactness (NOT recommended now)

2–4 weeks of focused work, high risk: reverse-engineer DPU-only BS/BN/EW/LUT
recipes (no vendor users, field semantics only partially documented in
`act/lut.md`), decide where per-channel weight dequant happens (RDMA per-channel
operands vs keeping it on CPU), build the LUT with out-of-range slopes for
SiLU, switch activation quantization to a static scale and re-qualify model
accuracy + generated ids, integrate as a third group in
`build_merged_submit`, then validate on hardware. No guarantee the DPU-only
int32-input arithmetic path works at all.

## 7. Artifacts delivered

* `scripts/probe_dpu_swiglu_exactness.py` — CPU-only exactness probe
  (captured-SiLU-LUT vs shipped fp32 SwiGLU+dynamic quantize; reports per-layer
  int8-code divergence, dynamic-scale mismatch, LUT range usage).
* `scripts/dpu_swiglu_exactness_result.json` — its output.
* This report: `oNPU/analysis/npufuse-task8-20261110.md`.
* Reference material used (all pre-existing): `tg-exp-npufuse/ref/npu/ops_rknn/`
  (`registers.xml`, `act/`), `ref/npu/docs/rk3588_trm.md`, driver source
  `/home/orangepi/rknpu-driver-fix-20260818/drivers/rknpu/`, RKLLM captures
  under `/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/`,
  oNPU analysis artifacts.

## 8. Recommendation

**Drop this lever.** Do not schedule NPU time for it. The exactness gate makes
it worth 0 ms, the hardware arithmetic cannot match fp32, and the dynamic-scale
round trip is architectural. The shippable path to a confirmed win remains the
CPU-side work on the critical path (tasks 1/6/7/10); the submit count is at its
bit-exact floor.
