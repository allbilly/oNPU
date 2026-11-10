# What the 9,923 domain-1 helper tasks actually are (MiniCPM3 prefill)

Offline decode of the deterministic capture (`bo/gem5.bin` + `bo/gem6.bin` +
`submits/run1.jsonl`) and the vendor timing stream. CPU-only. Prior art read:
`analysis/npufuse-task8-20261110.md` (DPU-only 69-word task = data movement, DPU
stage/register map, chained DPU→CNA proven on hardware).

## TL;DR

The domain-1 stream is **NPU attention**: for every layer and each of the two 64-row
chunks, the vendor runs 40 heads x 2 matmuls (QK and PV) **in FP16 on the CNA**, each
preceded by a 69-word **DPU-only staging/format-conversion** task in the same chain:

* 9,920 helper submits = 62 layers x 2 chunks x 80 = **160 chains per layer** = 40 heads
  x (QK + PV) x 2 chunks; 80 per layer-chunk (matches the vendor timing cycles).
* 12 byte-identical programs = **4 FP16 matmul geometries x 3 per-core scratch sets**;
  each is a 2-task chain `[DPU 69-word movement/convert] -> [CNA FP16 matmul 108-word]`.
* Device time: 250.2 ms for the helpers (+18.6 ms for the 3-submit lm_head tail) =
  269 ms of dom1 `hw_elapse`, inside the vendor's ~1.47 s prefill. Per chunk ~2.0 ms.
* oNPU equivalent CPU work: the fused MLA attention, **553 ms** of the prefill host
  budget. That is the host gap this stream explains.
* **Exactness: NOT bit-exact.** The attention matmuls are FP16 CNA, oNPU's CPU MLA
  attention is exact FP32. The DPU staging part is data movement/format conversion
  (the class npu-fuse proved chainable/exact), but it exists only to feed the FP16
  matmuls.

## 1. Census of the dom1 submit stream

15 distinct task slices are re-submitted (one BO snapshot is enough):

| slice kind | distinct slices | submits | task list (per submit) |
|---|---:|---:|---|
| helper chains | 12 | 9,920 | 6 tasks = the 2-task chain `[A,B]` repeated for the 3 subcore entries |
| lm_head tail | 3 | 3 | 4 tasks: int8 CNA matmul m=1,n=8128,k=2560 + 12/16-word patch programs |

Substantiating facts:
* every helper submit has `core_mask` 1/2/4 (one core) and `number=6`; `subcores` is
  `(start,2)` repeated 3x, i.e. the same chain is presented to each subcore.
* the 12 helper programs fall into **3 address sets** ~16 MB apart inside the domain-1
  `internal` buffer (gem8, 46,006,272 B, base 0xefd8e000):
  set A `0xefe9e000/0xeff6a000/0xefd8e000/0xf0036000`, set B `0xf0d3e000/...`,
  set C `0xf1bde000/...`. Three ~15-16 MB scratch regions = **one set per core**.
* per-program submission counts are **868 = 62 layers x 14** (set A) and
  **806 = 62 x 13** (sets B, C) -> heads per core **14/13/13 = 40 heads**.
* 12 programs = 4 geometries x 3 cores; per layer each geometry is submitted exactly 40
  times (10 chunk-1 + ... no: 40 = the 40 heads of one chunk); total per layer
  = 4 x 40 = 160 = 2 chunks x 80. This matches the 80-dom1-submits-per-cycle timing.

## 2. Task A (69 words, `op_idx=0`, `enable_mask=0x18`): DPU-only staging

Verbatim example (gem5 task 34448): targets 0x1001 (DPU) and 0x2001 (DPU_RDMA);
69 words; blocks 0x40xx + 0x50xx only, no CNA/PPU words. Key values:

| register | value | meaning (npufuse-task8 stage map) |
|---|---|---|
| 0x1001/0x4004 DPU_OP_EN | 0x0e | DPU pipeline enables |
| 0x2001/0x5004 DPU_RDMA_OP_EN | 0x0e | RDMA enables |
| 0x1001/0x4020 dst | 0xeff6a000 | staging destination (inside dom1 scratch) |
| 0x2001/0x5018 SRC_BASE_ADDR | 0xefe9e000 | staging source (inside dom1 scratch) |
| 0x2001/0x5020 BS / 0x502c BN / 0x5038 EW | 0 | no BS/BN/EW operands |
| 0x1001/0x4070 EW_CFG | **0x383** | EW_BYPASS / EW_OP_BYPASS / LUT_BYPASS / RELU_BYPASS - **no arithmetic** |
| 0x1001/0x4084 OUT_CVT_SCALE | 0x00010001 | output converter scales (1,1) - raw pass-through |
| 0x4100-0x412c LUT regs | 0 | no LUT/activation |
| 0x1001/0x4058, 0x405c, 0x4030..0x403c | 0x20017, 0x3003f, 0x3f, 3, ... | surface geometry (row-blocked, ~64 rows x 16-wide blocks) |
| 0x1001/0x40c0 SURFACE_ADD | 0x400 | surface addressing |

Verdict: a **pure data-movement / format-conversion task** (the same class as
npufuse-task8's task 28639): it restages the attention operand (K or V for the current
head/chunk) from the internal buffer into the CNA RHS surface. No math beyond format
conversion; if in/out are both FP16 this is exactly a layout copy (bit-exact class).

## 3. Task B (108 words, `op_idx=1`, `enable_mask=0xd`): FP16 CNA matmul

CNA register block 0x201, 108 words. Geometry decode (its own M/K/N formulas; these are
**not** the int8 recipe - `op_idx=1` and FP16):

| program (m,n,k) | 0x1020 (w,h) | 0x1024 k | 0x1030 weight_bytes | 0x1034 bytes/kernel | 0x1038 n | CNA lhs/rhs/dst |
|---|---:|---:|---:|---:|---:|---|
| (64, 64, 96) | 1,64 | 96 | 12,288 | 192 = 2*96 -> **FP16** | 64 | q @ K^T, ctx 64 |
| (64, 128, 96) | 1,64 | 96 | 24,576 | 192 | 128 | q @ K^T, ctx 128 |
| (64, 64, 64) | 1,64 | 64 | 8,192 | 128 = 2*64 | 64 | P @ V, ctx 64 |
| (64, 64, 128) | 1,64 | 128 | 16,384 | 256 | 64 | P @ V, ctx 128 |

Other CNA words: 0x100c=0x20000120, 0x1010=0x410, 0x1028=1, 0x102c=64, 0x1040=0xb1,
0x1044=3, 0x107c=12, 0x1084=(1<<16)|64, 0x1088=k, 0x400c=0x1e4, 0x4010=0xa8000002,
0x4084=1, 0x40c0=0x40.

Interpretation (fits MiniCPM3 MLA: 40 heads, key_length 96, two 64-token chunks):
- **QK**: m=64 (chunk tokens) x k=96 (q/k head dim) x n=context (64 for chunk 1, 128 for
  chunk 2) -> attention scores.
- **PV**: m=64 x k=context x n=64 (v head dim) -> per-head attention output.
- Softmax is **not** on the NPU here: EW/LUT are bypassed in every helper program ->
  the softmax runs on the CPU between the QK and PV submits (vendor-side host work).
- The RHS of every program is the staging surface written by task A; lhs is the chunk's
  q or P; the same 12 byte-identical programs are re-submitted per head, so per-head
  addressing/data is supplied by the surrounding pipeline (open detail, see §6).

## 4. Where the 250 ms goes / mapping to oNPU CPU labels

| vendor dom1 work | chains/layer | device ms (total) | oNPU CPU counterpart (prefill budget) | host ms |
|---|---:|---:|---|---:|
| QK fp16 (ctx 64 + 128) | 80 | ~125 | `CPU:rockchip_cpu_mla_qk` inside the fused attention | ~553 combined |
| PV fp16 (ctx 64 + 128) | 80 | ~125 | `CPU:rockchip_cpu_mla_pv` inside the fused attention | (fused label 553) |
| DPU staging | 160 (in-chain) | (inside the 250) | layout/copy/convert part of the same attention path (`E_*`, copies) | small |
| (CPU softmax, vendor) | - | 0 on NPU | `rockchip_cpu_mla_softmax` part of the fused 553 | - |
| lm_head tail (3 submits) | 1 | 18.6 | oNPU lm_head int8 on NPU | 0 |

oNPU prefill host budget (Lead's decomposition): fused CPU MLA attention **553 ms**,
projection **255 ms**, other host **~430 ms** (rockchip_dequantize 38.9,
rockchip_quantize 58.1, int8_swiglu_pack 76.4, cpu_rmsnorm 16, E_* ~55, copies ~51).
The dom1 stream only addresses the **attention 553 ms**; it contains no
projection-sized geometry (no k=2560 matmuls except the 3-submit lm_head tail), so the
255 ms projection and the ~295 ms of dequant/quant/swiglu/rmsnorm/E_*/copy labels are
NOT covered here - vendor also runs most of those on the CPU (its ~690 ms host share).

## 5. Offload-ceiling table (dom1-class work only)

| item | host saving ceiling (oNPU prefill) | NPU cost if offloaded | exactness verdict |
|---|---:|---|---|
| QK + PV attention matmuls | up to ~553 ms gross (the fused CPU MLA attention); realistically ~500-550 minus the CPU softmax/staging that would remain | ~+250 ms device time (~83 ms/core at the measured 2.0 ms/chunk; vendor NPU is at ~53% utilisation so there is headroom) | **NOT bit-exact**: FP16 CNA arithmetic vs oNPU's exact FP32 attention. Cannot be adopted under the "identical generated_ids" bar without empirical ID verification, and it changes the attention numeric basis. |
| DPU staging / layout+format movement | small (part of the 553) | included above | data-movement class is bit-exact-compatible (npu-fuse proved DPU-only chains); but it is only staging for the FP16 matmuls, so it is not independently useful. |
| lm_head int8 tail | 0 (oNPU already does int8 lm_head on NPU) | - | exact int8 |

Fairness note: the vendor reaches its prefill time with **FP16 attention on the NPU**.
The current "W8A8 vs W8A8" comparison therefore has oNPU computing attention in exact
FP32 on the CPU while the vendor computes it in FP16 on the NPU. If the benchmark keeps
the bit-exact bar for oNPU, this lever has a **host ceiling of ~0 ms** (numerics would
change); the actionable host targets remain the CPU attention/softmax itself (553 ms)
and the projection (255 ms), i.e. host-side optimisation, not NPU offload.
If the team decides that matching the vendor's numerics is acceptable, the offload
ceiling is ~550 ms of host time for ~+250 ms of NPU device time - by far the largest
single lever left on prefill.

## 6. Open details

1. How per-head data is addressed: the 12 helper programs are byte-identical for all 40
   heads, so the per-head K/V (or q/P) content must be placed at the same scratch
   addresses by the surrounding submits (previous NPU op / host). Reproducing this
   exactly needs the per-submit task-start ordering, not just the programs.
2. Softmax implementation on the vendor CPU side (not in these captures).
3. Whether the vendor also runs the MLA **projection** on the NPU (dom0 has 8 submits per
   core per chunk; oNPU's CPU projection is 255 ms). Not part of the dom1 stream;
   needs the dom0 op inventory mapped to the MiniCPM3 graph (follow-up).
4. DPU staging format: source/destination surfaces look FP16-shaped; one targeted
   capture with distinct input patterns would confirm whether any conversion is lossy.
