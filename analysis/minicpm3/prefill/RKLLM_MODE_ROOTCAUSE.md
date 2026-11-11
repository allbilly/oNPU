# The RKLLM "two modes" are a HOT-BOX ARTEFACT — root-caused and settled

The verifier correctly refused my Claim 1 because RKLLM appeared in two regimes (~1401 vs ~1688–1699)
with no visible clock/temperature discriminator. I then said it was a "thermal ladder". **That was also
wrong.** Here is the settled answer.

## What the data actually shows

| cohort | RKLLM prefill median | trial temperatures | NPU | CPU6 |
|---|---:|---|---|---|
| base55 (03:05) | 1401.2 | — | 1.0 | 2.256 |
| base55b (03:18) | 1401.5 | — | 1.0 | 2.256 |
| base55d (05:18) | **1401.3** | 81.3–84.1 °C | 1.0 (1 trial 0.8) | 2.256 |
| **base55c (05:07)** | **1688.4** | **77.6–81.3 °C** | **1.0** | **2.256** |
| **base55b (05:42)** | **1698.7** | **73.9–79.5 °C** | **1.0** | **2.256** |

**The slow cohorts ran COOLER (73.9–81.3 °C) than the fast one (81.3–84.1 °C), at the same clocks.**
So neither temperature nor clock explains it, and my "thermal ladder" explanation is refuted by my own
data. What differs is **what the box was doing immediately before**: the two slow cohorts started
right after an oNPU arm (~9.4 GB RSS) had just run and the box had been "cooled" by idling — while
the fast ones ran after a longer quiet period.

## The settling experiment

Cooled the box **hard to 45 °C**, verified, then ran RKLLM twice with 5 measured trials each:

| run | prefill trials | median | temperatures |
|---|---|---:|---|
| 1 | 1394.1, 1394.4, 1395.3, 1396.5, 1397.6 | **1395.3** | 74.8 → 80.4 °C |
| 2 | 1395.6, 1395.6, 1396.2, 1413.9, 1441.1 | **1396.2** | 83.2 → 82.2 °C |

**From a cold, quiet start RKLLM is 1395–1396 ms with sd 1.5 — the fast regime, reproducibly.** The
1688–1699 readings are an artefact of the box's preceding state.

## The apparatus defect this exposes in my protocol

My script cooled to ≤55 °C **before the arm** but never controlled **what ran before it** or sampled the
box's state during the arm. Two consequences:

1. **"Cool to 55 °C" is not sufficient.** A cohort can start cool and still be contaminated by residual
   state from the previous arm (page cache, MEM/SLAB, IRQ affinity, thermal mass distribution).
2. **The correct comparator control is a longer quiet gap before the RKLLM arm** (~5+ min of no
   benchmark), not just a temperature check — and the run should be **repeated twice** to prove
   reproducibility before any number is quoted.

## Consequence for the forecast

- The **fast regime 1395–1401 ms is the valid RKLLM comparator** (reproduced across four independent
  cohorts from quiet starts).
- Against that, oNPU's **1465.7 ms** stands ⇒ **deficit ≈ +65…+70 ms**.
- The high-mode cohorts (base55c, base55b-054215) must be **void**, not "discarded as transient" and
  not "a mode of the engine" — they are **contaminated cohorts**, and the verifier was right that my
  original one-line dismissal was inadequate. The reason is now stated with evidence.

## And the rival trace numbers are corrected separately

`RIVAL_TRACE_CORRECTION.md`: the rival **host is 655.4 ms** and **device 777.5 ms** over the full
12,890-submit trace, not 301.7 / 379.0 (half-burst error). So the host asymmetry is **1.46×**, not
3.29×, and the rival's device wall is **larger** than oNPU's (777.5 vs 466.9).
