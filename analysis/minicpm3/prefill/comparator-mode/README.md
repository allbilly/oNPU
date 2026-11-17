# Historical RKLLM prefill variability — soak v6 (2026-11-12)

**Historical snapshot.** The seven RKLLM arms below show substantial prefill spread while decode
remained comparatively steady. The data does not establish two universal modes or a root cause.
Do not select one cluster as a cross-window comparator; use paired same-window measurements.

## The evidence

Soak v6's seven RKLLM arms, split by phase (from `../soak6-prefill-paired-20261112-000751/`):

| pair | **prefill ms** | decode ms | decode tok/s | NPU | temp start |
|---|---:|---:|---:|---:|---:|
| 1 | **1548.3** | 10678.1 | 5.900 | 1 GHz | 80.4 °C |
| 2 | 1402.7 | 10692.5 | 5.892 | 1 GHz | 80.4 °C |
| 3 | 1398.3 | 10688.6 | 5.894 | 1 GHz | 84.1 °C |
| 4 | 1399.3 | 10696.4 | 5.890 | 1 GHz | 85.0 °C |
| 5 | **1570.7** | 10726.6 | 5.873 | 1 GHz | 83.2 °C |
| 6 | 1406.2 | 10863.3 | 5.799 | 1 GHz | 83.2 °C |
| 7 | 1399.8 | 10719.8 | 5.877 | 1 GHz | 80.4 °C |

**Only prefill flips. Decode is flat at 5.80–5.90 tok/s in every arm.**

| cluster | n | median prefill | sd |
|---|---:|---:|---:|
| normal | **5** | **1399.8 ms** | **3.2** |
| slow | 2 | 1559.5 ms | 11.2 |

## What these observations do and do not establish

- All seven arms recorded NPU at 1 GHz; the two slower arms started cooler than one faster arm. This
  does not identify a thermal or non-thermal cause.
- The logged single-owner state and load samples do not explain the spread.
- Decode was comparatively steady in these runs, but that does not prove the prefill variance is an
  intrinsic engine mode or isolate a process-start mechanism.

## Scope of this soak-v6 observation

The soak design runs **`RUNS=1`** (one measured trial per arm, each arm a fresh process). The seven
observations in this cohort therefore show a wide across-process spread, but are too few to establish
a general or bimodal distribution. The pre-registered confidence interval for this cohort spans zero,
so its formal phase result is inconclusive; do not generalize that result to later cohorts.

**Within one process, RKLLM is very stable.** A 7-trial single-process run measured
**[1472.8, 1463.3, 1475.0, 1468.9, 1466.1, 1466.6, 1467.6]** ⇒ median **1467.6**, sd **4.0 ms**,
spread **11.7 ms (0.28 % CV)**.

## Comparator rule

The ~1400 ms five-arm cluster is one observation from this historical window, not a universal
comparator. Do not replace the all-arm result with a selected cluster or use it to forecast another
window. Current timing conclusions come from paired, same-window cohorts and are summarized in
`../FINAL_SPEED_VERDICT.md`.

## Measurement guidance

1. Keep comparator and oNPU trials paired within the same measurement window.
2. Report prefill and decode separately; the spread in one phase does not describe the other.
3. Do not infer a root cause or choose a comparator subset unless a retained artifact supports that
   decision.

Files: the per-arm JSONs live in `../soak6-prefill-paired-20261112-000751/p{1..7}-rkllm/`.
