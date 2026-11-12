# cache_k is IDENTICAL between builds — and that deepens the contradiction rather than resolving it

Round 20 (continued). Ran the single-target test from the previous analysis. It **refuted the last
remaining suspect**, which means my probes are still not measuring the arm's actual execution. Recording
that honestly instead of inventing a fifth hypothesis.

## The test

Hashed **all 62 `cache_k` tensors** after a real `_hidden_from_embeddings` prefill, exact vs fp16:

| build | hook install | cache_k result |
|---|---|---|
| `ONPU_ATTN_FP16_NPU=0` | 0 blocks | 62 hashes |
| `ONPU_ATTN_FP16_NPU=1` | **62 blocks** | 62 hashes |

**Identical: 62. Differing: 0. Errors: 0.**

## The five measured facts, which now cannot all be true of the same computation

1. **exact ARM** → `generated[0] = 59320`
2. **fp16 ARM** → `generated[0] = 1544`
3. **exact dump and fp16 dump, with and without pool** → last-position argmax **59320**
4. **`cache_k` after prefill** → **identical** (62/62 sha match)
5. **JIT=0 vs JIT=1** on the fp16 arm → **identical ids**

**If the prefill logits agree AND `cache_k` agrees, the decode start state is the same, so the first
token must be the same.** Facts 1 and 2 say it is not. **⇒ at least one probe is still not measuring what
the arm does.**

## What has been ruled out, with evidence

| hypothesis | verdict | how |
|---|---|---|
| lever silently inactive | **refuted** | 62 vs 124 hook fires; TTFT −406 ms |
| guard falls back under symbolic shapes | **refuted** | 0 FALLBACK lines either path |
| tracing causes it | **refuted** | JIT=0 ids byte-identical to JIT=1 |
| pool path differs | **refuted** | pooled dump bit-identical to unpooled (max│Δ│ 0.0000) |
| dump unfaithful for exact | **refuted** | exact arm 59320 = exact dump 59320 |
| **`cache_k` differs** | **refuted** | **62/62 identical** |

## The most likely resolution now

The probes exercise `_hidden_from_embeddings` **directly**, whereas the arm goes through
`generate()`. In `generate` the prefill is invoked as
`out = self(inp, sp, temp)` with **`sp = v_start_pos.bind(0)`** and **`nt = v_toks.bind(128)`** — a
**bound-PARAM** path, not a literal `int` start. My dump and cache probe pass **literal `0`**:

```python
hidden, _ = model._hidden_from_embeddings(x, 0)     # literal int 0
```

**If the hook behaves differently for a bound-UOp start than for a literal int**, the probes would see the
"exact-like" result while the arm sees the FP16 result — precisely the observed split. The hook's guard
explicitly special-cases this: `_static_start(start)` returns an int for `Ops.CONST` or a **PARAM with
`arg.val` set**, and returns `None` otherwise (→ `return None` → fall back to CPU).

**So the probes may be *falling back* while the arm *fires***, or vice versa — and the "identical
cache_k + identical logits" result is then the *CPU-fallback* result in the probes. That is a concrete,
falsifiable claim: run the probe with the **same bound-PARAM invocation as the arm** and see whether its
result changes.

## Honest status

| item | state |
|---|---|
| divergence location | **not localised** — cache_k refuted too |
| cause | **unidentified** |
| probes faithful to the arm | **not established** for the `start_pos` call convention |
| speed result | unaffected: fp16 arm is **−406 ms** vs exact (both arms measured identically) |

**I have now falsified five hypotheses in five rounds.** The pattern is consistent and points at my test
harness, not the lever: **every probe agrees with the exact build, and only the arm disagrees.** The next
test must reproduce the arm's *call convention* (bound PARAMs, `generate()`), not write a sixth theory.

## Process note

The check I keep failing to run first: **a probe must reproduce a KNOWN ARM RESULT before its other
outputs are trusted.** For the exact build it does (59320). For the fp16 build it does **not** (probe
59320 vs arm 1544) — that single fact should have stopped all fp16-probe interpretation at round 14.
