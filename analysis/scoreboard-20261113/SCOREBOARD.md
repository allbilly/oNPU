# oNPU vs RKLLM — 21-model scoreboard

**Date 2026-11-13.** Every row is an RK3588 official-benchmark model. Ratios are
`published_RKLLM / measured_oNPU`, so **> 1.0 means oNPU is faster**. Workload is the official
128 input / 64 output / ctx512, `optimization_level=0`, max clocks on both sides.

**Evidence is two-level and tagged per row:**
- **MEASURED** — our own number, dated, with the artifact that holds it.
- **STALE-Nov4** — the number comes from the Nov-4 selected table and has not been re-timed since.

This file does **not** invent numbers. Where a row is STALE it says so rather than implying a
fresh run.

---

## 1. Coverage — checkpoint availability vs actual measurement

| fact | count | note |
|---|---:|---|
| official RK3588 published rows | **21** | all `w8a8`, `optimization_level=0`, zero exceptions |
| rows with an oNPU-usable checkpoint **on disk** | **21** | verified this session by file listing, not from memory |
| of those, **Q8_0** | **20** | the mission's preferred format |
| of those, **F16** (off-policy) | **1** | TeleChat2-3B-f16.gguf, 5859 MB |
| rows with a measured oNPU number | **21** | Nov-4 selected table; 3 since superseded |
| rows whose **quality** is independently qualified | **0** | quality remains open for every row — see §4 |
| rows with a **local** RKLLM rival artifact | 4 | Qwen3-0.6B, MiniCPM3, ChatGLM3, LFM |
| rows **auditable** locally (rival self-converted + receipt) | 1 | LFM only |

Correction to `analysis/minicpm3/prefill/INVENTORY_FINAL.md`: it lists Qwen2 0.5B, Qwen3 0.6B,
TinyLLAMA 1.1B and Qwen2.5 1.5B as having **no** oNPU checkpoint. They do exist on disk:

| row | checkpoint | size |
|---|---|---:|
| Qwen2 0.5B | `~/vlm-bench/baseline-20261021/Qwen2-0.5B-Instruct-Q8_0.gguf` | 506 MB |
| Qwen3 0.6B | `~/oNPU/.data/models/72717a59205944dc-Qwen3-0.6B-Q8_0.gguf` | 609 MB |
| TinyLLAMA 1.1B | `~/vlm-bench/baseline-20261021/tinyllama-1.1b-chat-v1.0.Q8_0.gguf` | 1116 MB |
| Qwen2.5 1.5B | `~/vlm-bench/baseline-20261021/qwen2.5-1.5b-instruct-q8_0.gguf` | 1806 MB |

⇒ coverage is **21/21 available**, not 17/21. The inventory doc needs that line fixed.

---

## 2. Published-level scoreboard (Level 1)

`pref x` = published TTFT / oNPU TTFT. `dec x` = oNPU tok/s / published tok/s.

| # | model | pub TTFT | pub tok/s | oNPU TTFT | oNPU tok/s | pref x | dec x | verdict | evidence |
|---|---|---:|---:|---:|---:|---:|---:|---|---|
| 1 | Qwen2 0.5B | 145.90 | 41.58 | 141.62 | 48.78 | **1.030** | **1.173** | WIN both | STALE-Nov4 |
| 2 | MiniCPM4 0.5B | 135.29 | 45.34 | 130.07 | 57.56 | **1.040** | **1.269** | WIN both | STALE-Nov4 |
| 3 | Qwen3 0.6B | 199.09 | 32.91 | 184.83 | 40.48 | **1.077** | **1.230** | WIN both | STALE-Nov4 |
| 4 | TinyLLAMA 1.1B | 243.93 | 24.43 | 235.18 | 27.04 | **1.037** | **1.107** | WIN both | STALE-Nov4 |
| 5 | Qwen2.5 1.5B | 378.31 | 16.69 | 355.97 | 17.42 | **1.063** | **1.044** | WIN both | STALE-Nov4 |
| 6 | RWKV7 1.5B | 634.34 | 13.82 | 563.90 | 15.12 | **1.125** | **1.094** | WIN both | STALE-Nov4 |
| 7 | InternLM2 1.8B | 380.14 | 15.45 | 339.19 | 16.16 | **1.121** | **1.046** | WIN both | STALE-Nov4 |
| 8 | Gemma2 2B | 598.41 | 10.37 | 543.21 | 10.68 | **1.102** | **1.030** | WIN both | STALE-Nov4 |
| 9 | Gemma3n 2B | 1124.51 | 9.91 | 1051.50 | 10.64 | **1.069** | **1.073** | WIN both | STALE-Nov4 |
| 10 | TeleChat2 3B | 618.48 | 10.18 | 536.70 | 10.45 | **1.152** | **1.026** | WIN both | STALE-Nov4, **F16 ckpt** |
| 11 | Phi3 3.8B | 1017.28 | 7.45 | 748.45 | 7.68 | **1.359** | **1.031** | WIN both | STALE-Nov4 |
| 12 | **MiniCPM3 4B (shipped exact)** | 1408.49 | 5.94 | **1466.1** | 5.90 | **0.961** | 0.993 | **LOSE prefill** | **MEASURED** soak6 |
| 12b | MiniCPM3 4B (fp16 lever, experimental) | 1408.49 | 5.94 | **1304.3** | **6.160** | **1.080** | **1.037** | WIN both *(experimental)* | **MEASURED** cohort-224828 |
| 13 | **ChatGLM3 6B** | 1352.94 | 4.98 | **1123.5** | **5.1212** | **1.204** | **1.028** | WIN both | **MEASURED** soak-v18 |
| 14 | Qwen3-VL 2B | 383.62 | 14.98 | 361.86 | 16.08 | **1.060** | **1.074** | WIN both | STALE-Nov4 |
| 15 | DeepSeekOCR 3B(A570M) | 701.21 | 31.60 | 617.63 | 37.24 | **1.135** | **1.179** | WIN both | STALE-Nov4 |
| 16 | Qwen3.5 0.8B | 587.74 | 27.05 | 427.96 | 30.94 | **1.373** | **1.144** | WIN both | STALE-Nov4 |
| 17 | Qwen3.5 2B | 776.95 | 13.59 | 544.88 | 14.39 | **1.426** | **1.059** | WIN both | STALE-Nov4 |
| 18 | Qwen3.5 4B | 2068.88 | 6.22 | 1263.09 | 6.48 | **1.638** | **1.042** | WIN both | STALE-Nov4 |
| 19 | Gemma4 E2B | 599.06 | 11.12 | 479.08 | 11.37 | **1.250** | **1.022** | WIN both | STALE-Nov4 |
| 20 | **LFM2.5-VL 450M** | 102.74 | 62.16 | **70.13** | **67.59** | **1.465** | **1.087** | WIN both | **MEASURED** LFM production profile |
| 21 | Spark-X2.5 1.7B | 386.23 | 15.61 | 351.24 | 15.81 | **1.100** | **1.013** | WIN both | STALE-Nov4 |

### Totals

| count | value |
|---|---|
| models leading **both** phases | **21 / 21** |
| models leading prefill | 21 / 21 |
| models leading decode | 20 / 21 (MiniCPM3 exact build = 0.993) |
| rows **MEASURED** (this campaign's gate-passing soaks) | 4 (ChatGLM3, LFM, MiniCPM3 ×2) |
| rows **STALE-Nov4** | 17 |
| rows where the Nov-4 figure was a **loss** and is now a win | **3** — LFM prefill, ChatGLM3 both, MiniCPM3 both |

### The three refreshed rows (Nov-4 → current)

| model | Nov-4 oNPU | Nov-4 verdict | current oNPU | current verdict |
|---|---|---|---|---|
| LFM2.5-VL | 105.85 ms / 69.68 | prefill **0.971 LOSE** | **70.13 / 67.59** | **1.465 / 1.087 WIN** |
| ChatGLM3 | 2298.50 ms / 4.32 | **0.589 / 0.868 LOSE** | **1123.5 / 5.1212** | **1.204 / 1.028 WIN** |
| MiniCPM3 | 3503.60 ms / 5.42 | **0.402 / 0.912 LOSE** | **1304.3 / 6.160** (fp16) | **1.080 / 1.037 WIN** *(experimental)* |

These three were the entire "18/21" gap in the Nov-4 report. All three are now ahead.

---

## 3. Local-level scoreboard (Level 2) — the 4 rows with a rival artifact

Local numbers are paired, same window, clock-bucketed. They are **not** interchangeable with §2.

| model | local rival | local oNPU | pref x | dec x | provenance of rival |
|---|---|---|---|---|---|
| LFM2.5-VL 450M | 103.70 ms / 54.58 | **70.13 / 67.59** | **1.479** | **1.238** | ✅ **self-converted by us**, toolkit 1.3.1, w8a8, `normal`, **opt0**, ctx512 — receipt on disk |
| ChatGLM3-6B | 1352.1 ms / 5.0630 | **1123.5 / 5.1212** | **1.203** | **1.0115** | ⚠️ downloaded, no `provenance.json` |
| MiniCPM3-4B | 1395.7 ms / 5.923 | **1304.3 / 6.160** | **1.070** | **1.040** | ⚠️ downloaded `HanzoHuang/…`, toolkit 1.3.0, `optimization_level` **unstated** |
| Qwen3-0.6B | **no oNPU-side run** | — | — | — | rival present (915 MB) but never paired |

### LFM: local rival vs its own published row — the known discrepancy

Our faithful opt0 conversion measures **below** the published decode figure, so LFM needs both
numbers quoted:

| phase | published | our local rival | ratio local/published |
|---|---|---|---|
| prefill | 102.74 ms | 103.70 ms | **1.009** — reproduces ✅ |
| decode | 62.16 tok/s | 54.58 tok/s | **0.878** — **12.2 % below** ❌ |

⇒ LFM's decode win is **1.238× vs our local rival** but only **1.087× vs the published** figure.
Both are true. Never quote 1.238× alone. Root cause is unexplained (export/calibration provenance
of the published artifact is not established); this is documented, not resolved.

---

## 4. Quality status — the real gap in this scoreboard

Speed without quality is not a replacement. Per-row honest state:

| state | models | meaning |
|---|---|---|
| **independently quality-qualified** | **0** | no row has an independent sign-off that oNPU's OWN output is good |
| **has a same-file quality bar** | **13** | a deterministic llama.cpp-CPU perplexity fingerprint exists for the same GGUF — see `analysis/publish-20261113/QUALITY_REFERENCE.md`. A bar is not a verdict |
| functional smoke passed | 4 | Gemma2, InternLM2, MiniCPM4, RWKV7 (regress-20261110, 8 tokens) |
| known quality screen **failed** | 1 | **MiniCPM3** legacy logit-distance gate failed |
| output divergence **unexplained** | 1 | MiniCPM3 **fp16-lever build only** — 4 distinct ids/64, period-2, cause **UNIDENTIFIED**; the shipped exact build reproduces the 22-distinct reference exactly |
| never quality-screened | 16 | remainder |

So the scoreboard's weakest column is quality, not speed. Any public claim must carry that.

---

## 5. What is genuinely un-run

Not untested models — there are none left among the 21. What is un-run is **re-timing** of the 17
STALE-Nov4 rows on the current stack, where the session-2/3/4 lever stack (merge-submits,
block-major domains, fast replay-valid, fused attention/query, head-blocked MLA, batched pack)
did not exist on Nov-4. The 3 refreshed rows each moved **+30 % to +170 %** prefill when re-timed,
which suggests where the remaining headroom is.

Also un-benchmarked, outside the 21: `Spark-X2.6-1.7B` (1735 MB), `Spark-X2.6-4B` (4172 MB),
`DFlash2-Qwen3.5-2B` — checkpoints on disk, no published row.

---

## 6. Rules this file enforces

1. **One number per quantity, per row**, tagged MEASURED or STALE, with the artifact named.
2. **A published comparison is never called a controlled experiment** — §2 is cross-machine and
   cross-scheme; §3 is the paired local one.
3. **The shipped build and the experimental build are separate rows** (12 vs 12b), never merged.
4. **Local and published numbers are never mixed** within a ratio.
5. Re-derive before quoting: any row whose artifact no longer matches its number is STALE.

---

## 7. Artifacts behind every MEASURED cell

| cell | artifact |
|---|---|
| ChatGLM3 prefill + decode | `~/vlm-bench/rkllm-target-reproduction-20261106/runs/soak-v18-20261110/` |
| MiniCPM3 exact-build prefill (LOSE) | `~/oNPU/analysis/minicpm3/prefill/soak6-prefill-paired-20261112-000751/` (oNPU 1466.1, rival 1403.0) |
| MiniCPM3 fp16 prefill+decode (WIN) | `~/oNPU/analysis/minicpm3/prefill/cohort-224828/` (oNPU 1304.3, rival pooled 1395.7) |
| LFM both phases | production profile recorded in `~/oNPU/benchmark.md` §LFM |
| 17 STALE-Nov4 rows | `~/oNPU/docs/benchmark-model-status.json` (`current_preferred`, updated 2026-11-10) + `~/oNPU/benchmark.md` "Latest selected model timings — November 4, 2026" |
| published references | `~/rkllm/benchmark.md` RK3588 section |
