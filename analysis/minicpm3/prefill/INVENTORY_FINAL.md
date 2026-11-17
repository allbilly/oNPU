# FINAL INVENTORY — all 21 RK3588 rows with explicit **oNPU ckpt** and **RKLLM ckpt** columns

Checkpoint presence and byte sizes rechecked 2026-11-14 against the local filesystem; disk-space
receipt: `analysis/audit-20261114/df-h-20261114.txt`. Rival artifact inventory remains based on the
2026-11-13 filesystem-wide scan. This corrects the four oNPU checkpoint cells below that were
previously listed as missing.

## THE TABLE — 21 rows

`oNPU ckpt` = the checkpoint oNPU loads. `RKLLM ckpt` = the `.rkllm` artifact the rival loads.
`— none —` means the artifact was not found. `prov` = provenance of the RKLLM artifact.

| # | Model | Size | Dtype | TTFT ms | tok/s | **oNPU ckpt** | **RKLLM ckpt** | prov |
|---|---|---|---:|---:|---:|---|---|---|
| 1 | Qwen2 | 0.5B | **w8a8** | 145.90 | 41.58 | `Qwen2-0.5B-Instruct-Q8_0.gguf` 506 MB | **— none —** | — |
| 2 | MiniCPM4 | 0.5B | **w8a8** | 135.29 | 45.34 | `MiniCPM4-0.5B.Q8_0.gguf` 441 MB | **— none —** | — |
| 3 | **Qwen3** | 0.6B | **w8a8** | 199.09 | 32.91 | `72717a59205944dc-Qwen3-0.6B-Q8_0.gguf` 609 MB | `qwen3-0.6b_w8a8_rk3588.rkllm` **915 MB** | download |
| 4 | TinyLLAMA | 1.1B | **w8a8** | 243.93 | 24.43 | `tinyllama-1.1b-chat-v1.0.Q8_0.gguf` 1116 MB | **— none —** | — |
| 5 | Qwen2.5 | 1.5B | **w8a8** | 378.31 | 16.69 | `qwen2.5-1.5b-instruct-q8_0.gguf` 1806 MB | **— none —** | — |
| 6 | RWKV7 | 1.5B | **w8a8** | 634.34 | 13.82 | `RWKV7-Goose-World3-1.5B-HF.Q8_0.gguf` 1615 MB | **— none —** | — |
| 7 | InternLM2 | 1.8B | **w8a8** | 380.14 | 15.45 | `internlm2-chat-1_8b.Q8_0.gguf` 1916 MB | **— none —** | — |
| 8 | Gemma2 | 2B | **w8a8** | 598.41 | 10.37 | `gemma-2-2b-it-Q8_0.gguf` 2655 MB | **— none —** | — |
| 9 | Gemma3n | 2B | **w8a8** | 1124.51 | 9.91 | `google_gemma-3n-E2B-it-Q8_0.gguf` 4566 MB | **— none —** | — |
| 10 | TeleChat2 | 3B | **w8a8** | 618.48 | 10.18 | `TeleChat2-3B-f16.gguf` 5859 MB *(F16, not Q8_0)* | **— none —** | — |
| 11 | Phi3 | 3.8B | **w8a8** | 1017.28 | 7.45 | `Phi-3-mini-4k-instruct-Q8_0.gguf` 3873 MB | **— none —** | — |
| 12 | **MiniCPM3** | 4B | **w8a8** | 1408.49 | 5.94 | `MiniCPM3-4B.Q8_0.gguf` **4130 MB** | `MiniCPM3-4B_RK3588_w8a8.rkllm` **4301 MB** | **download** `HanzoHuang/…`, tk 1.3.0, **opt unstated** |
| 13 | **ChatGLM3** | 6B | **w8a8** | 1352.94 | 4.98 | `chatglm3-6b.Q8_0.gguf` **6328 MB** | `chatglm3-6b-rk3588-w8a8-opt0.rkllm` **6231 MB** | **download**, **no provenance.json** |
| 14 | Qwen3-VL | 2B | **w8a8** | 383.62 | 14.98 | `Qwen3VL-2B-Instruct-Q8_0.gguf` 1749 MB | **— none —** | — |
| 15 | DeepSeekOCR | 3B(A570M) | **w8a8** | 701.21 | 31.60 | `DeepSeek-OCR-Q8_0.gguf` 2981 MB | **— none —** | — |
| 16 | Qwen3.5 | 0.8B | **w8a8** | 587.74 | 27.05 | `Qwen3.5-0.8B-Q8_0.gguf` 774 MB | **— none —** | — |
| 17 | Qwen3.5 | 2B | **w8a8** | 776.95 | 13.59 | `Qwen3.5-2B-Q8_0.gguf` 1918 MB | **— none —** | — |
| 18 | Qwen3.5 | 4B | **w8a8** | 2068.88 | 6.22 | `Qwen3.5-4B-Q8_0.gguf` 4274 MB | **— none —** | — |
| 19 | Gemma4 | E2B | **w8a8** | 599.06 | 11.12 | `google_gemma-4-E2B-it-Q8_0.gguf` 4737 MB | **— none —** | — |
| 20 | **LFM2.5-VL** | 450M | **w8a8** | 102.74 | 62.16 | `LFM2.5-VL-450M-Q8_0.gguf` **361 MB** | `LFM2.5-VL-450M-w8a8-opt0-normal1-ctx512.rkllm` **477 MB**<br>*(+ `…text-w8a8-opt1-ctx512` 477 MB, non-equivalent)* | ✅ **SELF-CONVERTED** by us: tk 1.3.1, w8a8, `normal`, **`opt0`**, ctx512 — **receipt on disk** |
| 21 | Spark-X2.5 | 1.7B | **w8a8** | 386.23 | 15.61 | `Spark-X2.5-1.7B-Q8_0.gguf` 1735 MB | **— none —** | — |

## Tally

| metric | count |
|---|---:|
| rows | **21** |
| rows whose `Dtype` is **`w8a8`** | **21 / 21 (100 %)** |
| rows with an **oNPU ckpt on disk** | **21 / 21** |
| rows with an **RKLLM ckpt** | **4** (#3, #12, #13, #20) |
| **rows with BOTH → comparable timing artifacts available** | **4** (#3, #12, #13, #20) |
| **auditable** (self-converted rival + receipt) | **1** (#20, LFM) |
| rows with **neither** | **0** |
| rows with **oNPU only** | **17** |
| rows with **RKLLM only** | **0** |

The manifest pack is a separate question: it pins 18/21 official-row GGUFs; see
`~/oNPU/checkpoints/README.md` for the three missing retrieval receipts.

## The 4 rows with both artifacts — what each side actually is

| # | Model | oNPU ckpt | RKLLM ckpt | verdict |
|---|---|---|---|---|
| **3** | **Qwen3-0.6B** | `72717a59205944dc-Qwen3-0.6B-Q8_0.gguf` 609 MB | `qwen3-0.6b_w8a8_rk3588.rkllm` 915 MB | ⚠️ third-party rival download |
| **20** | **LFM2.5-VL 450M** | `LFM2.5-VL-450M-Q8_0.gguf` 361 MB, from **`LiquidAI` official** GGUF | `…w8a8-opt0-normal1-ctx512.rkllm` 477 MB, **we built it** with toolkit 1.3.1 + receipt | ✅ **auditable** |
| **13** | **ChatGLM3-6B** | `chatglm3-6b.Q8_0.gguf` 6328 MB, `mradermacher` repack | `…w8a8-opt0.rkllm` 6231 MB, **download**, no `.provenance.json` | ⚠️ **weak** |
| **12** | **MiniCPM3-4B** | `MiniCPM3-4B.Q8_0.gguf` 4130 MB, `mradermacher` repack | `…_w8a8.rkllm` 4301 MB, **download** `HanzoHuang`, **opt unstated** | ⚠️ **weakest** |

## Checkpoints on disk that are NOT benchmark rows

Present in `checkpoints/` but absent from the RK3588 table (so not usable for a benchmark claim):

| dir | file | size |
|---|---|---:|
| `DFlash2-Qwen3.5-2B` | `model.safetensors` (**not a GGUF**) | 675 MB |
| `Spark-X2.6-1.7B` | `Spark-X2.6-1.7B-Q8_0.gguf` | 1735 MB |
| `Spark-X2.6-4B` | `Spark-X2.6-4B-Q8_0.gguf` | 4172 MB |

And the RKLLM artifacts that are **not** w8a8 benchmark rows:

| file | size | what it is |
|---|---:|---|
| `qwen3-bench/matched/Qwen3-0.6B-fp16-3core.rkllm` | 1453 MB | **FP16**, not w8a8 |
| `qwen3-bench/matched/Qwen3-0.6B-fp16-1core.rkllm` | 1444 MB | **FP16**, not w8a8 |
| `vlm-bench/vendor/text-w8a8-ctx8192.rkllm` | 212 MB | vendor reference |
| `vlm-bench/vendor/text-w8a8.rkllm` | 199 MB | vendor reference |
| `vlm-bench/parity/…/synthetic-w8a8-opt0-ctx512.rkllm` | 22 MB | synthetic smoke test |

**Total `.rkllm` on disk: 10 files ≈ 12.6 GB.**

## Format mismatch — applies to all 3 comparable rows

| dimension | oNPU side | RKLLM side |
|---|---|---|
| container | **GGUF Q8_0** | **`.rkllm`** |
| weights | block-wise ~**8.5 bits/weight** | per-channel **8 bits** |
| activations | **per-token INT8, runtime** | **8-bit, converter-baked** |
| calibration | **none** | converter `normal` + dataset |
| attention | **exact FP32 CPU** (or fp16 NPU lever) | **FP16 CNA on NPU** |
| source | GGUF republisher's repack | converter's input |

## Blockers

1. **Disk snapshot (2026-11-14): 12 GB free of 233 GB.** A w8a8 MiniCPM3 is estimated to need ~4.5 GB
   output plus ~9 GB F16 intermediate (~13.5 GB total), so it needs at least **1.5 GB additional
   space** before A1 can run; this excludes any safety margin or other temporary files. Recheck
   `df -h /` immediately before any conversion.
2. **`convert_gguf.py` rejects quantised GGUF** — `ERROR: Not support GGMLQuantizationType: MOSTLY_Q8_0!`,
   `load_gguf failed: -1` (118 s, **not** an OOM). Needs **F16/F32** input.
3. **MiniCPM3 HF-bin conversion previously OOM-killed (exit 137).** Mitigations identified, untried.
4. **LFM's QEMU build took 2 h 08 m** for 450 M; a 4 B model is materially more.
5. **No artifacts were deleted — they were never produced.** Session search (DSH 8 sessions, Codex
   1,616 files, opencode none): the "converted" names in old logs are **planned outputs**;
   `MiniCPM3-4B_w8a8-opt0-ctx512.rkllm` and `LFM…w8a8-opt0-ctx512.rkllm` **never existed**.
