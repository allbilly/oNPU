# Historical competitor-variability audit — soak v6 (2026-11-12)

**Historical snapshot.** Soak v6 had a wide RKLLM prefill spread and an inconclusive phase verdict.
This audit described the seven observations as two clusters, but that description does not establish
a cause or a universal comparator mode. Use same-window paired measurements; see
`RKLLM_MODE_ROOTCAUSE.md` for the current interpretation.

## Method

For each cohort, pool every *measured* trial of each engine (not the medians) and compute range and sd.
A win whose margin is smaller than the competitor's own spread is not a win. A rival with a tight
distribution supports even a small margin.

## Result 1 — ChatGLM3-6B decode soak-v18 (the delivered +1.15% win): **HEALTHY**

15 measured trials per engine, from `analysis/session3/soak-v18.json`:

| engine | n | range (tok/s) | sd (tok/s) |
|---|---:|---:|---:|
| oNPU | 15 | 5.0614 – 5.1373 | **0.0233** |
| **RKLLM** | 15 | **5.0510 – 5.0700** | **0.0057** |

- **The rival is 4.1× MORE stable than oNPU**, its entire 15-trial spread is **0.019 tok/s**.
- Paired ratios: **1.01289 / 1.01154 / 1.01086**, all > 1, **sign 3/3**, paired median **1.0115**.
- Temp gap 0 °C on all three pairs; both engines at 1 GHz NPU; `generated_ids` bit-identical.

**Conclusion: the ChatGLM decode win is real and needs no revision.** A +1.15% margin is small, but it is
measured against a competitor whose own variation is 0.11 %, and it is positive in every pair.

## Result 2 — MiniCPM3 prefill soak v6: **high variability; cause not established**

| engine | range (ms) | sd (ms) |
|---|---:|---:|
| oNPU | 1455.2 – 1509.3 | **18.1** |
| **RKLLM** | 1398.5 – **1570.9** | **77.5** |

RKLLM had five arms in a ~1398–1406 cluster and **two arms ~150 ms slower** (1548.6, 1570.9).
The pre-registered rule could not fire because the CI spanned zero. This establishes high spread in
that cohort, not a mechanism or a universally valid fast mode.

## What the cohort spread does and does not establish

| cohort | observed rival spread | what the record supports |
|---|---:|---|
| ChatGLM decode v18 | **0.0057 tok/s sd (0.11 %)** | tight spread in this cohort |
| MiniCPM3 prefill v6 | **77.5 ms sd**; five arms near 1398–1406 ms and two near 1549–1571 ms | the pre-registered interval spans zero; this cohort is inconclusive |

The large observed spread limits the conclusion from this particular soak-v6 cohort; it does not
establish a general resolution limit or replace the later build-qualified five-cohort verdict. Two
measurement lessons remain:

1. **Before choosing a statistical rule, measure the competitor's own trial spread in the same window.**
   If spread is large relative to the effect being tested, apply the pre-registered decision rule and
   report its result; do not infer a root cause from the spread alone.
2. **Never let a lever test and a phase test share a statistic.** Soak v6's rule 4 required the *median
   pair delta* to fall while that statistic also moves when the **rival** drifts (−24.3 ms between v5 and
   v6). The lever was in fact **positive** (oNPU 1477.5 → 1466.1, −11.4 ms) and the rule could not see it.

## What this audit does NOT say

It does **not** change the current MiniCPM3 prefill verdict. In soak v6, the median gap was **+55.8 ms**;
the five-arm cluster was an exploratory subset, not a substitute for the full paired result. The
current shipped-build verdict is **+64.7…+183.7 ms** across five strict-clock cohorts. The audit also
records that the *delivered* wins (LFM2.5-VL both phases,
ChatGLM3-6B both phases, MiniCPM3 decode) were measured against competitors that were stable in their
own windows.

## Reproduction

`analysis/session3/soak-v18.json` (ChatGLM v18) and
`analysis/minicpm3/prefill/soak6-prefill-paired-20261112-000751/soak.json` (MiniCPM3 v6). Pool
`trials[i].decode_tps` / `trial_tps` for the former, `first_token_ms` for the latter.
