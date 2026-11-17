# Complete inventory of `~/rkllm/benchmark.md` (RK3588) — every model, its source, and its dtype

**Status (2026-11-14): historical inventory.** Checkpoint availability and current measurement
coverage are maintained in `analysis/scoreboard-20261113/SCOREBOARD.md`; use that file rather than
this round-specific inventory for current portfolio counts.

Round 29. The user asked for **all models**, not a sample. This is the complete RK3588 table with each
row's origin and whether our copy is w8a8.

## The answer in one line

**Every row in the RK3588 LLM table is `w8a8` — all 21 rows, zero exceptions.** Our oNPU checkpoint for
every covered model is a **Q8_0 GGUF from a third-party republisher**, and we hold a **w8a8 competitor
artifact for only 3**.

## The complete RK3588 table, with provenance

`Dtype` is verbatim from the table. `oNPU checkpoint` and `source` come from each checkpoint's
`download.json`. `w8a8 rival` = do we have a `.rkllm` artifact for it?

| # | Model | Size | Dtype | TTFT ms | tok/s | our oNPU checkpoint | its source repo | w8a8 rival? |
|---|---|---|---:|---:|---:|---|---|---|
| 1 | Qwen2 | 0.5B | **w8a8** | 145.90 | 41.58 | *(none)* | — | ❌ none |
| 2 | MiniCPM4 | 0.5B | **w8a8** | 135.29 | 45.34 | `MiniCPM4-0.5B.Q8_0.gguf` | `mradermacher/MiniCPM4-0.5B-GGUF` | ❌ none |
| 3 | Qwen3 | 0.6B | **w8a8** | 199.09 | 32.91 | *(none)* | — | ❌ none |
| 4 | TinyLLAMA | 1.1B | **w8a8** | 243.93 | 24.43 | *(none)* | — | ❌ none |
| 5 | Qwen2.5 | 1.5B | **w8a8** | 378.31 | 16.69 | *(none)* | — | ❌ none |
| 6 | RWKV7 | 1.5B | **w8a8** | 634.34 | 13.82 | `RWKV7-Goose-World3-1.5B-HF.Q8_0.gguf` | `mradermacher/…-GGUF` | ❌ none |
| 7 | InternLM2 | 1.8B | **w8a8** | 380.14 | 15.45 | `internlm2-chat-1_8b.Q8_0.gguf` | `mradermacher/…-GGUF` | ❌ none |
| 8 | Gemma2 | 2B | **w8a8** | 598.41 | 10.37 | `gemma-2-2b-it-Q8_0.gguf` | `bartowski/…-GGUF` | ❌ none |
| 9 | Gemma3n | 2B | **w8a8** | 1124.51 | 9.91 | `google_gemma-3n-E2B-it-Q8_0.gguf` | `bartowski/…-GGUF` | ❌ none |
| 10 | TeleChat2 | 3B | **w8a8** | 618.48 | 10.18 | `TeleChat2-3B-f16.gguf` (**F16**, not Q8) | *(none recorded)* | ❌ none |
| 11 | Phi3 | 3.8B | **w8a8** | 1017.28 | 7.45 | `Phi-3-mini-4k-instruct-Q8_0.gguf` | `bartowski/…-GGUF` | ❌ none |
| 12 | **MiniCPM3** | 4B | **w8a8** | 1408.49 | 5.94 | `MiniCPM3-4B.Q8_0.gguf` | `mradermacher/MiniCPM3-4B-GGUF` | ✅ **DOWNLOADED**, `HanzoHuang/…`, opt-level unstated |
| 13 | **ChatGLM3** | 6B | **w8a8** | 1352.94 | 4.98 | `chatglm3-6b.Q8_0.gguf` | `mradermacher/chatglm3-6b-GGUF` | ✅ **DOWNLOADED**, no provenance |
| 14 | Qwen3-VL | 2B | **w8a8** | 383.62 | 14.98 | `Qwen3VL-2B-Instruct-Q8_0.gguf` | `Qwen/…-GGUF` (**official**) | ❌ none |
| 15 | DeepSeekOCR | 3B(A570M) | **w8a8** | 701.21 | 31.60 | `DeepSeek-OCR-Q8_0.gguf` | `ggml-org/DeepSeek-OCR-GGUF` | ❌ none |
| 16 | Qwen3.5 | 0.8B | **w8a8** | 587.74 | 27.05 | `Qwen3.5-0.8B-Q8_0.gguf` | `unsloth/…-GGUF` | ❌ none |
| 17 | Qwen3.5 | 2B | **w8a8** | 776.95 | 13.59 | `Qwen3.5-2B-Q8_0.gguf` | `unsloth/…-GGUF` | ❌ none |
| 18 | Qwen3.5 | 4B | **w8a8** | 2068.88 | 6.22 | `Qwen3.5-4B-Q8_0.gguf` | `unsloth/…-GGUF` | ❌ none |
| 19 | Gemma4 | E2B | **w8a8** | 599.06 | 11.12 | `google_gemma-4-E2B-it-Q8_0.gguf` | `bartowski/…-GGUF` | ❌ none |
| 20 | **LFM2.5-VL** | 450M | **w8a8** | 102.74 | 62.16 | `LFM2.5-VL-450M-Q8_0.gguf` | `LiquidAI/…-GGUF` (**official**) | ✅ **SELF-CONVERTED** (opt0 + opt1, toolkit 1.3.1, receipt) |
| 21 | Spark-X2.5 | 1.7B | **w8a8** | 386.23 | 15.61 | `Spark-X2.5-1.7B-Q8_0.gguf` | `XHToken/…-GGUF` | ❌ none |

## Tally

| metric | count |
|---|---:|
| RK3588 LLM rows | **21** |
| of those, **`w8a8`** | **21 (100 %)** |
| non-w8a8 rows in this section | **0** |
| oNPU checkpoint available | **17** (Qwen2 / Qwen3 / TinyLLAMA / Qwen2.5 absent) |
| **w8a8 rival artifact we hold** | **3** (LFM, ChatGLM3, MiniCPM3) |
| **self-converted by us** (auditable receipt) | **1** (LFM) |
| **downloaded** (no/unknown provenance) | **2** (ChatGLM3, MiniCPM3) |

## Other sections of the same file (for completeness)

`benchmark.md` has five sections. | Section | distinct dtypes |
|---|---|
| **RK3588** (our board) | **w8a8 × 21** |
| RK3576 | w8a8 (and `RK3588(w8a8)` labels) |
| RK3562 | w8a8 |
| RV1126B | w8a8 |
| Multimodal | *(no dtype column — image/audio encoders run FP16 on RKNN)* |

**File-wide dtype counts:** `w8a8` **51**, `w4a16` **25**, `w4a16_g128` **23**, `RK3588(w8a8)` **1**.
So the file does contain quantisation variants — **`w4a16` / `w4a16_g128` rows are a separate block for
the same models, not part of the w8a8 claim.** For MiniCPM3 specifically: w8a8 = **1408.49 ms / 5.94**,
w4a16 = **2536.68 ms / 4.87**.

**The single FP16 mention in the whole file is:**
> *"The img-encoder and audio-encoder runs inference on RKNN with FP16, tested using all NPU cores."*
That is the **multimodal encoders**, not any LLM row.

## The consequence you were driving at

| | oNPU | RKLLM |
|---|---|---|
| what we run | **Q8_0 GGUF** (block-quant, ~8.5 bits/w) | **w8a8 `.rkllm`** (converter output) |
| activations | **per-token INT8 at runtime** | **8-bit, baked by the converter** |
| source checkpoint | a **GGUF republisher's repack** | the converter's input |
| calibration | none | converter `normal` algorithm |
| attention datapath | exact FP32 CPU (or fp16 NPU with the lever) | **FP16 CNA on the NPU** |

**We do not have a w8a8 artifact for 18 of the 21 models, and the 2 we do have (ChatGLM3, MiniCPM3) are
third-party downloads with unknown `optimization_level`.** Only **LFM** is a like-for-like comparison,
because we converted the rival ourselves from the **official** `LiquidAI` GGUF with a recorded receipt.

**⇒ Any per-model "we beat RKLLM" claim other than LFM is comparing a Q8_0 runtime repack against a
w8a8 artifact of unknown provenance.** The MiniCPM3 result (prefill 1.0701×, decode 1.0400×) is real for
*these two artifacts* but is **not** a w8a8-vs-w8a8 claim.

## What would make the rest auditable

`convert_gguf.py` requires **F16/F32 input** — it rejected our Q8_0 with
`ERROR: Not support GGMLQuantizationType: MOSTLY_Q8_0!`. So the route for each model is
**HF weights → F16 GGUF → w8a8**, one conversion per model. That is **~2–3 h each** on this board
(LFM's QEMU build took 2 h 08 m), so a full audited sweep of 21 models is **~40–60 h of box time** —
not a realistic single-session task, and worth doing only for the models we intend to claim on.
