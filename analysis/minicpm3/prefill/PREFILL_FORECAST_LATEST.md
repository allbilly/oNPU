# MiniCPM3 prefill — retired forecast, current disposition

**Updated 2026-11-14.** The previous path-to-win model is retired. Its integrated anchor was
**modelled**, not directly measured: it transferred a separate F32W ABBA delta to a soak-v4
baseline. Its projected roofline-efficiency savings and “WIN” rows are withdrawn and count as
**zero** in the current budget. Do not reuse its cross-window arithmetic.

## Current build-qualified result

- **Shipped exact-FP32 attention:** prefill remains behind by **+64.7…+183.7 ms** across five
  strict-clock cohorts. The integrated effect of the five exact-FP32 candidate levers is unmeasured.
- **Experimental FP16 NPU attention:** `cohort-224828` measured **1304.3 vs 1395.7 ms** prefill
  (**−91.4 ms; 1.0701×**) and **6.160 vs 5.923 tok/s** decode (**1.0400×**) in one window. It
  emitted **4 distinct IDs/64** with a period-2 cycle. The output defect is **UNIDENTIFIED**; the
  path remains default-OFF and is not approved as a quality-qualified or shipped-build win.

## Disposition of the old model

The old forecast combined a soak-v4 baseline with an F32W ABBA delta from another window. That
transfer was not verified as a combined configuration. A separate in-window mean of F32W2 ON arms
was not a same-window competitor comparison and did not validate the modelled anchor.

The prior attention/projection “efficiency” targets and combined path-to-win totals were projections,
not hardware outcomes. Their floor/target arithmetic did not establish executable savings. Rejected:
dividing a modelled floor by a chosen efficiency target describes a hypothetical, not a mechanism or
measured path. All such rows are **WITHDRAWN / COUNTED = 0**.

The underlying F32W2 ABBA remains a valid local increment: TTFT **−36.82 ms** and projection-label
mean **237.6 → 198.8 ms** (−38.8 ms), with bit-identical output. It is not soak-validated and must
not be transferred into another cohort's total. See `PREFILL_MEASURED_TABLES_AND_PATH.md`.

## Trace boundary

The oNPU NPU profile-label sum is **466.317 ms**. The vendor per-core `hw_ns` busy mean is
**777.483 ms**, and the mean per-core inter-submit gap sum is **646.111 ms**. These are different
estimators and do not establish a direct phase-speed ratio or a measured idle-time budget. The
vendor trace does not provide a complete host-phase total or operation-level timing allocation.
See `PREFILL_TABLE_CPU_NPU.md`.

## Current gates

Keep exact-FP32 as the shipped/default path and measure combined candidate effects in a
pre-registered same-window cohort before changing its verdict. Keep FP16 attention default-OFF until
the generated-arm path and output defect are understood and independently reviewed. Hardware work
requires the manual clock preflight and an exclusive window.

Sources: `FINAL_SPEED_VERDICT.md`, `FINAL_VALID_PAIRED_COHORT.md`,
`PREFILL_MEASURED_TABLES_AND_PATH.md`, `PREFILL_TABLE_CPU_NPU.md`,
`CACHE_IDENTICAL_CONTRADICTION.md`, and
`../../problems-20261113/PROBLEMS_AND_TODOS_FINAL.md`.
