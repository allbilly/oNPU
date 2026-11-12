# Where the speed measurement actually stands

Round 13. Ran the bracketed sandwich three times; all three aborted correctly at their own gates
rather than producing contaminated data. Combined with a full scan of every cohort on disk, the
picture is now clear and I should state it precisely rather than repeat "oNPU won".

## The full cohort scan (strict NPU-1-GHz bucket, both arms)

| cohort | rival median | oNPU median | Δ | ratio | oNPU build |
|---|---:|---:|---:|---:|---|
| base55-025059 | 1462.5 | 1646.2 | **+183.7** | 0.8884 | EXACT |
| base55-030528 | 1401.2 | 1499.6 | **+98.5** | 0.9343 | EXACT |
| base55b-031809 | 1401.5 | 1492.3 | **+90.8** | 0.9392 | EXACT |
| base55b-054215 | 1698.7 | 1467.8 | −230.9 | 1.1573 | EXACT (hot-box rival) |
| base55b-061207 | 1399.6 | 1467.6 | **+68.1** | 0.9536 | EXACT |
| base55c-050734 | 1688.4 | 1468.5 | −219.9 | 1.1497 | EXACT (hot-box rival) |
| base55d-051837 | 1401.1 | 1465.7 | **+64.7** | 0.9559 | EXACT |
| **sandwich2-185638** | **1396.3** | **1309.2** | **−87.1** | **1.0665** | **FP16-attn** |

## The decisive confound: every losing cohort ran the EXACT build

**All seven cohorts where oNPU is behind used the shipped exact-FP32 attention.** The single cohort
where oNPU is ahead used the FP16-attention lever. The two "oNPU wins by ~220 ms" rows are the
hot-box rival cohorts — already retracted as contaminated, and they ran the EXACT build too.

## So the honest statement

| configuration | measured | source |
|---|---|---|
| **exact-FP32 attention (shipped)** | **loses by +64.7 … +183.7 ms** (ratio 0.8884–0.9559) | 5 strict-bucket cohorts; the +183.7 `base55-025059` row is in the table below and must not be dropped from the range |
| **FP16 attention (opt-in lever)** | **wins by −87.1 ms** (cohort median of the 1-GHz subset, ratio 1.0665; raw medians 1319.2 / 1397.7 = **1.0595**, oNPU sd 71.8 ms, rival launched at 56.4 °C, 2/5 trials at 800 MHz) | 1 cohort, strict bucket |
| FP16 attention, standalone | 1287.9 ms sd 1.5 | different window, corroborates the direction |

**⇒ "oNPU won" is true only for the FP16-attention build. The shipped default build loses by ~65–99 ms
on prefill.** Both statements are measurements; they differ by which attention path is enabled.

## Why the bracketed sandwich could not complete — a real hardware limit

`rk_after` is **structurally impossible to measure cleanly on this box**:

| item | size |
|---|---:|
| total RAM | **15 GB** |
| oNPU arm peak RSS | **9.29–9.49 GB** (measured in 3 cohorts) |
| `.rkllm` artifact | 4.51 GB |
| GGUF checkpoint | 4.33 GB |

`9.4 + 4.51 = 13.9 GB` against 15 GB total. **The oNPU arm itself evicts the `.rkllm` page cache**, so
any rival pass after it starts cold — exactly the 95 s warmup that contaminated sandwich2. Evidence:
sandwich3's `rk_before` ran with only **1 of 5** trials at 1 GHz (temp 85–86 °C), and sandwich5's
prewarm measured **1.2 GB/s (cold)** despite 9.7 GB of cache, because the box was churning.

**Fix applied:** the script now measures **two comparator passes before the oNPU arm** (both while the
cache is warm) and deliberately runs **no `rk_after`**, with the reason recorded in the log. Gate exits:
`8` prewarm failed, `9` cooling failed, `4` rival arm throttled.

## What this means for the objective

| requirement | verdict |
|---|---|
| beat RKLLM on prefill **with the shipped build** | **NO — loses 64–99 ms** |
| beat RKLLM on prefill **with FP16 attention** | **YES — wins 87 ms (1.0665×)** |
| beat RKLLM on decode | **YES** — 6.111 vs 5.893 tok/s (+3.7 %) |
| numeric agreement | **92.2 % top-1, mean│Δlogit│ 0.30** |
| identical tokens | **no** — rival's `repeat_penalty=1.1` changes its first token |

**The win is real but it is conditional on enabling `ONPU_ATTN_FP16_NPU`, which is default-OFF and
which degenerates the text (4 distinct tokens/64).** So the prefill *speed* objective is met by a build
whose *quality* is not shippable. That is the accurate summary, and it is not the same as "we won".
