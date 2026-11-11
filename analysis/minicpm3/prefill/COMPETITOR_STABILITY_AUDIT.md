# Competitor-stability audit — does the soak-v6 bimodality undermine any delivered win?

Written because soak v6 (2026-11-12) returned a formally INCONCLUSIVE phase verdict **only because the
competitor flipped between two modes** inside one window. The obvious follow-up question is whether the
wins this campaign has already delivered rest on the same unstable footing. Audited each pre-registered
cohort's **trial-level** competitor spread, which is the sharpest available test.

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

## Result 2 — MiniCPM3 prefill soak v6: **BIMODAL, and it is the reason the verdict is INCONCLUSIVE**

| engine | range (ms) | sd (ms) |
|---|---:|---:|
| oNPU | 1455.2 – 1509.3 | **18.1** |
| **RKLLM** | 1398.5 – **1570.9** | **77.5** |

RKLLM had five arms in a ~1398–1406 cluster and **two arms ~150 ms slower** (1548.6, 1570.9). The
pre-registered rule could not fire because the CI spanned zero — a competitor artefact, not an oNPU
improvement. On the five normal-mode pairs oNPU loses **+59.7 ms, sign 0/5**.

## Why the two cohorts differ, and what it means for the apparatus

| cohort | rival sd | verdict quality |
|---|---:|---|
| ChatGLM decode v18 | **0.0057 tok/s (0.11 %)** | **trustworthy** |
| MiniCPM3 prefill v5 | 77.5 ms (5.5 %) on median, arms 1398–1570 | **the CI could never resolve a 50 ms effect** |
| MiniCPM3 prefill v6 | 77.5 ms | same, and it fired INCONCLUSIVE |

**A 5.5 % competitor spread cannot resolve a 3.5 % effect.** That is the real limitation of the MiniCPM3
prefill measurements: not that oNPU is slow, but that the comparator is too noisy in this window for
any rule to decide. Two consequences, both now in the skill:

1. **Before choosing a statistical rule, measure the competitor's own trial spread in the same window.**
   If `sd/rival_mean` is comparable to the effect size, the cohort cannot decide anything and the honest
   output is "inconclusive — comparator unstable", not a WIN/LOSE verdict.
2. **Never let a lever test and a phase test share a statistic.** Soak v6's rule 4 required the *median
   pair delta* to fall while that statistic also moves when the **rival** drifts (−26 ms between v5 and
   v6). The lever was in fact **positive** (oNPU 1477.5 → 1466.1, −11.4 ms) and the rule could not see it.

## What this audit does NOT say

It does **not** rescue the MiniCPM3 prefill deficit. The deficit is real: **+55.8 ms median** in v6 and
**+59.7 ms sign 0/5** on the competitor's normal-mode pairs. The audit only separates "oNPU lost" from
"the comparator could not resolve it", and establishes that the *delivered* wins (LFM2.5-VL both phases,
ChatGLM3-6B both phases, MiniCPM3 decode) were measured against competitors that were stable in their
own windows.

## Reproduction

`analysis/session3/soak-v18.json` (ChatGLM v18) and
`analysis/minicpm3/prefill/soak6-prefill-paired-20261112-000751/soak.json` (MiniCPM3 v6). Pool
`trials[i].decode_tps` / `trial_tps` for the former, `first_token_ms` for the latter.
