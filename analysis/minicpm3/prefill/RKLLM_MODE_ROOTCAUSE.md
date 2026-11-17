# RKLLM prefill variability — historical observations, cause unassigned

**Status (2026-11-14): this record does not establish a current root cause or a cross-cohort
comparator.** Historical MiniCPM3 prefill cohorts reported medians around **1401 ms** and
**1688–1699 ms** under similar recorded NPU/CPU clocks. Two cold, quiet-start runs measured **1395.3**
and **1396.2 ms**. These are observations from separate windows; they do not prove that the slower
cohorts were caused by residual box state, nor that the faster mode is a universal comparator.

The temperatures in the historical records do not provide a simple thermal explanation: some slower
cohorts ran cooler than a faster cohort. The retained artifacts also do not fully characterize every
arm's launch state. Therefore the cause remains **unassigned**. Do not label the earlier rows
"hot-box artifacts" or reject them on that causal claim alone.

## Current comparison rule

Use only paired, same-window measurements with the declared protocol. Keep each cohort's rival
median attached to its oNPU arms; never combine windows. For the shipped exact-FP32 build, the
current qualified result is a **+64.7…+183.7 ms** prefill deficit across five strict-clock cohorts;
see `FINAL_SPEED_VERDICT.md`. The faster FP16-attention cohort remains experimental/default-OFF,
with an unexplained output defect.

The historical cold-start observations are not a substitute for the current paired result. Any new
hardware comparison requires the manual clock preflight and an exclusive hardware window.

## Vendor ioctl trace

The vendor trace's current definitions and derived gap/busy values are in
`../rkllm-regs/vendor-timing/VERIFY.md` and `PREFILL_TABLE_CPU_NPU.md`. In particular,
`wall − per-core hw_ns busy` is an unallocated residual, not measured host CPU time.
