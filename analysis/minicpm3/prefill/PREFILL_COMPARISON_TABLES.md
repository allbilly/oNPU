# MiniCPM3-4B prefill — retired cross-engine phase tables (2026-11-11)

**Do not use this file's former host total or role-by-role NPU timings.** Its oNPU values came from
the historical `F32W-ON` profile, while its vendor columns treated a wall-minus-device residual as
CPU time and allocated per-submit-class timings to individual operations. Those boundaries do not
support a direct phase comparison. The historical tables have been replaced by the separate,
re-derived ledgers below.

## Current trace measurements

| measurement | value | scope |
|---|---:|---|
| oNPU CPU / NPU / copy-label sums | **969.252 / 466.317 / 42.119 ms** | `F32W2-ON1`, wall 1488.0 ms |
| oNPU label residual | **10.313 ms** | labels total 1477.687 ms vs profile wall |
| RKLLM mean per-core inter-submit gap sums | **634.359 / 630.002 / 673.973 ms** | each value averages the summed gaps from core-mask streams 1/2/4; trial mean 646.111 ms |
| RKLLM per-core `hw_ns` busy means | **780.806 / 778.065 / 773.579 ms** | mean 777.483 ms |
| RKLLM JSONL spans | **1436.211 / 1427.588 / 1483.388 ms** | mean 1449.062 ms |
| mean vendor residual | **25.468 ms** | gap mean + busy mean vs mean JSONL span; cause unassigned |

The reported gap values are means of per-core stream sums, not sums across all three concurrent
streams; they are not a complete host-phase total or named CPU-operation timings. The
per-core busy estimate is not a role-by-role counterpart to oNPU profile labels. The decoded plan
shows the vendor's NPU attention path but does not establish an attention-time allocation.

## Disposition

The measurements above are not paired same-window TTFTs. The shipped exact-FP32 prefill remains
behind by **+64.7…+183.7 ms** across five strict-clock cohorts; the experimental FP16-attention
timing win remains unapproved because its output defect is unexplained. See
`PREFILL_TABLE_CPU_NPU.md`, `FINAL_SPEED_VERDICT.md`, and `CACHE_IDENTICAL_CONTRADICTION.md`.

Rejected: subtracting per-core driver-busy time from a runner wall does not measure host CPU time.
