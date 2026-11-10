# FP16 NPU attention — quality-gate status at session end (2026-11-10 18:06)

## Captured
- Reference (FP32 exact attention, `tg-exp-stream`, WIN_ENV): **SUCCESS**.
  `/tmp/minicpm/gate2/ref_fp32.npz` = 128 rows (warmup+measured; capture script was
  the pre-fix revision). Halves bit-identical -> normalized with
  `normalize_capture.py` to `ref_fp32.norm.npz` (64 rows, ids from the measured
  trial) = `afdc0ff8…`; ids reproduce the recorded reference exactly
  `[59320, 0, 1345, 28191, …]`.
- FP16 arm #1 (PACK_CHECK=1): **failed** with `AssertionError: usage of device CPU
  disallowed` (the debug `ONPU_MLA_NPU_PACK_CHECK` calls `.numpy()` inside the JIT
  worker, where device use is disallowed) -> PACK_CHECK must be used only on a
  non-JIT/eager path, or the check moved outside the worker. No npz.
- FP16 arm #2 (no PACK_CHECK): ran (prefill submits 1182, native replay) and
  reported a completed warmup trial; the measured trial was still executing
  (JIT=0 eager decode ~0.17 tok/s = ~6 min) when the window closed. No npz.

## CRITICAL QUALITY RED FLAG
The FP16 build's 64-token greedy output is **degenerate**:
`[1544, 59324, 73440, 73440, 1217, 73440, 73440, 1217, 73440, 1217, …]`
(repetition of 73440/1217 after token 2) versus the FP32 reference
`[59320, 0, 1345, 28191, 1377, 1358, 2017, …]`. A changed first token alone would
be fp16 noise; a degenerate repetitive sequence points at an **implementation bug**
in the FP16 attention path (most likely an operand/layout/softmax-mask issue in the
unabsorbed expansion/QK/PV chain), not ordinary fp16 rounding.

Therefore: **the FP16 NPU attention speed result (prefill TTFT 1289.2 / 1305.4 /
1319.7 ms vs RKLLM 1462.5 ms, baseline 1697.3) is measured and reproducible but
PROVISIONAL — the quality gate has NOT passed and must be treated as failed
pending a fix.** Do not claim MiniCPM3 prefill parity on this basis yet.

## Next steps (next session)
1. Debug the FP16 attention path: verify (a) k_nope/v expansion orientation vs
   `attn_k_b`/`attn_v_b` semantics, (b) the head-major q/K layouts and the row-major
   grouped ABI n/k assignment (QK n=128,k=96; PV n=64,k=128), (c) the softmax mask
   (`end=start+row+1`) and the `-inf`/tail handling, (d) the output unpack ordering
   `(h*64+d)` consumed by `attn_output`. Cheap discriminator: compare the 64-token
   ids of an FP16 build with `ONPU_ATTN_FP16_NPU_SKIP_LAYERS` set to all-but-one
   blocks (tier-2 tooling, staged) — if the degenerate behaviour disappears the bug
   is local; also run the FP32 capture with injected N(0,1.9e-3) noise to confirm
   that pure fp16 noise does NOT produce this sequence.
2. Fix `capture_logits.py` usage for PACK_CHECK (do not enable it on a JIT path) and
   finish the two-capture determinism + v2 gate.
3. Only if v2 says NOISE-CONSISTENT on the reference prompt and 3 held-out prompts:
   record the new reference and run the `--ids-ref` soak.
4. Bit-exact fallback if the FP16 path cannot be fixed: `ONPU_PREFILL_QUANT_REUSE`
   (-11 ms) + `ONPU_MLA_VALUE_ROWMAJOR`/`ONPU_INT8_ROW_FOLD` (~-35 ms) +
   row-paired attention kernel (-95 ms, `../attn3/`) -> prefill ~1554 ms, still
   ~6% behind RKLLM 1461.6, so the FP16 path (once correct) remains the only
   measured route to a prefill win.

## Gate-state update (2026-11-10 18:15, after verifier diagnostics)
- **Reference arm is valid and REUSABLE** (no recapture needed next session):
  `ref_fp32.npz` sha256 `949ea352…` (128 rows, finite, ids exactly the recorded
  reference), warmup/measured halves bit-identical; `ref_fp32.norm.npz`
  `afdc0ff8…` = last 64 rows, 64 rows, ids from the measured trial.
- **PACK_CHECK protocol corrected (my earlier recipe was wrong):**
  `ONPU_MLA_NPU_PACK_CHECK=1` calls `.numpy()` inside JIT/replay graph construction
  -> `AssertionError: usage of device CPU disallowed`. It must NEVER be enabled on
  a captured/JIT/native-replay run. Boundedness is covered instead by the offline
  `test_pack_outputs_all_finite`, a post-hoc `np.isfinite(logits).all()` scan of
  every capture, and optionally a separate eager probe (`ONPU_REPLAY_NATIVE_FROM=0`).
  Next FP16 captures run WITHOUT PACK_CHECK.
- **Canonical validation PASSED** (`WINDOW_CLOSED=1 logs/run_canonical_validation.sh`):
  41 passed, 5 skipped, 23 subtests, `pytest_rc 0`; binding log
  `analysis/minicpm3/prefill/attn-npu/wiring/stream/logs/tests.log` with
  `tree_digest 1849f8c9…`, test file `fcd7b06a…` (16,637 B); host pack bench
  3.859 ms/layer = 239.3 ms/prefill. The updated canonical test file is therefore
  cleared for the NEXT mint (a fix will re-manifest anyway); the CURRENT frozen
  12-file set stays exactly as measured (test file `f457bf81…`).
- **Degenerate ids confirmed implementation-bug-class** (period-3 attractor after
  token 2 vs normal reference) — no reference is recorded and no soak is run until
  a fixed build passes v2 NOISE-CONSISTENT on the reference prompt + 3 held-out
  prompts. v2 will first be run as a *diagnostic* on the fixed build's two valid
  FP16 captures (expected: BUG-class magnitude / D3 m[0]) before any acceptance.

---

# v2 runner, preconditions and soak prep (task-29, prepared 2026-11-10 18:31)

All artifacts are in `analysis/minicpm3/prefill/attn-npu/verify/`. Nothing below runs assembly
or hardware by itself; the Lead/verifier runs it only with the window closed and clocks pinned.

## A. Preconditions (runner enforces; also list for manual runs)
1. Lead posts "window closed"; `/home/orangepi/oNPU/.hw-lock` absent; box single-owner.
2. Clocks pinned: CPU6 scaling_cur_freq == **2256000**, `/sys/class/devfreq/fdab0000.npu/min_freq`
   == **1000000000** (else `sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh`).
3. **Reference capture (durable):** `verify/ref/ref_fp32.norm.npz`, sha256
   **`afdc0ff83486af683cc1e06865b936d5382976d0edf31a1a58a17258e1896cb6`**, logits (64, 73448)
   float32, ids = the recorded reference `[59320,0,1345,28191,...]`. Copy of
   `/tmp/minicpm/gate2/ref_fp32.norm.npz` (the /tmp copy is fallback only).
   **S0-regeneration if the durable file is lost:** re-capture the FP32 arm on hardware -
   `capture_logits.py --tree /home/orangepi/tg-exp-stream --checkpoint <MiniCPM3 ckpt>
   --input <minicpm3-4b.tokens> --tokens 64 --out /tmp/ref.npz --report /tmp/ref.report.json`
   with the WIN_ENV pair list (no `ONPU_ATTN_FP16_NPU`), then `normalize_capture.py` if 128 rows.
   Require ids exactly `[59320,0,1345,28191,1377,1358,2017,...]`; if sha differs, record the new
   sha + provenance and update `REF_SHA` in the runner - never silently accept a different ref.
4. **`FIX_MANIFEST`:** re-issued manifest.json carrying the fixed tree's 12 file hashes
   (the fixed build's kernel hashes change; the runner verifies the tree against this manifest,
   nothing is hardcoded). Record its sha256 in the capture log.
5. Tool hashes: `capture_logits.py a87ef7d9...`, `normalize_capture.py fd01dfe9...`,
   `quality_harness.py f9d6a3fe...`, `diagnostic_v2.py` hash logged per run.
6. Capture settings: two FP16 arms, `JIT=0`, `taskset -c 4-7`, `--tokens 64`, measured trial only,
   WIN_ENV (verbatim from the gate bundle) + `--extra-env ONPU_ATTN_FP16_NPU=1`, **NO
   `ONPU_MLA_NPU_PACK_CHECK`** (eager-only: in-graph `.numpy()` trips tinygrad ALLOW_DEVICE_USAGE),
   fresh `OUT` directory.

## B. Commands (two-capture determinism + both diagnostics)
```
WINDOW_CLOSED=1 FIXED_TREE=/home/orangepi/<fixed-fp16-build-tree> \
FIX_MANIFEST=/home/orangepi/oNPU/analysis/minicpm3/prefill/attn-npu/wiring/merged/<reissued>.json \
OUT=/tmp/minicpm/fixgate-$(date +%Y%m%d-%H%M%S) \
/home/orangepi/oNPU/analysis/minicpm3/prefill/attn-npu/verify/run_fix_gate_captures.sh
# + HELDOUT=1 for the 3 pre-registered held-out prompts (6 extra captures, ~30-60 min)
```
What it does: guards (window/lock/OUT/clock/tool hashes/tree-vs-manifest) -> records provenance
and tree-file sha256 -> two FP16 captures (`fp16_1.npz`, `fp16_2.npz`, shape 64, npz sha256) ->
`diagnostic_v2.py` (independent, task-29 D) + `quality_harness.py --v2 --repeat` (shipped) ->
prints both RCs (0=NOISE, 2=GREY, 1=BUG) and writes `diagnostic_v2.json` / `quality-gate.json`.
Acceptance is FIX_GATE.md S1-S7, not the RC alone (RC includes structure health in the
independent script; S1/S5/S6 are checked from their own artifacts).

## C. Independent numpy cross-check (task-29 D)
`verify/diagnostic_v2.py` recomputes every classification number from raw logits with its own
code (no import of `quality_harness.py`): per step d_max/d_mean, ref top1/top2 margin,
flip flags + flip margins, ΔNLL at ref top-1, KL(ref||fp16), systematic bias, safe-step fraction,
prefill-row vs decode-median localisation, top-1 agreement/flips, ids equality (informational),
and two-capture determinism. It also re-derives structure metrics for FIX_GATE S2 and, with
`--harness-json quality-gate.json`, prints a field-by-field MATCH/DIFF table against the shipped
harness. Exit: 0 NOISE-CONSISTENT (+structure healthy), 2 GREY, 1 BUG, 3 usage. **Any disagreement
with the shipped harness must be reconciled before the Lead acts.** Recorded numbers to compare
against (Lead's measured arms, provisional):
- FP16 candidate prefill TTFT: 1289.2 / 1305.4 / 1319.7 ms, **median 1305.4** (CLEAN-C1 /
  CLEANED-CONFIRM / PAIRED-C2; oNPU baseline 1697.3); decode 6.02 tok/s; prefill submits 1180.
- local RKLLM same session: 1440.1 / 1462.5 / 1579.1 ms, **median 1462.5**.
- capture npz shape/ids: logits (64, 73448) float32; FP32-reference ids as recorded above.
These are timing/context references; the quality verdict comes only from FIX_GATE.

## D. Soak prep (task-29 C) - run only after FIX_GATE S1-S6 PASS and the new reference is minted
1. Mint `new-reference-fp16-attn.json` from a **normal (non-capture) run** of the fixed build:
   `{"generated_ids":[...64 ids...], "tree_sha256": <manifest hash>, "manifest_sha256": ...,
   "env": {...,"ONPU_ATTN_FP16_NPU":"1"}, "capture": {"diagnostic_v2_sha256":..., "quality_gate_sha256":...},
   "prefill_ttft_ms": ...[observed], "source": "normal non-capture run"}`.
2. Cold-start soak (55 C target; window closed, clocks pinned, prewarm):
```
python /home/orangepi/oNPU/scripts/run_soak_coldstart.py --recipe minicpm3 \
  --target-c 55 --pairs 3 --runs 3 --tokens 64 --prewarm \
  --tree /home/orangepi/<fixed-fp16-build-tree> \
  --env ONPU_ATTN_FP16_NPU=1 \
  --out /home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs/soak-minicpm3-fp16attn-v1
```
3. Gate it (ids reference override is mandatory; ids change under the authorized basis):
```
python /home/orangepi/oNPU/scripts/verify_soak_gates.py \
  <out>/soak.json --profile minicpm3 \
  --ids-ref /home/orangepi/oNPU/analysis/minicpm3/prefill/attn-npu/verify/new-reference-fp16-attn.json
```
4. **Record checklist** (so the final manifest/README update is mechanical): soak.json sha256 +
out path; per-pair temp_before/after + temp_gap (must be <=2 C) and trial_tps; onpu arm raw
trials (first_token_ms/prefill_tps/decode_tps/prefill_submits/decode_submits/clocks_before/
after/generated_ids); rkllm arm raw trials likewise; placement signature (fused_swiglu_ffn_blocks
62, cpu_mla_attention_blocks 62, cpu_mla_projection_blocks 62, cpu_norms 125, tile_columns 24384,
share_projection_weights true); checkpoint sha a7741eca..., prompt sha 045dee77..., tree/manifest
hashes, capture script/harness hashes, new-reference json sha256, the FIX_GATE diagnostic JSONs,
and the verifier gate verdict (PASS/FAIL lines). Sanity references: local RKLLM median TTFT
1462.5 ms (1440.1/1462.5/1579.1), provisional candidate median 1305.4 ms (1289.2/1305.4/1319.7),
decode 6.02 tok/s; the recorded pre-fix soak used the same 55 C / 3-pair protocol, so compare
paired medians, not pooled means.

## v2.1 AMENDMENT ACTIVE (2026-11-10 18:52) - teacher-forced gate supersedes free-running id criteria
The active post-fix acceptance is `FIX_GATE_v2_1_AMENDMENT.md` (sha256 `a670ec20...`): ids are
informational only; acceptance uses per-stage attention error on real operands (A1), step-0/
prefill logits on the identical prefix (A2), teacher-forced per-step logits with bands calibrated
by the tier-2a N(0,1.9e-3) injected-noise envelope (A3), determinism (A4), held-out prompts via
FP32-free-run-ref + FP16-teacher-forced (A6), Q4 unchanged (A7). The original `FIX_GATE.md` is
kept for the record with a banner; its S2/S4/S5 id-agreement criteria are superseded by the
independently verified margin table (step 0 margin 1.014; thin margins are mid/late; any flip
cascades the greedy trajectory).
**Runner command (v2.1):**
```
WINDOW_CLOSED=1 FIXED_TREE=/home/orangepi/<fixed-tree> FIX_MANIFEST=<reissued manifest.json> \
OUT=/tmp/minicpm/fixgate-$(date +%Y%m%d-%H%M%S) \
/home/orangepi/oNPU/analysis/minicpm3/prefill/attn-npu/verify/run_fix_gate_captures.sh
# HELDOUT=1 adds the A6 phase (3 prompts x FP32 free-run ref + FP16 teacher-forced)
# ENVELOPE_JSON=<path> reuses a precomputed envelope; otherwise the runner creates it from an
# injected FP32 teacher-forced capture (runtime injection, no tree edit)
```
It captures: envelope arm (1), FP16 free-run (1, A2/A5 diagnostics), FP16 teacher-forced x2
(A3/A4) -> `diagnostic_v2.py --ref ... --teacher-fp16 tf1 --teacher-repeat tf2 --envelope env.json`
-> `fix_gate_v2_1.json`; exit 0/2/1 = NOISE/GREY/BUG. `capture_logits.py` supports
`--teacher-force` and `--inject-attn-rms` (sha256 `2c5a32db...`); ref ids `ref/ref_ids.json`
(sha256 `dadb3420...`). Teacher-forced runtime: JIT=0 eager ~5.9 s/token -> ~6.3 min for 64
forced steps + prefill ~0.5 min (~7 min/arm); 4-token smoke first.

## Envelope calibration update (2026-11-10 19:30) - A2 re-anchored, no reference minted
The tier-2a envelope arm succeeded and the verifier repeated it independently: FP32 teacher-forced
control is bit-identical to the durable reference; the injected N(0,1.9e-3) envelope at step 0 is
d_max=2.2169, d_mean=0.4320, dNLL=+0.1388, KL=0.0487 (per-row maxima: 3.0242 / 0.5819 / 0.4608 /
0.2168). The FP16 arm's row 0 (2.4994 / 0.4668 / +0.4162 / 0.1150) is **within the 2x-envelope
band**, so **A2 is NOISE-CONSISTENT**; the earlier "A2 BUG" wording (absolute d0_max>1.0 guard)
was below the fp16-noise floor and is withdrawn. A3 awaits the corrected 16-token teacher-forced
re-run (first artifact rows 1-15 invalid - teacher list exhausted by the warmup trial); A1 dump is
still blocked. Free-run ids are diagnostics only; per verifier decision (`FIX_GATE_v2_1_AMENDMENT`
§10) a degenerate free-run is **not** minted as a new quality reference and the soak's `--ids-ref`
is not built from teacher-forced rows. The lever's quality remains provisional; competitor parity
(oNPU-fp16 vs RKLLM W8A8) is now decisive for benchmark.md.

### A3 corrected 16-token result (2026-11-10 19:29) - GREY, not pass
Teacher-forcing restart fix validated: the corrected `fp16_tf16.npz` forced ids equal ref[:16]
on both trials. Row 0 is NOISE-CONSISTENT (d_max 2.4994 / d_mean 0.4668 / dNLL +0.416 / KL 0.115
vs 2x-envelope bands 6.07 / 1.18 / 0.932 / 0.454). Rows 1..15 show much larger same-prefix drift:
aggregate d_max 13.23, median_d 7.58, mean dNLL 2.84 nats (per-row +1.4..+8.35), mean KL 2.11,
bias 3.40 -> all above the 2x-envelope bands but below the envelope-relative BUG guard =>
**GREY (review)**. Likely systematic cumulative fp16 rounding rather than the iid envelope proxy,
but not proven; competitor parity vs RKLLM + CPU-emulated-fp16 control decide. No pass, no
classification, no new reference; lever remains provisional.

### Block-0 expectation correction (2026-11-10 19:36)
Per `wiring/gate/debug/OFFLINE_BLOCK0_ANALYSIS.md` §5 (sha 5368c1e2...): explicit emulation of the
NPU rounding points on fp32 operands predicts block-0 context error **2.7e-4 rel** (c 1.2e-4, P
1.2e-4, v 2.1e-4); the earlier 5.8e-3 figure was reference-contaminated (offline recomputed c_kv
differs ~1% rms from the model's dumped operand). **A1's block-0 ~1e-3 band is unchanged and now
consistent with the prediction.** This confirms the A3 GREY drift is multi-step systematic
fp16-cache/hidden accumulation (quality/precision), not an O(1) stage bug - the iid envelope
under-bounds systematic rounding.

### Precision-fork controls (2026-11-10 19:52)
FLAGOFF TF bit-identical to the durable reference (16/16 rows); FP32+injected-noise free-run gives
ids 64/64 identical to the reference (iid noise alone does not cause the attractor -> systematic
fp16 rounding required; §10 policy now well-founded); CPU_EMU free-run also degenerates but with a
different trajectory and first token = reference (precision-class; NPU-side effect not required).
A3 reproduced three ways (d_max_max 13.2264, median 7.5765, mean dNLL +2.8367, mean KL 2.1109,
12/16 flips). Open check: CPU_EMU teacher-forced vs FP16 teacher-forced on the same 16-token
reference prefix (`ref/ref_ids16.json` sha 110cdb2d...); pre-registered diagnostic class
FAITHFUL-CLASS iff aggregate d_max <= 0.5, |mean dNLL| <= 0.05 nats, top-1 agreement >= 12/16, else
REVIEW. Faithful => precision-limited (speed-positive/quality-not-parity; optional double-fp16
expansion fix only if parity fails); REVIEW => one more precision-oriented wiring fix attempt.
Competitor parity remains decisive for quality wording. No classification/reference recorded.

### FINAL QUALITY RECORD (2026-11-10 20:10) - FP16 prefill lever CLOSED: speed-positive, quality-not-parity
Verified from `/tmp/minicpm/parity` (r1_wikitext, 128-token continuations): oNPU FP16 build has
4/128 distinct ids, max run 123, period-1 attractor (0 mismatches); RKLLM W8A8 on the same prompt
has 36/128 distinct, max run 2, no attractor, and coherent English prose. Speed: TTFT 1333.2 ms
(win intact). => competitor parity FAILS on quality. Root cause: inherent systematic fp16 rounding
accumulation in the intended math (device plans certified; FLAGOFF bit-identical; FP32+injected
noise free-run 64/64 reference ids = iid noise alone insufficient; CPU_EMU also degenerates;
block-0 rounding-point emulation 2.7e-4). Decision: close the lever - document the speed result,
revert to exact-FP32 attention, pursue bit-exact prefill margins; do NOT mint a reference or soak
the FP16 build as quality. `FINAL_VERDICT_task26.md` sha a4c1c377...; amendment §12.

### Post-verdict artifact updates (2026-11-10 20:10)
`FINAL_VERDICT_task26.md` new sha256 `9975c958...` (verifier-approved wording appended + RKLLM
129-id generator note; no data changed). r2_wikitext oNPU reproduces the identical failure (both
warmup trials: 128 ids, distinct 4, max run 123, same head `[1496,59320,72,72,72,73440,...]`), so
the period-1 attractor is prompt-independent; r2 RKLLM was pending at close, leaving r1 as the
decisive parity result with r2 corroborating the oNPU failure.

### TASK-29 CLOSED - FINAL RECORD (2026-11-10 20:15)
Lead confirmed the close and committed final docs (`~/oNPU` commit `3ecfbfb`: benchmark.md
MiniCPM3-prefill CUT record, progress.md §10, MANIFEST CLOSED/CUT; patch set default-OFF as a
documented provable-negative). Full r2 pair measured: oNPU 4 distinct/128, max run 123, period-1
attractor (prompt-independent); RKLLM r2 14 distinct/128, max run 1, no attractor (repetitive but
coherent prose). r1 pair remains decisive; r2 corroborates. No formal 0.05-nat NLL band (skipped by
Lead decision - qualitative divergence decisive). **FINAL: speed-positive / quality-not-parity;
lever closed; exact-FP32 attention retained; no reference or quality soak minted.** The verifier
gate files (QUALIFICATION.md, QUALITY_STATUS_20261110.md, FIX_GATE_v2_1_AMENDMENT.md) are FINAL;
no further changes. Task-29 closed.
