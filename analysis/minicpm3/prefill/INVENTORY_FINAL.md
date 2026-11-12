# FINAL INVENTORY — all 21 RK3588 benchmark rows vs what we actually have (verified 2026-11-13 01:1x)

Supersedes `BENCHMARK_MODEL_INVENTORY.md` and `RKLLM_ARTIFACT_HUNT.md`. Every number below was re-derived
from the filesystem and each checkpoint's `download.json`, not from memory.

## Ground truth used

- **Benchmark table**: `~/rkllm/benchmark.md`, `### RK3588` section — **21 LLM rows**, `Dtype` column
  **`w8a8` on all 21** (zero exceptions). Header requires `optimization_level=0` at max clocks.
- **Our checkpoints**: `~/vlm-bench/baseline-20261021/checkpoints/` — **20 model directories**.
- **Every `.rkllm` on the box**: `find /home/orangepi -name '*.rkllm' -type f` → **10 files** (sizes below).
- **Disk**: `/dev/mmcblk1p1  233G  228G  2.3G  100%`.

## THE TABLE — 21 rows

`oNPU ckpt` = do we have an oNPU checkpoint. `w8a8 rival` = do we have a `.rkllm` w8a8 artifact.
`comparable` = both sides present.

| # | Model | Size | Dtype | TTFT | tok/s | oNPU ckpt | its source repo | w8a8 rival | comparable? |
|---|---|---|---:|---:|---:|---|---|---|---|
| 1 | Qwen2 | 0.5B | **w8a8** | 145.90 | 41.58 | ❌ none | — | ❌ none | ❌ |
| 2 | MiniCPM4 | 0.5B | **w8a8** | 135.29 | 45.34 | ✅ `MiniCPM4-0.5B.Q8_0.gguf` | `mradermacher` | ❌ none | ❌ |
| 3 | **Qwen3** | 0.6B | **w8a8** | 199.09 | 32.91 | ❌ **none** | — | ✅ **`qwen3-0.6b_w8a8_rk3588.rkllm` 915 MB** | ❌ **one side only** |
| 4 | TinyLLAMA | 1.1B | **w8a8** | 243.93 | 24.43 | ❌ none | — | ❌ none | ❌ |
| 5 | Qwen2.5 | 1.5B | **w8a8** | 378.31 | 16.69 | ❌ none | — | ❌ none | ❌ |
| 6 | RWKV7 | 1.5B | **w8a8** | 634.34 | 13.82 | ✅ `RWKV7-Goose-World3-1.5B-HF.Q8_0.gguf` | `mradermacher` | ❌ none | ❌ |
| 7 | InternLM2 | 1.8B | **w8a8** | 380.14 | 15.45 | ✅ `internlm2-chat-1_8b.Q8_0.gguf` | `mradermacher` | ❌ none | ❌ |
| 8 | Gemma2 | 2B | **w8a8** | 598.41 | 10.37 | ✅ `gemma-2-2b-it-Q8_0.gguf` | `bartowski` | ❌ none | ❌ |
| 9 | Gemma3n | 2B | **w8a8** | 1124.51 | 9.91 | ✅ `google_gemma-3n-E2B-it-Q8_0.gguf` | `bartowski` | ❌ none | ❌ |
| 10 | TeleChat2 | 3B | **w8a8** | 618.48 | 10.18 | ✅ `TeleChat2-3B-f16.gguf` (**F16!**) | *(none)* | ❌ none | ❌ |
| 11 | Phi3 | 3.8B | **w8a8** | 1017.28 | 7.45 | ✅ `Phi-3-mini-4k-instruct-Q8_0.gguf` | `bartowski` | ❌ none | ❌ |
| 12 | **MiniCPM3** | 4B | **w8a8** | 1408.49 | 5.94 | ✅ `MiniCPM3-4B.Q8_0.gguf` | `mradermacher` | ✅ **4,301 MB, DOWNLOAD** `HanzoHuang`, opt unstated | ✅ **yes — weak** |
| 13 | **ChatGLM3** | 6B | **w8a8** | 1352.94 | 4.98 | ✅ `chatglm3-6b.Q8_0.gguf` | `mradermacher` | ✅ **6,231 MB, DOWNLOAD**, no provenance | ✅ **yes — weak** |
| 14 | Qwen3-VL | 2B | **w8a8** | 383.62 | 14.98 | ✅ `Qwen3VL-2B-Instruct-Q8_0.gguf` | `Qwen` (**official**) | ❌ none | ❌ |
| 15 | DeepSeekOCR | 3B(A570M) | **w8a8** | 701.21 | 31.60 | ✅ `DeepSeek-OCR-Q8_0.gguf` | `ggml-org` | ❌ none | ❌ |
| 16 | Qwen3.5 | 0.8B | **w8a8** | 587.74 | 27.05 | ✅ `Qwen3.5-0.8B-Q8_0.gguf` | `unsloth` | ❌ none | ❌ |
| 17 | Qwen3.5 | 2B | **w8a8** | 776.95 | 13.59 | ✅ `Qwen3.5-2B-Q8_0.gguf` | `unsloth` | ❌ none | ❌ |
| 18 | Qwen3.5 | 4B | **w8a8** | 2068.88 | 6.22 | ✅ `Qwen3.5-4B-Q8_0.gguf` | `unsloth` | ❌ none | ❌ |
| 19 | Gemma4 | E2B | **w8a8** | 599.06 | 11.12 | ✅ `google_gemma-4-E2B-it-Q8_0.gguf` | `bartowski` | ❌ none | ❌ |
| 20 | **LFM2.5-VL** | 450M | **w8a8** | 102.74 | 62.16 | ✅ `LFM2.5-VL-450M-Q8_0.gguf` | `LiquidAI` (**official**) | ✅ **477 MB ×2, SELF-CONVERTED + receipt** | ✅ **YES — auditable** |
| 21 | Spark-X2.5 | 1.7B | **w8a8** | 386.23 | 15.61 | ✅ `Spark-X2.5-1.7B-Q8_0.gguf` | `XHToken` | ❌ none | ❌ |

## Tally — the numbers that matter

| metric | count |
|---|---:|
| RK3588 LLM rows | **21** |
| rows with **`w8a8`** | **21 / 21 (100 %)** |
| rows with an **oNPU checkpoint** | **18** (missing: Qwen2, Qwen3, TinyLLAMA, Qwen2.5) |
| rows with a **w8a8 rival artifact** | **4** (MiniCPM3, ChatGLM3, LFM ×2 variants, Qwen3-0.6B, plus LFM's opt1) |
| **rows where BOTH sides exist → comparable** | **3** (MiniCPM3, ChatGLM3, LFM) |
| **auditable comparisons** (self-converted rival with a receipt) | **1** (LFM) |
| rows with **neither** side | **17** |

## The 10 `.rkllm` files on disk, with sizes

| size | path | benchmark row? |
|---:|---|---|
| 6,231 MB | `vlm-bench/rkllm-…/artifacts/chatglm3-6b-rk3588-w8a8-opt0.rkllm` | ✅ #13 (download) |
| 4,301 MB | `vlm-bench/rkllm-…/artifacts/MiniCPM3-4B_RK3588_w8a8.rkllm` | ✅ #12 (download) |
| 1,453 MB | `qwen3-bench/matched/Qwen3-0.6B-fp16-3core.rkllm` | FP16 variant |
| 1,444 MB | `qwen3-bench/matched/Qwen3-0.6B-fp16-1core.rkllm` | FP16 variant |
| 915 MB | `qwen3-bench/models/qwen3-0.6b_w8a8_rk3588.rkllm` | ✅ #3 (download) |
| 477 MB | `vlm-bench/rkllm-…/artifacts/LFM2.5-VL-450M-w8a8-opt0-normal1-ctx512.rkllm` | ✅ #20 **self-converted** |
| 477 MB | `vlm-bench/rkllm-…/artifacts/LFM2.5-VL-450M-text-w8a8-opt1-ctx512.rkllm` | LFM opt1 (non-equivalent) |
| 212 MB | `vlm-bench/vendor/text-w8a8-ctx8192.rkllm` | vendor reference |
| 199 MB | `vlm-bench/vendor/text-w8a8.rkllm` | vendor reference |
| 22 MB | `vlm-bench/parity/sdk-export-smoke128/synthetic-w8a8-opt0-ctx512.rkllm` | synthetic smoke |

**Total w8a8 rivals ≈ 12.6 GB, of which ChatGLM3 alone is 6.2 GB.**

## Provenance class per comparable row

| model | oNPU side | rival side | auditable? |
|---|---|---|---|
| **LFM2.5-VL** | `LiquidAI` **official** GGUF → Q8_0 | **we converted it**: toolkit 1.3.1, w8a8, `normal`, `opt0`, ctx512, `provenance.json` on disk | ✅ **the only one** |
| **ChatGLM3-6B** | `mradermacher` Q8_0 (third-party repack) | filename says `w8a8-opt0` but **no `.provenance.json`** — only a `.sha256` | ⚠️ **no** |
| **MiniCPM3-4B** | `mradermacher` Q8_0 | `HanzoHuang/…`, toolkit **1.3.0**, **`optimization_level` unstated** | ⚠️ **no** |
| **Qwen3-0.6B** | **❌ absent** | ✅ 915 MB w8a8 | ❌ not comparable |

## Why the other 17 are not comparable

**Most of the benchmark table has not been engaged at all.** The campaign worked on 3 models (LFM,
ChatGLM3, MiniCPM3) and only those were ever given a w8a8 rival. The other 18 rows have an oNPU
checkpoint (or not) but **no competitor artifact**, so no comparison — auditable or otherwise — exists or
can be stated.

## The format mismatch (applies to every comparable row)

| dimension | oNPU | RKLLM |
|---|---|---|
| container | **GGUF Q8_0** | **`.rkllm`** |
| weights | block-wise ~**8.5 bits/w** | per-channel **8 bits** |
| activations | **per-token INT8 at runtime** | **8-bit, converter-baked** |
| calibration | **none** | converter `normal` + dataset |
| attention | **exact FP32 CPU** (or fp16 NPU lever) | **FP16 CNA on NPU** |
| source ckpt | GGUF republisher's repack | converter's input |

**"Both are 8-bit" is not the same thing.** Only LFM removes the source-ambiguity.

## Blockers recorded

1. **Disk: 2.3 GB free of 233 GB (100 %).** A w8a8 MiniCPM3 needs ~4.5 GB output **+** ~9 GB F16
   intermediate ⇒ **~15 GB must be freed before A1 can run.**
2. **`convert_gguf.py` rejects quantised GGUF** — `ERROR: Not support GGMLQuantizationType: MOSTLY_Q8_0!`,
   `load_gguf failed: -1` after 118 s (not an OOM). Needs **F16/F32**, hence the F16-GGUF intermediate.
3. **MiniCPM3's earlier HF-bin conversion failed with exit 137 (host-global OOM).** Mitigations identified
   (`--memory=6g --memory-swap=10g`, `OMP_NUM_THREADS=2`, idle box), untried.
4. **LFM's QEMU build cost 2 h 08 m** for a 450 M model ⇒ a 4 B conversion is materially more.
5. **Artifacts were never deleted — they were never produced.** Session search (DSH 8 sessions, Codex
   1,616 files, opencode none) shows the "converted" filenames in old logs are **planned outputs**;
   `MiniCPM3-4B_w8a8-opt0-ctx512.rkllm` and `LFM…w8a8-opt0-ctx512.rkllm` **never existed** (our real
   file is `opt0-normal1-ctx512`). No `.rkllm` in Docker volumes; no deleted-but-open files.
