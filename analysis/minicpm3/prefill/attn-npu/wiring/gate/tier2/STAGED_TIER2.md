# Tier-2 diagnostics — PRE-STAGED ONLY (not applied; tree frozen)

Requested by the verifier for a GREY classification (QUALIFICATION v2 §3.3, tier 2). Both edits are
env-gated diagnostics: **unset env = byte-identical to the frozen FINAL patch set**. They live only in
this directory; the hardware tree `/home/orangepi/tg-exp-attnnpu` has NOT been modified and stays
hash-locked to `wiring/merged/MANIFEST.md` (12/12).

## Staged files (apply only on a Lead/verifier GO for GREY)
| file | staged sha256 | frozen sha256 (unchanged on disk) | diff |
|---|---|---|---|
| `tinygrad/llm/kernels/rockchip_mla_attention.py` | `960472ade2d661533fa2108c63fd9d0a21c9f0c9f66a21baef3eec6ddfdcc179` | `dd00c63e433155b860ff9cb7b14453017307dff17f3cb0ef65509436172842d3` | `tier2a-inject-rms.diff` (33 lines) |
| `tinygrad/llm/kernels/rockchip_mla_npu_attn.py` | `b4317477b3a3f3a80a9dc445cac996261f344401a149ba84b5c51608512b94d3` | `dce81c87e9b7188cc430b7dab0009b850bbc3df8ec8528b25973752f61c049fb` | `tier2b-skip-layers.diff` (39 lines) |

Validation of the staged copies: `py_compile` clean; `ruff check --config <tree>/pyproject.toml` reports
only the same 2 pre-existing `line-too-long` entries as the frozen originals (no new lint). Diff
generated against the frozen tree files; nothing else changed. Staged delivery contains only source
files + diffs (no `__pycache__`/`.ruff_cache`).

## T2a — `ONPU_ATTN_DEBUG_INJECT_RMS` (noise-injection calibration on the FP32 path)
Injection point: `MLAAttention.query_key_softmax_value()` (the fused FP32 CPU attention context actually
used by the winning prefill stack). The field is `numpy.random.default_rng(20261110).standard_normal(
(1,heads,capacity,values)) * rms` — a true deterministic Gaussian, independent of timing/order and of
float32 integer precision (the earlier LCG draft was replaced because float32 `arange` above 2^24
quantises the uniforms into a patterned field; audit fix requested by the verifier). No-op if env
unset/0; only the concrete-shape fused output is instrumented (the reference arm runs
`ONPU_MLA_FUSED_ATTN=1`).
Procedure (capture harness, JIT=0, same flags):
1. **Smoke first:** one FP32-arm capture with `ONPU_ATTN_DEBUG_INJECT_RMS=0.05` must show visibly
   different logits/ids from the no-injection reference capture (guards against the `mark_zero_tail`
   recovery path swallowing the injected tensor). Do not proceed with the calibration if this no-ops.
2. reference calibration capture with `ONPU_ATTN_DEBUG_INJECT_RMS=1.9e-3` -> `ref_inject.npz`
3. compute `d_max`/median_t `d` between `ref_inject.npz` and the FP16 capture (`fp16*.npz`).
4. If the FP16 error is within a factor **2.0** of the injected-noise reference => fp16 noise;
   beyond => implementation bug. (QUALIFICATION v2 §3.3 T2a.)

## T2b — `ONPU_ATTN_FP16_NPU_SKIP_LAYERS` (single-block CPU fallback)
`MLANPUAttention.__call__` returns None (=> shipped exact FP32 path for that block) when the block's
index is listed; indices are assigned in `configure_prefill`. Env is comma-separated block indices
(e.g. `0`, `61`, `0,61`); empty/unset = all blocks use the FP16 hook (byte-identical to FINAL).
Procedure: two FP16 captures, `ONPU_ATTN_FP16_NPU=1` plus `ONPU_ATTN_FP16_NPU_SKIP_LAYERS=0` and
`=61` (first block / last block) -> compare `d_max` to the all-FP16 capture:
- a >50 % reduction => localized systematic bug in that block;
- <=10 % => distributed fp16-level noise. (QUALIFICATION v2 §3.3 T2b.)

## Budget / hashing discipline
Up to 3 additional JIT=0 captures (~14 GB RSS each, sequential) if GREY. If either staged file is
applied, the tree is unfrozen by the Lead, the verifier re-audits these exact hashes, and a tier-2
addendum (not a change to the FINAL runtime set) is recorded; a post-tier-2 capture uses the same
`GATE_BUNDLE.md` protocol and hash logging. Reverting = restore the frozen hashes above.
