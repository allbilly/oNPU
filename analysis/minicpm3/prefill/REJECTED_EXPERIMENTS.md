# Rejected prefill experiments (2026-11-10, session 4)

Three experiments tried against the remaining ~−300 ms prefill gap; all reverted,
tree is back to the committed rows1 snapshot
(`rockchip_mla_attention.c` sha256 361e27a1…). Numbers are from the same
`probe_prefill_profile.sh` recipe with the full lever stack, flag `ONPU_MLA_HEAD_BLOCK=4`.

## 1. Row-pair head blocking in qk/pv — REJECTED (slower)

Idea: extend the decode head blocking so *two query rows* share one packed-K
load (qk) / one latent-cache load (pv), i.e. 8 outputs per load instead of 4.

Measured: TTFT **2118 / 2124 ms** (vs 1850 / 1853 baseline), CPU MLA qk
**392.1** (vs 286.9), pv **449.4** (vs 287.9).

Diagnosis: the row-pair variants kept the per-head/per-row pointers in small
arrays (`const float *p[4][2]`, `q[4]`) indexed by loop variables, which compiles
to stack spills; and qk's 16 accumulators plus the two-row query pointers exceed
the NEON register budget. Reverted. A retry would need fully unrolled named
pointers/accumulators; the register budget makes a large win unlikely for qk
(4 heads × 2 rows × 4 key lanes = 32 FP32x4 accumulators = all 32 registers).

## 2. SDK prefill tiling flag (`ONPU_INT8_SDK_PREFILL=1`) — NEUTRAL here

The recorded MiniCPM3 recipe runs with SDK prefill disabled. Enabling it gives
identical NPU labels and TTFT (1849.4 / 1850.7 ms; `64_12288_2560` still
209.6 ms), i.e. the SDK path has no qualified tiling for k=2560/4096/2304 and
falls back to the same kernel. No change.

## 3. Vectorised softmax division / tail zeroing — NEUTRAL (reverted)

The fused MLA softmax kernel divided and tail-zeroed one element at a time.
Replacing both with float4 loops (identical IEEE per-lane results; 14/14
softmax+attention tests pass) changed nothing: softmax label 118.8 vs 119.9 ms,
TTFT 1853.4/1855.6 vs 1850.5/1853.1. The kernel is **memory-bound on the padded
score buffer**, not by the scalar loops: it writes `40 heads × 128 rows × 639
stride × 4 B = 13 MB` per call while only `40 × 128 × 128 = 2.6 MB` is used, so
~10 MB of tail zeros × 62 calls ≈ 620 MB per prefill. Reverted.

## Redirected idea (recorded for the next pass)

The 13 MB padded score buffer is written by both qk (scores) and the fused
softmax (out) every layer: ~2 × 620 MB of tail traffic per prefill. Reducing the
padded stride (`context + capacity - 1` → `context + rows - 1`, or dropping the
tail-zero contract) could save ~40-60 ms in softmax and a similar amount in qk,
but it changes the replay's packed input layouts (`mark_zero_tail`), so it needs
a careful graph-level change with bit-exact gates.
