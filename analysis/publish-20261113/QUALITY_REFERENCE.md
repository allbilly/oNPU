# Quality reference — llama.cpp CPU, same GGUF files

**What this is.** A deterministic FP32-CPU perplexity fingerprint for **13 of the 21** scoreboard
models, measured by llama.cpp reading **the same GGUF file** our engine reads.
**What it is not.** Evidence that oNPU's output is good. It is a *bar to compare against*, not a
verdict about our engine.

Source: `analysis/quality-ref-20261113/QUALITY_REF.md` (+ `ppl8.json`, `arch_probe.json`,
`gguf_headers.json`, `gen_sweep.json`, per-run logs with verbatim argv).

---

## 1. Build

| item | value |
|---|---|
| binary | `~/rkllama/ggml-org_llama.cpp/build/bin/llama-perplexity` |
| sha256 | `ad8a5f0acc5e79615186d27540faeaefc3d5c67ed9948139240e4b67b75f6bf6` |
| version | `0.8.0-dev (build 626, commit 0893ec9)` |
| build | 4 m 28 s, `--parallel 4`, existing build dir reused (69 → 91 MB) |
| aarch64 flags | auto-selected `-mcpu=cortex-a76.cortex-a55+crypto+dotprod+noi8mm+nosve` — no manual override needed |
| source tree | untouched (`git status --porcelain` empty) |

---

## 2. Architecture coverage — **0 of 12 small models fail**

All 12 files ≤ 2.02 GB load **and run**, including the unusual graph types:

| arch | models |
|---|---|
| `qwen2` | Qwen2-0.5B, Qwen2.5-1.5B |
| `lfm2` | LFM2.5-VL-450M |
| `minicpm` | MiniCPM4-0.5B |
| `qwen3` | Qwen3-0.6B |
| `qwen35` | Qwen3.5-0.8B, Qwen3.5-2B |
| `llama` | TinyLLAMA-1.1B |
| `rwkv7` | RWKV7-1.5B |
| `internlm2` | InternLM2-1.8B |
| `qwen3vl` | Qwen3-VL-2B |
| `spark2_5` | Spark-X2.5-1.7B |
| `gemma2` | Gemma2-2B (2.78 GB, added as a 13th) |

**The one architecture blocker in the whole 21-model set:**

| file | error | cause |
|---|---|---|
| `TeleChat2-3B-f16.gguf` | `unknown model architecture: 'telechat2'` | produced by a Tele-AI-patched converter; this build's 168-entry arch table has no `telechat2` |

That is a fact about **the converter**, not the model — and it is consistent with our own note that
TeleChat2's checkpoint is **F16, not Q8_0**, i.e. off-policy for the benchmark set anyway.

Method note worth keeping: the "is this arch known" probe used **zero-tensor GGUFs** carrying the
file's own `general.architecture` string, because arch resolution runs before any tensor is read.
A head-truncated-copy probe was tried first and **discarded as invalid** — the loader range-checks
every tensor (`src/llama-model-loader.cpp:592-597`) *before* arch resolution, so truncated files
always fail on bounds, never on arch.

The other 7 large files were **not** tested: honestly marked `NOT-TESTED-RAM` (box has ~12.7 GB
available; they are 2.98–6.33 GB with heavy run-time RSS). Their arch names are all known to this
build.

---

## 3. Perplexity fingerprint (wikitext-2 raw test, on disk, sha256 `d790b833…`)

Command shape, verbatim in the logs:

```
llama-perplexity -m <gguf> -f ~/vlm-bench/fix-context-wikitext2-test.txt \
  -c 512 --chunks 8 -t 4 --seed 42 --no-warmup
```

| model | **PPL** | sd | wall | peak RSS |
|---|---:|---:|---:|---:|
| RWKV7-1.5B | **8.69** | 0.48 | 238 s | 3.3 GB |
| Qwen2.5-1.5B | **10.25** | 0.61 | 137 s | 4.0 GB |
| InternLM2-1.8B | **10.68** | 0.62 | 151 s | 4.1 GB |
| Qwen3.5-2B | **11.87** | 0.74 | 158 s | 5.5 GB |
| Qwen3-VL-2B | **11.96** | 0.80 | 137 s | 4.7 GB |
| Gemma2-2B | **12.33** | 0.83 | 253 s | 7.1 GB |
| Qwen2-0.5B | **14.29** | 0.93 | 30 s | 2.0 GB |
| Qwen3.5-0.8B | **16.54** | 1.12 | 57 s | 3.2 GB |
| TinyLLAMA-1.1B | **17.79** | 1.30 | 82 s | 2.4 GB |
| Qwen3-0.6B | **19.11** | 1.42 | 43 s | 2.4 GB |
| MiniCPM4-0.5B | **19.58** | 1.34 | 28 s | 1.4 GB |
| LFM2.5-VL-450M | **36.29** | 2.73 | 21 s | 1.2 GB |
| Spark-X2.5-1.7B | **89.80** | 8.69 | 152 s | 4.4 GB |

Total 1485 s (~25 min) for 13 models, ~2 min each. **Determinism verified**: Qwen3.5-0.8B repeated
twice, identical to all four printed decimals and every per-chunk digit; unchanged with warmup on.

**Spark's 89.8 is NOT a quality verdict.** Its GGUF declares a **512-token sliding window over 28
layers**, so `-c 512` starves it: 64.7 at 4 chunks, **35.9 at c=1024**, 37.4 at c=2048, 205.2 on a
rotated corpus — while a Qwen3.5-2B control moved only 11.10 → 10.60 → 16.33. Its PPL is
context-sensitive by construction; do not quote 89.8 as "Spark is bad".

Coherence smoke: 12 of 13 emit "Paris" right after `The capital of France is` under greedy decoding
(Spark says "Paris." then drifts; Qwen2-0.5B reformats it as a fill-in-the-blank whose option A is
Paris). So none is silently emitting garbage while scoring finite PPL.

---

## 4. The honest bound

**Establishes:** a deterministic, same-file quality bar exists for 13 models; llama.cpp handles all
our non-TeleChat2 architectures; determinism holds; the box state is recorded per run.

**Does NOT establish:** that **oNPU's** output is good. A model scoring PPL 10.2 under llama.cpp is
not thereby verified in oNPU — the engines use different datapaths (Q8_0 blocks → our int8 dots,
per-token activations, FP32 host math). The scoreboard's quality column therefore remains
**0 of 21 qualified**, and this reference changes that to "13 of 21 have a bar", not "13 are
verified".

The offline comparison harness now exists at `scripts/bench/compare_quality_logits.py`; it decodes
llama.cpp's **uint16-coded log-probabilities** and refuses mismatched token IDs, context, or
vocabulary. Important alignment detail: `llama-perplexity --save-all-logits` emits only the latter
half of each context, so the supported 256-token window compares 127 rows at positions `[128, 255)`.
Its synthetic format/alignment tests pass (5/5), but no same-window model capture or independent
review has run. Therefore the scoreboard remains **0 of 21 independently quality-qualified**; this
tooling does not promote the old 92.2% / mean 0.30 exploratory comparison into a verdict.

---

## 5. Box state at completion

| item | value |
|---|---|
| peak RSS, any single process | **13.2 GB** (a default-context 129 024-token probe of Qwen3-VL-2B — generation, not perplexity) |
| peak RSS, the 13 perplexity runs | **7.09 GB** |
| `MemAvailable` before every load probe | ≥ 12.67 GB |
| overlap | none — one model at a time |
| disk | `233 G total / 228 G used / 2.5 G avail (99 %)`; this directory 2.3 MB, build cost 59 MB |
| downloads | none; no `.rkllm`, no NPU, no sudo |

Collateral note: `build/bin/llama-completion` was stale and segfaulted on `--help`; it was rebuilt
(9 s, now exit 0). `llama-cli`/`llama-bench` mtimes predate that rebuild.

---

## 6. What this unlocks

The scoreboard's weakest column is no longer empty for 13 models: there is now a **number to hold
oNPU against**, produced from the same bytes by an independent, deterministic engine. The next step
is the logit-window harness in §4 — it converts "a bar exists" into "oNPU clears the bar", which is
the claim the mission actually needs.
