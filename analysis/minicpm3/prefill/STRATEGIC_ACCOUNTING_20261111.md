# MiniCPM3 prefill — historical accounting, current disposition

**Updated 2026-11-14.** The original soak-v4 budget and “bit-exact path cannot win” conclusion are
not current. In particular, the old vendor host total and arithmetic derived from it are unsupported
by the ioctl trace boundaries. Use `PREFILL_TABLE_CPU_NPU.md` for trace measures and
`FINAL_SPEED_VERDICT.md` for the shipped-build result.

## Current build-qualified evidence

- **Shipped exact-FP32 attention:** behind by **+64.7…+183.7 ms** across five strict-clock cohorts.
  The five candidate levers have passed CPU goldens, but their integrated timing effect is unmeasured.
- **Experimental FP16 NPU attention:** `cohort-224828` measured **1304.3 vs 1395.7 ms** prefill and
  **6.160 vs 5.923 tok/s** decode in one same-window cohort. It emits **4 distinct IDs/64** with a
  period-2 cycle. The output defect is **unidentified**; the path remains default-OFF and is not a
  quality-qualified or shipped-build win.
- **Output evidence:** FP16-vs-exact prefill logits have top-1 agreement **128/128** (max |Δ| 0.0064);
  the attention pool and all 62 `cache_k` tensors are bit-identical. The divergence is post-prefill,
  with cause **unidentified**. The former systematic-rounding explanation is not supported.

## Vendor trace accounting

Three RKLLM traces report mean per-core inter-submit gap sums of **634.359 / 630.002 / 673.973 ms**
(mean **646.111 ms**), per-core `hw_ns` busy means of **780.806 / 778.065 / 773.579 ms** (mean
**777.483 ms**), and mean JSONL span **1449.062 ms**. The **25.468 ms** residual is unallocated.
The gap sum is not a complete host-phase total; the per-core busy estimate is not a wall-reconciled
device phase. The decoded programs establish that the vendor uses FP16 CNA attention, but do not
provide an operation-level timing allocation. Do not subtract per-core busy from wall and call the
remainder host CPU time.

## Disposition

Rejected: per-core busy and inter-submit-gap estimators do not establish host totals or phase savings;
isolated lever deltas are not additive without an integrated, matched-window measurement.

Keep exact-FP32 as the shipped/default path. Measure the combined exact-FP32 candidate in a
pre-registered same-window cohort before changing its verdict. Keep FP16 attention default-OFF until
the output defect is understood and independently reviewed. Hardware follow-up requires the manual
root clock preflight and an exclusive hardware window.

Sources: `PREFILL_TABLE_CPU_NPU.md`, `FINAL_SPEED_VERDICT.md`,
`FINAL_VALID_PAIRED_COHORT.md`, `CACHE_IDENTICAL_CONTRADICTION.md`,
`ROUND21_PROBE_FAILURES_AND_LESSON.md`, and
`../../problems-20261113/PROBLEMS_AND_TODOS_FINAL.md`.
