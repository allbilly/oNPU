# FIX_GATE v2.1 AMENDMENT - pre-registered post-fix acceptance (2026-11-10 18:52)

**Status (2026-11-14): historical preregistered gate, not a current pass or quality qualification.**
The experimental FP16 path remains default-OFF; its output divergence is unexplained. Current status
is owned by `../wiring/merged/MANIFEST.md` and `PUBLISH.md`.

**Status: this amendment is the active post-fix gate.** It is written AFTER the valid reference
capture existed but BEFORE any fixed-build data exists, using only the reference capture and
stream-diag's margin analysis (independently re-verified below). The original `FIX_GATE.md`
remains for the record; its **S2/S4/S5 id-agreement criteria are SUPERSEDED** by this document
(S1/S3/S6/S7 concepts remain, restated as A1/A4/A7). Ids equality was never an acceptance
criterion for this authorized lever.

## 1. Factual basis (independently verified by the verifier from `verify/ref/ref_fp32.norm.npz`)

Using `diagnostic_v2.step_metrics` (independent math, no shipped-harness import):
- `argmax(logits) == ids` 64/64; n=64 steps, vocab 73448.
- **Margins (top1 - top2), steps 0..11**:
  `1.0138, 5.0311, 4.0669, 0.0706, 2.6616, 1.3407, 0.4229, 1.9345, 2.5023, 3.7478, 0.9987, 0.6917`.
- **Thinnest 12 (margin, step)**: `(0.0005,50) (0.0034,25) (0.0567,39) (0.0706,3) (0.1131,13)
  (0.1477,40) (0.1563,23) (0.1978,31) (0.2564,32) (0.4229,6) (0.4448,26) (0.6917,11)`.
- Steps with margin < 0.5: **11/64** at steps `[3,6,13,23,25,26,31,32,39,40,50]`; median margin
  **2.0334**; min **0.000549**; max 10.1779. **Step 0 margin = 1.01379** (top1 59320, top2 1544).
- Correction recorded: an earlier message attributed 0.001/0.003 to steps 0/1 - that was a
  mis-attribution; the thin margins are mid/late (step 50/25), and step 0 is 1.014.
- Consequence: after any flip (at a thin-margin step, or at step 0 if the prefill shift is
  O(1)), greedy autoregression puts the rest of the trajectory on a different path. **Free-
  running 64-token id agreement therefore conflates trajectory divergence and cannot be a
  pass/fail criterion** (the broken build's period-3 ids, and a one-block-only fp16 control's
  57/64 differences, are diagnostics, not verdicts). At the same time, the observed broken arm's
  token 0 is the reference runner-up with a gap of 1.014, i.e. an **O(1) logit shift on the
  identical prompt prefix** - far above a naive fp16-class shift (~0.08) - which is exactly the
  bug signal the amended gate must catch.

## 2. Amended criteria (all pre-registered; acceptance requires A1-A7)

**A1. Per-stage attention error on real operands** (task-27 dump; independent of ids).
Mechanical checker: `verify/a1_check.py` (sha256 `2456dc3c...`), consuming the dump comparator
JSON attached to `analysis/minicpm3/prefill/abiaudit/A1_DUMP_CONTRACT.md` (owner stream-diag;
dump harness owner minicpm-prefill; tags: `q_nope,q_rope,c_kv,k_rope,ctx_npu`, `k_nope,v_exp,
scores,ctx`, `qa,exp_lhs,ka,va,prob`, `ref_*`, `cache`; per-block `block{N}_meta.json` with
`block,start,rows,flags{ONPU_ATTN_FP16_NPU,JIT},stages{tag:{shape,dtype,call}},tree_sha256`).
Command: `a1_check.py --dir <DUMP_DIR> [--blocks 0,1,61] [--json-out ...]`.
Rules (pre-registered):
- per-block attention rel-rms = `blocks[i].stages["ctx_npu_vs_ref_ctx"].rms_ratio` (equal to
  `cross_block.blocks[i].ctx_rms_ratio`);
- required blocks **0, 1, 61**: rel-rms inside **2e-4 .. 3e-3**; every reported block <=1e-2;
  context `max_abs >= 1.0` is a hard outlier;
- no per-head / per-row outlier: max `rms_ratio` < 1e-2 and no 10x-median outlier (dict entries
  `{"head":h,"rms_ratio":...,"max_abs":...}` preferred; legacy `[index,rms_ratio,max_abs]` parsed);
- no flags: `CONTEXT:`, `PER-HEAD outlier:`, `PER-ROW outlier:`, `SOFTMAX/MASK:`,
  `ORIENTATION/LAYOUT:`, `missing <tag>/<ref>`, `<tag>: shape ...`;
- `cross_block.verdict == HEALTHY` and the rationale contains the fp16-class healthy clause;
- softmax exactness `stages["prob_vs_exact_softmax_of_npu_scores"].max_abs <= 1e-3` (reported).
A1 PASS = `a1_check.py` verdict PASS (exit 0); missing required blocks -> INCOMPLETE (exit 2);
any rule violation -> FAIL (exit 1). The full per-block table + failures are in the JSON.
**A2. Step-0 / prefill logits on the identical prompt prefix** (no teacher forcing needed - both
arms see the same 128-token prompt): compare reference row 0 vs the FP16 capture row 0.
PASS (NOISE band): `d0_max = max_v |Δlogit| <= 2*E.d_step0 + 0.02` **and** top-10 identity.
BUG: `d0_max > 1.0` (O(1) shift, flips token 0: ref margin 1.014) or `d0_max > 5*E.d_step0` with
`d0_max > 0.1`. Anything between = GREY. `E` = tier-2a injected-noise envelope (see 4).

**A3. Teacher-forced per-step comparison on the reference token sequence** (the core criterion):
run the FP16 build with `capture_logits.py --teacher-force verify/ref/ref_ids.json`, which feeds
the reference ids as input at every step, so captured row k is the logits after prefix
`ref_ids[:k]` - the identical prefix as reference row k. Metrics: `d_max`, `median_d`,
`mean_dNLL` (at ref top-1), `max_dNLL`, `mean KL`, `bias_max = max_v |mean_t Δlogit_t,v|`.
PASS (NOISE): all of `d_max <= 2*E.d_max+0.02`, `median_d <= 2*E.median_d+0.02`,
`mean_dNLL <= 2*E.mean_dNLL+0.01`, `bias_max <= 2*E.bias_max+0.02`, `d_step0 <=
2*E.d_step0+0.02`.
BUG: `d_max > 1.0` or `d_step0 > 1.0` (O(1) shift) or `d_max > 5*E.d_max` with `d_max > 0.1`
or `bias_max > 5*E.bias_max` with `bias_max > 0.1` or non-finite logits. Otherwise GREY.
`E` = tier-2a envelope (injected N(0,1.9e-3) on the FP32 path, teacher-forced) - see 4.

**A4. Determinism:** two teacher-forced FP16 captures must be bit-identical in logits (uint32)
and ids. (Original S3 concept; still valid.)

**A5. Structure metrics:** free-running 64-token FP16 ids: distinct count, max token frequency,
max run, best small-period attractor. **Diagnostics only - not pass/fail** (trajectory divergence
is expected to change the ids); recorded for the report and for debug comparisons.

**A6. Held-out prompts (3 x 128 tokens, pre-registered):** per prompt: one FP32 free-running
capture (gives reference logits + ids) then one FP16 teacher-forced capture on those ids; apply
the A3 bands/GREY/BUG rules (same global envelope `E`; a per-prompt envelope would be stricter
but is not required). PASS iff all three NOISE; any BUG -> FAIL; any GREY -> CONDITIONAL
(Lead sign-off after tier-2).

**A7. Q4 simulation bound unchanged:** attention max error / ref RMS <= 1.0% and downstream INT8
code mismatch <= 2% (recorded 0.69% / 1.33%) - necessary, not sufficient.
After A1-A7 PASS: mint the new reference from a normal non-capture run and run the soak
(`QUALITY_STATUS_20261110.md` §soak; `--ids-ref` mandatory).

**Semantics of the amended gate (pre-registered, 2026-11-10 19:22).** Exact equality of
ids/logits to the FP32 reference is **superseded by construction** for this lever: the authorized
path uses FP16 CTA attention (as does the vendor RKLLM baseline's prefill attention), so the gate
does **not** test "equal logits". It tests **"a same-size perturbation produces same-size logit
motion"**: A2/A3 compare the FP16 arm's same-prefix logit motion against the tier-2a injected-noise
envelope E (2xE + slack, with an absolute O(1) BUG guard); A1 compares per-stage attention values
to the exact FP32 reference on real operands; ids/structure are informational. E is measured on
the **same prompt/prefix** as the FP16 arm (FP32 tree + `--inject-attn-rms 1.9e-3 --teacher-force
<same prefix ids>`), so both sides of the comparison share the prompt, prefix, tokenizer and
capture protocol.

## 3. Explicit supersession

Original `FIX_GATE.md` S2 (non-degenerate greedy as pass/fail), S4 (free-running v2
NOISE-CONSISTENT incl. top-1 agreement thresholds) and S5 (free-running held-out v2) are
**SUPERSEDED** by the margin evidence above: with a 1.014 step-0 margin and 11/64 thin steps,
free-running id agreement is not a measure of implementation quality. Ids remain informational
under the user's authorization ("generated_ids will change on this lever"); quality parity is
established by A1-A7 + the new recorded reference + the soak.

## 4. Tier-2a envelope and commands (runtime-injection, no tree edit)

The envelope `E` is measured once on the FP32 tree with an injected N(0, 1.9e-3) perturbation on
the fused prefill attention output (staged tier2a edit equivalent; implemented at runtime in
`capture_logits.py --inject-attn-rms`, same method `MLAAttention.query_key_softmax_value`,
deterministic per-call seed, no shipped-tree change):

```
# ref ids (committed): verify/ref/ref_ids.json  sha256 dadb3420...
PY=/home/orangepi/tinygrad/.venv/bin/python; V=.../attn-npu/verify
# 1) envelope arm: FP32 tree, teacher-forced on ref ids, injected 1.9e-3
JIT=0 taskset -c 4-7 $PY $V/capture_logits.py --tree /home/orangepi/tg-exp-stream \
  --checkpoint <ckpt> --input <minicpm3-4b.tokens> --tokens 64 \
  --teacher-force $V/ref/ref_ids.json --inject-attn-rms 1.9e-3 --inject-seed 20261110 \
  --out /tmp/minicpm/fixgate/env_injected.npz --report /tmp/minicpm/fixgate/env_injected.report.json <WIN_ENV pairs>
$PY $V/diagnostic_v2.py --ref $V/ref/ref_fp32.norm.npz --envelope-from /tmp/minicpm/fixgate/env_injected.npz \
  --json-out /tmp/minicpm/fixgate/envelope.json
# 2) FP16 candidate: free-running once (A2/A5) + teacher-forced twice (A3/A4)
JIT=0 taskset -c 4-7 $PY $V/capture_logits.py --tree <FIXED_TREE> ... --out .../fp16_free.npz <WIN_ENV + ONPU_ATTN_FP16_NPU=1>
JIT=0 taskset -c 4-7 $PY $V/capture_logits.py --tree <FIXED_TREE> ... --teacher-force $V/ref/ref_ids.json --out .../fp16_tf1.npz ...
JIT=0 taskset -c 4-7 $PY $V/capture_logits.py --tree <FIXED_TREE> ... --teacher-force $V/ref/ref_ids.json --out .../fp16_tf2.npz ...
$PY $V/diagnostic_v2.py --ref $V/ref/ref_fp32.norm.npz --teacher-fp16 .../fp16_tf1.npz \
  --teacher-repeat .../fp16_tf2.npz --envelope .../envelope.json --json-out .../fix_gate_v2_1.json
```

## 5. Teacher-forcing runtime plan (answers the runner-scoping question)

`capture_logits.py` **now supports forcing** (`--teacher-force`, sha256
`2c5a32dbbc52996abd8f2225013cf9a2d32a99b4b256378c01e253ff9d7fb331`): the greedy hook captures
the row, then returns the forced reference token instead of the argmax, so row k is exactly the
same-prefix logits and the model never leaves the reference trajectory. Protocol stays **JIT=0
eager** (the greedy hook only fires per step outside a captured jit; JIT=1 native replay cannot
per-step-force). Measured runtime from the session: decode ~5.9 s/token at JIT=0 -> 64 forced
steps ~6.3 min + prefill ~0.5 min = **~7 min per teacher-forced arm** (~6.3 min without prefill
amortised). Practical budget: envelope 1 + FP16 TF x2 + FP16 free-run 1 + held-out 6 = 10 runs
~65-75 min of hardware; A2 can reuse the TF run's row 0, so the free-run arm is optional
(A5 is diagnostics-only), reducing to 9. **First do a 4-token smoke** (`--tokens 4
--teacher-force <first 4 ids>`) to validate the forcing plumbing in ~40 s before full runs.

## 6. v2.1.1 correction (2026-11-10 19:07) - teacher-forcing per-trial restart, symbolic-safe envelope, FP32 control

**Two artifacts were found in the first hardware teacher-forced run and are now fixed; before
trusting any per-step table, rerun with `capture_logits.py` sha256 `b96b4885...` (script fixes)
and pass the FP32 control below.**

1. **Teacher list must restart each `generate()` call.** `benchmark_inference` runs a warmup trial
   before the measured trial; each generate call makes exactly `--tokens` greedy calls. The first
   implementation used a global captured-row counter, so a `tokens`-long teacher list was consumed
   during the warmup trial and the measured trial fell back to `teacher[-1]`.
   Hardware evidence: `/tmp/minicpm/tf/fp16_tf16.npz` measured ids were all 1358
   (= ref id[15], the last of the 16-id teacher list), and the warmup ids were the correct
   reference sequence. **Consequence: row 0 of that artifact is valid** (prefill logits on the
   identical 128-token prompt: `d0_max=2.4994`, `d0_mean=0.4668`, ref margin 1.0138 -> A2 BUG,
   confirmed independently by the verifier with `diagnostic_v2` math), but **rows 1..15 are
   invalid teacher-forced rows** (their input prefixes were `[1358]*k`, not the reference prefix),
   so the reported per-step d_max 10-21 must be discarded. Fixed: `step = (len(captured)-1) %
   tokens` (per-trial restart); `capture_logits.py` sha256 `b96b4885...`.
2. **Symbolic-shape-safe envelope injection.** The runtime injection built its numpy field from
   `tuple(out.shape)`, which contains the symbolic `toks` UOp (range 1..128) -> `ValueError: eval
   failed to be a single number`. Fixed: a fixed-capacity (1,heads,128,values) deterministic field
   is sliced with the symbolic row bound (`out + field[:, :, :rows, :]`), which tinygrad supports
   (the model itself slices with the same variable). Same injected method/path and per-call seeded
   RNG; no tree edit; envelope arm can now run.
3. **FP32 teacher-forced control is mandatory before reading any deltas.** Same protocol (tokens,
   teacher ids, WIN_ENV) on the FP32 tree with **no injection**; it must be **bit-identical** to
   the reference rows (uint32) and ids equal `ref_ids[:tokens]`. `diagnostic_v2.py --control`
   implements this (exit 0 identical, 1 not). If it is not identical, the teacher-forcing plumbing
   or the reference is wrong - stop, do not interpret per-step deltas.

**Cross-reference (2026-11-10 19:36):** the corrected block-0 expectation (~1e-3 band; 2.7e-4
rounding-point prediction; 5.8e-3 reference-contaminated) and the GREY read are now stated in
minicpm-prefill's `debug-dump/artifacts/FINAL_STAGE_ANSWER.md` sha256
`f3a4e0824a8512e4a6b7534f5c2c8bdcc496fb65ac2efea4a39f5e2776d3923b` (tightened clause: the
1.13x/1.08x envelope ratios are a lower bound on the **fp16-vs-fp32 deviation relative to the
iid-noise proxy**, *not* an engine-parity measure - competitor parity is the separate 0.05-nat NLL
band; SHA256SUMS refreshed; harness `run_attn_dump_arm.py` `aced8539...`, `compare_attn_dump.py`
`b12068d1...`), with attribution to this amendment §7/§9, commits `fd1ee01` + `39526b0`, and
`OFFLINE_BLOCK0_ANALYSIS.md` §5 sha `5368c1e2...`.
A1's band is unchanged (2e-4..3e-3 per required block) and the strict A1 verdict still awaits the
fixed v5 dump (minicpm-prefill produces the comparator JSON for `a1_check.py`).

### Corrected commands for the next window (Lead runs; CPU commands are for the verifier)

```
PY=/home/orangepi/tinygrad/.venv/bin/python; V=.../attn-npu/verify
CKPT=/home/orangepi/vlm-bench/baseline-20261021/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf
TOK=/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens
OUT=/tmp/minicpm/tf2; mkdir -p $OUT        # WIN_ENV pairs as in FIX_GATE/QUALITY_STATUS
# (0) FP32 teacher-forced CONTROL (must be bit-identical) - tokens=16 smoke first
JIT=0 taskset -c 4-7 $PY $V/capture_logits.py --tree /home/orangepi/tg-exp-stream \
  --checkpoint "$CKPT" --input "$TOK" --tokens 16 --teacher-force $V/ref/ref_ids.json \
  --out $OUT/fp32_tf16.npz --report $OUT/fp32_tf16.report.json <WIN_ENV>
$PY $V/diagnostic_v2.py --ref $V/ref/ref_fp32.norm.npz --teacher-fp16 $OUT/fp32_tf16.npz --control
# (1) ENVELOPE: FP32 + teacher-forced + injected 1.9e-3 (statistic for A2/A3 bands)
JIT=0 taskset -c 4-7 $PY $V/capture_logits.py --tree /home/orangepi/tg-exp-stream \
  --checkpoint "$CKPT" --input "$TOK" --tokens 16 --teacher-force $V/ref/ref_ids.json \
  --inject-attn-rms 1.9e-3 --inject-seed 20261110 \
  --out $OUT/env_tf16.npz --report $OUT/env_tf16.report.json <WIN_ENV>
$PY $V/diagnostic_v2.py --ref $V/ref/ref_fp32.norm.npz --envelope-from $OUT/env_tf16.npz --json-out $OUT/envelope16.json
# (2) FP16 corrected teacher-forced (fixed tree)
JIT=0 taskset -c 4-7 $PY $V/capture_logits.py --tree <FIXED_TREE> \
  --checkpoint "$CKPT" --input "$TOK" --tokens 16 --teacher-force $V/ref/ref_ids.json \
  --out $OUT/fp16_tf16.npz --report $OUT/fp16_tf16.report.json <WIN_ENV> --extra-env ONPU_ATTN_FP16_NPU=1
$PY $V/diagnostic_v2.py --ref $V/ref/ref_fp32.norm.npz --teacher-fp16 $OUT/fp16_tf16.npz \
  --envelope $OUT/envelope16.json --json-out $OUT/fp16_tf16_gate.json
# (3) full gate at tokens=64: control + envelope + FP16 TF twice (+ free-run for A5)
```

Status note (superseded by §9): the original A2 rule ("BUG if d0_max > 1.0") was calibrated
before the legitimate-noise envelope existed; the measured envelope puts the fp16-noise floor at
d_max ~2.2-3.0, so row 0 d0_max=2.4994 is **NOISE-CONSISTENT**, not BUG. See §9 for the verified
envelope table and the re-anchored bands.

## 7. Pre-A1 partial device-stage certification (2026-11-10 19:12; NOT an A1 pass)

Source: Lead's dump arm `/tmp/minicpm3-attn-dump-v4` (blocks 0/1/61; inputs skipped, FP32 refs
missing); stream-diag's `abiaudit/DUMP_V4_STAGE_CERTIFICATION.md`. The verifier re-derived the
device semantics independently in numpy (official contract unchanged):

| check on real dumped data | verifier result |
|---|---|
| QK: `scores == qa @ deblock(ka)^T` per head | rel **9.2e-8** (b0), 5.5e-8 (b1), 9.2e-8 (b61) -> device QK plan CORRECT |
| softmax pack: `prob == exact-order softmax(scores)` | max|d| **2.60e-4** (b0), 2.44e-4 (b1), 2.44e-4 (b61) -> fp16 packing class, pack CORRECT; causal-mask tail zeros verified |
| PV: `ctx == prob @ deblock(va)^T` | rel **9.8e-8** (b0), 6.3e-8 (b1), 8.8e-8 (b61) -> device PV plan CORRECT |
| finiteness / layouts | all dumped stages finite; `exp_lhs` replicated identically across the 40 heads; `k_nope`/`v_exp` finite |

**Correction to the block-0 expectation (2026-11-10 19:36, artifact
`wiring/gate/debug/OFFLINE_BLOCK0_ANALYSIS.md` §5 sha256 `5368c1e2...`):** an explicit emulation of
the NPU chain's rounding points (c_kv->fp16 expansions, q/rope->fp16, P->fp16, v->fp16, fp32
accumulation) predicts a block-0 context error of **2.7e-4 relative** (isolated: c 1.2e-4, P
1.2e-4, v 2.1e-4; q/rope ~1e-16 at this scale). The earlier "5.8e-3 block-0 end-to-end" figure was
**reference-contaminated** - the offline CPU-exact reference's recomputed c_kv/q_nope differ from
the model's dumped operands by ~1%/0.2% rms, ~20x larger than fp16 rounding, so that reference
carries ~1% operand error. **A1's block-0 expectation is therefore the ~1e-3 band (unchanged:
2e-4..3e-3), consistent with the 2.7e-4 prediction**; the strict A1 still requires the fixed dump
with true references. This also reinforces the GREY reading: per-block error is 1e-4..1e-3, so the
16-row same-prefix drift (mean dNLL 2.84, KL 2.11, growing with row) is multi-step **systematic
accumulation through the fp16 cache/hidden states** (quality/precision), not an O(1) stage/wiring
bug; the iid envelope is expected to under-bound systematic rounding.

Notes: block 0 raw scores are much larger (`[-4.44e3, 1.54e4]`) than blocks 1/61 (`[-556,318]`,
`[-176,264]`); after the `1/sqrt(96)` scale the softmax is well-defined (float64 reference gives
max|d| 2.60e-4). The comparator's `exp2v` is the unguarded fast path and overflows on block 0
(the verifier reproduced the NaN with a scalar copy; `np.exp2(float64)` is the interim fix) ->
comparator must port the two-path guard.

**This does NOT satisfy A1**: A1 still needs the FP32 absorbed reference (`ref_*`) and per-head/row
rel-rms (contract `abiaudit/A1_DUMP_CONTRACT.md`, checker `a1_check.py 2456dc3c...`). With QK,
softmax and PV certified correct on real data, the residual suspects for the A2 O(1) prefill shift
(`d0_max=2.4994`) are:
1. the **expansion** stage (`k_nope = c_kv @ W_kb`, `v_exp = c_kv @ W_vb^T`) - the only compute
   stage not certifiable from v4 (needs `ref_k_nope`/`ref_v_exp` from the fixed dump);
2. the **hook input operands** (q_nope/q_rope from the fused split, c_kv, k_rope) differing from
   the FP32 reference path;
3. **accumulated fp16-class error across 62 layers** (the tier-2a envelope arm decides).
Required dump fixes (minicpm-prefill; relayed): stash the **padded concrete** operands
(`capacity_input(...)`) instead of symbolic views; derive `ctx_npu` from the dumped `ctx`
(`ctx.transpose(1,0,2).reshape(rows,-1)`); port the guarded/float64 `exp2v` in the comparator;
optionally dump the reference expansions. Until then A1 remains INCOMPLETE and no A1 verdict exists.


## 8. Competitor-parity acceptance for benchmark.md (pre-registered 2026-11-10 19:22)

Full protocol: `verify/parity/PARITY_PROTOCOL.md` (prompt manifest `parity_prompts.json` sha256
`1983970f...`). Summary:
- **Prompt set (6 primary, all 128 tokens = the FP16 lever's single-chunk geometry):** reference
  `p0_reference`, the three held-out prompts `h1/h2/h3`, and two **realistic wikitext** prompts
  `r1_wikitext`/`r2_wikitext`; generation length **128 tokens** (long generation). Two 384-token
  long-context prompts are pre-registered as informational only (not acceptance; only the first
  chunk runs the FP16 lever and their scoring needs the deferred chunk-aware teacher-forced
  scorer - design in the protocol).
- **Engines:** oNPU-fp16 = normal non-capture run of the fixed tree (ids from the benchmark
  report; text decoded via `decode_ids.py`); RKLLM W8A8 = new `verify/parity/rkllm_generate.cpp`
  (collects `RKLLMResult.token_id` + text with the recorded greedy recipe, because the stock
  runner prints no ids/text), built with `verify/parity/build_rkllm_generate.sh`.
- **Scoring:** each engine's own 128-token continuation is used for degeneracy/text; the NLL
  comparison uses the **first 32 continuation tokens** (pre-registered: JIT=0 teacher-forced decode
  is ~5.9 s/token, so 32 keeps the window practical while giving 192 paired token positions).
  Score under the exact FP32 reference model by teacher forcing (`capture_logits.py
  --teacher-force <G32> --tokens 32`; `parity_eval.py score`).
- **Pre-registered band:** per prompt PASS iff `|mean ΔNLL(oNPU - RKLLM)| <= 0.05 nats` and the
  paired-bootstrap 95% CI (B=10000, seed=20261110) lies inside [-0.05,+0.05]; overall PASS iff all
  6 prompts and the pooled 192 paired tokens pass. Ids equality is not required.
- **Degeneracy check:** 128-token continuation metrics (distinct/freq/run/period) are reported as
  diagnostics only; a period-p<=4 with <=2 mismatches is flagged for Lead review.
- **Semantics:** this compares the oNPU engine against the actual baseline engine (which itself
  uses fp16 prefill attention), not against an unreachable FP32 bit-basis; the FP32 reference is
  the scorer only.


## 9. Envelope calibration correction and A2/A3 re-anchoring (2026-11-10 19:30; verifier-verified)

The tier-2a envelope arm succeeded (`/tmp/minicpm/tf2/{fp32_tf16,env_tf16}.npz`, 16 teacher-forced
rows, same reference prefix; `inject_attn_rms=0.0019`, seed 20261110). The verifier recomputed
everything independently with `diagnostic_v2` math:

| measurement (16 rows, same prefix) | value |
|---|---|
| FP32 teacher-forced **control** vs durable reference | **bit-identical, d=0, ids match** (plumbing valid) |
| envelope step 0: d_max / d_mean / dNLL / KL / top1-flip | **2.2169 / 0.4320 / +0.1388 / 0.0487 / no flip** |
| envelope per-row 1..15: d_max range | 2.119 .. 3.024 |
| envelope per-row 1..15: d_mean range | 0.340 .. 0.582 |
| envelope per-row 1..15: dNLL range | -0.461 .. +0.438 |
| envelope per-row 1..15: KL range | 0.0159 .. 0.2168 |
| envelope maxima used for bands | d_max_max **3.0242**, d_mean_max **0.5819**, |dNLL|_max **0.4608**, KL_max **0.2168**, bias_max **0.8049** |
| FP16 arm row 0 (only valid row of the old capture) | d_max **2.4994**, d_mean **0.4668**, dNLL **+0.4162**, KL **0.1150**, 1 flip |
| row-0 ratios FP16 / envelope-row0 | 1.13x d_max, 1.08x d_mean, 3.0x dNLL, 2.4x KL |
| FP16 row-0 vs envelope maxima | within envelope band: d_max 2.50 <= 2*3.024+0.02; d_mean 0.467 <= 2*0.582+0.02; dNLL 0.416 <= 2*0.461+0.01; KL 0.115 <= 2*0.217+0.02 |

**Correction (transparent):** the earlier absolute guard `BUG if d0_max > 1.0` was below the
measured fp16-noise floor - ordinary fp16-class noise alone moves step-0 logits by ~2.2. It is
**withdrawn**. The revised A2/A3 bands are envelope-relative as originally intended:
- **NOISE band**: candidate metric <= `2 x envelope_max` + slack, per metric
  (d_max/d_step0: 2x3.024+0.02 = **6.07**; d_mean/median: 2x0.582+0.02 = **1.18**;
  |dNLL|: 2x0.461+0.01 = **0.932**; KL: 2x0.217+0.02 = **0.454**; bias: 2x0.805+0.02 = **1.63**).
- **BUG guard** is now envelope-relative: only `metric > max(5 x envelope_max, 10.0 logits)` for
  d/dNLL/KL/bias or a non-deterministic repeat counts as BUG; anything above the NOISE band but
  below that is **GREY** (review), never auto-BUG.
- Band derivation uses the **control/envelope arm only** (factor 2 was already pre-registered);
  the FP16 row-0 value was known but did not set the factor. For the full 64-token gate the
  envelope must be recomputed at 64 rows so both sides use the same token count.
**Status:** FP16 row 0 is **NOISE-CONSISTENT** under the calibrated bands; the earlier "A2 BUG"
wording is withdrawn. **A3 corrected 16-token re-run (19:29) is GREY, not pass:** teacher restart
validated (forced ids == ref[:16] on both trials), but rows 1..15 show same-prefix drift far above
the iid-noise envelope - aggregate d_max 13.23, median_d 7.58, mean dNLL **2.84 nats** (per-row
+1.4..+8.35), mean KL 2.11, bias 3.40; row 0 remains 2.50/0.467/+0.416/0.115. All metrics exceed
the 2x-envelope bands, while staying below the envelope-relative BUG guard (d_max < max(5x env,
10)=15.1; |dNLL| < 10) -> **GREY (review)**. Interpretation: this is systematic same-prefix
distribution drift, larger than the per-call iid envelope proxy; it may be legitimate cumulative
fp16 rounding (envelope is iid, rounding is systematic) or a quality problem - the competitor-
parity band vs RKLLM (which also uses fp16 prefill attention) and the CPU-emulated-fp16 control
decide. Do not call A3 passed; do not classify BUG. A1 (dump) still blocked; A4 determinism (two
captures) not yet run at 16 tokens; A6/A7 unchanged. For the full gate, recompute the envelope at
64 rows and run two 64-token FP16 captures. No classification/new reference recorded.

## 10. Free-run attractor, new-reference and soak policy (verifier decision, 2026-11-10 19:30)

Inputs: the corrected free-run FP16 continuation is degenerate (periodic token attractor), while
the teacher-forced logit motion at the only valid step is inside the legitimate-noise envelope and
the device stages are certified correct. Decision:

1. **A free-run attractor under a noise-class perturbation must NOT be minted as the new quality
   reference.** The reference is the artifact the soak gate asserts as expected output; minting a
   repetitive sequence would encode a likely quality defect as "expected" and make the ids gate
   meaningless for quality. Ids stay diagnostics-only under the authorized basis.
2. **The lever therefore stays PROVISIONAL on quality.** Its logits-gate status (A1-A7) may be
   reported as the technical quality criterion, but no `new-reference-fp16-attn.json` and no
   quality-parity claim until a reference-quality free-run exists (or the Lead explicitly accepts
   a documented-degenerate artifact; see 3). The competitor-parity protocol
   (`PARITY_PROTOCOL.md`) is now decisive for benchmark.md: run oNPU-fp16 and RKLLM W8A8 on the
   same prompts and compare each engine's own continuation NLL under FP32. If RKLLM's continuation
   is normal and oNPU's is degenerate, the parity band will (correctly) fail and the lever is not
   quality-qualified; if both engines behave similarly, record the differential honestly with the
   degeneracy diagnostics and do not present repetitive samples as normal prose.
3. **`--ids-ref` cannot be built from teacher-forced rows.** The soak gate compares free-running
   generated_ids from normal runs; teacher-forced rows are not generated ids. If the Lead needs a
   speed-only soak, the only defensible option is to record the build's own actual ids as a
   **deterministic-output fingerprint** (not a quality reference), explicitly labelled
   "speed/determinism soak; quality not claimed; reference tail is a periodic attractor", and gate
   only speed/determinism/temperature; the verifier will not call that quality parity. Alternatively
   do not soak this lever until a non-degenerate free-run exists.
4. **Recommended path:** treat free-run ids strictly as diagnostics; use the v2.1 teacher-forced
   logits gate (A1-A7, envelope-calibrated) for the precision claim and the competitor-parity NLL
   band for benchmark.md; keep prefill speed numbers provisional until both pass. This is the
   honest reading of "bit-exact FP32 is off the table" without laundering a degenerate sample into
   a reference.

## 11. Precision-fork controls and decision rule (2026-11-10 19:52)

**Verified control results** (Lead artifacts; independently recomputed by the verifier):
- **FLAGOFF TF** (same debug tree, flag off, teacher-forced): 16/16 rows **bit-identical** to the
  durable reference -> tree/teacher/determinism clean.
- **FP32 + injected-noise free-run** (`DBG-NOISE-FREERUN`, 64 tokens): generated ids **64/64
  identical to the reference** -> the iid envelope alone does not produce the attractor; the
  systematic component of fp16 rounding is required. This strengthens §10: the free-run attractor
  is **not** mere trajectory sensitivity (iid noise at the declared scale leaves the reference
  trajectory intact for 64 tokens); it is a systematic-precision effect.
- **CPU_EMU free-run** (intended fp16 math on CPU ops): degenerate too, but a different trajectory;
  its first token matches the reference while the NPU arm flips at token 0. So precision-class is
  sufficient to explain the degeneracy (an NPU-side effect H2 is not required), but it does **not
  prove** the NPU chain equals intended fp16 math.
- Reproducibility: three independent computations (verifier `diagnostic_v2`, stream-diag, npu-fuse
  `compare_tf_triptych.py`) agree on A3: d_max_max 13.2264, median 7.5765, mean dNLL +2.8367,
  mean KL 2.1109, 12/16 top-1 flips; FP16 row 0 is deterministic across captures; FLAGOFF is
  bit-identical.

**Open implementation-vs-intended check (one hardware command, pending):** CPU_EMU teacher-forced
on the same reference prefix vs the corrected FP16 TF capture.
- teacher ids: `verify/ref/ref_ids16.json` (sha256 `110cdb2d...`; equals durable ref ids[:16]);
- capture: `JIT=0 taskset -c 4-7 capture_logits.py --tree /home/orangepi/tg-debug-fixes
  --checkpoint <MiniCPM3 ckpt> --input <minicpm3-4b.tokens> --tokens 16
  --teacher-force verify/ref/ref_ids16.json --out /tmp/minicpm/tf3/cpuemu_tf16.npz --report <...>
  <WIN_ENV> --extra-env ONPU_ATTN_FP16_NPU=1 --extra-env ONPU_ATTN_CPU_EMU=1`;
- compare: `diagnostic_v2.py --compare-captures /tmp/minicpm/tf3/cpuemu_tf16.npz
  /tmp/minicpm/tf2/fp16_tf16.npz --json-out /tmp/minicpm/tf3/cpuemu_vs_fp16.json`.
- pre-registered **diagnostic** class (not an acceptance criterion): **FAITHFUL-CLASS** iff
  aggregate d_max <= 0.5 logits AND |mean dNLL| <= 0.05 nats AND top-1 agreement >= 75% of rows
  (12/16); otherwise **REVIEW**.

**Decision table (recorded before the check):**
1. **FAITHFUL-CLASS** (NPU chain matches intended fp16 math) -> the GREY A3 is
   precision-limited, not an implementation defect; lever = **speed-positive / quality-not-parity**
   on the authorized basis. Fork: (a) accept precision-limited status, or (b) one precision-oriented
   fix (e.g. double-fp16 expansion LHS, which removes 1.2e-4 of the 2.7e-4 block-0 error at ~+54 ms
   NPU) only if competitor parity fails. No quality reference / quality soak in either case (§10).
2. **REVIEW** (NPU plans add systematic error beyond intended fp16 rounding) -> one more
   precision-oriented wiring fix attempt is warranted before calling the lever precision-limited.
3. **Competitor parity vs RKLLM** (separate 0.05-nat NLL band) stays decisive for benchmark.md:
   faithful + parity pass -> parity claim with documented degeneracy diagnostics; parity fail ->
   do not claim quality parity; fallback/hybrid or precision-fix decision.

## 12. Competitor-parity quality record and lever status (2026-11-10 20:10, verified)

Parity artifacts `/tmp/minicpm/parity` (Lead's parity_engine2; prompt `r1_wikitext`, 128-token
continuation, from `verify/parity/parity_prompts.json`). Verified by the verifier from the raw files:

| engine | ids (128) | distinct | max freq | max run | attractor | TTFT |
|---|---:|---:|---:|---:|---|---:|
| oNPU FP16 build | 128 | **4** | 123 (96.1%) | **123** | **period-1, 0 mismatches** | **1333.2 ms** |
| RKLLM W8A8 | 128 | 36 | 18 (14.1%) | 2 | none (period-8, 53 mism.) | - |

Both start with token 1496; oNPU degenerates to a repeated single token while RKLLM produces
coherent English prose (" The Doctor " of the television series Doctor Who ...). => **competitor
parity FAILS on quality** while the speed result stands. Note: the formal 0.05-nat paired-NLL band
was not run to completion (it needs FP32 32-token teacher-forced captures for both engines); the
qualitative divergence at r1 is decisive for the quality wording (r2 still in flight). The RKLLM
generator initially collected 129 ids because the FINISH callback repeated the final token - the
verifier fixed the source (sha256 `458be513...`), and all statistics above use the first 128 ids;
the formal scorer truncates to the protocol window anyway. **r2_wikitext completes the pair (Lead, 20:12):** oNPU 128 ids, distinct **4**, max run **123**,
identical head `[1496,59320,72,72,72,73440,...]` -> the period-1 attractor is prompt-independent;
RKLLM r2 128 ids, distinct **14**, max run **1**, no single-token attractor (text is repetitive
phrasing - "The poems from the period are ..." - but structurally coherent). The r1 pair remains
decisive; r2 corroborates both the oNPU failure and the competitor's non-degeneracy.

**Status: speed-positive / quality-not-parity. GO on speed, NO-GO on quality parity.** Do not ship
as parity; do not mint a new reference; do not run the soak as a quality reference. The verifier
accepts npu-fuse's recommendation to **close the lever**: keep the measured speed result documented,
revert to the shipped exact-FP32 attention, and pursue the bit-exact prefill margins (QUANT_REUSE
-11 ms; VALUE_ROWMAJOR/INT8_ROW_FOLD ~-35 ms; row-paired attention kernel -95 ms) and/or host-side
targets. The double-fp16 expansion LHS fix is a low-ceiling option only if the Lead reopens quality
work; the CPU_EMU teacher-forced capture stays documentation-only. Cross-record:
`wiring/gate/debug/FINAL_VERDICT_task26.md` sha256 `9975c958...` (updated from `a4c1c377...` by
appending the verifier-approved wording section and the RKLLM 129-id generator note; no data/stat
changed); the QUALIFICATION v2 quality
criterion is **superseded on quality** - the FP16 lever meets neither the envelope-calibrated A3
(GREY) nor competitor parity (degenerate). Frozen tree untouched, 12/12; no classification or
reference minted from the FP16 build.


## 13. FINAL CLOSURE (2026-11-10 20:15) - TASK-29 CLOSED

The Lead has confirmed the close and committed the final docs (`~/oNPU` commit `3ecfbfb`:
`benchmark.md` MiniCPM3-prefill CUT record, `progress.md` §10, and the attn-npu
`wiring/merged/MANIFEST.md` status CLOSED/CUT; the 12-file FP16 patch set stays default-OFF as a
documented provable-negative). **No formal 0.05-nat NLL band is required** - the r1 qualitative
divergence (and r2 corroboration) is decisive; the 32-token scoring captures are skipped. The
verifier-side authoritative gate files are hereby FINAL: `QUALIFICATION.md`,
`QUALITY_STATUS_20261110.md`, `FIX_GATE_v2_1_AMENDMENT.md` (this document), plus the evidence
artifacts (`FINAL_VERDICT_task26.md` sha `9975c958...`, `FINAL_STAGE_ANSWER.md`, parity captures,
`ref/ref_fp32.norm.npz`, `ref/ref_ids16.json`). **Record: speed-positive / quality-not-parity;
GO on speed, NO-GO on quality; lever closed; exact-FP32 attention retained; no reference or
quality soak minted.** Task-29 closed; no further changes to the gate files.
