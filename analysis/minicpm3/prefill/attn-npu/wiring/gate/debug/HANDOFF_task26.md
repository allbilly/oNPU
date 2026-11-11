# task-26 hand-off: FP16 NPU attention degenerate output (status 2026-11-10 19:20)

## What is ruled OUT (evidence)
1. **Device plan math**: QK/PV/softmax/expansions certified from the v4 dump (`/tmp/minicpm3-attn-dump-v4`)
   by two independent passes (minicpm-prefill `CERT_V4_DUMP.md`, mine `OFFLINE_BLOCK0_ANALYSIS.md`):
   QK rel 1e-7..2.6e-4, softmax bit-identical to fp16(exact), PV rel 1e-8, expansions rel 1.2e-7 against
   checkpoint-dequantized weights. Layout/orientation/n-k/mask/scale/unpack are correct.
2. **Operands**: block-0 recompute from `token_embd` (+attn_norm/q_a/q_a_norm/q_b/kv_a_mqa) with the
   checkpoint **LongRoPE short factors** vs dump: q_nope 2.1e-3, q_rope 4.0e-3, c_kv 1.0e-2,
   k_rope 8.0e-3 -> fp16-class. The fused-query split and capacity path hand the hook correct tensors.
   (LongRoPE factors are mandatory in recomputation; without them rope looks 40-70% wrong.)
3. **Block-0 end-to-end**: CPU-exact FP32 reference vs dumped NPU ctx = rel RMS 5.8e-3, per-row max
   2.7%, per-head max 2.9% (worst block: scaled logits RMS ~212, 52% rows Pmax>=0.99). Not O(1).

## NEW (19:25): envelope control makes the precision direction the leading one
stream-diag's teacher-forced envelope arm: FP32 + N(0,1.9e-3) step-0 `d_max 2.217 / d_mean 0.432 /
dNLL +0.139 / KL 0.0487`; FP16 row0 `d_max 2.499 / d_mean 0.467 / dNLL +0.416 / KL 0.115` =>
ratios 1.13x / 1.08x (logit scale), FP32 control bit-identical. The old "BUG if d0_max>1.0"
threshold is below the noise floor. **Free-running attractor may be trajectory divergence under
fp16-class perturbation, needing no wiring fix.** Decisive control now ready:
`/home/orangepi/tg-debug-noise` (frozen tree + only the audited tier-2a file `960472ad…` in
`rockchip_mla_attention.py`) run with `ONPU_ATTN_DEBUG_INJECT_RMS=1.9e-3`, no FP16 flag, tokens 16:
degenerate ids => accept noise-class explanation and stop the wiring hunt (v2.1 logits gate +
verifier decision on new reference/soak); normal ids => bug stays live.

## Live hypotheses
- H2/H3: NPU-plan execution or host-pool side effect corrupts the decode path (a single FP16 block
  `DBG2B-ONLY0` was non-degenerate; all-FP16 degenerates; native prefill replay engaged, reason None).
- PRECISION: compounding of fp16-class per-block error over 62 blocks (block 0 worst case).
- NOT evidenced: wiring/layout/orientation/mask/unpack/sum-vs-mean bugs.

## Joint stage answer (merged with minicpm-prefill)
`analysis/minicpm3/prefill/attn-npu/debug-dump/artifacts/FINAL_STAGE_ANSWER.md` (plus `CERT_V4_DUMP.md`,
`compare_v4_dump.json`): no O(1) stage bug at blocks 0/1/61; the fork is H2 (NPU/pool side effect) vs
H3 (62-layer fp16 compounding), decided by CPU_EMU. v5 dump (runner `aced8539…`, compare `b12068d1…`)
adds per-row/per-head `max_rel_to_slice_rms` + cross-block growth test (block 0 expected ~2.7%/2.9%,
matching this note; block 61 tells constant-vs-amplified).

## Debug tree (Lead-owned copy of the frozen tree; only ONE file differs)
`/home/orangepi/tg-debug-fixes/tinygrad/llm/kernels/rockchip_mla_npu_attn.py`
sha256 **433cf50a33db5157929c511b659bbba18a673afba97ebb8348badba09b31e910**
(diff `wiring/gate/debug/fixes/h1h2-debug-attn.diff` sha **e9ae12a0a343a00ba3763a62d515dbd9556ce5d45541dd58e7333aef69a36fa2**)
Flags (default off/unchanged): `ONPU_ATTN_DEBUG_ASSERT`, `ONPU_ATTN_CPU_EMU`, `ONPU_ATTN_NO_SOFTMAX_POOL`,
`ONPU_ATTN_STATIC_EXPANSIONS`, `ONPU_ATTN_COMBINE_EXPANSIONS`, `ONPU_ATTN_ABI8`.

## Next arms (priority order; hardware = Lead only)
1. **CPU_EMU** (`ONPU_ATTN_CPU_EMU=1`, JIT=0, tokens 16): normal ids => H2/H3 NPU side effect;
   degenerate => precision compounding. (~3-4 min with JIT=0/tokens 16; frozen tree untouched.)
2. **NO_SOFTMAX_POOL** (`ONPU_ATTN_NO_SOFTMAX_POOL=1`): normal => parked-pool interaction (H3).
3. **DEBUG_ASSERT** (`ONPU_ATTN_DEBUG_ASSERT=1`, JIT=0): flushes an in-process stage table
   `MLA_STAGE tag=1..6 md=.. mb=..` at the second eager prefill + `MLA_STAGE_COUNT` (the old atexit
   print died with `Pool not running`). Tags: 1 k_nope, 2 v_exp, 3 QK, 4 softmax P, 5 PV, 6 final ctx
   vs shipped absorbed-FP32 path. **tag-6 fix still needed** (assert4 skipped it 40+ times): the
   reconstructed cache is a `cat()`, and `MLAAttention._validate` requires `_whole_storage(cache)`
   (AFTER/RESHAPE-unwrapped BUFFER/PARAM with equal numel). Build it the model's way instead:
   `cf=Tensor.empty(1,1,context,latent+rope)`, `cf.realize()`, `st=Tensor(cf[:,:,:T,:].uop.store(chunk.uop))`,
   `cache=Tensor(cf.uop.after(st))`. Keep the tag-6 check optional; CPU_EMU does not depend on it.
4. **H2 family** if 1/2 normal: STATIC_EXPANSIONS=0, COMBINE_EXPANSIONS=1, ABI8=1.
5. H1 edge: `ONPU_MLA_FUSED_QUERY=0` (non-fused q path) on the frozen tree.

## If the fix changes files
- Update the 12-file manifest (`wiring/merged/manifest.json`) hashes, hand the Lead FIXED_TREE + FIX_MANIFEST;
  verifier runs `verify/run_fix_gate_captures.sh` (v2.1 amendment; durable ref `verify/ref/ref_fp32.norm.npz`).
- Freeze rule: no other edits; flag-off must stay byte-identical; CPU tests `DEV=CPU ROCKCHIP_TEST=0`.
