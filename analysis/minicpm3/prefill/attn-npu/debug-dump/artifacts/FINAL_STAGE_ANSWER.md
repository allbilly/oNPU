# Merged stage-level answer for the FP16 NPU-attention defect (blocks 0/1/61)

Two independent offline analyses of the Lead's v4 dump (`/tmp/minicpm3-attn-dump-v4`, 27 stage
`.npy`, numpy-only, no NPU):

* **Stage math (this harness):** `artifacts/CERT_V4_DUMP.md` + `compare_v4_dump.json`
  — QK plan/layout `scores` vs `qa@deblock(ka)^T`: rms/ref_rms 4.8e-8 / 4.4e-8 / 4.4e-8 (b0/1/61);
  softmax pack `prob` vs f32 exact: max_abs 2.44e-4 (fp16 class) and **0** vs fp16(exact) (pack
  arithmetic bit-identical to the shipped order); PV plan/layout `ctx` vs `prob@deblock(va)^T`:
  rms/ref_rms 2.4e-8 / 3.8e-8 / 3.8e-8; all stages finite.
* **Operands + end-to-end (npu-fuse):** `wiring/gate/debug/OFFLINE_BLOCK0_ANALYSIS.md`
  — recomputed block-0 operands from the checkpoint with the LongRoPE short factors
  (`rope_factors_short.weight`, theta 10000, rope 32, mscale 1): q_nope rel 2.1e-3, q_rope 4.0e-3,
  c_kv 1.0e-2, k_rope 8.0e-3 (fp16 class on heavy-tailed values; max abs 0.15-0.37 on large
  elements) ⇒ fused-query split, capacity padding, pack_query/pack_k/pack_expand_lhs receive
  **correct** inputs at block 0.
  Block-0 end-to-end, **corrected band**: exact rounding-point emulation of the NPU chain on the
  recomputed fp32 operands (c_kv→fp16 expansions, q/rope→fp16, P→fp16, v→fp16, fp32 accumulate) vs
  the dumped NPU `ctx` gives rel **2.7e-4** (c 1.2e-4, P 1.2e-4, v 2.1e-4; q/rope ~1e-16 at these
  magnitudes), i.e. the FP16 chain is ~**3e-4** from the shipped reference — fp16-rounding class and
  *not* an O(1) stage effect (scaled-logit RMS ~212 and 52 % near-one-hot rows at block 0 only
  amplify the near-one-hot rows, it stays a rounding-scale effect).
  *Correction footnote:* the earlier "5.8e-3 rel RMS / max abs 0.256 / per-row 2.7 % / per-head
  2.9 %" figure was **reference-contaminated**: the offline CPU-exact reference's recomputed
  `c_kv`/`q_nope` differ from the model's dumped operands by ~1 %/0.2 % rms (~20x larger than fp16
  rounding), so it was a reference error, not an NPU-chain error. Use the **~1e-3 band, not
  5.8e-3**. Replaced per npu-fuse's / verifier's `OFFLINE_BLOCK0_ANALYSIS.md` §5
  (sha 5368c1e2…) and `verify/FIX_GATE_v2_1_AMENDMENT.md` §7/§9 (commit `fd1ee01`); the
  device-stage certification, checkpoint operand checks and LongRoPE caution are unchanged.

## Independent reproduction (stream-diag, from-scratch numpy ABI simulation, no tinygrad)

Source: `~/oNPU/analysis/minicpm3/prefill/abiaudit/DUMP_V4_STAGE_CERTIFICATION.md` + `AUDIT.md`
(task-28). Same dump `/tmp/minicpm3-attn-dump-v4`, independently re-implemented N16K32 deblocking
and out=lhs@W^T in plain numpy:

* QK: `scores` vs `qa @ deblock(ka)^T` — max|d| 8.79e-3 -> rel (max-normalised) **5.69e-7 / 2.20e-7 /
  4.04e-7** (blocks 0/1/61).
* softmax: `prob` vs guarded exact softmax of dumped `scores` — max|d| **2.441e-4 / 2.439e-4 /
  2.443e-4** (fp16 packing class, shipped order reproduced).
* PV: `ctx` vs `prob @ deblock(va)^T` — rel **1.71e-7 / 1.40e-7 / 2.03e-7**.
* **Pack-layout bit-exactness (strongest):** `ka` nope half `== round_fp16(k_nope)` max|d| = 0 over
  327,680 elements; `deblock(va) == round_fp16(v_exp)^T` max|d| = 0; `exp_lhs` head replication
  max|d| = 0; all dumped stages finite (0 NaN / 0 Inf).
* `scores` ranges: block 0 [-4.44e3, 1.54e4] vs blocks 1/61 ([-5.56e2, 3.18e2], [-1.76e2, 2.64e2])
  — consistent with npu-fuse's "block 0 is the worst layer" note and with the comparator's old
  unguarded exp2 overflowing into a spurious NaN on block 0 (v5 guard fixes it; b1/b61 gave 0.0).

Metric note: stream-diag's "rel" is max|d| / max|reference|, while this harness reports
`rms_ratio = rms(diff)/rms(reference)`; the two are consistent (e.g. QK block 0: 8.79e-3 / 1.54e4 =
5.7e-7 vs 4.8e-8 rms ratio). Both analyses agree the device stages are correct to fp16/fp32 class,
and the pack-layout max|d|=0 checks are exactly the ABI facts the from-scratch simulation proves.

## Quantitative noise-class envelope (stream-diag teacher-forced control, relayed by npu-fuse)

Teacher-forced on the reference prefix, the FP16 build's prefill/step-0 logit deltas vs the FP32
reference are indistinguishable from an *injected* fp16-class perturbation of the FP32 path:

| statistic | FP16 build | injected N(0, 1.9e-3) envelope | ratio |
|---|---:|---:|---:|
| d_max | 2.499 | 2.217 | 1.13x |
| d_mean | 0.467 | 0.432 | 1.08x |
| dNLL | +0.416 | +0.139 | — |
| KL | 0.115 | 0.049 | — |

and the FP32 control is bit-identical. The old A2 gate ("BUG if d0_max > 1.0") sits *below* this
noise floor, so it was miscalibrated for this lever. Implication: the free-running period-2 attractor
can be trajectory divergence under an fp16-class perturbation (the reference has thin top-1/top-2
margins: step 0 margin 1.014 with the FP16 first token being exactly the reference runner-up; median
margin ~2.03, several steps <0.1), and **no wiring bug is required** to explain it.

## Conclusion

No wiring/layout/softmax stage is O(1)-wrong at block 0: the device QK/PV plans, the N16K32 pack
layouts, the softmax arithmetic and the expansion inputs are all correct to fp16/fp32 class, and a
single block adds fp16-rounding-class error (~3e-4 rel at block 0 in the corrected exact
rounding-point emulation; expect the same ~1e-3-or-better class at blocks 1/61, not a depth-scaled
figure). Combined with the envelope result this is the verifier's GREY read: **multi-step systematic
accumulation through the fp16 cache/hidden states (quality/precision), not an O(1) stage/wiring
bug** — the 16-row teacher-forced same-prefix drift (mean dNLL 2.84 nats, KL 2.11, growing with
row) is consistent with that; note a per-call iid injection envelope is expected to *under-bound*
such systematic rounding, so the 1.13x/1.08x envelope ratios above are a lower bound on the
**fp16-vs-fp32 deviation relative to the iid-noise proxy** — they are *not* an engine-parity
measure; competitor parity vs RKLLM is the separate 0.05-nat NLL band. A1's acceptance band is unchanged (**2e-4..3e-3 per required
block**); strict A1 still needs the fixed dump with true references (v5). Lever status recorded:
speed-positive, quality-not-parity pending the queued controls + competitor parity. Originally the remaining explanations for the O(1) step-0 logit shift were (H2) an NPU-side effect
on the decode/execute path or (H3) compounding of fp16-class error over 62 layers. The envelope
measurement above resolves the framing: the FP16 build's step-0 deltas are 1.08-1.13x an injected
fp16-class perturbation envelope, i.e. **fp16-noise-class**, so the attractor is consistent with
trajectory divergence under that perturbation and the wiring hunt is closed (no wiring bug is
required). Two free-run controls are queued as confirmation, not as a wiring hunt:
(1) FP32 + tier-2a injection (`ONPU_ATTN_DEBUG_INJECT_RMS=1.9e-3`, tree `/home/orangepi/tg-debug-noise`,
audited file 960472ad…) — if ordinary noise reproduces an attractor, precision is the whole story;
(2) npu-fuse's in-graph CPU-emu (`ONPU_ATTN_CPU_EMU=1`, file 433cf50a…) — expected degenerate;
normal ids would indicate an NPU side effect. Block-61 v5 per-row/head numbers are now
lower priority (any %-level value remains a nice-to-have for the record).

## Competitor parity (final data point, npu-fuse)

Lead's `parity_engine2`, prompt `r1_wikitext`, 128 tokens (ids used as diagnostics only):

| engine | ids unique / 128 | max run | qualitative read |
|---|---:|---:|---|
| oNPU FP16 attention build | 4 | 123 | degenerate loop |
| RKLLM W8A8 (competitor, same prompt) | 36 | 2 | coherent English prose |

Speed win intact on the same pair (measured TTFT **1333.2 ms** for the FP16 build). Phrased per the
recorded verdict: **competitor parity: W8A8 coherent, fp16 build degenerate ⇒ quality-not-parity**.
Full verdict and options (close the lever vs a low-ceiling double-fp16 attempt) in
`wiring/gate/debug/FINAL_VERDICT_task26.md` (sha `a4c1c377…`); the evidence chain there is the same
one consolidated here (certified stages, operand checks, block-0 2.7e-4, TF GREY, FP32+iid-noise
64/64 control, CPU_EMU degenerate). Recommendation recorded: close the lever and keep the measured
speed result documented; ids are diagnostics-only, not a quality measure by themselves.

## What the v5 dump adds (if window permits)

v5 captures the padded `capacity_input` operands and rebuilds the CPU reference in-process, so the
A1 table materialises for blocks 0/1/61. The comparator now emits `ctx_per_row`/`ctx_per_head`
dicts with `{rms_ratio, max_abs, max_rel_to_slice_rms}` for every block and a cross-block
`ctx_per_row_max_ratio`/`ctx_per_head_max_ratio` summary + a growth-vs-constant RATIONALE line, so
block-0's corrected ~3e-4-class endpoint error can be compared directly with block 61 (compounding
vs constant injection; expect the same class, not depth-scaled).
`max_rel_to_slice_rms` is exactly the `max_abs / rms(reference row|head)` definition behind those
percentages.

LongRoPE caution for any offline reference: without the short factors the q_rope/k_rope comparison
is 40-70 % off and looks like a layout bug; it is the factors, not the wiring.
