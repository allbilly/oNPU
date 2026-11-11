# RETRACTED: "three of four cores idle during prefill" was a sampling artefact

I published this finding earlier today. **It is wrong**, and the reason is a measurement defect I should
have caught before writing it.

## What I claimed

Sampling `/proc/stat` per core every 0.2 s for 45 s during an oNPU arm showed cpu4 at 100 % and cpu5/cpu6
at 4 %, and I concluded the **prefill** leaves three of four cores idle.

## Why it is wrong

Timing the arm's own phases from its report:

| phase | seconds |
|---|---:|
| `prepare_seconds` (weight packing/layout) | **49.0** |
| `load_seconds` (checkpoint) | 5.7 |
| 5 measured prefill trials × ~1.47 s | **7.3** |
| total arm | ~62 |

I sampled the **first 45 s** of a ~62 s arm — which is **almost entirely PREPARE and LOAD**, then only
barely reached the prefill. `prepare` is single-threaded weight preparation by construction, which is
*exactly* the cpu4-saturated / cpu5-6-idle signature I measured. **I was measuring the preparation
phase and attributing it to prefill.**

## What survives, and what does not

- **Does not survive**: "the prefill is single-core-bound", "cluster utilisation is 28 % during
  prefill", and the arithmetic that followed from it. Any forecast row built on those numbers is void.
  No such row was ever written, because I deliberately refused to add one until it was measured — that
  guard is the only reason this stayed out of the forecast.
- **Does survive, and is genuinely useful**: `prepare` takes **49 s on one core**. That is a real
  defect, but it is a **startup/cli-experience** cost, **not TTFT**. It cannot help the prefill deficit.

## The correct way to sample prefill utilisation

Harvest CPU time from the **process** during the measured trials only — take `/proc/<pid>/stat`
utime+stime before and after the trial loop, then subtract the prepare/load prefix, and divide by wall
time. Sampling `/proc/stat` wall-clock blind cannot distinguish phases.

## Lesson

A per-core utilisation sample is only meaningful if it is **gated to the phase you are asking about**.
`/proc/stat` has no phase label; the arm does, in its own JSON (`prepare_seconds`, `load_seconds`,
`trials[]`). I had that field available and did not use it before drawing a conclusion.

**Recorded as a retraction rather than deleted**, because the same mistake will recur otherwise.
