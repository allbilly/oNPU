# Causal-attention work-count measurement — no end-to-end savings inference

**Updated 2026-11-14.** This record corrects the operation count for a causal attention shape. It
does not establish an attainable performance floor, current optimization headroom, or a path to
parity. The former percentage-efficiency and savings conclusions are withdrawn; projected savings
count as **zero**.

## Measured operation-count correction

For 128 causal rows, row `r` visits `r+1` keys, so `Σ(r+1) = 8256` rather than 128×128. For the
documented geometry:

- QK: `40 × 8256 × 288 = 95.11 MMAC`
- PV: `40 × 8256 × 256 = 84.54 MMAC`
- Total: **179.65 MMAC**; the non-causal count would be **356.52 MMAC**.

In the same harness and geometry, causal ON measured **7.72 ms/call** and causal OFF **12.00
ms/call**. This is a harness measurement, not an end-to-end forecast.

## Disposition

The operation-count correction does not convert a theoretical FMLA ceiling into an attainable
kernel floor. Prior calculations of “efficiency,” headroom, and target-fraction savings mixed
different denominators; they are not used as a budget. Candidate outcomes must be measured in an
integrated, pre-registered same-window cohort.

The shipped exact-FP32 result remains **+64.7…+183.7 ms** behind across five strict-clock cohorts.
The experimental FP16-attention result remains default-OFF because its generated output has
**4 distinct IDs/64**, a period-2 cycle, and an **UNIDENTIFIED** defect.

Sources: `../FINAL_SPEED_VERDICT.md`, `../FINAL_VALID_PAIRED_COHORT.md`,
`../PREFILL_TABLE_CPU_NPU.md`, `../attn6/fmla_bench.c`, and
`../../../problems-20261113/PROBLEMS_AND_TODOS_FINAL.md`.
