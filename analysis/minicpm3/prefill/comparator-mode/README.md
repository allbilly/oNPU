# RKLLM's PREFILL phase is bimodal — the comparator has two modes, decode does not

Discovered 2026-11-12 while investigating why soak v6's phase verdict came back INCONCLUSIVE. This
corrects the diagnosis I published (rival "sd 77.5 ms, unstable"), which was right about the number and
wrong about the cause.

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

## What it is NOT

- **Not thermal**: all arms at 1 GHz NPU; the slow arms started at 80.4 and 83.2 °C, i.e. *cooler* than
  the 85.0 °C arm that ran normally.
- **Not load**: the single-owner gate logged `owner=0` and load ≤ 1.96 on every arm.
- **Not a clock throttle**: decode speed is identical, so the device ran at full rate.
- **Not general slowness**: if the process were slowed, decode would drop too. It does not.

So it is an **intrinsic RKLLM prefill behaviour** — most plausibly its per-process CPU scheduling / thread
pool start-up ordering on the big cluster. I have not proved the mechanism, so I am not naming one.

## Why this matters for every MiniCPM3 prefill verdict

The soak design runs **`RUNS=1`** (one measured trial per arm, one arm per pair, each arm a fresh
process). So each pair contributes **one** RKLLM number drawn from a distribution that is bimodal
**between process invocations**. That is why:
- the CI could never resolve a 3.5 % effect,
- the sign test flipped on two arms,
- and my earlier "rival sd 77.5 ms" statement treated between-process variance as if it were
  steady-state noise.

**Within one process, RKLLM is very stable.** A 7-trial single-process run measured
**[1472.8, 1463.3, 1475.0, 1468.9, 1466.1, 1466.6, 1467.6]** ⇒ median **1467.6**, sd **4.0 ms**,
spread **11.7 ms (0.28 % CV)**.

## Which comparator number is the honest one

**The fast-mode ~1400 ms.** It is RKLLM's own steady state, it is the *stronger* opponent, and using the
slow mode would flatter oNPU. Against it:

> oNPU 1466.1 ms vs RKLLM **1399.8 ms** (fast-mode median) ⇒ **+66.3 ms behind**.

That is the number every future forecast should plan against, and it is worse for oNPU than the
+55.8 the all-7 median suggested.

## Apparatus rules this establishes

1. **Pre-register a per-arm trial count of ≥ 5 measured runs in ONE process**, and take that arm's
   internal median. `RUNS=1` across fresh processes measures process-start variance, not the engine.
2. **Split the comparator by phase before quoting a spread.** Here decode was perfectly stable while
   prefill was bimodal; a single TTFT sd hides which phase is noisy.
3. **When a comparator is bimodal, pre-declare which mode you are comparing against** — and prefer the
   mode that is *stronger*, so a claim cannot be an artefact of the rival's bad day.

Files: the per-arm JSONs live in `../soak6-prefill-paired-20261112-000751/p{1..7}-rkllm/`.
