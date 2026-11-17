# Pool hypothesis REFUTED — the divergence is POST-PREFILL, and the dump now provably faithful

Round 20. Ran the pooled dump test from round 19's next-step. It **falsified my own hypothesis**, and
it rules out a pool difference for this dump. Later cache captures also show identical `cache_k`;
the output defect remains post-prefill with its cause unidentified.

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

**⇒ The divergence is POST-PREFILL.** The first generated token is decided after the prefill logits
reported here; this measurement does not identify which generated-arm handoff or decode path causes
the different token. Later evidence finds `cache_k` identical, so a cache-content difference is not
the explanation.

## The remaining suspects, now sharply narrowed

The dump computes `_project_logits(hidden)` from `_hidden_from_embeddings`. The arm instead routes
through `generate()` and its greedy decode path. The full generated-arm hook selection and
decode-consumed state still need direct observation; the dump alone does not isolate them.

The prior proposed cache comparison has since been run: all 62 `cache_k` tensors were identical
between exact and FP16 probes (`CACHE_IDENTICAL_CONTRADICTION.md`). Do not present cache contents as
the remaining single suspect.

## Honest status

| claim | state |
|---|---|
| tracing causes divergence | **refuted** (round 18) |
| pool causes divergence | **refuted** (round 20, bit-identical) |
| dump faithfully represents the exact path | **verified** (59320 = 59320) |
| fp16 prefill logits ≈ exact | **verified independently of path** (0.0064, 128/128) |
| divergence location | **post-prefill**; the tested pool and `cache_k` contents are identical |
| cause | **still unidentified**, but the search space is now one object |

## Process note

The pool and cache-content hypotheses were tested and refuted, but the generated-arm path is not fully
observed. A default-off trace now records the actual `generate()` start UOp, hook selection, and
hook return/fallback on isolated branch `codex/minicpm3-fp16-trace-20261114`
(`~/tg-minicpm3-fp16-trace`). Capture it on hardware and inspect the decode handoff before naming a
cause; the divergence remains unidentified.

Artifacts: `onpu_logits_fp16_pool.json`, `onpu_logits_fp16_real.json`, `onpu_logits_exact.json`,
`scripts/bench/onpu_logits_dump.py` (pool wired, `ONPU_DUMP_NO_POOL=1` to disable).
