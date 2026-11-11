# FINDING: three of four A76 cores idle during prefill; one core saturated

Measured 2026-11-12 03:18–03:26, valid 55 °C arm (`base55b-20261112-031809`), sampling `/proc/stat`
per core every 0.2 s for the 45 s the oNPU prefill arm was resident (`cores.txt`, n=198 samples/core).

## The measurement

| core | median | p90 | max | interpretation |
|---|---:|---:|---:|---|
| **cpu4** | **100 %** | 104 % | 104 % | **saturated** (143 of 198 samples above 90 %) |
| cpu5 | **4 %** | 13 % | 50 % | idle |
| cpu6 | **4 %** | 13 % | 17 % | idle |
| cpu7 | **4 %** | 39 % | 125 % | mostly idle, spikes at kernel/pool boundaries |

**Cluster utilisation ≈ 28 % of the 4-core A76.** (The >100 % samples on cpu4/cpu7 are `/proc/stat`
`guest`/`irq` accounting artefacts, not real; the robust reading is the median.)

This is a *corrected-protocol* measurement: both engines passed the decode sentinel (oNPU 5.748–5.764,
RKLLM 5.874–5.897 tok/s), NPU at 1 GHz throughout, box at 49 °C → 54 °C, sd across 5 trials ≤ 1.3 ms.

## Why this matters more than any kernel-math lead I have chased

Every candidate I have examined — attention rooflines, projection rooflines, pack traffic, quantize
passes, `E_*` memory floors, PV loop order — assumed the prefill **saturates the four cores** and asked
"how do I make the arithmetic cheaper". This measurement says the opposite: **the arithmetic is running
mostly on one core and three are parked.**

If even a 2× share were achieved on the big spent items, the arithmetic is:

| item | now (1 core effectively) | at 2 cores | at 4 cores |
|---|---:|---:|---:|
| fused attention | 465.5 ms | 232.8 | 116.4 |
| projection | 195.0 | 97.5 | 48.8 |
| pack | 103.6 | 51.8 | 25.9 |
| **subtotal of those three** | **764.2 ms** | **382.1** | **191.1** |

The deficit is **+90.5 to +99.0 ms**. So *any* real multi-core sharing of even one of these items
plausibly clears it — which is why this is now the highest-value thing to investigate, and why I am
**not** writing a forecast row for it until it is measured. Every previous row I wrote from a structural
argument was withdrawn after measurement.

## The candidate mechanisms, in order of cheapness to test

1. **`parallel()` may be returning `EBUSY` and kernels silently falling back to single-group.** The
   pool's `parallel_work` returns `EBUSY` if `busy` is already set, and every kernel treats a non-zero
   return as "fall back to group 0 only". A single nested/overlapping call would make a kernel run
   single-threaded while the workers sit idle. **This would look exactly like what we measured.** It is
   testable by instrumenting `parallel_work`'s return value and counting per-kernel fallbacks.
2. **The pool may only have 3 workers on cpu5/6/7 while the main thread holds cpu4** — which matches the
   4-core-permit, but then the main thread doing group 0 *and* three idle workers means the **work split
   is wrong**, not the pool.
3. **`ONPU_HOST_POOL_WFE` may be parking workers** after each call, so the wake cost dominates short
   kernels. `pack`/`quantize`/`E_*` are 45–104 ms total across 62–438 calls — tens of µs each — and a
   park/wake cycle can exceed that.
4. **Many kernels are gated to single-threaded by a shape guard** (`rows*depth>=32768`). e.g.
   `rows=128, depth=2560` → 327,680, passes; but `rows=64, depth=2560` → 163,840 also passes. Worth
   auditing which of the hot kernels take the `parallel=False` branch.

## What I am NOT doing

Not writing a forecast row from this. The previous five rows built on structural arguments (cache
re-reads, pass removal, roofline fractions) were all withdrawn after measurement. **This one gets
measured first.** The instrumented run is the next step: count `parallel()` return codes and per-kernel
group splits during one prefill, which costs no algorithm change and directly explains the 4 % idle
cores.

Files: `cores.txt` (198 samples × 4 cores), and the arm in `../base55b-20261112-031809/`.
