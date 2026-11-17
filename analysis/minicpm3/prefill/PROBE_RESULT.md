# PROBE RESULT: both paths fire the hook, but with different call counts — the paradox is explained

**Status (2026-11-14): the Round-16 “paradox is explained” attribution is superseded.** Later
evidence places the output divergence after prefill, refutes a cache difference, and leaves the cause
unidentified. The call-count observations remain specific to this probe.

Round 16. Instrumented the FP16 hook to log `ENTER` / `FIRE` / `FALLBACK` per call, then ran **both
instruments** with the probe on. This settles round 15's contradiction.

## Path A — the eager logits dump (`_hidden_from_embeddings` direct)

```
62 ENTER rows=128 start=0 hook_calls=0
62 FIRE  rows=128 start=0
```

**62 calls, 1 per layer, all fire. No fallbacks.** The dump measures a graph in which **every** MLA
block uses the FP16 NPU attention.

## Path B — the benchmark arm (`generate()` → TinyJit)

```
62 ENTER rows symbolic start=0 hook_calls=0
62 ENTER rows symbolic start=0 hook_calls=1
124 FIRE  rows=128 start=0
```

**124 calls, 2 per layer, all fire.** The arm calls the hook **twice per layer** where the dump calls it
once.

## Why that explains "identical logits but different ids"

- Both paths compute the FP16 attention — so both are "using the lever", which is why the arm's TTFT
  dropped 406 ms and the logits dump showed fp16≠exact at all (0.0064 max).
- **But the arm invokes it 124 times vs the dump's 62.** The only way that happens is the arm's graph is
  evaluated **twice** per layer — consistent with `generate()` doing a **chunked prefill** plus a
  **traced/verify call**, or the JIT tracing pass executing the hook alongside the real pass.
- The first `ENTER` in each pair has **`rows symbolic`** (the tracing call); the second pair member
  follows. So `hook_calls=0` and `hook_calls=1` are the **trace** and the **replay** of the same layer.

**⇒ The two instruments are not measuring the same execution.** A graph that runs the attention twice
per layer (trace + replay over the same state, with `cache_k` mutated between them) can very plausibly
produce different logits than a single eager pass — which is exactly the symptom.

## What this rules OUT and what it points AT

**Ruled out:**
- "the lever is silently inactive in the arm" — it fires 124 times.
- "the dump forgot to install the hook" — it fires 62 times.
- "the guard falls back under symbolic shapes" — **zero FALLBACK lines in either path**; the
  `rows symbolic` ENTER is followed by a successful FIRE because the guard rewrites `rows` to
  `self.capacity` when it is not an int (`rockchip_mla_npu_attn.py:88`).

**Points at:** the arm's **double evaluation per layer**. If the trace pass writes to `cache_k` or the
packed scratch and the replay pass then reads it, the arm's numerics differ from a single clean pass —
and the *ids* would differ while a separately-computed *logit dump* agrees.

## Honest status after the probe

| claim | state |
|---|---|
| lever active in both paths | **verified** (62 and 124 fires) |
| guard falls back under tracing | **refuted** (0 fallbacks) |
| the arm evaluates attention **twice per layer** | **measured** — this is the new finding |
| final explanation of the id divergence | **strongly implicated but not proven**: needs the trace-pass side effects checked |

**Next step is precise:** verify whether the **trace** invocation mutates `cache_k` (or the lever's
scratch) and therefore perturbs the replay. A one-line check: log `cache_k`'s content hash before and
after the first ENTER of each pair. If it changes on the trace call, that is the bug — and it would mean
the FP16 lever's *speed* win is real but its *output* is corrupted by a trace-time side effect, which is
fixable rather than a precision trade.

## Cleanup owed

The probe instrumentation is **debug code** in `rockchip_mla_npu_attn.py`. It must be removed (or kept
strictly behind `ONPU_ATTN_FP16_NPU_PROBE`, which it is) and the tree re-verified against
`MANIFEST.md` before any measurement is quoted. `scripts/bench/rockchip_mla_npu_attn.verified.py` holds
the pristine copy.
