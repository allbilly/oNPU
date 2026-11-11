# Offline block-0 analysis of the v4 dump (numpy only, no NPU)

Inputs: `/tmp/minicpm3-attn-dump-v4` (blocks 0/1/61 stage npys, produced by minicpm-prefill task-27
v4 runner on the frozen tree) + the checkpoint GGUF + the 128-token prompt. Weights are Q8_0,
dequantized q8_0 (fp16-rounded, matching HALF=1), read directly from the GGUF via
`tinygrad.llm.gguf.gguf_parse` (no model load, no NPU).

## 1. Device-plan certification (independently reproduced)
- QK `scores` vs `qa @ deblock(ka)^T`: rel RMS 7.1e-08 / 9.0e-08 / 8.8e-08 (blocks 0/1/61).
- softmax `prob` vs f32 exact causal softmax of the NPU scores: max abs 2.6e-4 (fp16 P rounding);
  above-diagonal exactly 0; `prob` vs fp16(exact softmax) = 0 (bit-identical).
- PV `ctx` vs `prob @ deblock(va)^T`: rel RMS 1.9e-08 / 6.1e-08 / 6.2e-08.
- `k_nope`/`v_exp` vs `exp_lhs @ kb` / `exp_lhs @ vb^T` with **checkpoint-dequantized weights**:
  rel 1.2e-07 / 1.1e-07 (block 0) -> expansion orientation, packed-weight layout and both static
  expansion plans are exactly right.
Conclusion: no device/layout/softmax/PV bug at these blocks.

## 2. Operand certification (fused-query / kv_a path), block 0
Recomputed from token_embd (128 prompt tokens, `* embedding_scale=12` which cancels in RMSNorm) through
attn_norm -> q_a -> q_a_norm -> q_b and kv_a_mqa -> kv_a_norm/normalization with the **checkpoint's
LongRoPE short factors** (`rope_factors_short.weight`, `freqs/theta` division, mscale=1; theta=10000,
rope_dim 32):
| operand | max abs | rel RMS vs dump |
|---|---|---|
| q_nope | 1.53e-1 | 2.1e-3 |
| q_rope | 3.41e-1 | 4.0e-3 |
| c_kv | 2.59e-1 | 1.0e-2 |
| k_rope | 3.69e-1 | 8.0e-3 |
All differences are fp16-class (values have heavy tails; max abs on large elements). **The inputs
reaching the hook are correct** — including the fused-query split and the LongRoPE rotation. (An
earlier attempt without LongRoPE factors mismatched q_rope/k_rope by 40-70 %; the factors are essential
for any offline recomputation.)

## 3. Block-0 end-to-end FP16-chain error vs CPU-exact FP32 reference
CPU-exact reference = absorbed path computed in fp32 from the same checkpoint operands
(`q_abs=q_nope@kb`, `scores=q_abs@c_kv^T + q_rope@k_rope^T`, scale 1/sqrt(96), causal softmax,
`ctx=P@c_kv`, `v=ctx@vb^T`), compared with the dumped NPU `ctx` (head-major):
- rel RMS **5.8e-3**, max abs 0.256 on ctx RMS 0.325
- per-row rel: median 2.6e-3, **max 2.7 %** (row 5); per-head rel: median 3.6e-3, max 2.9 % (head 2)
Block 0 is the worst case: its QK scores are huge (scaled logits RMS ~212, 52 % of rows have
P_max >= 0.99), so fp16 operand rounding (~5e-4 relative) perturbs near-one-hot softmax rows far more
than in later blocks (blocks 1/61 scaled RMS ~4.5).

## 4. Interpretation / next arms
- No O(1) wiring bug found in any stage so far; every stage is internally exact and the operands are
  correct. Block-0 error 5.8e-3 rel is fp16-class (a few times the naive 1e-3 estimate because of the
  huge early logits), not a layout fault.
- The remaining possibilities are (a) compounding of this per-layer fp16-class error across 62 layers,
  or (b) an NPU-plan side effect on the decode path (H2/H3 pool interaction). The decisive cheap arms
  are `ONPU_ATTN_CPU_EMU=1` (same intended math + fp16 rounding, CPU ops, no NPU plans: normal ids =>
  NPU side effect; degenerate => precision compounding) and `ONPU_ATTN_NO_SOFTMAX_POOL=1` (normal =>
  parked-pool interaction). The in-graph DEBUG_ASSERT arm (file fb425483, tag table) needs its
  atexit print fixed (pool is shut down at exit: "Pool not running") - print at the start of the
  second prefill or read the realised buffer via memoryview instead of numpy.

## 5. Follow-up (19:35): rounding-source decomposition and a reference caveat
Using the **recomputed fp32 operands** as truth, an explicit emulation of the NPU chain's rounding
points (c_kv -> fp16 for both expansions; q_nope/q_rope/k_rope -> fp16; P -> fp16; v -> fp16;
fp32 accumulation between) predicts a block-0 context error of only **2.7e-4 relative**
(isolated contributions: c 1.2e-4, P 1.2e-4, v 2.1e-4; q/rope rounding alone ~1e-16 at this scale -
the scores are dominated by the c/A-W term). The dumped NPU ctx differs from my CPU-exact reference by
5.8e-3, i.e. ~20x that prediction. The explanation is **my recomputed operands, not the NPU chain**:
the dumped `exp_lhs[0]` (fp16 of the model's actual c_kv) differs from `fp16(my recomputed c_kv)` by
~1% rms (my q_nope differs by ~0.2%), which is ~20x larger than fp16 rounding; so my offline
"CPU-exact" reference carries ~1% operand error, and the true block-0 FP16-chain error against the
shipped reference is likely ~3e-4, not 5.8e-3. Root cause of my recompute mismatch is not yet pinned
(candidates: an unseen model-side cast/order at block 0; it does not affect the device-math conclusion).
Consequence: the stage certifications stand (device math 1e-7..2.6e-4 class); the multi-step
teacher-forced GREY drift is then a *quality/precision* question (accumulation over 62 layers x 16
positions), not evidence of O(1) wiring error. Precision-lever estimate if ever needed: double-fp16
for the expansion LHS (c_kv hi+lo) removes the largest single rounding source (1.2e-4 of 2.7e-4 at
block 0) at ~2x expansion plans (~+54 ms NPU prefill); P/v fp16 rounding remain and are irreducible
with CNA FP16 plans.
