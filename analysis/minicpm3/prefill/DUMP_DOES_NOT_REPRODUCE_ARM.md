# The logits dump does NOT reproduce the arm — so the "identical logits" result was measuring the exact path

Round 19. Ruling out tracing (the round-18 test) and then checking the dump against the arm's actual
inputs exposes the real problem, and it is in **my instrument**, not in the lever.

## Round 18 result: tracing is NOT the cause

`JIT=1` vs `JIT=0` on the FP16 arm, same tree, same flags:

```
JIT=1 measured : 1544, 59324, 73440, 73440, 1217, 73440, ...
JIT=0 trial 0   : 1544, 59324, 73440, 73440, 1217, 73440, ...   ← identical
JIT=0 trial 1   : 1544, 59324, 73440, 73440, 1217, 73440, ...   ← identical
```

**Byte-identical ids with and without tracing.** The "trace-time side effect" hypothesis is **refuted**.
Two rounds of instrumentation chased a cause that does not exist.

## The real finding: the dump and the arm disagree about the answer

Checked the arm's actual inputs and outputs against all three dumps:

| | first generated token |
|---|---|
| **exact ARM** | **59320** |
| **fp16 ARM** | **1544** |
| oNPU exact dump (last-pos argmax) | 59320 |
| oNPU **fp16** dump (last-pos argmax) | **59320** |
| RKLLM dump (last-pos argmax) | 59320 |

**Also verified the inputs match:** both arms used `input_ids[:5] = [1358, 2017, 59320, 0, 1345]`, exactly
the tokens file. So the two arms differ in **nothing but the flag** — confirmed again.

## What this proves

1. **The exact arm agrees with the dumps** (59320 = 59320). The dump path is therefore faithful **when the
   lever is off**.
2. **The fp16 dump also predicts 59320**, i.e. it disagrees with the fp16 **arm** (1544).
3. **⇒ the dump path is computing effectively-exact attention in *both* configurations**, so the
   "fp16 logits ≈ exact (0.0064)" measurement was **not evidence about the arm** — it was measuring the
   exact computation twice, with the hook's 62 fires producing numerically negligible change.

**This retracts round 14's interpretation, not its numbers.** The numbers (max│Δ│ 0.0064, 128/128 top-1)
are real; the *inference* "therefore the FP16 lever does not explain the degenerate output" was wrong, because
the dump does not reproduce the arm's behaviour.

## Why the dump can fire the hook yet reproduce the exact result

The dump calls `_hidden_from_embeddings` **once**, eagerly, with the full 128 tokens and `start=0`.
The arm calls `generate()`, which:
- runs a **chunked** prefill loop (`n_toks = min(chunk_size, len(tokens)-start_pos)`),
- manages **`self._cached_tokens` / `get_start_pos`** across trials,
- and installs the hook through `rockchip_mla_attention.configure(...)`, whose **pool** argument differs
  (`configure_prefill(model, pool=pool)` in the arm vs `configure_prefill(model)` with no pool in the dump).

**The `pool` argument is the concrete difference I have not yet tested.** `MLANPUAttention._pool_address()` returns
`int(pool.prefill_address)` only when a pool is supplied, and the dump passes none — so the dump may be taking a
**serial** softmax-pack path while the arm takes the **parked pool** path. Those are documented as byte-identical
in output, but if that claim is wrong for this geometry, it would explain exactly this: same maths, different
execution, one degenerate.

## Honest status

| claim | state |
|---|---|
| tracing causes the divergence | **refuted** (JIT=1 == JIT=0) |
| fp16 prefill logits ≈ exact | **numbers valid, inference retracted** — the dump reproduces the exact path |
| dump faithfully represents the arm | **refuted** |
| lever active in both | **verified** (62 vs 124 fires) |
| cause of degenerate text | **still unidentified**, but now localised to a difference between `generate()`+pool and a single eager call |

**Next concrete test:** run the dump **with** the attention pool (`configure_prefill(model, pool=...)`,
matching how `benchmark_inference.py` installs it) and see whether its last-position argmax becomes 1544.
If it does, the discrepancy is the pool path, and the "fp16 is numerically fine" claim dies properly.

## Process note

I have now spent three rounds on instrument-level contradictions (probe, fingerprint, JIT A/B) and the root
cause each time was **my harness, not the lever**. The lesson worth recording: **before comparing two
measurements, verify they agree on a case where the answer is known.** The exact arm and the exact-equivalent
dump agreed — that check was available in round 14 and would have shown the fp16 dump was suspect immediately.
