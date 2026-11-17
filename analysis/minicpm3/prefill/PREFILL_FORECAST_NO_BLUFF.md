# MiniCPM3 prefill — retired baseline and draft forecast

**Status (2026-11-14): historical cohort, not the current verdict or a current savings budget.**
The `base55b-20261112-061207` comparison measured RKLLM median **1399.5 ms** (15 trials) and
oNPU median **1467.6 ms** (5 trials), a **+68.1 ms** gap in that window only. The shipped exact-FP32
result is now summarized across five strict-clock cohorts as **+64.7…+183.7 ms** in
`FINAL_SPEED_VERDICT.md`. Do not combine the old single-window number with other cohorts.

## Vendor trace measurements and limits

The three raw RKLLM traces each contain 12,890 submit event rows; trial 2's summary counters disagree
with that row count, as detailed in `../rkllm-regs/vendor-timing/VERIFY.md`. Re-derived values are:

| measure | trial 1 | trial 2 | trial 3 | mean |
|---|---:|---:|---:|---:|
| mean per-core inter-submit gap sums | 634.359 ms | 630.002 ms | 673.973 ms | **646.111 ms** |
| per-core `hw_ns` busy | 780.806 ms | 778.065 ms | 773.579 ms | **777.483 ms** |
| JSONL span | 1436.211 ms | 1427.588 ms | 1483.388 ms | **1449.062 ms** |

Each reported gap value is the mean of the three per-core stream sums, not their aggregate. These
gaps do not measure a complete vendor host phase or name individual CPU operations.
The per-core busy sum is a device-busy estimate, not a wall-reconciled device phase. Their means
leave **25.468 ms** unallocated against the mean JSONL span. See `PREFILL_TABLE_CPU_NPU.md` for the
raw-source derivation.

Rejected: treating `wall − per-core NPU busy` as CPU host time, or allocating submit-class totals to
individual operations, is not supported by these trace boundaries. The old mode explanation and
cross-cohort `+68.1 ms` gap are not current verdicts.

## Historical candidate measurements

The old output-zeroing microbenchmark reported **0.143–0.154 ms/call** (about **8.9–9.5 ms** over a
62-call prefill). This was an isolated candidate estimate, not an integrated end-to-end saving; it
counts as **zero** in the current budget unless remeasured in a controlled cohort. The old combined
roofline and numerics projections are withdrawn as a path-to-win claim.

## Current gates

- Keep exact-FP32 as the shipped path; measure the integrated candidate levers in a pre-registered,
  same-window cohort before changing its verdict.
- Keep FP16 attention default-OFF; its output defect is still unidentified.
- Any hardware work requires the manual root clock preflight and an exclusive window. See
  `../../problems-20261113/PROBLEMS_AND_TODOS_FINAL.md` for the remaining gates.
