# attn9 — historical attention depth scan and causal-skip probe

**Status (2026-11-14):** these are scoped microbenchmark observations, not an end-to-end budget.
The old roofline-efficiency, headroom, and fixed-cost conclusions are withdrawn; projected savings
count as **zero**. The causal-skip candidate is a measured performance no-op.

## Depth-scan observations

The instrumented variant (`-DINSTR -DSKIP_SOFTMAX -DSKIP_PV`) tested attention depths 64/128/256
(`nope`, `width=nope+32`) at production geometry (40 heads, 128 rows, causal, 4 A76):

| `nope` | full fused (ms) | QK-only (ms) | implied softmax + PV (ms) |
|---:|---:|---:|---:|
| 64 | 5.930 | 1.357 | 4.573 |
| 128 | 6.402 | 2.257 | 4.145 |
| 256 | 7.520 | 3.362 | 4.156 |

The line `qk = 0.689 + 0.01044 × nope` ms is an endpoint interpolation through the displayed
`nope=64` and `nope=256` QK values, not a fit through all three observations. At `nope=128` it
predicts **2.025 ms**, versus the table's **2.257 ms** (a **+0.232 ms** residual). Neither the
interpolation nor the `softmax + PV` values establish an attainable floor, general operation bound,
or end-to-end saving. The original depth-scan binary outputs were not retained; treat these numbers
as historical report values, not independently rederived measurements.

## Fast-causal candidate

For the full-capacity prefill case (`start==0`, `rows==capacity`), the candidate skips the
`mla_causal_safe_values` scan. Its 5 MB output was bit-identical to the baseline in the recorded
FNV and byte-comparison checks.

The isolated scan measurement reported **2.30 ms per prefill** across 15,872 calls (**0.15 µs/call**).
The later 20-pair interleaved timing test reported median delta **−0.014 ms**, mean **+0.027 ms**,
and minimum **−0.435 ms**, consistent with no measurable performance effect. Do not count a saving
for this flag.

## Current disposition

The depth scan does not establish an optimization target. Measure any integrated exact-FP32
candidate in a pre-registered same-window cohort before changing the build-qualified verdict.
Hardware work requires the manual clock preflight and an exclusive hardware window.

Sources: `rockchip_mla_attention_instr.c`, `scan_iso.c`, `fastcausal_kernel.c`,
`bench_fast.c`, and `../FINAL_SPEED_VERDICT.md`.
