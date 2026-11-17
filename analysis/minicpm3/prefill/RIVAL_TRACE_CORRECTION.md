# MiniCPM3 vendor trace — current measurement boundaries

The three raw RKLLM traces each contain 12,890 submit event rows; trial 2's summary counters disagree
with that row count, as detailed in `../rkllm-regs/vendor-timing/VERIFY.md`. Re-derived measurements are:

| quantity | trial 1 | trial 2 | trial 3 | mean |
|---|---:|---:|---:|---:|
| mean per-core inter-submit gap sums | 634.359 ms | 630.002 ms | 673.973 ms | **646.111 ms** |
| per-core `hw_ns` busy | 780.806 ms | 778.065 ms | 773.579 ms | **777.483 ms** |
| JSONL trace span | 1436.211 ms | 1427.588 ms | 1483.388 ms | **1449.062 ms** |

For each trial, each value is the mean of the summed inter-submit gaps from the three `core_mask`
streams (1/2/4), not their aggregate. The gaps are measured intervals, not a complete host-phase
total or named CPU-operation timings. Per-core `hw_ns` busy is a device-busy estimate, not a wall-reconciled NPU phase. Their
means leave a **25.468 ms** residual against the mean JSONL span; the cause is unassigned. See
`PREFILL_TABLE_CPU_NPU.md` for sources and derivation.

Rejected: `wall − per-core NPU busy` is a residual, not a measurement of host CPU time. The prefill
is the full 12,890-submit trace, not only the first burst.

Use `FINAL_SPEED_VERDICT.md` for the current shipped-build timing result. Do not reuse the historical
cross-cohort mode claims or the old host/device decomposition as a current verdict.
