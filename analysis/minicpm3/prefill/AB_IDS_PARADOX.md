# Controlled A/B: the ids differ 64/64 with ONE flag changed — and that contradicts the logit dump

**Status (2026-11-14): historical Round-15 instrument contradiction.** Later evidence finds matching
prefill top-1 logits and bit-identical `cache_k`; divergence is post-prefill and its cause remains
unidentified. Do not cite this round as a current causal result.

Round 15. Ran the decisive controlled experiment. It cleanly reproduces the divergence, and it
**contradicts the round-14 logit measurement**. One of my two instruments is measuring the wrong thing.

## The A/B, stated precisely

**Same tree (`tg-exp-attnnpu`), same 40-flag WIN env, back-to-back, only `ONPU_ATTN_FP16_NPU` changed:**

| arm | TTFT | generated ids |
|---|---:|---|
| `ONPU_ATTN_FP16_NPU=0` | **1702.7 ms** | `59320, 0, 1345, 28191, 1377, 1358, 2017, ...` (22 distinct) |
| `ONPU_ATTN_FP16_NPU=1` | **1296.5 ms** | `1544, 59324, 73440, 73440, 1217, 73440, ...` (4 distinct) |

**ids identical: False. Divergence at index 0. 64/64 positions differ. TTFT −406.2 ms (−23.9 %).**

So the cross-cohort confound is **eliminated**: the lever alone changes both the speed and the output.
That confirms the earlier observations were not contamination.

## The contradiction

| instrument | result |
|---|---|
| **logits dump** (round 14, hook on 62 blocks) | fp16 vs exact: max │Δ│ **0.0064**, top-1 agreement **128/128 (100 %)** |
| **A/B arms** (round 15) | generated ids **differ at position 0** |

**These cannot both be `correct measurements of the same computation`:**
the first generated token is the argmax of the last prefill position. If the prefill logits agree at
128/128, the first token **must** be `59320` in both arms. The fp16 arm produced `1544`.

## What I verified and ruled out

- **`npu_mla_prefill: False` in both arms is NOT evidence of an inactive lever.** That report field
  mirrors the `--npu-mla-prefill` *argument*, which I never passed; the lever is selected by the
  `ONPU_ATTN_FP16_NPU` env var. The behaviour changed (TTFT −406 ms, ids changed), so the lever **was
  active**.
- `configure_prefill` **is** reached on the arm path: `rockchip_mla_attention.py:317-320` calls it whenever
  `ONPU_ATTN_FP16_NPU` is truthy, and both arms ran with `--cpu-mla-attention` (so `hooks` is non-empty
  and the `RuntimeError` guard did not trigger).
- The dump script **does** install the hook (verified: `configure_prefill installed hook on 62 MLA
  block(s)`).

## The remaining difference between the two instruments

| | logits dump | benchmark arm |
|---|---|---|
| entry point | `_hidden_from_embeddings(x, 0)` called directly | `generate()` → `greedy_prefill_jit` / `greedy_uncached_jit` |
| token input | all 128 tokens, **`start_pos=0`, one call** | chunked: `n_toks = min(chunk_size, len(tokens)-start_pos)` = **128**, one chunk |
| `ONPU_STATIC_PREFILL` | not set | not set |
| JIT capture | plain call, `JIT=1` | TinyJit, and the first call **traces** before it runs |

**Most likely culprit: the arm's first measured trial runs through a freshly traced JIT.** The hook's
guard reads `int(q_nope.max_shape[2])` and `_static_start(start)`; under tracing those are symbolic and
the hook **falls back** (`return None`) or sees a different shape than a direct eager call. If the hook
fires under one path and falls back under the other, the two instruments compute *different* graphs —
which is exactly what the contradiction looks like.

**This remains an unverified hypothesis, not a conclusion.** A default-off trace has since been added
on isolated branch `codex/minicpm3-fp16-trace-20261114` (`~/tg-minicpm3-fp16-trace`). With
`ONPU_ATTN_FP16_TRACE=1` it records the actual generated-arm start UOp, hook selection, and whether
the hook returns a context or falls back. It has CPU-only test coverage, but no hardware trace has
been captured yet.

## Honest status

| claim | status |
|---|---|
| lever alone changes TTFT (−406 ms) and ids (64/64) | **measured, controlled, same window** |
| fp16 prefill logits ≈ exact (max 0.0064) | **measured at prefill; does not explain post-prefill token divergence** |
| which instrument is wrong | **unknown** |
| cause of the degenerate text | **still unidentified** |

**Do not pick whichever result is convenient.** The next step is to run the instrumented FP16 arm and
retain its trace, then compare with the exact build. No causal result is established until that trace
is captured and reviewed.
