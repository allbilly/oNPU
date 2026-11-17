# Decoded domain-1 helper tasks — vendor NPU attention path (historical capture)

Offline decode of the deterministic capture (`bo/gem5.bin` + `bo/gem6.bin` +
`submits/run1.jsonl`) and the vendor timing stream. CPU-only. Prior art read:
`analysis/npufuse-task8-20261110.md` (DPU-only 69-word task = data movement, DPU
stage/register map, chained DPU→CNA proven on hardware).

**Scope:** program identities and task geometry from this capture. The earlier host-time
counterpart, offload-saving ceiling, and per-phase comparison are not supported by the trace
boundaries. Current derived timing measures are in
`../prefill/PREFILL_TABLE_CPU_NPU.md`.

## TL;DR

The domain-1 stream is **NPU attention**: for every layer and each of the two 64-row
chunks, the vendor runs 40 heads x 2 matmuls (QK and PV) **in FP16 on the CNA**, each
preceded by a 69-word **DPU-only staging/format-conversion** task in the same chain:

* 9,920 helper submits = 62 layers x 2 chunks x 80 = **160 chains per layer** = 40 heads
  x (QK + PV) x 2 chunks; 80 per layer-chunk (matches the vendor timing cycles).
* 12 byte-identical programs = **4 FP16 matmul geometries x 3 per-core scratch sets**;
  each is a 2-task chain `[DPU 69-word movement/convert] -> [CNA FP16 matmul 108-word]`.
* The old capture reported 250.2 ms of aggregate helper `hw_elapse` plus 18.6 ms for the
  3-submit lm_head tail. This is the sum over submitted tasks, not a wall-time phase or a
  host/device reconciliation.
* The decode establishes that the vendor uses FP16 CNA QK/PV programs. It does not measure
  the corresponding oNPU CPU work or establish a host-time saving.
* FP16 CNA and FP32 CPU attention use different arithmetic, but this capture alone does not
  establish the cause of the later output divergence. The FP16 path remains default-OFF;
  current output evidence says the divergence is post-prefill and its cause is unidentified.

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

## 4. Timing and operation-allocation limits

The decoded program sequence supports identifying the vendor's FP16 QK/PV attention path. It does
not assign measured elapsed time to QK, PV, softmax, or host-side preparation. The reported
`hw_elapse` sum is accumulated across parallel per-core submits; it is not a wall-time saving or a
direct counterpart to an oNPU CPU profile label. See `../prefill/PREFILL_TABLE_CPU_NPU.md` for the
separate vendor gap and busy estimators.

The declared timing basis is oNPU Q8_0 GGUF versus RKLLM w8a8. Timing equivalence does not establish
output quality. The experimental FP16-attention path remains default-OFF because its generated output
defect is unexplained; no offload-saving ceiling is counted as a current projection.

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
