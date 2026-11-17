# llama.cpp CPU quality reference — 2026-11-13

CPU-only. No NPU, no `/dev/mali0`, no oNPU harness, no sudo, no `.rkllm`.
Writes go to this directory plus llama.cpp **build outputs** only; the llama.cpp source
tree is unchanged (`git -C ~/rkllama/ggml-org_llama.cpp status --porcelain` → empty).

---

## 1. Build result — **YES**

```
cd ~/rkllama/ggml-org_llama.cpp
cmake -S . -B build -DLLAMA_BUILD_TOOLS=ON -DLLAMA_BUILD_COMMON=ON -DCMAKE_BUILD_TYPE=Release
cmake --build build --target llama-perplexity --parallel 4
```

| item | value |
|---|---|
| configure | 3.5 s (existing build dir reused, `GGML_OPENCL=OFF`, `GGML_VULKAN=OFF`, `GGML_CUDA=OFF`, `GGML_BLAS=OFF`, `GGML_CPU=ON`) |
| build | **4 min 28 s** (`real 4m28.244`, user 13m56, sys 0m31), `--parallel 4` |
| binary | `/home/orangepi/rkllama/ggml-org_llama.cpp/build/bin/llama-perplexity` |
| binary sha256 | `ad8a5f0acc5e79615186d27540faeaefc3d5c67ed9948139240e4b67b75f6bf6` |
| impl lib sha256 | `libllama-perplexity-impl.so` = `746e1ead6067e3d7e676c24c443372520f5c380522506e0b295cd1de4d42bd6d` |
| shared deps | `libllama.so.0.8.0` = `42f8c89e…`, `libllama-common.so.0.8.0` = `e55cfa4a…`, `libggml-cpu.so.0.28.0` = `79380449…`, `libggml-base.so.0.28.0` = `6db0ad0d…` |
| `--help` / `--version` | exit 0; `version: 0.8.0-dev (build 626, commit 0893ec9)` |
| aarch64 flags | configure auto-selected `-mcpu=cortex-a76.cortex-a55+crypto+dotprod+noi8mm+nosve` (no manual flags needed) |
| disk added | 59 MB of build artifacts (`build/` 69 → 91 MB) |

No toolchain problem occurred; the "if GCC needs RK3588 flags" fallback was not required.

Incremental collateral: `build/bin/llama-completion` in this tree was stale (built
2026-10-03 against a `libllama-completion-impl.so` of the same date; `--help` segfaulted,
exit 139). I rebuilt it: `cmake --build build --target llama-completion --parallel 4` (9 s),
after which `--help` exits 0. `llama-cli` and `llama-bench` in `build/bin` carry mtimes
06:28 / 06:30, i.e. after my perplexity link at 06:02 and before my completion rebuild at
06:58 — **not attributable to my commands**, so I record them as observed state, not as my
change. All four tools return `--help` exit 0 with no unresolved `ldd` entries.

---

## 2. Architecture coverage

Method: `llama-perplexity -m <gguf> -p 1 -n 1 -t 4 --no-warmup`, one model at a time,
peak RSS measured per-process via `getrusage(RUSAGE_CHILDREN)`. `MemAvailable` was
≥ 12 674 MB before every probe and no two model processes ever overlapped. `LOADS` = the
model graph was built and the tool reached its perplexity stage.

Scope: the 12 files the brief listed as small (all ≤ 2.02 GB on disk) were tested as
instructed, plus **Gemma2-2B at 2.78 GB**, which sits in the band the brief neither required
nor barred (it fitted: 7.1 GB peak). Of the 9 files above 2.02 GB, only Gemma2 was loaded;
the other 8 were not — 1 classified by architecture, 7 reported NOT-TESTED-RAM.

Arch names were read from the files with `gguf-py` header-only readers (`gguf_headers.json`).
Classification of "is this arch *known* to this build" used zero-tensor GGUFs carrying the
file's own declared `general.architecture` string: with no tensors, arch resolution
(`src/llama.cpp:325` → `llama_model_create`) runs before anything else can fail. A
head-truncated-copy method was tried first and **discarded as invalid** — `llama_model_loader`
range-checks every tensor (`src/llama-model-loader.cpp:592-597`) *before* arch resolution, so
truncated files always die on "tensor data is not within the file bounds" regardless of arch.

### 2a. Small models — the 12 files the brief named all load; Gemma2-2B (2.78 GB) added as a 13th

| model | gguf (MB) | arch | result | evidence |
|---|---|---|---|---|
| Qwen2-0.5B | 531.1 | `qwen2` | **LOADS** | exit 0; reached `tokenizing the input`; `control-looking token 128247` warning proves vocab built |
| LFM2.5-VL-450M | 379.2 | `lfm2` | **LOADS** | exit 0; reached `tokenizing the input` (prompt → 2 tokens) |
| MiniCPM4-0.5B | 462.8 | `minicpm` | **LOADS** | exit 0; reached `tokenizing the input` (3 tokens) |
| Qwen3-0.6B | 639.4 | `qwen3` | **LOADS** | exit 0; reached `tokenizing the input` |
| Qwen3.5-0.8B | 811.8 | `qwen35` | **LOADS** | exit 0; reached `tokenizing the input` (prompt → 1 token) |
| TinyLLAMA-1.1B | 1170.8 | `llama` | **LOADS** | exit 0; reached `tokenizing the input` (3 tokens) |
| Qwen2.5-1.5B | 1894.5 | `qwen2` | **LOADS** | exit 0; reached `tokenizing the input` |
| RWKV7-1.5B | 1693.6 | `rwkv7` | **LOADS** | exit 0; reached `tokenizing the input`; only EOS/EOG tokenizer warnings |
| Spark-X2.5-1.7B | 1820.1 | `spark2_5` | **LOADS** | exit 0; reached `tokenizing the input` |
| InternLM2-1.8B | 2009.6 | `internlm2` | **LOADS** | exit 0; reached `tokenizing the input` |
| Qwen3-VL-2B | 1834.4 | `qwen3vl` | **LOADS** | exit 0; reached `tokenizing the input` |
| Qwen3.5-2B | 2012.0 | `qwen35` | **LOADS** | exit 0; reached `tokenizing the input` |
| Gemma2-2B (2.78 GB, outside the 12 named) | 2784.5 | `gemma2` | **LOADS** | exit 0; reached `tokenizing the input` |

`arch` and tensor counts are from `gguf_headers.json` (header-only read of each file), not
from llama.cpp's log; the llama.cpp-side evidence is the exit code plus the reached stage.
`-v` was enabled only on the LFM and Qwen3.5-0.8B probes; one of those printed
`loaded meta data with 46 key-value pairs and 320 tensors`, which is where the tensor
count for `qwen35` was confirmed.

All 13 also **run**: each completed a real perplexity pass (§3 table) and, in a 16-token
greedy continuation of `The capital of France is` (`-no-cnv`), produced "Paris" as the
answer — 12 verbatim, e.g. Qwen2.5-1.5B "…Paris.", InternLM2 "…Paris. It is the largest
city in the country", Qwen3-VL-2B "…Paris, and the capital of Spain is Madrid", Gemma2-2B
"…Paris. Is this statement true or false?". The 13th, Qwen2-0.5B, reformats it as a
fill-in-the-blank and answers "…______. A. Paris". Spark-X2.5 says "…Paris." then drifts to
unrelated text, which is the same instability its perplexity shows (caveat 2 in §3).

Only load-time warnings, all benign:
`control-looking token 128247 '</s>' was not control-type` (Qwen2/Qwen3/Qwen2.5/Qwen3-VL/Gemma2),
`special_eos_id is not in special_eog_ids` (RWKV7 only). Neither is an error and neither
changed a verdict.

### 2b. Large models (table has 8 rows: 7 NOT-TESTED-RAM + 1 UNSUPPORTED-ARCH)

| model | gguf (MB) | arch | result | evidence |
|---|---|---|---|---|
| TeleChat2-3B | 6144 (F16) | `telechat2` | **UNSUPPORTED-ARCH** | `llama_model_load: error loading model: unknown model architecture: 'telechat2'` |
| DeepSeekOCR-3B | 3126 | `deepseek2-ocr` | NOT-TESTED-RAM | arch known: zero-tensor probe reached `error loading model hyperparameters` |
| Phi3-3.8B | 4061 | `phi3` | NOT-TESTED-RAM | arch known (same probe) |
| MiniCPM3-4B | 4331 | `minicpm3` | NOT-TESTED-RAM | arch known (same probe) |
| Qwen3.5-4B | 4482 | `qwen35` | NOT-TESTED-RAM | arch known (same probe) |
| Gemma3n-2B | 4788 | `gemma3n` | NOT-TESTED-RAM | arch known (same probe) |
| Gemma4-E2B | 4968 | `gemma4` | NOT-TESTED-RAM | arch known (same probe) |
| ChatGLM3-6B | 6636 | `chatglm` | NOT-TESTED-RAM | arch known (same probe) |

(Sizes are decimal MB (`bytes/1e6`); the brief quotes MiB, e.g. TeleChat2 5 859 MiB = 6 144 MB
and ChatGLM3 6 328 MiB = 6 636 MB. Both describe the same files — see `gguf_sha256.txt`.)

Reason for the 7 NOT-TESTED-RAM rows: 3.1–6.6 GB of weights plus context/KV against 15 GB
total with ~12.7 GB available at test time, and the default-context probes in this task
already peaked at 13.2 GB. DeepSeekOCR-3B is 3 126 MB and might fit in isolation; it was
excluded because it sits with the ≥3.8 GB group in this pass (it is also an OCR model, so a
wikitext perplexity would not be a fair quality probe for it). None of the 7 was loaded.
`telechat2` is **the only architecture gap in the whole 21-model set**: this
`0893ec9` build's `LLM_ARCH_NAMES` table has 168 entries and `telechat2` is not among
them, and no other local llama.cpp tree (`~/rkllama/*/src`) contains it either. It was
converted by a Tele-AI-patched converter (`checkpoints/TeleChat2-3B/…conversion.json`,
converter sha256 `8161c87…`), so no stock llama.cpp can read it. Honest count:
**13 of 21 files load in stock llama.cpp on this box; 1 of 21 fails on architecture;
7 of 21 were not attempted for RAM.**

---

## 3. Perplexity reference

Corpus: **`/home/orangepi/vlm-bench/fix-context-wikitext2-test.txt`** — the standard
wikitext-2 raw test set (1 256 449 bytes, sha256 `d790b833ef8cf03a90db7bf1271b7520b83c45ce07ba3c1a9699df81e239eca0`).
It already existed on disk; nothing was downloaded. Its 13 tokenizers turn it into
297 949–343 120 tokens (per-model counts below), and 8 chunks × 512 = 4 096 tokens of it are
scored, so only the file's opening ~4 k tokens are used.

Headline — the brief's step-3 protocol, with `--no-warmup` added (the only deviation). I
verified warmup changes nothing: the same command without `--no-warmup` returns
`PPL = 16.5392 +/- 1.12420` with the identical per-chunk vector (`logs_ppl8/WARMUP_*.log`).
Every run in this document used `--no-warmup` so the numbers stay mutually comparable.

```
/home/orangepi/rkllama/ggml-org_llama.cpp/build/bin/llama-perplexity \
  -m /home/orangepi/vlm-bench/baseline-20261021/checkpoints/Qwen3.5-0.8B/Qwen3.5-0.8B-Q8_0.gguf \
  -f /home/orangepi/vlm-bench/fix-context-wikitext2-test.txt \
  -c 512 --chunks 8 -t 4 --seed 42 --no-warmup
```
(verbatim argv is stored in `meta_ppl8/Qwen3.5-0.8B.json`)

| field | value |
|---|---|
| model | Qwen3.5-0.8B, `qwen35`, `Qwen3.5-0.8B-Q8_0.gguf` |
| gguf size / sha256 | 811 843 840 B / `0ad885ffd4bb022fc4f0d33a3308fa108ef8613159d3b3a67e23abca056b7a6c` |
| chunks / ctx / batch / n_seq | 8 / 512 / 2048 / 4 |
| threads | 4 (`NEON=1 ARM_FMA=1 FP16_VA=1 DOTPROD=1 LLAMAFILE=1 OPENMP=1 REPACK=1`) |
| **final PPL** | **16.5392 ± 1.12420** (log line: `Final estimate: PPL = 16.5392 +/- 1.12420`) |
| per-chunk | `[1]7.6686 [2]11.4107 [3]12.9789 [4]15.0161 [5]15.6688 [6]16.3619 [7]16.4520 [8]16.5392` |
| wall / peak RSS | 56.7 s / 3209 MB |
| raw output | `logs_ppl8/Qwen3.5-0.8B.log`, `meta_ppl8/Qwen3.5-0.8B.json` |
| determinism | **bit-identical** on two further runs: one repeat with `--no-warmup` (`logs/ppl_Qwen3.5-0.8B.log`) and one with warmup enabled (`logs_ppl8/WARMUP_Qwen3.5-0.8B.log`) — both `PPL = 16.5392 +/- 1.12420`, same 8-value per-chunk vector |

Budget sensitivity (same file, same seed, only the chunk budget changes — reported because
`--chunks N` scores a *different prefix* of the corpus, not a sub-sample of one answer):

| budget | Qwen3.5-0.8B cumulative PPL |
|---|---|
| 4 chunks (2 048 tok) | 15.0161 |
| **8 chunks (4 096 tok) — headline** | **16.5392** |
| 32 chunks (16 384 tok) | 14.4715 |
| 204 of 602 chunks (partial run, killed; **not a final estimate**) | 16.011 |

The 8-chunk value is not a converged corpus PPL. The whole-file run is 602 chunks and
llama.cpp's own ETA put it at ~39 min; I killed mine at chunk 204 (16.011 cumulative at
that point, no final estimate) to keep the box responsive. Treat 16.54 as a
fixed-protocol fingerprint, which is what a cross-engine reference needs.

### Same protocol applied to all 13 (this is the added value — the brief only asked for one)

`-f <same file> -c 512 --chunks 8 -t 4 --seed 42 --no-warmup`, sequential, one at a time.
Total 1 484.5 s. Peak RSS 7 093 MB (Gemma2-2B). Raw logs `logs_ppl8/`, machine-readable
`ppl8.json`.

| model | arch | ppl ± sd | tokens from this file | wall s | RSS MB |
|---|---|---|---|---|---|
| Qwen2-0.5B | qwen2 | 14.2899 ± 0.93495 | 309 010 | 29.7 | 2005 |
| LFM2.5-VL-450M | lfm2 | 36.2898 ± 2.72533 | 306 191 | 20.6 | 1177 |
| MiniCPM4-0.5B | minicpm | 19.5836 ± 1.34435 | 337 198 | 28.4 | 1378 |
| Qwen3-0.6B | qwen3 | 19.1053 ± 1.42022 | 309 010 | 42.7 | 2408 |
| Qwen3.5-0.8B | qwen35 | **16.5392 ± 1.12420** | 308 708 | 56.7 | 3209 |
| TinyLLAMA-1.1B | llama | 17.7939 ± 1.30092 | 343 120 | 81.9 | 2418 |
| Qwen2.5-1.5B | qwen2 | 10.2465 ± 0.61453 | 309 010 | 136.9 | 3968 |
| RWKV7-1.5B | rwkv7 | 8.6912 ± 0.48234 | 297 949 | 237.8 | 3343 |
| Spark-X2.5-1.7B | spark2_5 | 89.8015 ± 8.68665 | 317 585 | 151.7 | 4419 |
| InternLM2-1.8B | internlm2 | 10.6839 ± 0.61583 | 307 642 | 150.6 | 4071 |
| Qwen3-VL-2B | qwen3vl | 11.9597 ± 0.80110 | 309 010 | 136.5 | 4737 |
| Qwen3.5-2B | qwen35 | 11.8741 ± 0.74361 | 308 708 | 157.6 | 5506 |
| Gemma2-2B | gemma2 | 12.3290 ± 0.83216 | 308 032 | 253.4 | 7093 |

sha256 of every checkpoint named in this document plus the two alternates
(`gguf_sha256.txt`, 23 lines). Verbatim argv of every run: the `meta*/` JSON next to
each log.

Three caveats, all measured, none of them a request to re-read the numbers:

1. **These are not comparable across models.** Same 1.26 MB text tokenizes to 297 949
   tokens (RWKV7) vs 343 120 (TinyLLAMA) — 15 % divergence — and each model also scores a
   different 4 096-token prefix. Use each row only against another engine reading the
   *same* GGUF.
2. **Spark-X2.5-1.7B is protocol-sensitive, so its 89.8 is not a quality verdict.** Its
   GGUF declares `spark2_5.attention.sliding_window = 512` with a 3-in-4 pattern over 28
   layers, so at `-c 512` it is attention-starved by construction. Measured series:
   c=512/4ch **64.6753**, c=512/8ch **89.8015**, c=1024/4ch **35.8962**,
   c=2048/4ch **37.3956** (242.6 s, 4 381 MB, 39.03 s per 2 048-token pass). Control on
   the same runs: Qwen3.5-2B c=512/4ch 11.0977, c=2048/4ch 10.6029. Two further controls:
   on a rotated corpus (same bytes, offset 400 000 chars, sha256 `9dd2cf50…`) Spark gives
   **205.1848** while Qwen3.5-2B gives 16.3317 — so Spark's score moves with both window
   and content far more than any other model here. Verdict: **loads and runs; its
   perplexity is not a usable quality proxy at c=512.**
3. MiniCPM4, TinyLLAMA, RWKV7, Qwen3.5-2B and Spark have one non-monotone chunk step
   (e.g. TinyLLAMA 18.4159 → 17.9163 at chunk 7). That is the cumulative estimator
   re-weighting as new text arrives, not an error; the headline is the last chunk's value.

---

## 4. What this does and does not establish

**Establishes.**
- `llama-perplexity` builds and runs on the RK3588 CPU cores from this tree (4m28s, `--parallel 4`).
- 13 of the 21 scoreboard GGUF files load **and run** in stock llama.cpp, including the
  unusual ones: `lfm2`, `rwkv7`, `spark2_5`, `qwen3vl`, `internlm2`, `minicpm`, `gemma2`.
- Each of those 13 has a reproducible FP32-CPU perplexity fingerprint on a named on-disk
  corpus with a recorded sha256. Determinism was verified on one model (Qwen3.5-0.8B): two
  independent runs agree to all four printed decimals and to every per-chunk digit.
- `telechat2` is unsupported by this build (168 arch names, not one of them), which is the
  single architecture blocker in the set and is a fact about the converter, not the model.
- Coherence at the token level: 12 of 13 emit "Paris" immediately after `The capital of
  France is` under greedy decoding (Spark emits "Paris." and then drifts to unrelated
  text); the 13th (Qwen2-0.5B) reformats the prompt as a fill-in-the-blank whose option A
  is Paris. So none is silently emitting garbage while scoring finite perplexity. This is
  a smoke test, not an evaluation.

**Does NOT establish.**
- **It says nothing about oNPU's output quality.** This is a reference for the *same file*
  read by a *different engine* on a *different datapath* (Q8_0 → int8 dots, FP32 CPU math).
  No oNPU number was produced here and none can be inferred from these values. A model
  scoring PPL 10.2 under llama.cpp is not thereby "verified" in oNPU; it only means a
  quality bar now exists to compare against.
- It is not a corpus-converged perplexity (8 chunks of 602) and not a leaderboard figure:
  llama.cpp's README states its numbers are not comparable to other projects.
- It does not cover the 8 largest-table files: 7 are arch-supported but unmeasured here,
  and 1 (`telechat2`) is not loadable by any stock llama.cpp build.
- It does not test chat quality, instruction following, or anything prompt-sensitive.
  The 16-token continuations are a smoke test, not an evaluation.

---

## 5. C1 logit-comparison harness — implemented, model comparison pending

`scripts/bench/compare_quality_logits.py` decodes the current llama.cpp `_logits_` format and
compares it with an oNPU dump. The earlier 128-token recipe was misaligned: `llama-perplexity`
serializes only `n_ctx - 1 - n_ctx/2` rows from the latter half of each context. Use one 256-token
context; the comparable rows are positions `[128, 255)` (127 rows), not all 128.

1. Run llama.cpp on text that tokenizes to at least 512 tokens, with `-c 256 --chunks 1 -t 4 --save-all-logits <out.kld>`. Its KLD header records the exact first 256 token IDs.
2. Export those IDs: `python scripts/bench/compare_quality_logits.py export-tokens <out.kld> <window.tokens>`.
3. Run `DEV=CPU python scripts/bench/onpu_logits_dump.py <tree> <same.gguf> <window.tokens> <out.npz>`; NPZ is the compact format, and the dump records `input_ids` plus the token-file SHA-256 (legacy JSON is also accepted).
4. Compare: `python scripts/bench/compare_quality_logits.py compare <out.kld> <out.npz> --output <report.json>`. It rejects token/vocabulary/context mismatches and reports top-1 agreement, centered-log-probability mean/max absolute error, and KL(oNPU‖llama.cpp) at T=1.
5. The llama probabilities are quantized and clipped by the saved format; these metrics are an approximate cross-engine comparison, not a quality verdict. The rival still emits no benchmark `generated_ids`, so “matches RKLLM” is not checkable.
6. **Status:** synthetic format/alignment tests pass (5/5). No same-window model capture or independent quality review has been run; C1 remains open.

---

## 6. Box state at the end

- Peak RSS of any single process in this task: **13 204 MB** (raw-continuation probe of
  Qwen3-VL-2B at its default 129 024-token context — the default-context *generation*
  probe, not perplexity, is the memory hog; the 13 perplexity runs peaked at
  **7 093 MB**). `MemAvailable` was ≥ 12 674 MB before every load probe (recorded per run in
  `arch_probe.json`); per-perplexity-run `avail_before` was not recorded, and no two model
  runs ever overlapped.
- Disk: `df -h /` → **233 G total, 228 G used, 2.5 G available (99 %)**;
  `df -k` → 2 532 528 kB free at completion. The build cost 59 MB; this directory holds
  2.3 MB of logs, JSON and scripts. No `.rkllm` was fetched, nothing was downloaded.
- Nothing outside `~/oNPU/analysis/quality-ref-20261113/` and the llama.cpp `build/`
  tree was written. `git status --porcelain` in `~/rkllama/ggml-org_llama.cpp` is empty.
- Machine-readable evidence: `ppl8.json`, `arch_probe.json`, `arch_meta.json`,
  `gguf_headers.json`, `gen_sweep.json`, `token_counts.json`, `ctx2048.json`,
  `followup.json`; per-run logs under `logs_ppl8/`, `logs/`, `logs_ppl/`, `logs_gen/`,
  `logs_tok/`, `logs_arch_meta/`. Provenance and the one discarded method: `README_NOTES.md`.
