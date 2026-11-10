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
