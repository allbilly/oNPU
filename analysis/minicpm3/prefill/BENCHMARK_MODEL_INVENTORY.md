# Inventory: every model in the official benchmark table, where our copy comes from, and whether it is w8a8

Round 28. Two findings: **(1)** the official table is **w8a8 for every LLM row**; **(2)** our oNPU
checkpoint for **every** model is a **Q8_0 GGUF from a third-party GGUF republisher**, and for most models
we have **no w8a8 competitor artifact at all**.

## 1. The official table — `~/rkllm/benchmark.md` (RK3588 section)

Header, verbatim:
```
- This performance data were collected based on the maximum CPU and NPU frequencies of each platform.
- The script for setting the frequencies is located in the scripts directory.
- All models should be converted with optimization_level set to 0
```

**`Dtype` column: `w8a8` on all 19 rows. Zero exceptions.** (The file's *only* FP16 mention is
"the img-encoder and audio-encoder runs inference on RKNN with FP16" — multimodal encoders, not the LLM.)

| Model | Size | Dtype | TTFT | tok/s | mem MB |
|---|---|---:|---:|---:|---:|
| Qwen2 | 0.5B | w8a8 | 145.90 | 41.58 | 669.56 |
| MiniCPM4 | 0.5B | w8a8 | 135.29 | 45.34 | 534.82 |
| Qwen3 | 0.6B | w8a8 | 199.09 | 32.91 | 791.11 |
| TinyLLAMA | 1.1B | w8a8 | 243.93 | 24.43 | 1093.66 |
| Qwen2.5 | 1.5B | w8a8 | 378.31 | 16.69 | 1689.21 |
| RWKV7 | 1.5B | w8a8 | 634.34 | 13.82 | 1486.19 |
| InternLM2 | 1.8B | w8a8 | 380.14 | 15.45 | 1775.56 |
| Gemma2 | 2B | w8a8 | 598.41 | 10.37 | 2779.22 |
| Gemma3n | 2B | w8a8 | 1124.51 | 9.91 | 2702.59 |
| TeleChat2 | 3B | w8a8 | 618.48 | 10.18 | 2788.39 |
| Phi3 | 3.8B | w8a8 | 1017.28 | 7.45 | 3758.34 |
| MiniCPM3 | 4B | w8a8 | 1408.49 | 5.94 | 4384.02 |
| ChatGLM3 | 6B | w8a8 | 1352.94 | 4.98 | 5985.99 |
| Qwen3-VL | 2B | w8a8 | 383.62 | 14.98 | 1868.98 |
| DeepSeekOCR | 3B(A570M) | w8a8 | 701.21 | 31.60 | 3066.66 |
| Qwen3.5 | 0.8B | w8a8 | 587.74 | 27.05 | 1039.66 |
| Gemma4 | E2B | w8a8 | 598.41 | 11.12 | 2498.70 |
| LFM2.5-VL | 450M | w8a8 | 102.74 | 62.16 | 436.94 |
| Spark-X2.5 | 1.7B | w8a8 | 386.23 | 15.61 | 1830.32 |

(A separate `w4a16` block exists for some models — e.g. MiniCPM3 `w4a16` 2536.68 ms / 4.87 tok/s — but
that is a **different quantisation**, not the w8a8 claim.)

## 2. Our oNPU checkpoints — ALL Q8_0 GGUF, all from third-party republishers

| Model | our checkpoint | source repo | **w8a8 competitor artifact?** |
|---|---|---|---|
| ChatGLM3-6B | `chatglm3-6b.Q8_0.gguf` | `mradermacher/chatglm3-6b-GGUF` | **have it — DOWNLOADED** |
| LFM2.5-VL-450M | `LFM2.5-VL-450M-Q8_0.gguf` | `LiquidAI/LFM2.5-VL-450M-GGUF` (official) | **have it — SELF-CONVERTED** (opt0 + opt1) |
| **MiniCPM3-4B** | `MiniCPM3-4B.Q8_0.gguf` | `mradermacher/MiniCPM3-4B-GGUF` | **have it — DOWNLOADED, provenance unknown** |
| MiniCPM4-0.5B | `MiniCPM4-0.5B.Q8_0.gguf` | `mradermacher/MiniCPM4-0.5B-GGUF` | **NO** |
| Gemma2-2B | `gemma-2-2b-it-Q8_0.gguf` | `bartowski/gemma-2-2b-it-GGUF` | **NO** |
| Gemma3n-2B | `google_gemma-3n-E2B-it-Q8_0.gguf` | `bartowski/…GGUF` | **NO** |
| Gemma4-E2B | `google_gemma-4-E2B-it-Q8_0.gguf` | `bartowski/…GGUF` | **NO** |
| InternLM2-1.8B | `internlm2-chat-1_8b.Q8_0.gguf` | `mradermacher/…GGUF` | **NO** |
| Phi3-3.8B | `Phi-3-mini-4k-instruct-Q8_0.gguf` | `bartowski/…GGUF` | **NO** |
| RWKV7-1.5B | `RWKV7-Goose-World3-1.5B-HF.Q8_0.gguf` | `mradermacher/…GGUF` | **NO** |
| Qwen3.5-0.8B / 2B / 4B | `…-Q8_0.gguf` | `unsloth/…GGUF` | **NO** |
| Qwen3-VL-2B | `Qwen3VL-2B-Instruct-Q8_0.gguf` | `Qwen/…GGUF` (official) | **NO** |
| Spark-X2.5-1.7B / X2.6-1.7B / X2.6-4B | `…Q8_0.gguf` | `XHToken/…GGUF` | **NO** |
| TeleChat2-3B | `TeleChat2-3B-f16.gguf` | (none) | **NO** |
| DeepSeekOCR-3B | `DeepSeek-OCR-Q8_0.gguf` | `ggml-org/DeepSeek-OCR-GGUF` | **NO** |
| DFlash2-Qwen3.5-2B | `model.safetensors` | `rasyosef/Qwen3.5-2B-DFlash2` | **NO** |

**⇒ Of 19 benchmark models we have an oNPU checkpoint for every one, but a w8a8 competitor artifact for
only 3: ChatGLM3 (downloaded), LFM (self-converted, 2 variants), MiniCPM3 (downloaded, unknown
provenance).**

## 3. The asymmetry, stated plainly

| | oNPU | RKLLM |
|---|---|---|
| format | **Q8_0 GGUF** (third-party repack) | **w8a8** (converter output) |
| weights | 8-bit block-quantised, ~8.5 bits/w | 8-bit per-channel |
| activations | **per-token INT8** applied at runtime | **8-bit**, baked in by the converter |
| source weights | a GGUF republisher's repack | the converter's input HF/GGUF |
| calibration | none (runtime per-token max) | converter `normal` algorithm |
| attention datapath | exact FP32 on CPU (or fp16 NPU with the lever) | **FP16 CNA on the NPU** |

**Both are "8-bit weights", but they are not the same scheme and they do not come from the same source
checkpoint.** That is why token streams differ, and why the comparison is not like-for-like.

## 4. What this means for the objective, per model

| model | speed verdict | like-for-like? |
|---|---|---|
| **LFM2.5-VL** | wins both (70.13 / 67.59 vs 103.70 / 54.58) | **closest** — we self-converted the competitor from the **official** `LiquidAI` GGUF, `opt0`, toolkit 1.3.1 with a recorded receipt |
| **ChatGLM3-6B** | wins both (1261.5 / 5.1212 vs 1372.5 / 5.0630) | **weak** — competitor is a **download**, no provenance; oNPU side is `mradermacher` Q8_0 |
| **MiniCPM3-4B** | prefill 1.0701× / decode 1.0400× **with the fp16 lever** | **weakest** — competitor download with `optimization_level` unstated |

**Only LFM's comparison is fully auditable.** The other two compare artifacts of unknown or differing
provenance.

## 5. The A1 failure, for the record

The conversion attempt failed with a concrete, fixable cause:

```
ERROR: Not support GGMLQuantizationType: MOSTLY_Q8_0!
load_gguf failed: -1
```
after **118 s** at the `load` phase (it did **not** OOM — the earlier exit-137 was a different failure).

**`≈convert_gguf.py` cannot ingest an already-quantised GGUF.** It needs **F16/F32** input. So A1 requires
first producing an **F16 GGUF** from the HF weights (7.6 GB `pytorch_model.bin` is present) — one extra
step, and the F16 intermediate is the part that needs memory headroom.

## 6. Recommendation

If the goal is **auditable like-for-like comparisons**, the cheapest wins are:

1. **A1 from the HF weights → F16 GGUF → w8a8** (the only route to a same-source MiniCPM3 comparator).
2. Where an **official** GGUF exists (LFM, Qwen3-VL), use it — as we already did for LFM.
3. Accept that **ChatGLM3 and MiniCPM3 comparisons are approximate** and label them as such in
   `benchmark.md`, rather than implying w8a8-vs-w8a8 parity.
