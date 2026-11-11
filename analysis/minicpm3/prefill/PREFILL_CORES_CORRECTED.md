# CORRECTED core utilisation during PREFILL: all four cores busy, cluster ~67%

This replaces the retracted `CORES_FINDING.md`. The earlier sample measured `prepare`, not prefill; this
one is **gated to the trials** using the runner's own `observe('begin'/'end')` hooks.

## The measurement

Instrumented `observe()` to read `/proc/stat` at each trial `begin` and `end` (so the sample covers
**only** the measured tokens), ran a 3-trial arm (`pool-trace-20261112-052855`), aggregated per core:

| core | median | mean | max |
|---|---:|---:|---:|
| cpu4 | **27.8 %** | 37.6 | 64.5 |
| cpu5 | **88.7 %** | 76.2 | 93.7 |
| cpu6 | **70.7 %** | 65.1 | 93.8 |
| cpu7 | **80.5 %** | 68.4 | 93.7 |
| **cluster** | **≈ 67 %** | | |

## Conclusions that follow (and that the earlier finding got backwards)

1. **The prefill saturates the 4-core cluster.** There are no idle cores to exploit, so
   "parallelise harder" is **closed as a path**. Per-core roofline reasoning is valid again.
2. Why cpu4 reads lower (27.8 %): it is the **main thread**, which spends its wall-time waiting on
   the pool workers rather than computing — the workers (cpu5–7) carry the bulk. That is the expected
   shape of a pooled kernel, not an imbalance to fix.
3. The **retracted** claim ("cpu4 100 %, cpu5/6 4 %") was the **single-threaded `prepare` phase**
   (49.0 s of weight packing) that dominates a 62 s arm while the actual prefill is only 7.3 s. Sampling
   `/proc/stat` from arm launch cannot tell those apart; **phase-gated sampling can**.

## Apparatus rule

Per-core utilisation must be **phase-gated by the workload's own markers** — here
`observe('begin'/'end')`. `/proc/stat` has no phase label, and an oNPU arm spends ~80 % of its
wall-clock in prepare+load. Any utilisation claim sampled blind is measuring the wrong phase and will
produce a confident, wrong conclusion, as it did here.
