# Pool hypothesis REFUTED — the divergence is POST-PREFILL, and the dump now provably faithful

Round 20. Ran the pooled dump test from round 19's next-step. It **falsified my own hypothesis**, and
that closes the instrument question. The remaining explanation is narrow.

## The test and its result

Dump built with a **real attention pool**, installed exactly as the arm does
(`configure_prefill(model, pool=attention_pool())`, `prefill_address=547630158512`):

| configuration | last-position argmax |
|---|---|
| exact dump | 59320 |
| fp16 dump, **no pool** | 59320 |
| fp16 dump, **WITH pool** | **59320** ← the arm produces **1544** |

| comparison | max │Δ│ | mean │Δ│ | top-1 |
|---|---:|---:|---:|
| pooled vs exact | 0.0064 | 0.0005 | **128/128** |
| pooled vs no-pool | **0.0000** | 0.0000 | 128/128 |

**⇒ The pool makes no difference at all (bit-identical), and the arm's `1544` is reproduced by *no*
dump configuration.**

## What this settles

1. **The pool hypothesis is dead.** `_pool_address()` was a plausible suspect because the dump previously
   passed no pool; with a real pool the output is **byte-identical**.
2. **The dump is now demonstrably faithful to the exact path**: exact arm → `59320`, exact dump → `59320`.
3. **The FP16 lever's prefill really is numerically near-exact** (max 0.0064, top-1 128/128) — and this is
   no longer an inference from an unfaithful instrument, because the same instrument reproduces the exact
   arm's answer exactly.
4. **Yet the FP16 arm emits `1544`.** Since the prefill logits at position 127 are `59320`-argmax in every
   dump configuration, the arm must be **not starting its decode from that prefill result**.

**⇒ The divergence is POST-PREFILL.** The first generated token is decided by the decode step that consumes
the prefill's last hidden state; if the lever leaves that state (or `cache_k`) different, the argmax changes
even though the *logits computed inside the prefill* are fine.

## The remaining suspects, now sharply narrowed

The dump computes `_project_logits(hidden)` from `_hidden_from_embeddings`. The arm instead takes
`hidden[:,-1:]` through `_project_logits` inside `greedy_forward`/`logits_from_embeddings`, after
`generate()` has:

- written `k_store` into **`self.cache_k`** (`model.py:481-482`),
- and possibly run the **decode step's own attention** over that cache.

**The single untested difference is `cache_k`.** In the dump I never write to `cache_k` through
`generate()`; I bypass it. So a difference in what the lever leaves in `cache_k` (or in the hook's
`mark_zero_tail`/packed scratch reused by decode) would be invisible to my dump and fatal to the arm.

That is a **reproducible, checkable claim**: compare `cache_k` after prefill, exact vs fp16.

## Honest status

| claim | state |
|---|---|
| tracing causes divergence | **refuted** (round 18) |
| pool causes divergence | **refuted** (round 20, bit-identical) |
| dump faithfully represents the exact path | **verified** (59320 = 59320) |
| fp16 prefill logits ≈ exact | **verified independently of path** (0.0064, 128/128) |
| divergence location | **post-prefill** — narrowed to `cache_k` / decode-consumed state |
| cause | **still unidentified**, but the search space is now one object |

## Process note

Three hypotheses tested and falsified in order (trace side-effects → pool path → dump infidelity), each
settled by a **one-arm experiment** rather than more reasoning. The instrument is now trustworthy in the
direction that matters: it reproduces the exact arm's answer. The next test has a single target.

Artifacts: `onpu_logits_fp16_pool.json`, `onpu_logits_fp16_real.json`, `onpu_logits_exact.json`,
`scripts/bench/onpu_logits_dump.py` (pool wired, `ONPU_DUMP_NO_POOL=1` to disable).
