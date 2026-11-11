# task-26 FINAL VERDICT — FP16 NPU attention prefill lever (2026-11-10 20:10)

**Speed: WIN (reproducible). Quality: FAIL (precision-limited, no wiring bug). Verdict: GO on speed,
NO-GO on quality parity; do not ship as parity and do not mint a reference from it.**

## Competitor parity (decisive, Lead's parity_engine2, /tmp/minicpm/parity, prompt r1_wikitext, 128 tokens)
- oNPU FP16 build: ids uniq **4/128**, max run **123** (`[1496,59320,72,72,72,73440,73440,...]`),
  measured-trial TTFT 1333.2 ms.
- RKLLM W8A8 same prompt: ids uniq 36/128, max run 2, coherent English continuation
  (" The Doctor " of the television series Doctor Who ...").
=> the fp16 attention build degenerates while the W8A8 competitor produces normal prose: parity FAILS.

## Root cause (certified, not a wiring bug)
- Device plans: QK/PV 1e-7..2.6e-4, softmax pack bit-identical to shipped order, expansions/packs
  certified against real device stages (three independent passes).
- Operands: fp16-class vs checkpoint (LongRoPE-corrected): q_nope 2.1e-3, q_rope 4.0e-3, c_kv 1.0e-2,
  k_rope 8.0e-3.
- Block-0 exact rounding-point emulation: chain error **2.7e-4 rel** (c 1.2e-4, P 1.2e-4, v 2.1e-4);
  earlier 5.8e-3 was a reference artifact (~1% operand offset).
- Teacher-forced 16-row drift: d_max_max 13.23, mean dNLL +2.84, mean KL 2.11 (12/16 flips) vs
  injected-noise envelope 3.02 / +0.072 / 0.107 (1 flip). FP32+injected-noise free-run = 64/64
  reference ids => iid noise alone does not produce the attractor; the systematic component of fp16
  rounding (accumulated through cache/hidden states over 62 layers) is required.
- CPU_EMU (same intended fp16 math, CPU ops, no NPU plans) also degenerates => the lossiness is in
  the fp16 MATH, not NPU execution (pending the CPU_EMU teacher-forced same-prefix comparison for the
  final faithful-class classification).

## Options
1. **Close the lever** (recommended): keep the measured speed result documented as
   speed-positive/quality-failed; revert to the shipped exact-FP32 attention; pursue the bit-exact
   prefill levers (ONPU_PREFILL_QUANT_REUSE -11 ms, ONPU_MLA_VALUE_ROWMAJOR/ONPU_INT8_ROW_FOLD ~-35 ms,
   row-paired attention kernel -95 ms) and/or the host-side targets.
2. **One precision-improvement attempt** (only if the Lead wants it): double-fp16 expansion LHS
   (c_kv hi+lo) removes the largest single rounding source at ~+54 ms NPU prefill; P/v fp16 rounding
   remain (CNA FP16 plans) and dominate afterwards, so parity-grade gain is unlikely — expected to
   reduce TF drift but not proven to clear the quality bar.
3. Do not mint `new-reference-fp16-attn.json`; do not run the soak with the FP16 build as reference.

## Artifacts
`FINAL_STAGE_ANSWER.md` (minicpm-prefill, corrected band), `OFFLINE_BLOCK0_ANALYSIS.md`,
`HANDOFF_task26.md`, verifier QUALIFICATION §10-11, parity captures `/tmp/minicpm/parity/`.
Frozen tree untouched, 12/12; all experiments in throwaway copies.

## Final quality record wording (verifier-approved, commit 50adac9)
"MiniCPM3-4B FP16-attention prefill lever: **speed WIN** (TTFT 1333.2 ms in-session vs RKLLM
1462.5 ms), **quality NO-GO**. The authorized FP16 path degenerates on the competitor-parity prompt
(128-token continuation: 4 distinct tokens, max run 123, period-1 attractor) while RKLLM W8A8 produces
coherent prose (36 distinct, max run 2) on the same prompt; teacher-forced same-prefix logits drift
beyond the injected-noise envelope, device plans are certified correct, and an iid-noise control
preserves 64/64 reference ids — so the lossiness is inherent systematic fp16 rounding accumulation,
not a wiring/plan bug. The lever is closed; the shipped exact-FP32 attention is retained; no new
reference or quality soak was minted."

Notes: RKLLM generator emitted 129 ids for new_tokens=128 (FINISH callback repeat); stats use the
first 128 ids and the formal scorer truncates to the protocol window — verdict unchanged (fixed
generator sha `458be513…`). r2_wikitext was still in flight at close; r1 is decisive for the wording.
