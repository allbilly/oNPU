# oNPU vs RKLLM — 21-model scoreboard

**Updated 2026-11-17.** Every row is an RK3588 official-benchmark model. `pref x` is
`published_RKLLM_TTFT / measured_oNPU_TTFT`; `dec x` is
`measured_oNPU_tok/s / published_RKLLM_tok/s`. Thus **> 1.0 means oNPU is faster** for either
metric. Workload is the official 128 input / 64 output / ctx512, `optimization_level=0`, max clocks
on both sides.

**Evidence is two-level and tagged per row:**
- **MEASURED** — our own number, dated, with the artifact that holds it.
- **STALE-Nov4** — the number comes from the Nov-4 selected table and has not been re-timed since.

Three exploratory app-API retimes exist for Qwen2 0.5B, Qwen2.5 1.5B, and TinyLLAMA; they used
112/123/125 prompt tokens with prefix caching. The Qwen2 and Qwen2.5 official rows instead use
separate exact-128-token standalone retimes. TinyLLAMA remains `STALE-Nov4`.

Every stale row's verdict is labelled historical so it cannot be mistaken for a current result.
This file does **not** invent numbers. Where a row is stale it says so rather than implying a fresh
run. Gemma4 and DeepSeekOCR have source-manifested Nov-5 API timing cohorts already reflected in
their table values; they are not part of the direct exact-protocol cohort and do not establish
independent quality or maximum-context qualification. The retained cold observations for Qwen3.5
0.8B/2B/4B, Gemma4, and Spark-X2.5 lacked native prefill replay; later warmed 2B/4B/Spark retimes
provide direct decode screens, not full-row replacements. Distinct warmed 1+3 siblings passed
offline validation; the 0.8B attempt was blocked before warm-up by its post-ready temperature gate
(maximum 51.769 °C, zero in-band samples). The 2B retime measured median decode 14.3259 tok/s with
an 11.038× TTFT-proxy spread; 4B measured 6.3555 tok/s with a 15.804× spread; Spark-X2.5 measured
15.8878 tok/s with a 17.592× spread. All three full rows remain stale. The warmed retime queue is
complete. Details are in
`../release-20261115/r2-lfm-20261116/QUICK_SCREEN_PUBLISHED_COMPARISON_20261116.md`.

---

## 1. Coverage — checkpoint availability vs actual measurement

| fact | count | note |
|---|---:|---|
| official RK3588 published rows | **21** | all `w8a8`, `optimization_level=0`, zero exceptions |
| rows with an oNPU-usable checkpoint **on disk** | **21** | verified this session by file listing, not from memory |
| of those, **Q8_0** | **20** | the mission's preferred format |
| of those, **F16** (off-policy) | **1** | TeleChat2-3B-f16.gguf, 5859 MB |
| rows with a selected measured oNPU number | **21** | mixed cohorts; Gemma4 and DeepSeekOCR use Nov-5 API timing |
| official model rows with a current exact-protocol result | **5** | Qwen2, Qwen2.5, LFM, ChatGLM3, MiniCPM3 exact |
| current exact-protocol timing entries, counting MiniCPM3 FP16 separately | **6** | the five model rows above plus MiniCPM3 experimental |
| current Nov-5 API timing rows outside the direct exact-protocol cohort | **2** | Gemma4 and DeepSeekOCR; source-manifested 3-warmup/10-measured 128/64 cohorts; quality/max context remain limited |
| official rows still showing Nov-4 values | **14** | no qualified full-row replacement |
| stale rows with a newer nearest-length app-API retime | **1** | TinyLLAMA; exploratory, not a qualified full-row replacement |
| official rows with a newer cold-only observation lacking native prefill replay | **5** | Qwen3.5 0.8B, 2B, 4B, Gemma4 E2B, and Spark-X2.5; not qualified retimes |
| rows whose **quality** is independently qualified | **0** | quality remains open for every row — see §4 |
| rows with a **local** RKLLM rival artifact | 4 | Qwen3-0.6B, MiniCPM3, ChatGLM3, LFM |
| rows **auditable** locally (rival self-converted + receipt) | 1 | LFM only |

The corrected `analysis/minicpm3/prefill/INVENTORY_FINAL.md` now lists all **21/21** oNPU checkpoint
files present locally, including the Qwen2, Qwen3, TinyLLAMA, and Qwen2.5 files that were omitted
from its previous inventory version. This is local availability, not complete manifest-pack coverage:
`checkpoints/README.md` records pinned manifests for 18/21 official rows.

---

## 2. Published-level scoreboard (Level 1)

`pref x` = published TTFT / oNPU TTFT. `dec x` = oNPU tok/s / published tok/s.

| # | model | pub TTFT | pub tok/s | oNPU TTFT | oNPU tok/s | pref x | dec x | verdict | evidence |
|---|---|---:|---:|---:|---:|---:|---:|---|---|
| 1 | Qwen2 0.5B | 145.90 | 41.58 | **151.301** | **43.6088** | **0.964** | **1.049** | **LOSE TTFT proxy / WIN decode** (timing only) | **MEASURED** [exact retime](../retime-20261114/qwen2-0.5b/report.json); 51→63 °C |
| 2 | MiniCPM4 0.5B | 135.29 | 45.34 | **104.01** | **57.10** | **1.301** | **1.259** | **WIN both (stabilized 3+3)** | **MEASURED** [stabilized run](../release-20261115/r2-lfm-20261116/stabilized-minicpm4-20261117/) |
| 3 | Qwen3 0.6B | 199.09 | 32.91 | 184.83 | 40.48 | **1.077** | **1.230** | Historical WIN both (Nov-4) | STALE-Nov4 |
| 4 | TinyLLAMA 1.1B | 243.93 | 24.43 | **204.3** | **26.7379** | **1.194** | **1.095** | **WIN both (stabilized last trial)** | **MEASURED** [retime](../release-20261115/r2-lfm-20261116/candidate-retime-20261117-tinyllama/); 3+3 confirmed on MiniCPM4 |
| 5 | Qwen2.5 1.5B | 378.31 | 16.69 | **366.766 TTFT** | **17.8547** | **1.031 TTFT proxy** | **1.070** | **FAVORABLE TTFT proxy / decode (timing only)** | **MEASURED** [exact retime](../retime-20261114/qwen2.5-1.5b/report.json); 53→71 °C |
| 6 | RWKV7 1.5B | 634.34 | 13.82 | 563.90 | 15.12 | **1.125** | **1.094** | Historical WIN both (Nov-4) | STALE-Nov4 |
| 7 | InternLM2 1.8B | 380.14 | 15.45 | **299.8** | **16.7351** | **1.268** | **1.083** | **WIN both (stabilized last trial)** | **MEASURED** [retime](../release-20261115/r2-lfm-20261116/candidate-retime-20261117-internlm2/); 3+3 confirmed on MiniCPM4 |
| 8 | Gemma2 2B | 598.41 | 10.37 | **458.1** | **10.9515** | **1.306** | **1.056** | **WIN both (stabilized last trial)** | **MEASURED** [retime](../release-20261115/r2-lfm-20261116/candidate-retime-20261117-gemma2/); 3+3 confirmed on MiniCPM4 |
| 9 | Gemma3n 2B | 1124.51 | 9.91 | **750.2** | **10.6362** | **1.499** | **1.073** | **WIN both (stabilized last trial)** | **MEASURED** [retime](../release-20261115/r2-lfm-20261116/candidate-retime-20261117-gemma3n/); 3+3 confirmed on MiniCPM4 |
| 10 | TeleChat2 3B | 618.48 | 10.18 | 536.70 | 10.45 | **1.152** | **1.026** | Historical WIN both (Nov-4) | STALE-Nov4, **F16 ckpt** |
| 11 | Phi3 3.8B | 1017.28 | 7.45 | 748.45 | 7.68 | **1.359** | **1.031** | Historical WIN both (Nov-4) | STALE-Nov4 |
| 12 | **MiniCPM3 4B (shipped exact)** | 1408.49 | 5.94 | **1466.1** | 5.90 | **0.961** | 0.993 | **LOSE prefill** | **MEASURED** soak6 prefill and screening decode; registered shipped exact decode is `soak-minicpm3-hb-v1` 6.0195 vs 5.8260 (1.0389×); later `s11-verify` 6.124–6.13 on `tg-exp-stream` is not the registered cohort |
| 12b | MiniCPM3 4B (FP16 lever, experimental/default-OFF) | 1408.49 | 5.94 | **1304.3** | **6.160** | **1.080** | **1.037** | Timing WIN both; output diverges (4 IDs/64, period-2, cause unknown) | **MEASURED** cohort-224828 |
| 13 | **ChatGLM3 6B** | 1352.94 | 4.98 | **1123.5** | **5.1212** | **1.204** | **1.028** | Timing WIN both; historical outer soak-runner path/hash missing, not reproducible release evidence | **MEASURED** soak-v18 (internal timing only) |
| 14 | Qwen3-VL 2B | 383.62 | 14.98 | **288.9** | **16.2546** | **1.328** | **1.085** | **WIN both (stabilized last trial)** | **MEASURED** [retime](../release-20261115/r2-lfm-20261116/candidate-retime-20261117-qwen3vl-textonly/); 3+3 confirmed on MiniCPM4 |
| 15 | DeepSeekOCR 3B(A570M) | 701.21 | 31.60 | **617.63** | **37.24** | **1.135** | **1.179** | Measured API timing WIN both (Nov-5); later decode screen has unstable TTFT; quality scope limited | **MEASURED API** [Nov-5 cohort](../../docs/benchmark-deepseek-api-current-20261105.json) |
| 16 | Qwen3.5 0.8B | 587.74 | 27.05 | 427.96 | 30.94 | **1.373** | **1.144** | Historical WIN both (Nov-4); retained cold samples lack native prefill replay; warmed 1+3 attempt blocked before warm-up after 7,202.6 s below the 52–55 °C gate (0/3 measured trials) | STALE-Nov4 |
| 17 | Qwen3.5 2B | 776.95 | 13.59 | **488.7** | **14.3259** | **1.590** | **1.054** | **WIN both (stabilized last trial)** | **MEASURED** [retime](../release-20261115/r2-lfm-20261116/candidate-retime-20261117-qwen35-2b/); 3+3 confirmed on MiniCPM4 |
| 18 | Qwen3.5 4B | 2068.88 | 6.22 | **1210.6** | **6.3555** | **1.709** | **1.022** | **WIN both (stabilized last trial)** | **MEASURED** [retime](../release-20261115/r2-lfm-20261116/candidate-retime-20261117-qwen35-4b/); 3+3 confirmed on MiniCPM4 |
| 19 | Gemma4 E2B | 599.06 | 11.12 | **479.08** | **11.37** | **1.250** | **1.022** | Measured API timing WIN both (Nov-5); newer cold-only sample lacks native prefill replay; quality/max context unqualified | **MEASURED API** [Nov-5 cohort](../../docs/benchmark-gemma4-api-current-20261105.json) |
| 20 | **LFM2.5-VL 450M** | 102.74 | 62.16 | **70.13** | **67.59** | **1.465** | **1.087** | WIN both | **MEASURED** LFM production profile |
| 21 | Spark-X2.5 1.7B | 386.23 | 15.61 | **302.9** | **15.8878** | **1.275** | **1.018** | **WIN both (stabilized last trial)** | **MEASURED** [retime](../release-20261115/r2-lfm-20261116/candidate-retime-20261117-spark25/); 3+3 confirmed on MiniCPM4 |

### Totals

| count | value |
|---|---|
| official model rows with current exact-protocol measurements | **5** (Qwen2, Qwen2.5, ChatGLM3, LFM, MiniCPM3 exact) |
| official model rows with stabilized 1+3 / 3+3 timing | **9** (MiniCPM4 3+3; TinyLLAMA, InternLM2, Gemma2, Gemma3n, Qwen3-VL, Qwen3.5 2B, Qwen3.5 4B, Spark-X2.5 last-trial) |
| official model rows with Nov-5 API timing | **2** (Gemma4, DeepSeekOCR) |
| official model rows still showing Nov-4 values | **5** (Qwen3, RWKV7, TeleChat2, Phi3, Qwen3.5 0.8B) |
| of those, with no newer qualified full-row retime | **5** |
| rows with independent quality sign-off | **0** |
| portfolio-wide current win count | **not established** — 9 stabilized timing rows are timing-only, 5 rows still show Nov-4 values, quality is not independently signed off, and the MiniCPM3 FP16 timing entry is experimental with unexplained divergence |

**Trial-order correction (2026-11-17).** The 1+3 retimes' TTFT spreads are a deterministic
warm-up artifact, not thermal noise. Across nine retimed models and four independent H5 cold
cohorts, the last measured trial is **6.7–15.7× faster** than the median of the three measured
trials. Under the last-trial reading, the nine retimed models have prefill ratios of
**1.19–1.71×**, and MiniCPM3 H5 is **0.891–0.924×**. This does not promote any row by itself:
the last-trial choice is post-hoc, so a pre-registered stabilization rule (3 warm-ups + 3 measured,
or discard the first two measured trials) must be confirmed on at least one model before
re-scoring. See `plan.md` §“TTFT trial-order correction” and
`../release-20261115/r2-lfm-20261116/h5-cold-cohorts-20261117/trial_order_analysis.json`.

### Refreshed and current rows

| model | Nov-4 oNPU | Nov-4 verdict | current oNPU | current verdict |
|---|---|---|---|---|
| Qwen2 | 141.62 ms / 48.78 | **1.030 / 1.173 WIN** | **151.301 ms / 43.6088** | **0.964 LOSE TTFT proxy / 1.049 WIN decode**; exact 128-token run, no local RKLLM pair |
| Qwen2.5 | 355.97 ms / 17.42 | **1.063 / 1.044 WIN** | **366.766 ms / 17.8547** | **1.031 / 1.070 WIN**; exact 128-token run, no local RKLLM pair |
| LFM2.5-VL | 105.85 ms / 69.68 | prefill **0.971 LOSE** | **70.13 / 67.59** | **1.465 / 1.087 WIN** |
| ChatGLM3 | 2298.50 ms / 4.32 | **0.589 / 0.868 LOSE** | **1123.5 / 5.1212** | **1.204 / 1.028 timing WIN** — internal only; historical outer soak-runner path/hash missing |
| MiniCPM3 | 3503.60 ms / 5.42 | **0.402 / 0.912 LOSE** | **1304.3 / 6.160** (fp16); shipped exact build 1466.1 / 5.90 | **1.080 / 1.037 WIN** *(experimental)*; shipped exact build **0.961 prefill LOSE / 0.993 decode** |

The Qwen2 and Qwen2.5 exact runs pass the prompt/cache/source qualifier, with CPU4/6, DDR and NPU
clock samples unchanged at each trial's before/after boundary (not continuously sampled).
Temperatures rose 51→63 °C and 53→71 °C, respectively;
neither run has a paired local RKLLM arm, and neither independently qualifies output quality.
LFM has current measured wins. ChatGLM3 has a recorded same-window timing win, but its receipt lacks
the historical outer soak/orchestration-runner path/hash; keep it internal timing evidence and out of
reproducible release claims unless that provenance is recovered. MiniCPM3's experimental timing is
supported by the cohort's 1180-submit runtime signature and matching source hashes, although the raw
`ONPU_ATTN_FP16_NPU` environment value is not serialized. The shipped exact-FP32 build still loses
prefill, and the FP16 output divergence remains unexplained. Do not count that experimental row as
a shipped-build or quality-qualified win.

**H5 candidate status (2026-11-17).** The four-file dirty candidate
(`/home/orangepi/tg-minicpm3-candidate`, HEAD `bad06095633562a32d20dbd84a1704d0dd35fbb7`) passed
fresh CPU qualification (**64 passed in 19.80 s**, `DEV=CPU ROCKCHIP_TEST=0`) and was loaded on the
board at context 512. Its corrected per-JIT census passes: `/api/status` reports `state=ready`,
`backend_path=/home/orangepi/tg-minicpm3-candidate`, `selected_profile=ROCKCHIP`,
`actual_device=CPU+ROCKCHIP`, `context=512`, and `mla_native_execution` for all four JITs. Prefill
captures: pack 62, projection 124, fused_attn 62, query_head_entry 62, softmax/QK/PV 0. Rollout
captures: pack 62, projection 124, softmax/QK/PV 62, fused_attn 0. Each JIT has 124 selected-pool
projection calls. The 1-warm-up/3-measured CLI run completed with `timing_validity=PASS`
(64 `generated_ids` per measured trial, matching the recorded reference; NPU finish bucket 1 GHz):
decode median **5.7897 tok/s**, TTFT median **15,472.98 ms** with a **42.75×** max/min spread,
ready temperature **67.461 °C**, quality not assessed. The candidate has a correctness pass but no
qualified prefill win, and its decode median is below the shipped exact build's 5.90 tok/s; the
MiniCPM3 row above is unchanged. Three independent cold 1+3 cohorts show a deterministic
trial-order pattern — trial 1 ≈15.1–15.5 s, trial 2 ≈62.5–65.8 s, trial 3 ≈1.52–1.54 s — with
clocks pinned at 1 GHz NPU / 2.256 GHz CPU6 / 2.112 GHz DDR and the third trial the hottest
(80–81 °C) but fastest. The median of 3 is the first-trial artifact, not a stable prefill; the
clean prefill is the third trial. A cache-state probe measured warm-prefix TTFT **187.58 ms** median
with a **1.014×** spread; the app's `cache_prompt=false` cold path returned 0 completion tokens on
all four cold trials, so the cold prefill variance is not cache warmth and the app's cold path is a
harness limitation. The app's `/api/benchmarks` path does not expose `generated_ids`,
so exact-output qualification uses the CLI child runner (`run_h5_minicpm3_timing.py`), which
captures `generated_ids` and compares them to `analysis/minicpm3/recorded_reference.json`.

---

## 3. Local-level scoreboard (Level 2) — 4 models with a rival artifact

Local numbers are same-window timing comparisons and are **not** interchangeable with §2.
MiniCPM3's rival receipt conflicts internally: `protocol` says top_p=0.95, temperature=0.8,
repeat_penalty=1.1, ignore_eos=false, while its `sampling` object says top_p=1.0,
temperature=0.0, ignore_eos=true and omits repeat_penalty. Do not claim sampling or output parity;
those MiniCPM3 rival rows are timing comparisons only.

| model | local rival | local oNPU | pref x | dec x | provenance of rival |
|---|---|---|---|---|---|
| LFM2.5-VL 450M | 103.70 ms / 54.58 | **70.13 / 67.59** | **1.479** | **1.238** | ✅ **self-converted by us**, toolkit 1.3.1, w8a8, `normal`, **opt0**, ctx512 — receipt on disk |
| ChatGLM3-6B | 1352.1 ms / 5.0630 | **1123.5 / 5.1212** | **1.203** | **1.0115** | ⚠️ downloaded, no `provenance.json`; outer soak-runner path/hash missing (internal timing only) |
| MiniCPM3-4B | 1395.7 ms / 5.923 | **1304.3 / 6.160** | **1.070** | **1.040** | ⚠️ downloaded `HanzoHuang/…`, toolkit 1.3.0, optimization level **unstated**; sampling metadata conflicts |
| MiniCPM3-4B exact shipped decode | 5.8260 tok/s | **6.0195 tok/s** | — | **1.0389 paired median** | Registered `soak-minicpm3-hb-v1` local cohort, distinct from Nov-17 source-pinned 5.7264 tok/s screen; 3/3 pairs ahead, IDs match our reference; rival IDs unavailable |
| Qwen3-0.6B | **no oNPU-side run** | — | — | — | rival present (915 MB) but never paired |

For the shipped exact-build decode row, the registered paired median ratio is **1.0389**; the ratio
of the displayed median throughputs is **6.0195 / 5.8260 = 1.0332**. Report the paired statistic
when describing the cohort. Its 64 generated IDs match the oNPU recorded reference, not RKLLM IDs.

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

Speed without quality is not a replacement. These are overlapping, cross-cutting status counts,
not a partition of the 21 models: MiniCPM3 appears in both the failed-screen and unexplained-
divergence rows, while “same-file quality bar” is an independent attribute.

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

All 21 models have selected timing entries: **14 official rows still carry Nov-4 values**, two
(Gemma4 and DeepSeekOCR) use source-manifested Nov-5 API cohorts, and five have current
exact-protocol results. The Nov-5 API cohorts are 3 warmups plus 10 measured 128/64 requests; they
are timing-qualified for that API path, but do not qualify quality or maximum context. Among the
14 stale rows, ten have later decode screens with unresolved TTFT, one (Qwen3.5 0.8B) has only
cold-only observations, and three remain blocked. Qwen3.5 2B, 4B, and Spark-X2.5 have direct decode
screens, but their TTFT-proxy spreads leave all three full rows stale. TinyLLAMA's additional nearest-length, prefix-cached API
retime does not meet protocol. Qwen2 and Qwen2.5 have separate exact-128 standalone retimes. The
separate current measurements for LFM, ChatGLM3, and MiniCPM3 are shown above.

The Nov-4-to-current prefill speed ratios for LFM, ChatGLM3, and MiniCPM3 are approximately **+51%,
+105%, and +169%**, respectively; MiniCPM3's figure is experimental FP16 only. Qwen2's exact run
loses its TTFT proxy and wins decode against the published table. None of these measurements
justifies projecting a gain to the 14 stale rows.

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
| 14 formal STALE-Nov4 rows | `~/oNPU/docs/benchmark-model-status.json` (`current_preferred`, updated 2026-11-10) + `~/oNPU/benchmark.md` "Latest selected model timings — November 4, 2026"; Gemma4/DeepSeekOCR are current Nov-5 API rows |
| published references | `~/rkllm/benchmark.md` RK3588 section |
