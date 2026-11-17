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

**⇒ The trace-time side-effect hypothesis was not established and is no longer the leading explanation.**
Later JIT=0/JIT=1 output comparison is identical, and newer evidence places the divergence after prefill;
the cause remains unidentified.

## What would actually prove it

A fingerprint must be taken at a point where the tensors are **realised**, not symbolic:

1. **realise `cache_k` between layers** and hash it, comparing the trace pass against the replay pass;
2. or run the arm with `JIT=0` (no tracing) and see whether the ids become deterministic and match the
   eager logits — **this is the cheap decisive test**: if `JIT=0` removes the divergence, tracing is
   definitively implicated.

The JIT=0 comparison has since been run: its generated IDs match JIT=1. This does not identify the
remaining cause. A default-off trace now records the generated-arm start UOp, hook selection, and
hook return/fallback in isolated worktree `~/tg-minicpm3-fp16-trace` (branch
`codex/minicpm3-fp16-trace-20261114`). No hardware trace has been captured yet.

## Honest status of the objective

| requirement | state |
|---|---|
| prefill speed with FP16 lever | historical controlled A/B measured **−406 ms**; not the current qualifying cohort |
| prefill speed with shipped build | **behind by +64.7…+183.7 ms** across 5 strict-bucket cohorts |
| decode speed with FP16 lever | **1.0400×** in `cohort-224828` (6.160 vs 5.923 tok/s); experimental |
| prefill attention logits, FP16 vs exact | **128/128 top-1; max │Δ│ 0.0064** |
| generated IDs | **4 distinct/64**, period-2; compared with our recorded reference, not RKLLM IDs |
| root cause of the divergent tokens | **UNIDENTIFIED**; evidence places the divergence after prefill |
| tree integrity | **clean**, sha matches MANIFEST |

The FP16 timing is measured, but the output divergence is still unexplained. Do not treat this
probe's older root-cause hypothesis as current.
