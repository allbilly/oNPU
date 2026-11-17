# MiniCPM3 prefill — historical host-gap analysis, current disposition

**Status (2026-11-14): historical mechanism investigation, not a current phase decomposition or
optimization plan.** Its vendor host total, role-level timing allocations, savings arithmetic, and
projected path to parity were not supported by the ioctl trace boundaries. The vendor trace
measurements are re-derived in `PREFILL_TABLE_CPU_NPU.md`; the current build-qualified timing
results are in `FINAL_SPEED_VERDICT.md`.

## What the retained evidence establishes

- The decoded RKLLM submit programs establish that the vendor uses FP16 CNA matmuls in its
  attention path. They do not provide measured per-operation attention timings or a vendor host
  phase total.
- The raw RKLLM traces support mean per-core inter-submit gap sums and per-core `hw_ns` busy
  estimates. Together they leave an unallocated residual against the JSONL span; neither estimator
  is a complete host/device wall decomposition. See `../../rkllm-regs/vendor-timing/VERIFY.md`.
- The named `F32W-ON` and `F32W2-ON1` oNPU profiles are valid measurements for their own trees and
  runs. They are not paired with the vendor traces and cannot establish a cross-engine CPU or NPU
  winner.
- The current exact-FP32 MiniCPM3 build remains behind by **+64.7…+183.7 ms** across five
  strict-clock cohorts. The integrated effect of the five candidate levers is not established.

## FP16-attention experiment

The experimental FP16-attention path measured **1304.3 vs 1395.7 ms** prefill and **6.160 vs
5.923 tok/s** decode in `cohort-224828`. It emitted **4 distinct IDs/64** with a period-2 cycle.
The output defect is **unidentified**; keep the path default-OFF and do not treat its timing as a
quality-qualified or shipped-build win.

Later evidence refutes the former claim that the defect was established as systematic FP16-rounding
accumulation: prefill top-1 agrees 128/128, the attention pool and all 62 `cache_k` tensors are
bit-identical, and the divergence is post-prefill. The cause remains unknown.

## Disposition of the historical recommendations

Rejected: subtracting a per-core busy estimate from a runner wall does not measure host CPU time;
isolated lever estimates are not additive without an integrated measurement.

Keep exact-FP32 as the shipped/default path. Measure the combined exact-FP32 candidate in a
pre-registered same-window cohort before changing its verdict. Any hardware work requires the
manual root clock preflight and an exclusive hardware window.

Sources: `PREFILL_TABLE_CPU_NPU.md`, `FINAL_SPEED_VERDICT.md`,
`FINAL_VALID_PAIRED_COHORT.md`, `CACHE_IDENTICAL_CONTRADICTION.md`,
`ROUND21_PROBE_FAILURES_AND_LESSON.md`, and
`../../problems-20261113/PROBLEMS_AND_TODOS_FINAL.md`.
