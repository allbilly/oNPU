# MiniCPM3 prefill — retired roofline/path-to-win forecast

**Updated 2026-11-14.** This forecast's projected savings and win totals are withdrawn and count as
**zero**. The causal-work correction below is a kernel-work measurement; it does not establish
attainable end-to-end savings or a path to parity. The older efficiency percentages used inconsistent
denominators and are removed.

## Current build-qualified result

- **Shipped exact-FP32 attention:** prefill remains behind by **+64.7…+183.7 ms** across five
  strict-clock cohorts. The combined exact-FP32 candidate has not been measured.
- **Experimental FP16 NPU attention:** the `cohort-224828` timing is faster in one same-window
  comparison, but its output has **4 distinct IDs/64**, period 2, and an **unidentified** defect.
  Keep it default-OFF and unapproved.

## Retained causal-work measurement

For a causal 128-row attention shape, the key counts are `Σ(r+1) = 8256` rather than 128×128.
The resulting operation count is **179.65 MMAC** for the documented QK/PV geometry. In the same
microbenchmark, causal ON measured **7.72 ms/call** and causal OFF **12.00 ms/call**. These figures
describe the tested kernel/harness only; they do not predict an integrated prefill saving.

The measured A76 FMLA ceiling and the causal work count may be useful for diagnostic modelling, but
the former “floor”, “efficiency”, headroom, and target-efficiency arithmetic did not demonstrate an
executable optimization. Rejected: dividing a modelled floor by a chosen target fraction is not a
mechanism-backed timing result.

## Current gates

Keep exact-FP32 as the shipped/default path. Measure the integrated exact-FP32 candidate in a
pre-registered same-window cohort before changing its verdict. Keep FP16 attention default-OFF until
the generated-arm trace and output defect are understood and independently reviewed. Hardware work
requires the manual clock preflight and an exclusive window.

Sources: `FINAL_SPEED_VERDICT.md`, `FINAL_VALID_PAIRED_COHORT.md`,
`PREFILL_TABLE_CPU_NPU.md`, `roofline-correction/README.md`,
`CACHE_IDENTICAL_CONTRADICTION.md`, and
`../../problems-20261113/PROBLEMS_AND_TODOS_FINAL.md`.
