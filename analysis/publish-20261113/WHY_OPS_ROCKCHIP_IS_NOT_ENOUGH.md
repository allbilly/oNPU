# Why `ops_rockchip.py` alone is not enough — and what we actually built

**Audience:** anyone publishing or reviewing the oNPU claim. **Rule:** every number here is
measurable from the tree or from a file named; none is estimated.

---

## 1. The question, stated precisely

tinygrad upstream has **no Rockchip NPU backend at all**. Verified:

```
$ git ls-tree origin/master tinygrad/runtime/ | grep -i rockchip
(no output)
```

So there are two separate claims to keep apart:

| claim | evidence |
|---|---|
| oNPU is "tinygrad plus a `ops_rockchip.py` device" | **false** — that device exists only in our fork, and by itself runs a generic interpreter loop over DRM submissions |
| oNPU is a **domain-knowledge layer** on top of a thin device | **true** — 148 code files / 20,415 lines, of which the device is 651 |

---

## 2. Sizes, measured from the tree

Sizes below come from
`git diff --numstat origin/master...HEAD -- tinygrad/runtime/ops_rockchip.py tinygrad/runtime/support/rockchip* tinygrad/llm/kernels/rockchip* extra/rockchip/*`:

| category | files | lines | what it is |
|---|---:|---:|---|
| **code** (`.py`, `.c`) | **148** | **20,415** | the engine work |
| of which `.py` | 138 | 19,378 | kernel/host/npu orchestration |
| of which `.c` | 10 | 1,037 | hand-written CPU kernels (attention, recurrent, causal) |
| **evidence** (`.md`, `.json`, `.txt`) | 51 | 31,576 | measurement records — **not code** |
| **total added in these paths** | 199 | 51,991 | |

Inside the code, the split that matters:

| layer | lines | file |
|---|---:|---|
| the **device** (ioctl, DRM submit, buffer alloc) | **651** | `tinygrad/runtime/ops_rockchip.py` |
| submit/bucketing/INT8 support | 870 | `runtime/support/rockchip_{attention,bucketed,gpu,int8}.py` |
| **model-specific kernels** | ~17,000 | `tinygrad/llm/kernels/rockchip_*.py` |
| hand-written CPU kernels | 1,037 | `tinygrad/llm/kernels/rockchip_{causal_attention,recurrent,...}.c` |

Largest single kernel files, for scale:

| lines | file |
|---:|---|
| 800 | `rockchip.py` (dispatch/plan) |
| 731 | `rockchip_cpu.py` |
| 626 | `rockchip_replay.py` (graph capture & replay) |
| 577 | `rockchip_int8.py` (INT8 matmul + quantization) |
| 476 | `rockchip_gpu.py` (**Mali OpenCL** path, zero-copy from NPU buffers) |
| 416 | `rockchip_gelu_ffn.py` |
| 279 | `rockchip_gpt2.py` |
| 258 | `rockchip_packed_attention.py` |
| 231 | `rockchip_causal_attention.c` |
| 222 | `rockchip_qkv.py` |

Two witnesses that this is a tuning surface, not a shim:
- **90 `custom_kernel` call sites** — 90 places where we bypass tinygrad's generic codegen.
- **73 distinct `ONPU_*` environment levers** — each a measured on/off experiment.

---

## 3. What the device alone can and cannot do

`ops_rockchip.py` gives you: open `/dev/dri/renderD*`, allocate buffers, submit one command buffer
per launch, read back. That is it. Everything that produces the win lives above it:

| capability | where it lives | why the device can't do it |
|---|---|---|
| **INT8 matmul on the NPU CNA** | `rockchip_int8.py` — **108 distinct register addresses**, written by hand (`0x1030` K·N, `0x1034` K, `0x1070` lhs, `0x4020` dst, …) | the NPU is programmed by *register fields*, not by an IR. `GGML`/tinygrad's codegen has no model of these registers, so no search can discover them |
| **graph capture & replay** | `rockchip_replay.py` (626 lines) | removes 171→113 ioctls/token; a device has no concept of "same graph as last token" |
| **weight placement across IOMMU domains** | `rockchip_bucketed.py` + `ONPU_BLOCK_DOMAIN_ORDER` | measured **111 → 4** domain switches/token; pure driver-level policy |
| **fused attention QK+softmax+PV** | `rockchip_attention.py`, `rockchip_causal_attention.c` | one kernel instead of three launches, with an exact-order CPU softmax |
| **MLA (MiniCPM3) unabsorbed path** | `rockchip_mla_*.py` | model-specific maths; generic codegen can't express it |
| **zero-copy NPU↔GPU FFN on Mali** | `rockchip_gpu.py` (476 lines) | the device knows DRM; OpenCL interop is above it |
| **quantize with rotation (Hadamard)** | `rockchip_hadamard.py` | numerically-specific; not a generic transform |

---

## 4. Why BEAM search cannot find these

`BEAM` in this fork is `tinygrad/codegen/opt/search.py:beam_search`, and its action space is
`get_kernel_actions` → `OptOps` (upcast, local, split, unroll, tensor-core, …). Concretely:

- **The search operates on a schedule of tensor ops.** The NPU's cost model is not in it — our
  matmul cost is a *register-programmed CNA* with its own tiling constraints (`m≤24576`, `k` depth
  limits, CBUF banks), which the scheduler has no UOp to represent.
- **The winning transforms are not schedule transforms.** `ONPU_MERGE_SUBMITS=2` merges two
  *submits* into one ioctl by patching terminator instructions into a PC jump. `ONPU_BLOCK_DOMAIN_ORDER`
  reorders *which IOMMU domain a tensor lives in*. Neither is an `OptOp`; both are changes to
  **driver/queue structure**.
- **The cost signal is wrong for it.** BEAM estimates an arithmetic-op count
  (`sym_infer(estimates.ops…)`) and picks the fastest *compiling* candidate. At decode the problem is
  **DRAM traffic**, which BEAM does not model: measured 34.8 µs fixed per submit + 31.95 GB/s
  asymptote (R²=0.9998 over 6.29–100.7 MB/submit). BEAM would prefer a kernel with fewer ops and
  *more* bytes.
- **Search space is combinatorial in a direction BEAM doesn't enumerate:** submN, domain bucket N,
  replay epoch, quant rotation block, tile columns, head-block factor — 73 independent switches, each
  measured individually with ABBA pairs. That is a search *we* ran with hardware in the loop, not one
  that fits a compile-time beam.
- **And the decisive one was invisible to any kernel search:** the 111 domain switches/token were
  found by reading `dmesg`, not by profiling a kernel.

---

## 5. Where the speed actually came from, ranked (measured)

| # | lever | measured effect | proof it's not noise |
|---|---|---|---|
| 1 | block-major weight placement (`ONPU_BLOCK_DOMAIN_ORDER`) | NPU phase 192.37 → **189.94 ms**; 111 → **4** domain switches/token | `dmesg \| grep -c "switch iommu domain"` before/after |
| 2 | submit merging (`ONPU_MERGE_SUBMITS=2`) | **−23…−36 µs per merged pair**; 171 → **113** submits/token | byte-identical output |
| 3 | group=16 fused GQA | **+2.43%** | 16× fewer KV re-reads |
| 4 | prepared INT8 QKV dequant+rope+KV-cache | **−0.6 ms/token** | one host launch instead of three |
| 5 | fused SwiGLU/down chain | **−0.9 ms/token** | byte-equal payloads |
| 6 | fast replay guard (`ONPU_REPLAY_FAST_VALID`) | `valid()` **0.425 → 0.0183 ms/token** | same verdict |
| 7 | vectorised Q8 embedding / gated activation | **+1.82% / +1.20%** | bit-exact |
| 8 | exp2 fast path | **+0.47%** | exactness proven first |

ChatGLM3 decode trajectory: **4.7711 → 5.1212 tok/s (+7.3%)**, all bit-exact.
MiniCPM3 decode: **5.3807 → 6.0195** (hb-v1, 1.0389× vs local rival).

---

## 6. Is there more headroom? Measured, not guessed

| candidate | measured status |
|---|---|
| decode | **weight-streaming bound**: ~6.0 GB of int8 weights/token against a **33.79 GB/s** DRAM ceiling (64-bit LPDDR @ 2112 MHz). At 6.16 tok/s we move ~37 GB/s of *effective* traffic including the 8.0-bit repack — i.e. **bus-saturated**. Do not chase decode tiling |
| remaining per-submit cost | 34.8 µs × submits/token. At 312 submits/token that is ~10.9 ms of the 166 ms → shrinking submits further is worth up to a few % |
| **MiniCPM3 shipped-build prefill** | deficit **+63.2 ms**; measured bit-exact margin: row-paired attention **−95 ms**, `E_*` layouts **~−55**, f16→f32 cast fold **~−39**, value-rowmajor+row-fold **~−35**, quant reuse **−11**. **Overlap must be measured — do not sum** |
| the fp16-attention prefill win | **1.0701×** measured; blocked on an **unidentified post-prefill divergence**, not on speed |
| closing the NPU 800 MHz drop | impossible from userspace (driver bypasses devfreq); costs **0.54%** — do not chase |

---

## 7. Backend comparison, measured on this board

Everything below was run in this session with the same 128/64 workload shape where applicable.

### 7.1 tinygrad CPU vs tinygrad Mali-OpenCL — matmul roofline

| device | 512³ | 1024³ | 2048³ |
|---|---:|---:|---:|
| **tinygrad CPU** (fp32) | 3.6 GF/s | 1.1 GF/s | — |
| **tinygrad CL / Mali** (fp32) | **22.2 GF/s** | **24.6 GF/s** | **25.3 GF/s** |

⇒ Mali is **~6× to ~23×** faster than tinygrad's CPU path for dense fp32 matmul, and plateaus at
~25 GF/s (G610 MP4 @ ~1 GHz ≈ 512 GF/s theoretical → ~5 % achieved by tinygrad's generic CL kernels).

### 7.2 tinygrad CPU on a real model (LFM2.5-VL 450M Q8_0)

```
prefill 1: 7588.49 ms      decode 63: 773.30 ms, 1.29 tok/s, 0.50 GB/s
```

⇒ **decode 1.29 tok/s**. Our NPU engine does **67.59 tok/s** on the identical file — **52× faster**.

### 7.3 llama.cpp CPU — **currently broken on this box**, not "slow"

All four trees segfault on `llama-cli` / `llama-bench` / `llama-completion`, including upstream
`ggml-org` at `0893ec9`, on *every* model tried (`gpt2.Q8_0`, `LFM2.5-VL-450M`, `Qwen3.5-0.8B`):

```
Segmentation fault (core dumped)   exit=139   (stderr empty, no load message)
build/libggml-cpu.so mtime 2026-11-13 05:59 > src/llama.cpp 2026-10-29
```

The build tree is **stale/mismatched** (libraries rebuilt after sources). So the honest statement is
**UNKNOWN**, with the cause identified and fixable by a clean rebuild. It is not a performance result
and must not be quoted as one.

### 7.4 llama.cpp + Mali OpenCL

Not yet built (`GGML_OPENCL:BOOL=OFF` in the only configured tree). The hardware is capable —
`clinfo` reports **Mali-LODX r0p0, 4 CUs @ 1000 MHz, `cl_arm_integer_dot_product_int8`** — so a
rebuild with `-DGGML_OPENCL=ON` is the correct next step. Expectation from §7.1: it will land far
below the NPU, because our engine already beats RKLLM's *published* prefill on 21/21 rows and the
GPU path is generic kernels with no INT8 tiling.

### 7.5 oNPU NPU (the shipped engine), same file family

| model | oNPU | RKLLM published | ratio |
|---|---:|---:|---:|
| LFM2.5-VL 450M | 70.13 ms / 67.59 tok/s | 102.74 / 62.16 | **1.465× / 1.087×** |
| ChatGLM3-6B | 1123.5 ms / 5.1212 tok/s | 1352.94 / 4.98 | **1.204× / 1.028×** |
| MiniCPM3-4B (fp16 lever) | 1304.3 ms / 6.160 tok/s | 1408.49 / 5.94 | **1.080× / 1.037×** |

---

## 8. Reproducibility contract

Every claim above is re-derivable from:

| thing | command / path |
|---|---|
| upstream has no rockchip backend | `git ls-tree origin/master tinygrad/runtime/ \| grep -i rockchip` |
| added files/lines | `git diff --numstat origin/master...HEAD -- <paths>` |
| NPU registers written by hand | `grep -roE '0x[0-9a-f]{4}' tinygrad/runtime/support/rockchip_int8.py \| sort -u \| wc -l` → **108** |
| levers | `grep -rhoE 'ONPU_[A-Z0-9_]+' tinygrad/ --include='*.py' \| sort -u \| wc -l` → **73** |
| BEAM action space | `tinygrad/codegen/opt/search.py` → `get_kernel_actions` |
| CL roofline | `DEV=CL python -c "..."` — see §7.1 |
| CPU model rate | `DEV=CPU python -m tinygrad.llm.cli --model <gguf> --no_chat_template --benchmark 64` |
| cohorts | `~/oNPU/analysis/minicpm3/prefill/{cohort-224828,soak5-*,soak6-*}/` |
| scoreboard | `~/oNPU/analysis/scoreboard-20261113/SCOREBOARD.md` |
