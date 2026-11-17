# cache_k is IDENTICAL between builds — and that deepens the contradiction rather than resolving it

Round 20 (continued). This test **refuted a cache-difference hypothesis**, but did not resolve the
contradiction between the FP16 arm's generated token and the standalone dump. Later evidence places
the divergence after prefill; its cause remains unidentified.

## The test

Hashed **all 62 `cache_k` tensors** after a real `_hidden_from_embeddings` prefill, exact vs fp16:

| build | hook install | cache_k result |
|---|---|---|
| `ONPU_ATTN_FP16_NPU=0` | 0 blocks | 62 hashes |
| `ONPU_ATTN_FP16_NPU=1` | **62 blocks** | 62 hashes |

**Identical: 62. Differing: 0. Errors: 0.**

## Observations from different paths that remain unreconciled

1. **exact generated arm** → `generated[0] = 59320`
2. **fp16 generated arm** → `generated[0] = 1544`
3. **direct exact/fp16 dumps, with and without pool** → last-position argmax **59320**
4. **direct-probe `cache_k` after prefill** → **identical** (62/62 sha match)
5. **JIT=0 vs JIT=1** on the fp16 generated arm → **identical ids**

These observations come from different execution paths, so they are not five facts about one
computation. Matching prefill logits and direct-probe `cache_k` do not establish that `generate()`
uses the same hook path or decode-consumed state as the standalone probe. The arm and probe still
disagree; the actual generated-arm path must be observed rather than inferred from these tensors.

## What the probes rule out (not necessarily generated-arm behavior)

| hypothesis | verdict | how |
|---|---|---|
| hook inactive in the direct probe | **refuted in that probe only** | 62 vs 124 hook fires; the historical −406 ms A/B does not establish the generated arm's hook path |
| guard falls back under symbolic shapes in the direct probe | **not observed in that probe** | 0 FALLBACK lines in the captured probe paths |
| tracing causes it | **refuted** | JIT=0 ids byte-identical to JIT=1 |
| pooled vs unpooled direct-probe result differs | **refuted in that probe** | pooled dump bit-identical to unpooled (max│Δ│ 0.0000) |
| exact direct probe is unfaithful | **refuted for this probe** | exact arm 59320 = exact dump 59320 |
| **`cache_k` differs in this probe** | **refuted for this probe** | **62/62 identical** |

The probe results do not establish whether the divergent `generate()` arm selects the same hook,
falls back, or consumes the same state. Those generated-arm decisions remain unobserved until the
instrumented hardware trace is captured.

## Bound-PARAM guard check

The probes exercise `_hidden_from_embeddings` **directly**, whereas the arm goes through
`generate()`. In `generate` the prefill is invoked as
`out = self(inp, sp, temp)` with **`sp = v_start_pos.bind(0)`** and **`nt = v_toks.bind(128)`** — a
**bound-PARAM** path, not a literal `int` start. My dump and cache probe pass **literal `0`**:

```python
hidden, _ = model._hidden_from_embeddings(x, 0)     # literal int 0
```

The `_static_start` helper explicitly accepts a **PARAM with `arg.val` set**, in addition to a literal
integer or `Ops.CONST`. Its CPU-only unit test passes for both `v.bind(0)` and `v.bind(128)`:
`test/runtime/test_rockchip_mla_npu_attn.py::test_static_start_resolution` (**1 passed**). This rules
out the simple explanation that the guard rejects every bound-PARAM start.

This helper test does **not** prove that the full `generate()` capture takes the same hook path as the
arm, or that its captured start argument has the expected `arg.val`. A default-off trace now records
the actual start UOp, hook selection, and return/fallback during generation on isolated branch
`codex/minicpm3-fp16-trace-20261114` (`~/tg-minicpm3-fp16-trace`). It must still be captured on
hardware and compared with the exact build; do not infer hook activation from CPU tests alone.

## Honest status

| item | state |
|---|---|
| divergence location | **post-prefill**; the equal `cache_k` result rules out a cache-content difference in this probe |
| cause | **unidentified** |
| bound-PARAM start resolver | **unit-tested** for bound values 0 and 128 |
| full generated arm takes the same hook path | **not established**; trace implementation exists, hardware capture pending |
| speed result | the **−406 ms** value is a historical controlled A/B, not the current qualifying timing cohort |

The cause remains unknown. The bound-PARAM resolver unit test accepts values 0 and 128, but does not
establish that the full generated arm takes the same hook path. Run the instrumented divergent
`generate()` call with `ONPU_ATTN_FP16_TRACE=1`, retain stderr, and inspect the start argument, hook
selection, and fallback result.

## Process note

The check I keep failing to run first: **a probe must reproduce a KNOWN ARM RESULT before its other
outputs are trusted.** For the exact build it does (59320). For the fp16 build it does **not** (probe
59320 vs arm 1544) — that single fact should have stopped all fp16-probe interpretation at round 14.
