# Historical apparatus observations — cause of soak-v6 spread unassigned

Written 2026-11-12. This file records measured thermal/clock and page-cache observations from
particular runs. Those observations do **not** establish a cause for the soak-v6 prefill spread or
explain every cross-process variation. In soak v6, all RKLLM arms recorded NPU at 1 GHz, the two
slower prefill arms started cooler than one faster arm, and decode remained comparatively steady.
The cause of that cohort's spread remains unassigned; see `../RKLLM_MODE_ROOTCAUSE.md`.

## Observation 1: thermal throttling in a separate run

After ~30 minutes of back-to-back benchmark processes, one recorded run reached **86 °C**; CPU6
dropped from **2.256 GHz to 1.80 GHz** (and CPU4 to 2.21 from 2.256). Decode also fell in that run:

| state | prefill | decode tok/s | CPU6 | temp |
|---|---:|---:|---:|---:|
| normal | ~1400–1475 ms | **5.79–5.90** | 2.256 | 76–83 °C |
| throttled | **~2450 ms** | **4.26** | **1.80** | **86 °C** |

Decode fell 5.88 → 4.26 tok/s (**−28 %**) in this throttled run. This is evidence of throttling in
that run, not a universal decode-rate validity threshold or an explanation for soak-v6's prefill
spread.

After 60 s idle, the box fell to **64 °C** and CPU6 returned to 2.256 GHz. Do not use this observation
to replace the current hardware protocol: run the manual clock preflight, preserve the single-owner
window, and evaluate the cohort using its declared gates.

## Observation 2: page-cache read-rate difference

| read | rate |
|---|---:|
| cold (not cached) | **1.6 GB/s** |
| warm (cached) | **4.3 GB/s** |

The measured model size was **4.51 GB** and one snapshot showed ~8.6 GB cached. A cold read at
1.6 GB/s would take about **2.8 s** if the full file were read at that rate; this arithmetic does
not establish how much I/O overlapped with each benchmark or explain a ~70 ms prefill difference.
Page-cache residency remains a possible factor to test, not an assigned cause.

## Scope of these observations

These measurements do not explain the soak-v6 spread or establish universal validity gates. The
soak-v6 arm values remain historical observations; the formal result was inconclusive for its
pre-registered rule. The shipped exact-FP32 result is **+64.7…+183.7 ms** behind across five
strict-clock cohorts; use `../FINAL_SPEED_VERDICT.md`. Keep each cohort paired and apply its declared
protocol rather than selecting a mode post hoc.

The old `/tmp` paths named in the original investigation are not treated as durable evidence. No
current conclusion depends on those temporary files.
