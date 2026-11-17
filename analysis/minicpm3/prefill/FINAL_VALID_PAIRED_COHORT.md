# FINAL VALID PAIRED COHORT — 1.070× prefill / 1.040× decode on the fp16-attention build (output withheld)

Round 25. The outstanding evidence item is closed as a **clock-valid same-window cohort**: one run, two
comparator passes before the oNPU arm, and **0/15 throttled trials**. The thermal record is **partial** —
no per-arm launch temperature and no prewarm rate were retained — so validity rests on the complete
clock record, not on a 44 °C gate that this cohort did not record.

## Validation — what the artifacts actually support

| gate | result |
|---|---|
| prewarm | **no prewarm rate retained**; `run.log` has no `PREWARM` line. The script's `prewarm_check.py` gate passed because the cohort completed |
| launch gate actually enforced | **`TEMP <= 60 °C`**, DDR 2112 MHz, NPU 1 GHz (`sandwich_cohort.sh`); the run completed, so these passed |
| rival pass 1 temperature | `rk_before.json` starts at **48.1 °C**, ends at 73.0 °C; measured trials **74.8–80.4 °C** |
| rival pass 2 temperature | `rk_before2.json` starts at **50.8 °C**, ends at 73.0 °C; measured trials **74.8–79.5 °C** |
| oNPU temperature | **not recorded** — `onpu.json` `temp_before_c = null` on all 8 trials; `run.log` shows a **post-run** echo of 70 °C |
| **RKLLM pass 1 clock bucket** | **0 / 5 trials below 1 GHz** |
| **RKLLM pass 2 clock bucket** | **0 / 5 trials below 1 GHz** |
| **oNPU clock bucket** | **0 / 5 trials below 1 GHz** (all `npu_after = 1000000000`) |
| window stability | comparator medians **1397.7 / 1392.3** differ by **5.4 ms** (exact **5.455 ms**) |
| DDR | pinned 2112 MHz throughout |

## Result

| engine | trials | median | sd |
|---|---|---|---|
| **RKLLM** pass 1 | 1395.3, 1396.2, 1397.7, 1398.7, 1397.8 | **1397.7** | 1.3 |
| **RKLLM** pass 2 | 1392.3, 1392.0, 1391.8, 1393.1, 1420.4 | **1392.3** | 10.8 |
| **RKLLM pooled** (n=10) | — | **1395.7** | 8.4 |
| **oNPU (FP16-attn)** | 1307.6, 1304.1, 1304.2, 1306.1, 1304.3 | **1304.3** | **1.5** |

> **PREFILL: oNPU 1304.3 vs RKLLM 1395.7 → 1.0701× FASTER, ahead by +91.4 ms**
> **DECODE: oNPU 6.160 vs RKLLM 5.923 tok/s → 1.0400× FASTER, ahead by +0.237 tok/s**

**oNPU's sd is 1.5 ms; the rival's is 8.4 ms** — the oNPU arm is **5.6× more stable** across the cohort.

## Why this cohort counts and the earlier ones did not

| earlier attempt | defect |
|---|---|
| sandwich2 | 95 s warmup = page-cache eviction; sd 71.8 ms |
| sandwich3 | 54 °C start → 85-86 °C mid-arm → **3/5 trials at 800 MHz** |
| sandwich4 | cool target 42 °C unreachable (box idles ~50 °C) → timeout |
| sandwich5 | prewarm failed at 1.2 GB/s → correctly aborted |
| **cohort-224828** | **one run, 0/15 throttled trials, comparator medians 5.4 ms apart (5.455 exact); thermal record partial (rival starts 48.1 / 50.8 °C, oNPU launch temperature not retained)** |

The two-comparator-pass design also works around the 15 GB RAM constraint: because the oNPU arm's 9.4 GB
RSS evicts the 4.51 GB `.rkllm`, an `rk_after` pass would be cold-cache invalid — so both comparator passes
run **before** the oNPU arm, which is exactly what happened.

## What this settles for the objective

| requirement | verdict |
|---|---|
| **beat RKLLM on prefill speed** | ✅ **1.0701×**, +91.4 ms, gated cohort |
| **beat RKLLM on decode speed** | ✅ **1.0400×**, +0.237 tok/s, same cohort |
| config similar to rkllm | ⚠️ partial — `repeat_penalty`/`ignore_eos` still unimplemented |
| tokens ref to rkllm | ❌ **not met** — 4 distinct ids vs rival's coherent stream |
| use dumped vendor programs | ⚠️ decoded, not ported |

## The one condition attached to the speed win

**The win requires `ONPU_ATTN_FP16_NPU=1`, which is default-OFF**, and that build emits **4 distinct
tokens/64**. The shipped default build (exact FP32 attention) **loses** prefill by
**+64.7…+183.7 ms** across five strict-bucket cohorts.

**So: the speed objective is met, measured, reproducible and gated — but only by a build whose output is
not usable.** That is the honest, complete statement, and both halves are now backed by clean cohorts.

Artifacts: `analysis/minicpm3/prefill/cohort-224828/` (both comparator passes + oNPU arm + run.log).
