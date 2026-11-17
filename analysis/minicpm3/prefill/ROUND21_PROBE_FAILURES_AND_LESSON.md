# Round 21: four probe attempts, all blocked — and the lesson is about what NOT to build

**Status (2026-11-14): historical probe-failure record.** Its −406 ms FP16 comparison, old decode
and logit rows, and proposed next instrument are not the current cohort or root-cause verdict.
Current status: default-OFF FP16 output divergence is post-prefill and unexplained; shipped exact-FP32
prefill loses by +64.7…+183.7 ms across five strict-clock cohorts.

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

The failed probes in this round remain historical observations, not a current causal diagnosis.
Later evidence places divergence after prefill, finds fp16-vs-exact prefill top-1 agreement at 128/128
and bit-identical `cache_k`, and leaves the cause unidentified. A default-off trace now records the
actual FP16 `generate()` start UOp, hook selection, and return/fallback decision. The trace is
implemented on isolated branch `codex/minicpm3-fp16-trace-20261114` in `~/tg-minicpm3-fp16-trace`;
the hardware observation remains pending. The older proposed profile diff is not the next step for
this divergence question.

## Process note

**Four failed instrument builds in one round.** The pattern across rounds 15–21: every attempt to
*re-implement the arm in a probe* has failed or produced a misleading result, while measurements taken
**from the arm itself** (its ids, its profile, its TTFT) have been reliable every time. The lesson is to
prefer instruments that read the arm's own artifacts over instruments that re-run the model.

## Status

| item | state |
|---|---|
| speed (fp16 lever) | historical controlled A/B: **−406 ms**; not the current qualifying cohort |
| speed (shipped exact build) | **behind +64.7…+183.7 ms**, 5 strict-bucket cohorts |
| current experimental timing cohort | **1304.3 vs 1395.7 ms (1.0701×)** prefill; **6.160 vs 5.923 tok/s (1.0400×)** decode |
| FP16 output | **4 distinct IDs/64, period-2**; default-OFF |
| prefill evidence | fp16-vs-exact top-1 **128/128**, max │Δ│ 0.0064; cache tensors bit-identical |
| token-divergence cause | **UNIDENTIFIED**; evidence locates it after prefill |
| next instrument | run with `ONPU_ATTN_FP16_TRACE=1` on hardware and retain stderr; no trace capture has run |
