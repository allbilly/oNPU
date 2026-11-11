# MiniCPM3 prefill — where the gap really is (2026-11-10, Lead, direct measurement)

## The decisive measurement
Stock RKLLM runner wrapped with an LD_PRELOAD ioctl shim that reads the driver's
`hw_elapse_time` after every blocking `DRM_IOCTL_RKNPU_SUBMIT` (reference-only;
oNPU code never calls librknnrt). Artifacts + audit:
`analysis/minicpm3/rkllm-regs/vendor-timing/` (`onpu_vendor_ioctl.c`,
`vendor_submits_{1,2,3}.jsonl`, `VERIFY.md`).

| | wall | NPU busy / core | host (wall − NPU) |
|---|---:|---:|---:|
| vendor RKLLM prefill (3 trials) | 1468 / 1446 / 1496 ms | **~780 ms** (690 matmul + 90 attention) | **~690 ms** |
| oNPU prefill (current stack) | 1683.9 ms | **461.7 ms** | **~1222 ms** |

Vendor structure: 124 cycles of `[24 dom0 matmul submits (~8.4 ms) + 80 dom1
attention submits (~1.9 ms)]` = 62 layers x 2 chunks of 64 rows. The vendor does
**not** tile m=128: every k>2048 matmul is an A16/C4 M=64 chain (14+50) and its
NPU re-streams weights 2x, exactly like oNPU — its NPU is 320 ms **slower**.

## Consequence
The prefill gap is **host-side**, and the host gap is one lever: the vendor runs
MLA attention QK+PV as **FP16 CNA matmuls on the NPU** (dom1 helpers; 160 chains
per layer = 40 heads x (QK+PV) x 2 chunks; 250 ms NPU device, softmax stays on
CPU), while oNPU runs exact FP32 attention on the CPU for 553 ms.
Vendor host 690 ≈ oNPU host 1222 − QK/PV 553 + CPU softmax ~120.

Retracted/refuted premises:
- "vendor tiles m=128, oNPU tiles 64 ⇒ NPU phase halvable": the executed SDK
  register recipe has no m=128 deep-K task; a whole-K 128-row A tile does not fit
  CBUF (`0x1044 = m*k/64 <= 2000`); the vendor also does 2x64 passes and also
  streams weights twice. oNPU's 462 ms NPU phase is already better than the
  vendor's 780 ms.
- "closing the last ~222 ms needs the SDK M128/A16-C4 tiling port": the tiling
  port is at best an ioctl-count lever (~-11 ms) and may regress. The 128-row
  deep-K chain (`ONPU_SDK_DEEPK`) is bit-exact but streams the weight 2x, same as
  today.

## Live host-side tracks (bit-exact unless stated)
1. **NPU FP16 MLA absorbed projections for prefill only** (stream-diag):
   removes `CPU:rockchip_cpu_mla_projection` 273.9 ms; raw arm measured +60…+90
   because the grouped-op payload repack costs 227.5 ms CPU + 60 ms copies
   (arm D1: `analysis/minicpm3/prefill/npumla-ab/D1/`). With a dedicated C pack
   kernel the net should be ≈ -215 ms. Numerics: fp16 activations in the two
   absorbed projections; gate = identical 64 generated_ids.
2. **Fused prefill attention optimisation** (host-attn): 553-564 ms at ~
   4.46 ms/layer-chunk; qk part is head-blocked (4 heads share a K block) but
   still re-reads K per row; row-group blocking / smaller key blocks / spill
   relief could take 50-100 ms, bit-exact (uint32 equality).
3. **Host EW folds** (host-fuse): swiglu pack 77.9, quantize 74.5, dequantize
   40.9, E_28toks2A256029 38.5, copies 50.7 → target 40-60 ms, bit-exact.
   Shipped quant-reuse fold already in hand (~12-15 ms).
4. **Vendor-style FP16 NPU attention** (npu-fuse, GO/NO-GO): could remove up to
   ~550 ms host for ~+250 ms NPU (net -300), but it changes QK/PV numerics ⇒
   only acceptable if the 64 generated_ids are unchanged. Blueprint:
   `analysis/minicpm3/rkllm-regs/DOM1_HELPERS.md`.

## Method notes
- Warm prefill probe protocol: `scripts/probe_prefill_deepk_ab.sh` arm A2 (full
  winning env from `scripts/run_soak_coldstart.py`, 128-token prompt, 3 warmups,
  2 runs, `first_token_ms`); compare arms within one session, >=2 trials/arm
  (session baseline A2 = 1748.9 / 1695.0 ms; recorded 1683.9).
- Never edit `/home/orangepi/tg-exp-stream` or `/home/orangepi/tg-decode-all`;
  candidates come as diffs and get their own tree.

## DECISION (2026-11-10, Lead; user-authorized)
The user explicitly authorized the vendor-style **FP16 NPU attention** path for MiniCPM3
prefill. This is the lever that actually closes the gap: RKLLM runs MLA attention
QK+PV as FP16 CNA matmuls on the NPU (250 ms device) while oNPU runs exact FP32
attention on the CPU (553 ms). Every bit-exact host lever left sums to <= -120 ms
optimistically, so the 228 ms gap is unreachable without changing attention numerics.

Consequence for the benchmark basis: generated_ids WILL change vs the recorded FP32
reference (measured evidence: the smaller FP16 NPU absorbed-projection change already
diverges at token 3). The evaluation basis for this lever therefore becomes
**quality parity vs the FP32 CPU reference (logit/attention error below the greedy
top-1 margin, held-out NLL screen) plus a newly recorded reference run**, with the
decode path kept untouchable (decode win must survive).

Implementation (GO, npu-fuse cost model -491 ms central / -330 pessimistic):
`analysis/minicpm3/prefill/attn-npu/REPORT.md` — switch prefill MLA to the vendor's
unabsorbed form: two grouped FP16 expansions (k_nope/v from the latent cache) + QK
(40 groups, m=128, n=128, k=96) + PV (k=128, n=64) as version-8 dynamic row-major
FP16 grouped plans, with the exact-order CPU softmax preserved. Host packs/softmax/
unpack 200 ms, NPU 128 ms; removes 553 (attention) + 256 (projections) + 27 (value
transpose) = 836 ms. Expected TTFT ~1193 ms vs RKLLM 1461.6 -> +18%.
Wiring: npu-fuse (graph/program) + stream-diag (pack/replay plumbing, N16K32,
dynamic weights); qualifier: verifier (QUALIFICATION.md, FP16-simulation error model).
Bit-exact margin still landing separately: ONPU_PREFILL_QUANT_REUSE (-11 ms measured,
64/64 ids identical), residual fold parked (symbolic-shape guard crash).
