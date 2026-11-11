# INVALID COHORT — thermal + clock gates failed. Kept as evidence, not as a result.

Run 2026-11-12 02:08–02:25. Attempted the first "valid protocol" cohort (5 in-process trials per arm,
page-cache pre-warm, cooldown-before-arm). **It failed my own validity gates and must not be cited as a
measurement.**

## What happened

| stage | temperature |
|---|---:|
| cohort start | **60 °C** |
| after pair 1 | **81 °C** |
| after pair 2 | **80 °C** |

Cooling to ≤72 °C before each arm was not enough: the thermal mass of this passive-heatsink box means
a single arm adds ~15–20 °C, and the cooldown loop cannot remove it faster than the arms add it.

## The gate failures

| gate | p1 oNPU | p1 RKLLM | p2 oNPU | p2 RKLLM |
|---|---|---|---|---|
| decode sentinel ≥ 5.70 tok/s | **4.807 FAIL** | **4.266 FAIL** | **4.137 FAIL** | **3.854 FAIL** |
| NPU at 1 GHz | ok | **0.8 FAIL** | ok | **0.8 FAIL** |

Every arm failed at least one gate. RKLLM ran its whole NPU phase at **800 MHz** in both pairs, and
decode fell to **3.85–4.30 tok/s** against its healthy **5.88**. The oNPU arms decayed *within* their
own 5-trial series (p1: 5.627 → 4.807), which is exactly what the sentinel is designed to catch and
what a start-temperature check alone would have missed.

## The numbers, recorded but NOT used

| arm | TTFT median | sd | decode range |
|---|---:|---:|---|
| p1 oNPU | 1756.0 | 102.2 | 4.807–5.627 |
| p1 RKLLM | 2449.1 | 9.8 | 4.266–4.299 |
| p2 oNPU | 1842.5 | 88.9 | 4.137–5.530 |
| p2 RKLLM | 2458.1 | 4.7 | 3.854–4.291 |

Both engines are ~25 % slower than their healthy levels, so the *ratio* is meaningless too: thermal
throttling does not scale both engines equally (the CPU-bound one degrades differently from the
NPU-bound one).

## What this establishes

1. **The decode-rate sentinel works and is necessary.** It caught intra-arm decay that the start
   temperature did not. This is now a mandatory gate, not an optional check.
2. **A cooldown threshold of 72 °C is too high for a multi-arm cohort.** Starting at 60 °C still
   reached 81 °C within one pair. The realistic requirement for a 2-pair cohort is a start at
   **≤ 50 °C** with a cooldown to **≤ 55 °C between arms**, and even then only ~2 pairs are feasible
   before the box is out of budget.
3. **This box cannot sustain a long benchmark cohort.** Cooling from 81 °C to 55 °C took **270 s**. A
   7-pair soak therefore needs ~30 min of cooling interleaved with ~50 min of arms — which is why
   earlier soaks (v3, v4, v5, v6) drifted thermally as they progressed, and why their later pairs were
   the unreliable ones.
4. **Discard, do not bucket.** A 800 MHz NPU plus 4.2 tok/s decode is not a "clock bucket" case; it is an
   invalid arm. AGENTS.md's bucketing rule is for the ~0.3–0.5 % NPU drop, not for a 25 % collapse.

Files: `p{1,2}-{onpu,rkllm}/` arm reports and logs, `run.log` with the per-stage temperatures.
