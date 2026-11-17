# Historical cohort scan — current verdict is build-dependent

This records the earlier strict-clock cohort scan and bracketed-sandwich attempts. It is not the
current MiniCPM3 verdict: the later gated `cohort-224828` is the qualifying FP16 timing cohort, while
the output divergence remains unexplained. Use `benchmark.md` and `FINAL_VALID_PAIRED_COHORT.md` for
the current build-qualified result.

## The full cohort scan (strict NPU-1-GHz bucket, both arms)

| cohort | rival median | oNPU median | Δ | ratio | oNPU build |
|---|---:|---:|---:|---:|---|
| base55-025059 | 1462.5 | 1646.2 | **+183.7** | 0.8884 | EXACT |
| base55-030528 | 1401.2 | 1499.6 | **+98.5** | 0.9343 | EXACT |
| base55b-031809 | 1401.5 | 1492.3 | **+90.8** | 0.9392 | EXACT |
| base55b-054215 | 1698.7 | 1467.8 | −230.9 | 1.1573 | EXACT (excluded; unpaired comparator cohort) |
| base55b-061207 | 1399.6 | 1467.6 | **+68.1** | 0.9536 | EXACT |
| base55c-050734 | 1688.4 | 1468.5 | −219.9 | 1.1497 | EXACT (excluded; unpaired comparator cohort) |
| base55d-051837 | 1401.1 | 1465.7 | **+64.7** | 0.9559 | EXACT |
| **sandwich2-185638** | raw median 1397.7 | raw median 1319.2 | **−78.5** | **1.0595** | **FP16 exploratory; not the qualifying cohort** |

## The decisive confound: every losing cohort ran the EXACT build

**Within this historical scan**, the five strict-bucket exact-FP32 cohorts all lose; two other
exact-build rows have unpaired comparator cohorts and are not valid wins. Their cause is not assigned
here. The sandwich2 FP16 row is
exploratory and is superseded as the qualifying comparison by `cohort-224828`.

## So the honest statement

| configuration | measured | source |
|---|---|---|
| **exact-FP32 attention (shipped)** | **loses by +64.7 … +183.7 ms** (ratio 0.8884–0.9559) | 5 strict-bucket cohorts; the +183.7 `base55-025059` row is in the table below and must not be dropped from the range |
| **FP16 attention (opt-in lever)** | **wins by 91.4 ms** (1304.326 vs pooled RKLLM 1395.741 ms, **1.0701×**; decode 6.160 vs 5.923 tok/s, **1.0400×**) | `cohort-224828`; experimental, default-OFF, output diverges |
| FP16 attention, standalone | 1287.9 ms sd 1.5 | different window; not the paired qualification result |

**The shipped exact-FP32 build loses prefill by +64.7…+183.7 ms across five strict-bucket cohorts.
The experimental FP16-attention build wins timing in `cohort-224828`, but emits 4 distinct ids/64
(period-2); the post-prefill divergence cause is UNIDENTIFIED. This is not a quality-qualified or
shipped-build win.**

## Why these bracketed-sandwich attempts did not produce a clean after-pass

The three attempts documented here did not produce a clean `rk_after`. In this run shape, the oNPU
arm's memory use evicted the `.rkllm` page cache, making the after-pass cold and confounded:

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
| prefill with shipped exact-FP32 build | **NO — loses +64.7…+183.7 ms** across five strict-bucket cohorts |
| FP16-attention timing | **YES in `cohort-224828` — 1304.3 vs 1395.7 ms (1.0701×)**; experimental, default-OFF |
| FP16-attention decode timing | **6.160 vs 5.923 tok/s (1.0400×)** in the same experimental cohort |
| output quality | **not qualified** — 4 distinct generated IDs/64, period-2; cause UNIDENTIFIED |
| token parity with RKLLM | **not checkable from the saved rival artifacts**; they contain no `generated_ids` |

The FP16 path's timing advantage is measured, but it is withheld from shipped-build claims because
its output divergence is unexplained. Keep `ONPU_ATTN_FP16_NPU` default-OFF.
