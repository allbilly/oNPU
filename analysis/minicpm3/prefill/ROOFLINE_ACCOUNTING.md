# MiniCPM3 prefill — historical roofline analysis, current disposition

**Updated 2026-11-14.** This analysis is not a current savings budget or path-to-win forecast. The
causal MAC-count correction remains a kernel-work measurement, but its former efficiency, floor,
headroom, and “arithmetically possible/impossible” conclusions did not establish end-to-end savings.
All such projections are withdrawn and count as **zero**.

## Retained measurements

- The measured A76 vector FMLA ceiling used in the original analysis was **2.00 vector-FMLA/cycle**
  at 2.256 GHz across four cores.
- For the documented causal QK/PV geometry, `Σ(r+1) = 8256` keys across 128 rows. The resulting
  operation count is **179.65 MMAC**; charging all rows for all 128 keys would produce the
  non-causal count **356.52 MMAC**.
- In the recorded microbenchmark, causal ON measured **7.72 ms/call** and causal OFF **12.00
  ms/call**. This measures that harness and geometry, not an end-to-end optimization.
- Tested local candidates include k-pair projection, which has a measured local increment, and
  several attention/worker changes that were neutral or slower in their named experiments. Their
  results are not additive and do not predict the combined candidate.

## Current build-qualified result

The shipped exact-FP32 MiniCPM3 prefill remains behind by **+64.7…+183.7 ms** across five
strict-clock cohorts. The combined exact-FP32 candidate has not been measured.

The experimental FP16-attention path measured **1304.3 vs 1395.7 ms** in `cohort-224828`, but
emitted **4 distinct IDs/64** with a period-2 cycle. Its output defect remains **UNIDENTIFIED**;
the path is default-OFF and is not an approved quality-qualified result.

Rejected: a causal work count or theoretical machine ceiling does not prove an attainable floor,
and a projected fraction of that floor is not a measured saving. Measure the integrated candidate
in a pre-registered same-window cohort; keep FP16 attention withheld until its generated-arm trace
and output defect are understood.

Sources: `FINAL_SPEED_VERDICT.md`, `FINAL_VALID_PAIRED_COHORT.md`,
`PREFILL_TABLE_CPU_NPU.md`, `roofline-correction/README.md`,
`CACHE_IDENTICAL_CONTRADICTION.md`, and
`../../problems-20261113/PROBLEMS_AND_TODOS_FINAL.md`.
