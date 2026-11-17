# MiniCPM3 projection kernel — scoped instruction census

**Status (2026-11-14):** retain the measured kernel time and emitted-instruction census only. The
roofline percentages, theoretical headroom, and target-efficiency savings are withdrawn; projected
savings count as **zero**. This record does not establish an end-to-end prefill budget.

## Scoped measurements

| quantity | value | scope |
|---|---:|---|
| MACs per projection call | **83.89 MMAC** | query or value projection |
| measured projection time | **1.593 ms/call** | historical profile: 197.49 ms / 124 calls |
| inner 2-k-step instructions | **12 loads / 32 FMLA** | emitted `f32w` full-tile path |

The assembly census was recorded from the emitted kernel's inner loop. Under the documented A76
issue model, those loads consume about 6 load-issue cycles while the 32 FMLA operations require
about 16 FMLA-issue cycles. This rules out treating the counted loads as the whole latency budget;
it does not apportion the measured wall time or identify a complete critical path.

## Disposition

The instruction count does not provide a mechanism-backed latency saving. Do not project kernel
time from a chosen fraction of a theoretical roof. The F32W2 local ABBA is a separate measured
increment and is not additive with other candidate deltas; the integrated exact-FP32 candidate
still requires a matched hardware cohort.

Sources: `../arms/F32W2-ON1/profile.jsonl`, `../attn6/fmla_bench.c`,
`../PREFILL_MEASURED_TABLES_AND_PATH.md`, and `../../../../AGENTS.md`.
