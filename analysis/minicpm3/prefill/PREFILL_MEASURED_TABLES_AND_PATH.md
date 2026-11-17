# MiniCPM3-4B prefill — historical ABBA and retired phase comparison (2026-11-11)

**Historical record, not the current verdict or a savings budget.** Its Nov-11 `F32W-ON` profile
and ABBA remain historical measurements. The old vendor CPU total and role-by-role NPU timing
allocation were not supported by the ioctl trace boundaries; those tables are removed. Use
`PREFILL_TABLE_CPU_NPU.md` for the re-derived vendor trace ledger and `FINAL_SPEED_VERDICT.md` for
the shipped-build timing result.

The vendor traces measure mean per-core inter-submit gap sums of **634.359 / 630.002 / 673.973 ms**
(mean **646.111 ms**) and per-core `hw_ns` busy means of **780.806 / 778.065 / 773.579 ms** (mean
**777.483 ms**). The mean JSONL span is **1449.062 ms**; the two estimators leave a **25.468 ms**
per-core residual. The inter-submit gaps are not a complete host-phase total and do not identify named CPU
operations. The NPU busy estimate is not a role-by-role counterpart to the oNPU profile labels.
Derivation and full run scope: `PREFILL_TABLE_CPU_NPU.md`.

The historical oNPU ABBA below is retained as a measurement of that arm only. It is not paired with
the vendor trace and must not be used to claim a cross-engine phase winner.

---

## §1 — the fresh f32w A/B that fixes the current baseline

Same tree, single variable, all four arms ids 64/64, no stalls, single-owner precheck logged:

| order | arm | TTFT | projection label |
|---|---|---:|---:|
| 1 | OFF1 | 1521.1 | 235.4 |
| 2 | ON1 | **1488.0** | **197.5** |
| 3 | ON2 | **1508.8** | **200.1** |
| 4 | OFF2 | 1549.3 | 239.8 |

**ABBA estimator: (1488.0 + 1508.8)/2 − (1521.1 + 1549.3)/2 = −36.82 ms.** Projection label
**237.6 → 198.8 ms (−38.8 ms over 124 calls, −16.3 %)**, which brackets the wall delta.
`ONPU_MLA_PROJ_F32W` is therefore **confirmed as a −37 ms bit-exact lever** (uint32-identical,
0 mismatches of 1,810,432). Cost: **+310 MiB RSS** (peak 9.30 → 9.72 GB).

---

## §2 — Historical path-to-win forecast (withdrawn)

This 2026-11-11 forecast used an intermediate eight-lever baseline and projected host/attention
reductions; its combined totals were never measured as an integrated arm. Later strict-clock cohorts
show the shipped exact-FP32 build still loses by **+64.7…+183.7 ms**. Rejected: the roofline gains
and combined paths below were not evidence of a win. Do not reuse their arithmetic or add isolated
lever deltas; the current measured result is in `FINAL_SPEED_VERDICT.md`, and integrated candidate
effects require a new same-window cohort.
