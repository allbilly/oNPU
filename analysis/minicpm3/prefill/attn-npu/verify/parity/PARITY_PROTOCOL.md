# Competitor-parity acceptance: oNPU-FP16 prefill attention vs local RKLLM W8A8 (pre-registered 2026-11-10 19:22)

Written **before** the calibration/envelope numbers and before any parity numbers exist, so the
band cannot be fitted. Context: bit-exact FP32 is off the table by construction (the NPU lever
uses FP16 CTA attention and the vendor RKLLM baseline itself uses fp16 prefill attention). The
acceptable question is therefore **"is the oNPU engine's output distribution as good as the
baseline engine's when both are scored under the exact FP32 reference model?"** - not "are the
ids/logits equal to FP32".

## 1. Prompt set (pre-registered; files+sha256 committed)
`parity_prompts.json` sha256 **`1983970fb2a5e80ddc82bc0f24cc737a96fff75e499aa39cf0e41e860c1c8ae4`**;
tokenizer = MiniCPM3 HF `tokenizer.json` (sha recorded in the manifest); realistic text =
`/home/orangepi/vlm-bench/fix-context-wikitext2-test.txt` (sha in manifest).

| name | tokens | source |
|---|---:|---|
| `p0_reference` | 128 | recorded MiniCPM3 benchmark prompt (sha 045dee77...) |
| `h1_rotate64`, `h2_reverse`, `h3_shuffle_20261110` | 128 | pre-registered held-out prompts (sha in heldout manifest) |
| `r1_wikitext`, `r2_wikitext` | 128 | realistic natural text: first 128 tokens of two disjoint wikitext spans |
| `r1_wikitext_384`, `r2_wikitext_384` | 384 | **informational only** (long-context; NOT acceptance, see §7) |

All primary prompts are exactly **128 tokens = the FP16 NPU prefill lever's qualified single-chunk
geometry**; generation length is **128 tokens** (2x the benchmark's 64) so both engines are judged
on a long continuation. Longer prompt contexts are deliberately not in the acceptance set because
only the first 128-token chunk runs the FP16 lever (later chunks fall back to the exact CPU path,
a different basis) and would need the chunk-aware scorer in §7.

## 2. Engines and exact extraction
**oNPU (fixed FP16 tree):** normal non-capture benchmark run (replay path, no JIT=0) with the
hardware WIN_ENV + `ONPU_ATTN_FP16_NPU=1`, `--input <prompt.tokens> --tokens 128 --context 512
--warmups 1 --runs 1 --report <out.json>`; ids = `report["trials"][-1]["generated_ids"]` (the
measured trial); text = `decode_ids.py` on those ids. (No capture overhead; this is the shipped
path.)

**RKLLM W8A8 (local baseline):** the stock runner prints timing only - **no ids/text** - so a
parity generator is delivered: `parity/rkllm_generate.cpp` (sha256 `954548995c24...`) collects
`RKLLMResult.token_id` per `RKLLM_RUN_NORMAL` callback and `RKLLMResult.text`, with the **same
greedy recipe recorded for the benchmark** (`top_k=1, temperature=0, ignore_eos=true,
repeat_penalty=1.0, max_context_len=512, 4 CPUs mask 0xf0, embed_flash=1, n_batch=1`). Build once
(CPU-only):
```
parity/build_rkllm_generate.sh     # g++ -O2 -std=c++17 -I qwen3-bench/runtime-1.3.1 ... -lrkllmrt
parity/rkllm_generate /home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/artifacts/MiniCPM3-4B_RK3588_w8a8.rkllm \
  <prompt.tokens> 128 <out.json>    # writes ids JSON + <out.json>.txt decoded text
```

## 3. Scoring under the FP32 reference model (teacher-forced NLL; pre-registered scoring window = 32 tokens)
Both engines still **generate 128-token continuations** (long generation + degeneracy diagnostics).
The NLL comparison uses the **first 32 continuation tokens** (pre-registered before any numbers):
JIT=0 teacher-forced decode is the expensive path (~5.9 s/token observed), so scoring 6 prompts x
2 engines x 128 tokens would need ~2.5 h of hardware; 32 tokens keeps it ~<1 h while still giving
192 paired token positions for the bootstrap. (If a cheap direct logits scorer lands later, a
128-token window can be added as a strictly stronger confirmation - without changing the band.)
Let G128 be the engine's 128-token continuation and G32 = G128[:32]. For every prompt x engine:
```
JIT=0 taskset -c 4-7 $PY verify/capture_logits.py --tree /home/orangepi/tg-exp-stream \
  --checkpoint <MiniCPM3 ckpt> --input <prompt.tokens> --tokens 128 \
  --teacher-force <G32.json> --tokens 32 --out score_<engine>_<prompt>.npz --report ... <WIN_ENV>
$PY verify/parity/parity_eval.py score --ids <G.json> --capture score_<engine>_<prompt>.npz \
  --prompt <prompt.tokens> --engine <onpu_fp16|rkllm_w8a8> --out score_<engine>_<prompt>.json
```
Teacher forcing feeds G32 after each captured row (prompt = single 128-token chunk; `--tokens 32`),
so row k = FP32 logits on the identical prefix `prompt+G32[:k]`; the score is the per-token NLL of
`G32[k]` under that row. (Capture ids must equal G32; `parity_eval` warns otherwise.) The hook's
per-trial restart makes both the warmup and measured rows valid and the measured rows are used.
Write the ids files with e.g. `python3 -c "import json;d=json.load(open('ids128.json'));json.dump(d['ids'][:32],open('ids32.json','w'))"`.

## 4. Pre-registered acceptance band (no fitting to results)
For each primary prompt, compare the two engines' paired per-token NLLs
(`Δ = NLL_onpu - NLL_rkllm`):
- **PASS** iff `|mean(Δ)| <= 0.05 nats` **and** the paired-bootstrap 95% CI of `mean(Δ)`
  (B=10000, seed=20261110, resampling token positions) lies inside `[-0.05, +0.05]`, and both
  per-token NLL arrays are finite.
- **Overall PASS** iff **all 6 primary prompts PASS** and the aggregate over all 192 paired tokens
  (6 x 32) PASSes the same rule.
Rationale (stated before measurement): 0.05 nats ≈ 5% perplexity difference; it is a fair
"same-quality-class" band for a W8A8 baseline comparison, not a claim of equality. The comparison
is engine-vs-engine, so any calibration/model noise common to both engines cancels in Δ.
`parity_eval.py compare` implements this (single pair or `--pairs` aggregate mode).

## 5. Long-generation degeneracy check (diagnostics only, NOT pass/fail)
Each engine's 128-token continuation per prompt: distinct-token count, max token frequency, max
same-token run, and smallest period p<=8 with mismatches over the last 64 tokens
(`parity_eval` records these). A found period p<=4 with <=2 mismatches is **flagged for Lead
review**; per the Lead's instruction repeat/attractor metrics are reported as diagnostics only,
not automatic failure.

### Hardware budget (pre-registered)
- Engine continuations: 6 prompts x (oNPU normal run + RKLLM run) ≈ 15-20 min (one 128-token
  prefill + 128-token decode each; prepare/load dominates).
- FP32 scoring captures: 6 prompts x 2 engines x (`--tokens 32`, JIT=0) ≈ 12 x 3-4 min ≈ 40-50 min.
- Optional FP32 teacher-forced control on one prompt (~2 min) to validate plumbing (A2/A3 gate
  already established it; recommended once).

## 6. Text samples / artifacts for benchmark.md
RKLLM text from `<out.json>.txt`; oNPU text from `decode_ids.py` (system python + MiniCPM3
tokenizer). Save per prompt/engine: ids JSON, captured npz, score JSON, text sample. The parity
report must record: prompt manifest sha, engine ids sha, capture sha256, score JSON sha, the
per-prompt ΔNLL table + bootstrap CI + verdict, ppl per engine, structure metrics, and the
checkpoint/tree/tokenizer hashes. Ids equality between engines is **not** required.

## 7. Deferred: long-context (informational prompts l1/l2, 384 tokens)
Not part of acceptance. Only the first 128-token prefill chunk uses the FP16 NPU lever; scoring a
>128-token prompt requires a chunk-aware teacher-forced scorer: the hook must know the prompt
length (first `ceil(P/128)` greedy calls are prefill chunks, force nothing there), force `G[0]`
after the last prefill call, force `G[k]` on subsequent calls, and select the rows from the last
prefill call onward. This is specified here so it can be added without changing the acceptance
rules; until then l1/l2 are pre-registered only.

## 8. Why this is the right gate now
Bit-exact FP32 equality is superseded by construction for this lever. The quality question is
answered by: (a) the same-prefix teacher-forced logit-motion gate A2/A3 (envelope-normalized:
"same-size perturbation => same-size logit motion", not equal logits), (b) per-stage attention
error on real operands (A1 dump), and (c) this competitor-parity band showing the oNPU engine's
own continuations are as well-modeled by the exact FP32 reference as the vendor baseline's.
