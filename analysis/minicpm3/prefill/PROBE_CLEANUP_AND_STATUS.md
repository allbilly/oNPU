# Probe cleanup done, and the honest bound on what it proved

Round 17. Removed the debug instrumentation and re-verified the lever tree. Recorded here because the
probe could **not** answer its final question, and that limit should be written down rather than
papered over.

## Cleanup performed

- `tinygrad/llm/kernels/rockchip_mla_npu_attn.py` restored from
  `~/oNPU/scripts/bench/rockchip_mla_npu_attn.verified.py`.
- **sha256 `dce81c87e9b7188cc430b7dab0009b850bbc3df8ec8528b25973752f61c049fb`** — **matches
  `wiring/merged/MANIFEST.md` exactly**.
- `grep -c ONPU_ATTN_FP16_NPU_PROBE` = **0**. No debug code remains.

## What the probe established (rounds 16–17)

| finding | evidence |
|---|---|
| both instruments **do** fire the hook | 62 FIRE (dump) vs **124 FIRE** (arm), **0 fallbacks** either path |
| the guard does **not** fall back under symbolic shapes | the `rows symbolic` ENTER is followed by a successful FIRE, because the guard rewrites `rows = self.capacity` when it is not an int |
| **the arm evaluates attention twice per layer** | 124 fires / 62 blocks = 2, with paired `hook_calls=0 / hook_calls=1` ENTERs |

## What the probe could NOT establish, and why

I intended to fingerprint the hook's inputs across the trace and replay calls to prove whether the
**trace invocation mutates state**. That failed for a concrete reason:

- `q_nope` / `q_rope` / `c_kv` / `k_rope` are **symbolic tensors** during the traced pass:
  `q=<sym>|(1, 40, UOp(Ops.PARAM, arg=ParamArg(-1, dtypes.weakint, vmin_vmax=(1,128) ... name='toks')))`.
- Calling `.numpy()` on a symbolic tensor cannot yield a fingerprint, so the value comparison is
  impossible **at that point in the graph**.
- Fingerprinting `cache_k` was also not reachable from the hook, because the cache lives on the **block**
  (`block.cache_k`), not on the hook object, and the hook has no handle to its owning block.

**⇒ The "trace-time side effect" hypothesis is still unproven.** It remains the leading explanation for
round 15's contradiction (identical logits in one instrument, divergent ids in the other) together with
the double-evaluation finding, but I am not calling it proven.

## What would actually prove it

A fingerprint must be taken at a point where the tensors are **realised**, not symbolic:

1. **realise `cache_k` between layers** and hash it, comparing the trace pass against the replay pass;
2. or run the arm with `JIT=0` (no tracing) and see whether the ids become deterministic and match the
   eager logits — **this is the cheap decisive test**: if `JIT=0` removes the divergence, tracing is
   definitively implicated.

**`JIT=0` is the test I should have run first.** It costs one arm and settles cause-vs-coincidence.

## Honest status of the objective

| requirement | state |
|---|---|
| prefill speed with FP16 lever | **ahead by 406 ms in the controlled A/B** (1702.7 → 1296.5) |
| prefill speed with shipped build | **behind by 64.7–98.5 ms** across 5 cohorts |
| decode speed | **ahead** (6.111 vs 5.893 tok/s) |
| numeric agreement with RKLLM | **92.2 % top-1, mean │Δ│ 0.2984** |
| identical tokens | **no** — differing at position 0 |
| root cause of the divergent tokens | **narrowed to "tracing evaluates attention twice per layer"**, cause not yet proven |
| tree integrity | **clean**, sha matches MANIFEST |

**The gap between "we have a fast build" and "we have a fast build we can ship" is now a single
unproven hypothesis with a one-arm test available.**
