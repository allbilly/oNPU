# Round 21: four probe attempts, all blocked — and the lesson is about what NOT to build

Round 21 tried to make a probe reproduce the **arm's own** execution. Every attempt failed for a
different technical reason, and the runner has been returned to its pristine state. Recording the failures
because the *pattern* is the finding.

## What was attempted and why each failed

| # | approach | failure | cause |
|---|---|---|---|
| 1 | `arm_reprobe.py`: call `rockchip.configure(...)` then `generate()` then dump | `OSError: Bad address` on the NPU ioctl | my `configure()` call passed a **partial** keyword set; missing options left the NPU submit struct malformed |
| 2 | probe inside the runner, in-loop after `generate()` | `RuntimeError: cycle detected in assign graph` | calling `_hidden_from_embeddings` again **after** generate's graph exists collides with its assign nodes |
| 3 | probe inside the runner, **before** `generate()`, `index >= warmups` | same cycle error | the warmup trial has already built the assign graph, so "before generate" on a later index is still after a graph |
| 4 | probe inside the runner, **`index == 0` only** | same cycle error | even the first call collides, because the runner has already realised the model's weights/caches |

**Cleanup: `grep -c ONPU_LOGIT_PROBE_OUT extra/rockchip/benchmark_inference.py` = 0.** The runner is
byte-identical in behaviour to before this round.

## What IS now established (and it is the useful part)

**The arm's own first token is reproducible and stable** — captured 6 times across this round's failed
probes, always `1544`, always the same continuation (`1544, 59324, 73440, 73440, 1217, 73440`):

```
trial 0 warmup    ids [1544, 59324, 73440, 73440, 1217, 73440]
trial 1 measured  ids [1544, 59324, 73440, 73440, 1217, 73440]
```

Combined with rounds 18–20, the **full evidence set** is:

| fact | confidence |
|---|---|
| fp16 ARM → `1544`, 4 distinct, deterministic | **high** (≥8 independent captures) |
| exact ARM → `59320`, 22 distinct | **high** |
| fp16 lever is **−406 ms faster** in a controlled A/B | **high** |
| every eager probe (dump, cache, pooled dump) reproduces the **exact** result | **high** |
| JIT=0 vs JIT=1 identical ids | **high** |
| `cache_k` identical between builds | **high** |
| the probe cannot be made to reproduce the arm's `1544` | **this round, 4 attempts** |

## The honest conclusion

**I cannot yet explain the divergence, and I have exhausted the cheap probe paths.** The remaining
explanations are structural and each needs a heavier instrument:

1. **The arm's prefill is not a single `_hidden_from_embeddings` call.** `generate()` may split the 128-token
   prompt across multiple graph invocations, so the arm's *last* logits come from a graph whose cache
   state was written in an earlier invocation. My probes do it in **one** call.
2. **The lever may corrupt state *between* generate calls** (across trials), which the first-token
   stability across trials argues against — but the within-run chunking has not been checked.

**The only reliable next instrument is the arm's own output, not a parallel re-computation.** That means
either (a) instrument the *hook itself* to log its inputs `q_npu/c_kv` values **when realised inside the
arm**, or (b) diff the arm's `onpu.json` label profile between the two builds to see *which* host labels
changed — i.e. stop trying to re-run the model and instead compare the profiles the arm already emits.

**(b) is cheap and I have not done it.** Both arms already emit full per-label profiles; a label-set
diff between exact and fp16 would show whether an unexpected extra kernel (or a missing one) appears —
the same technique that previously exposed `ONPU_SWIGLU_PACK_STATIC_LAYOUT` silently disabling the
residual fold.

## Process note

**Four failed instrument builds in one round.** The pattern across rounds 15–21: every attempt to
*re-implement the arm in a probe* has failed or produced a misleading result, while measurements taken
**from the arm itself** (its ids, its profile, its TTFT) have been reliable every time. The lesson is to
prefer instruments that read the arm's own artifacts over instruments that re-run the model.

## Status

| item | state |
|---|---|
| speed (fp16 lever) | **ahead −406 ms**, measured in a controlled A/B |
| speed (shipped exact build) | **behind +64.7…+98.5 ms**, 5 cohorts |
| decode | **ahead** 6.111 vs 5.893 tok/s |
| logit agreement vs RKLLM | **92.2 % top-1, mean │Δ│ 0.2984** |
| token divergence cause | **unexplained after 7 rounds**; probes exhausted |
| next instrument | **label-profile diff between the two arms** (cheap, uses arm's own output) |
