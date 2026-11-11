# Dump v4 independent certification + required dump-harness fixes (2026-11-10 19:10)

Source: `/tmp/minicpm3-attn-dump-v4/` (Lead's FP16 dump arm, blocks 0/1/61; inputs skipped, refs
missing). I re-derived the device semantics in numpy (no tinygrad): deblock the 5-D N16K32 payload
to the (n,k) RHS, `out[h] = lhs[h] @ W[h]^T`, and compared against the ACTUAL dumped device stages.

| stage (real data) | check | result |
|---|---|---|
| QK (`scores`) | `scores == qa @ unblock(ka)^T`, per group, f32 | **max\|d\| 8.8e-3 / rel 5.7e-7** (block0), 1.2e-4 (b1), 1.1e-4 (b61) -> device QK plan CORRECT |
| softmax (`prob`) | `prob == guarded-exact-softmax(scores)`, fp16 | **max\|d\| 2.44e-4** = fp16 packing class -> softmax pack CORRECT |
| PV (`ctx`) | `ctx == prob @ unblock(va)^T` | **rel 1.7e-7** (b0), 1.4e-7 (b1), 2.0e-7 (b61) -> device PV plan CORRECT |
| PV full | `ctx == exact-softmax(scores) @ unblock(va)` | rel 2.1e-4..2.9e-4 (softmax fp16 class) |
| finiteness | all dumped stages | **finite** (0 NaN/0 Inf in qa,ka,scores,prob,va,ctx,k_nope,v_exp,exp_lhs) |
| expansions (`k_nope`,`v_exp`) | needs `W_kb`/`W_vb` + inputs | NOT verifiable from v4 (inputs/refs skipped); next dump needed |

Other observations: block 0 raw score magnitudes are large (`scores` in [-4.4e3, 1.5e4],
`qa`/`ka` up to 56/68) vs blocks 1/61 ([-5.6e2,3.2e2]); after the 1/sqrt(96) scale the softmax is
still well-defined and the pack kernel handles it (the numpy *comparator* reference overflows on
these rows because its `exp2v` lacks the slow-path guard — see fix 3).

## Required fixes for the next dump (all in minicpm-prefill's harness; no frozen-tree change)

1. **Symbolic-operand materialisation**: the hook wrapper must stash the **padded** operands
   (`capacity_input(q_nope)`, `capacity_input(q_rope)`, `capacity_input(c_kv)`,
   `capacity_input(k_rope)` — all have concrete `max_shape`), not the raw symbolic `toks` views.
   That is exactly what the hook itself uses (`dense_q/dense_r/dense_k/dense_kr`), so stash those
   or re-derive them in the wrapper. Then `_np` works and `_reference` can be built (inputs
   complete), which unblocks `ref_k_nope/ref_v_exp/ref_scores/ref_prob/ref_ctx_heads/ref_ctx`.
2. **`ctx_npu`**: don't raw-read the symbolic reshape; derive it from the dumped `ctx`:
   `ctx_npu = np.ascontiguousarray(ctx.transpose(1,0,2).reshape(rows, -1))` (rows=128, concrete).
3. **Comparator `exp2v` guard**: `compare_attn_dump.exp2v` is the old unguarded fast path; block 0's
   large scores make it overflow (`RuntimeWarning: overflow ... invalid value ...`) -> NaN
   `prob_vs_exact_softmax_of_npu_scores` for block 0 (blocks 1/61 gave 0.0). Port the shipped
   two-path check: if `abs(x) >= 125` use the slow path (`rockchip_cpu.rockchip_exp2_slow`
   semantics) or simply `np.exp2(x.astype(np.float64))` for the reference (slow but numpy).
4. Optional but cheap: dump `W_kb`/`W_vb`-derived `ref_k_nope`/`ref_v_exp` (already computed in
   `_reference`) and record `pool_address` in `block{N}_meta.json` (A1/H3 contract).

## Consequence for the bug hunt

On real data, the **QK plan, the exact-order softmax pack and the PV plan are all mathematically
correct** (to fp16 class), and all stages are finite. The residual suspects for the O(1) step-0
logit deviation (A2 diagnostic: `d0_max=2.4994` > pre-registered 1.0) are therefore:
1. the **expansion** stage (`k_nope = c_kv @ W_kb`, `v_exp = c_kv @ W_vb^T`) — the only stage not yet
   certified on real data (needs the fixed dump), or
2. the hook input operands (q_nope/q_rope from the fused split / c_kv / k_rope) differing from what
   the FP32 reference path uses, or
3. fp16-class error accumulating through 62 layers (the tier-2a envelope arm decides).
The fixed dump gives 1 and 2 directly (per-stage rel-rms vs exact reference); the DEBUG_ASSERT
table gives them too if the atexit dump lands.
