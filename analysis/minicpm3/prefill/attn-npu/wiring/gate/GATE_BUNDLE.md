# Quality-gate capture bundle — MLA FP16 NPU-attention prefill (verifier v2 gate §3.6)

Owner: npu-fuse. For the Lead (hardware) and verifier (gate). **Run only after "window closed".**
Manifest of record: `../merged/MANIFEST.md` (status MEASURED). This bundle is the data hand-off the
verifier requested in `verify/QUALIFICATION.md` §3.6.

## Arms and exact env (apples-to-apples: identical except the one flag)

| arm | tree | FP16 flag | PACK_CHECK | notes |
|---|---|---|---|---|
| FP32 reference | `/home/orangepi/tg-exp-stream` | unset | no | current verified stack, exact FP32 CPU attention |
| FP16 candidate #1 | `/home/orangepi/tg-exp-attnnpu` (cleaned) | `ONPU_ATTN_FP16_NPU=1` | `ONPU_MLA_NPU_PACK_CHECK=1` | first capture also serves the ABI-10 boundedness smoke |
| FP16 candidate #2 | same | `ONPU_ATTN_FP16_NPU=1` | no | determinism repeat |

Both arms get the identical hardware-arm env from `scripts/probe_prefill_deepk_ab.sh` `WIN_ENV`
(embedded verbatim in `run_gate_captures.sh`; includes `ONPU_MLA_FUSED_ATTN=1`,
`ONPU_MLA_FUSED_QUERY=1`, `ONPU_MLA_QK_SOFTMAX=1`, `ONPU_MLA_HEAD_BLOCK=4`,
`ONPU_MLA_PROJ_BLOCKED=1`, merge/domain/pool flags, `ONPU_BENCHMARK_CHECKPOINT_SHA256=…`).
Capture protocol: `capture_logits.py`, JIT=0 eager greedy hook (no native-replay npz by design),
`--tokens 64`, prompt = the 128-token MiniCPM3 file below.

## Inputs / provenance
- checkpoint: `/home/orangepi/vlm-bench/baseline-20261021/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf` (4,331,350,208 B; `ONPU_BENCHMARK_CHECKPOINT_SHA256=a7741eca9cf158d51c7a55da432b0609382b16fe9134aa7e1308f09784f56215`)
- prompt tokens: `/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens` (646 B, sha256 `045dee778d566ed85cf95ddce32744d9eb847a3167e8e4f7c9ae1a259c865d47`)
- capture script: `verify/capture_logits.py` sha256 **`a87ef7d92943d93b4cec02fe5487db27eb91b9a8e198f5eaad5e3d0064dd8599`** (commit `cd25527`; hash lineage `254eb78f…` -> `0d48850d…` -> `a87ef7d9…`)
- gate script: `verify/quality_harness.py` sha256 `f9d6a3fec6af88c23f317321bbc9af95b48d8d9c95f98371b02364e318e502e9`
- normalize helper (option-a for a pre-fix reference npz): `verify/normalize_capture.py` sha256 `fd01dfe95bd152805aac650b00ec1f023c86d5338469733cedb27bcd47bec9d0` — requires `rows == 2*tokens` and bit-identical warmup/measured halves; writes the last `--tokens` rows + measured-trial ids; prints input/output sha256; rc 2 if the halves differ (then rerun the arm with `a87ef7d9…`). Command: `python verify/normalize_capture.py --npz <ref.npz> --report <ref.report.json> --tokens 64 --out <ref.norm.npz>`
- candidate build: the 12-file clean set in `../merged/MANIFEST.md`; the cleaned tree differs from the
  1289.2 ms measured build only by the two behaviour-neutral debug strips
  (`../merged/debug-strip-attn.diff`, `../merged/debug-strip-ops.diff`); Lead confirmation arm pending.
- reference-arm pin (log-only, recorded by the script; not a refusal guard — `tg-exp-stream` is the
  verified FP32 stack): `model.py 4d1acc97…`, `rockchip_mla_attention.py 6c6ddbe0…`,
  `rockchip.py 9a99f3f6…`, `ops_rockchip.py 18c04c1f…`, `rockchip_replay.py 29a5a701…`,
  `benchmark_inference.py 117b465f…`; the FP16 wiring files
  (`tinygrad/llm/kernels/rockchip_mla_npu_attn.py`, `tinygrad/runtime/support/rockchip_mla_npu_pack.py`)
  must be **absent** in the reference tree (asserted in the log) — that is what makes the arm the exact
  FP32 baseline rather than a partial wiring.

## Commands
Copy-paste script: `./run_gate_captures.sh` (writes `/tmp/minicpm3-gate/{ref_fp32,fp16,fp16b}.npz`
+ reports; override `OUT=`). The four raw commands it runs:

```bash
PY=/home/orangepi/tinygrad/.venv/bin/python
V=/home/orangepi/oNPU/analysis/minicpm3/prefill/attn-npu/verify
# 1) FP32 reference
JIT=0 taskset -c 4-7 $PY $V/capture_logits.py --tree /home/orangepi/tg-exp-stream \
  --checkpoint <ckpt> --input <tokens> --tokens 64 --out /tmp/minicpm3-gate/ref_fp32.npz \
  --report /tmp/minicpm3-gate/ref_fp32.report.json <WIN_ENV as --extra-env pairs>
# 2) FP16 candidate #1 (boundedness smoke)
JIT=0 taskset -c 4-7 $PY $V/capture_logits.py --tree /home/orangepi/tg-exp-attnnpu \
  --checkpoint <ckpt> --input <tokens> --tokens 64 --out /tmp/minicpm3-gate/fp16.npz \
  --report /tmp/minicpm3-gate/fp16.report.json <WIN_ENV pairs> \
  --extra-env ONPU_ATTN_FP16_NPU=1 --extra-env ONPU_MLA_NPU_PACK_CHECK=1
# 3) FP16 candidate #2 (determinism)
... --out /tmp/minicpm3-gate/fp16b.npz <WIN_ENV pairs> --extra-env ONPU_ATTN_FP16_NPU=1
# 4) gate (verifier)
$PY $V/quality_harness.py --logits /tmp/minicpm3-gate/ref_fp32.npz /tmp/minicpm3-gate/fp16.npz \
  --v2 --repeat /tmp/minicpm3-gate/fp16b.npz --json-out /tmp/minicpm3-gate/quality-gate.json
```

## Expected result / evidence to compare (v2 gate, not v1)
- Both arms: 64 generated tokens from the 128-token prompt, context 512, same prompt/flags.
- **The FP16 arm's ids will differ and that is expected under the authorized basis.** The hardware
  first-token greedy flip is already known pre-capture: FP16 `[1544, 59324]` vs FP32 reference
  `[59320, 0]`. The v2 gate **does not require ids equality** (`ids_identical` is informational);
  the v1 "no top-1 flips" criterion is superseded because it fails by construction here.
- **Classification (fixed thresholds in `verify/QUALIFICATION.md` §3.2, pre-registered):**
  **BUG** (any of: `d_max > 1.0`; median `d > 0.30`; a flip at a step with reference margin
  `m > 1.0`; `bias > 1.0`; top-1 agreement `< 48/64`; repeat capture not bit-identical;
  `d[0] > 2*median(d[1:])` with `d[0] > 0.5`) → reject the lever, no new reference;
  **NOISE-CONSISTENT** (all of: `d_max <= 0.5`; median `d <= 0.15`; mean/max ΔNLL `<= 0.10/0.5`
  nats; every flip `m <= 0.5`; safe-step fraction `>= 0.90`; `bias <= 0.5`; top-1 agreement
  `>= 60/64`; mean KL `<= 0.01`) → proceed to held-out prompts + Q4 sim bound;
  **GREY** otherwise → run the tier-2 discriminators first (§3.3), not a quality judgement.
- **Decisive first-token test is D3:** report `m[0]` (reference top1−top2 margin at step 0) for the
  observed flip. `m[0] <= 0.5` = noise-consistent; `0.5 < m[0] <= 1.0` = GREY (tier 2); `m[0] > 1.0`
  = BUG. D1 = the two FP16 captures must be bit-identical, else BUG. D2 = magnitude thresholds
  above. D4/D5 = bias + prefill-row localization (`d[0]` vs median `d[1:]`).
- Offline expectation (simulation bound, not fitted to the ids): attention max error 1.9e-3
  (0.69 % RMS), downstream dynamic-INT8 codes ~1.2–1.8 % shifted by 1 LSB, propagated logit
  perturbation **O(0.1) sub-unit, not O(1)**. The classification decides, not these priors.
- Acceptance = NOISE-CONSISTENT on the reference prompt **AND** the same on 3 held-out 128-token
  prompts (per prompt: top-1 agreement ≥ 60/64, all flips `m <= 0.5`, `d_max <= 0.5`, mean ΔNLL
  ≤ 0.10) **AND** Q4 sim bound (attention max err / ref RMS ≤ 1.0 %; INT8 code mismatch ≤ 2 %)
  **AND** determinism. Then mint `new-reference-fp16-attn.json` from a normal (non-capture) FP16
  run; soak with `verify_soak_gates.py --profile minicpm3 --ids-ref <new reference>`.

## Run-integrity guards implemented in the script
- refuses unless `WINDOW_CLOSED=1` (rc 2) and refuses if `.hw-lock` exists (rc 1) — the header is not
  the only guard, `.hw-lock` is absent while the window is active;
- fresh `OUT` only: timestamped default (`/tmp/minicpm3-gate-<utcstamp>`), refuses a pre-existing
  non-empty `OUT` (rc 3) so stale npz cannot mix into a retry;
- **candidate-tree integrity check**: all 12 files must match `../merged/manifest.json` hashes, else
  refuses (rc 9) — any tree change after the verifier audit therefore requires a re-issued bundle;
- clock state recorded before / after-ref / after captures (`policy4/6 scaling_cur_freq`,
  `fdab0000.npu min_freq/cur_freq`, `dmc/cur_freq`) as pin evidence;
- produced npz sha256 recorded in `$OUT/capture.log`; all output tee'd to that log.

## Window-budget note
Three JIT=0 captures (ref + FP16 twice), each a full 128-token prefill + 64 greedy decode steps at
~14 GB RSS, run sequentially. If the window is tight, ref + ONE FP16 arm still allows classification
but skips the determinism check — the verdict would then be labelled
"NOISE-CONSISTENT (determinism unverified)" per the verifier. Two FP16 captures are preferred.

## Capture-harness fix and CURRENT STATUS (corrected 2026-11-10 17:40)
**The gate captures have NOT succeeded: there are no `.npz` files on disk yet.** The Lead's attempts
failed on two argument-form bugs:
1. `verify/capture_logits.py`'s `BENCH_FLAGS` defaulted to `--warmups 0`, which `benchmark_inference`
   rejects ("Need prompt, >=2 output tokens, warmup and measured runs, within context"). The verifier
   fixed this at 17:38 (default `--warmups 1`) — new capture-script hash
   **`0d48850d7977999828e4eabfcc5dc1167b3402749afefd3dcaded16a9e1a7a56`** (supersedes `254eb78f…`);
   `quality_harness.py` unchanged `f9d6a3fe…`.
2. The retry workaround passed `--benchmark-flag --warmups --benchmark-flag 1`, which argparse cannot
   parse (it needs `--benchmark-flag=--warmups` + `--benchmark-flag=1`, or nothing at all now that the
   default is fixed). Our `run_gate_captures.sh` no longer passes any warmups workaround (redundant with
   the fixed default) and is back at its audited hash `169d7df5…`.
**Second harness bug (found during the retry, fixed):** with a now-valid `--warmups 1`, the greedy hook
also fires during the **warmup** trial, so the old save path produced a `(2*tokens, vocab)` npz with
warmup-trial ids. Fixed in `verify/capture_logits.py` commit `cd25527` (keeps only the measured trial's
last `--tokens` rows and the non-warmup ids; self-tested synthetically): **current capture-script hash
`a87ef7d92943d93b4cec02fe5487db27eb91b9a8e198f5eaad5e3d0064dd8599`** (supersedes `0d48850d…`).
Consequence: the Lead's in-flight **reference** arm loaded the previous script, so
`/tmp/minicpm/gate2/ref_fp32.npz` may carry 128 rows (2×64); acceptable after normalization with
`verify/normalize_capture.py` (`fd01dfe9…`: bit-identical-halves check, last 64 rows + measured ids,
sha256s printed; rc 2 -> rerun) or the reference arm is re-run. **The FP16 arms must use `a87ef7d9…`.**

**Action:** re-run/finish the three captures with the current `capture_logits.py` (either the commands
below or `WINDOW_CLOSED=1 ./run_gate_captures.sh`). Classification is blocked until `ref_fp32.npz`,
`fp16*.npz` exist (hashed in the log) and the Lead confirms the actual names. Tier-2 debug edits are
pre-staged and verifier-audited (`tier2/STAGED_TIER2.md`), not applied to the frozen tree.
## Tier-2 diagnostics (pre-staged, NOT applied)
`tier2/STAGED_TIER2.md` + `tier2/files/` + `tier2/tier2{a,b}-*.diff` stage the two GREY-contingency
edits (`ONPU_ATTN_DEBUG_INJECT_RMS` on the FP32 fused attention output; `ONPU_ATTN_FP16_NPU_SKIP_LAYERS`
single-block CPU fallback). Env-unset = byte-identical to the FINAL set; the frozen tree is untouched.
Staged hashes: `rockchip_mla_attention.py c0a5b26c…`, `rockchip_mla_npu_attn.py b4317477…` (procedure +
budget in the tier-2 doc). They are applied only on a Lead/verifier GO after a GREY classification.

## Binding rule (verifier, accepted)
Any change to the captured files/env must be reflected in `../merged/MANIFEST.md`; the candidate tree
minted for the gate is the 12-file set in that manifest. If the Lead's confirmation arm changes any
tree file, this bundle is re-issued with new hashes before captures run.
