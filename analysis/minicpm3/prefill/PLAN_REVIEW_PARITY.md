# MiniCPM3 comparison-basis review — current disposition

**Updated 2026-11-14.** Timing is compared on the declared cross-scheme basis: oNPU Q8_0 GGUF versus
RKLLM w8a8. The rival emits no token IDs, so output quality is not a bit-exact comparison against
RKLLM; it requires coherence/logit evidence and independent review. Do not reintroduce a W8A8-only
input constraint or treat that timing basis as a quality endorsement.

## Current build-qualified result

- **Shipped exact-FP32 attention:** prefill remains behind by **+64.7…+183.7 ms** across five
  strict-clock cohorts. Integrated effects from isolated candidate levers have not been measured.
- **Experimental FP16 NPU attention:** `cohort-224828` measured **1304.3 vs 1395.7 ms** prefill and
  **6.160 vs 5.923 tok/s** decode in one window. It remains default-OFF and is not approved: it emits
  **4 distinct IDs/64** with a period-2 cycle, and the defect is **UNIDENTIFIED**.
- Keep these results separate. Do not use the older 1399.5 ms comparator from another window to
  recalculate the FP16 margin, and do not call a timing-only result a quality-qualified win.

## Superseded analysis

The former claim that the defect was a certified FP16-rounding accumulation problem is contradicted
by later evidence: prefill top-1 agrees 128/128, the attention pool and all 62 `cache_k` tensors are
bit-identical, and JIT=0/1 token IDs agree. The divergence is post-prefill, with cause unidentified.
The proposed compensated-`c_kv` repair and its projected timing margin were not validated and are
not a current plan.

Rejected: a historical cross-window comparator and a modeled precision repair cannot establish the
current speed or quality verdict.

## Current gates

1. Keep exact-FP32 as shipped/default; measure integrated candidate effects in a pre-registered,
   same-window cohort.
2. Keep FP16 attention default-OFF until the actual generate-path trace and output defect are
   understood and independently reviewed.
3. Any hardware comparison requires manual root clock preflight and an exclusive window; quality
   capture also requires adequate disk headroom.

See `FINAL_SPEED_VERDICT.md`, `CACHE_IDENTICAL_CONTRADICTION.md`,
`ROUND21_PROBE_FAILURES_AND_LESSON.md`, and
`../../problems-20261113/PROBLEMS_AND_TODOS_FINAL.md` for current evidence and remaining gates.
