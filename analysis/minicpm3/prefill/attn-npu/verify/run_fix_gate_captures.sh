#!/usr/bin/env bash
# task-29 v2.1 (amended 2026-11-10 18:52): teacher-forced fix-gate runner for a FIXED FP16 build.
# Acceptance = FIX_GATE_v2_1_AMENDMENT.md A1-A7. Free-running ids are informational only.
# Hardware: single-owner; window closed; clocks pinned. NO PACK_CHECK.
set -uo pipefail
REFUSE(){ echo "REFUSING: $*" >&2; exit "${2:-4}"; }
[ "${WINDOW_CLOSED:-0}" = "1" ] || REFUSE "set WINDOW_CLOSED=1 only after the Lead posts 'window closed'" 2
[ ! -e /home/orangepi/oNPU/.hw-lock ] || REFUSE "/home/orangepi/oNPU/.hw-lock exists (window active)" 1
[ -n "${FIXED_TREE:-}" ] || REFUSE "set FIXED_TREE=/home/orangepi/<fixed-fp16-build-tree>" 5
[ -n "${FIX_MANIFEST:-}" ] || REFUSE "set FIX_MANIFEST=<re-issued manifest.json with the fixed tree hashes>" 5
PY=/home/orangepi/tinygrad/.venv/bin/python
V=$(cd "$(dirname "$0")" && pwd)
OUT=${OUT:-/tmp/minicpm/fixgate-$(date +%Y%m%d-%H%M%S)}
if [ -e "$OUT" ] && [ -n "$(ls -A "$OUT" 2>/dev/null)" ]; then REFUSE "OUT=$OUT exists and is not empty (use a fresh OUT)" 3; fi
mkdir -p "$OUT"; LOG="$OUT/capture.log"; say(){ echo "$*" | tee -a "$LOG"; }

REF=${REF:-$V/ref/ref_fp32.norm.npz}
if [ ! -f "$REF" ]; then REF=/tmp/minicpm/gate2/ref_fp32.norm.npz; fi
REF_SHA=afdc0ff83486af683cc1e06865b936d5382976d0edf31a1a58a17258e1896cb6
CAP_SHA=b96b48858e39fac916f5dbbce620fe7d0c9eaf1ca594c039e24c8ca6bdadd042
NORM_SHA=fd01dfe95bd152805aac650b00ec1f023c86d5338469733cedb27bcd47bec9d0
[ -f "$REF" ] || REFUSE "reference capture missing (see QUALITY_STATUS v2 S0-regeneration)" 5
[ "$(sha256sum "$REF" | cut -d' ' -f1)" = "$REF_SHA" ] || REFUSE "reference sha256 mismatch (expected $REF_SHA)" 5
[ "$(sha256sum "$V/capture_logits.py" | cut -d' ' -f1)" = "$CAP_SHA" ] || REFUSE "capture_logits.py sha256 mismatch (expected $CAP_SHA)" 5
[ "$(sha256sum "$V/normalize_capture.py" | cut -d' ' -f1)" = "$NORM_SHA" ] || REFUSE "normalize_capture.py sha256 mismatch" 5
[ -f "$FIX_MANIFEST" ] || REFUSE "FIX_MANIFEST=$FIX_MANIFEST does not exist" 5
CPU6=$(cat /sys/devices/system/cpu/cpufreq/policy6/scaling_cur_freq 2>/dev/null || echo missing)
NPUMIN=$(cat /sys/class/devfreq/fdab0000.npu/min_freq 2>/dev/null || echo missing)
[ "$CPU6" = "2256000" ] || REFUSE "CPU6 not pinned (got $CPU6); run prepare_clocks_rk3588.sh" 6
[ "$NPUMIN" = "1000000000" ] || REFUSE "NPU min_freq not 1e9 (got $NPUMIN); pin clocks first" 6

CKPT=/home/orangepi/vlm-bench/baseline-20261021/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf
TOK=/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens
REF_TREE=/home/orangepi/tg-exp-stream
HEADOUT=$V/heldout
WIN_ENV=(
  ONPU_MLA_CAUSAL_WORK=1 ONPU_MLA_FUSED_SOFTMAX=1 ONPU_CPU_MLA_PROJECTION_POOL=1
  ONPU_SWIGLU_PREFILL_ROWS=4 ONPU_FFN_PACKED_UPLOAD=1 ONPU_INT8_NATURAL2304=1
  ONPU_INT8_SDK_PREFILL=0 ONPU_NPU_DOMAINS=3 ONPU_NPU_DOMAIN_BYTES=3221225472
  ONPU_CPU_TOKEN_INPUTS=1 ONPU_ZERO_PAD_VIEWS=1 ONPU_REPLAY_BORROW_OUTPUTS=1 ONPU_REPLAY_BORROW_BATCH=1
  ONPU_REPLAY_NATIVE_FROM=1 ONPU_REPLAY_NATIVE_FROM_LARGE=1 ONPU_INT8_DECODE_NARROW_CBUF=0
  ONPU_SWIGLU_K_SPLIT=0 ONPU_SHARED_HOST_POOL=0 ONPU_MERGE_SUBMITS=2 ONPU_REPLAY_FAST_VALID=1
  ONPU_BLOCK_DOMAIN_ORDER=1 ONPU_MLA_HEAD_BLOCK=4 ONPU_MLA_PROJ_BLOCKED=1 ONPU_MLA_QK_SOFTMAX=1
  ONPU_MLA_FUSED_ATTN=1 ONPU_MLA_FUSED_QUERY=1 ONPU_CPU_RMS_ALL_WIDTHS=1
  ONPU_HOST_REALIZE_NORM_WEIGHTS=1 ONPU_NORM_QUANT_DECODE=1 ONPU_FFN_GROUP_POOL_ALL=1
  ONPU_FFN_DOWN_MERGE=1 ONPU_CPU_RMS_ALL_ROWS=1 ONPU_CPU_DECODE_POOL=1 ONPU_HOST_POOL_WFE=1
  ONPU_DECODE_HOST_WFE=0 ONPU_EXP2_SCALE_BITS=1
  ONPU_BENCHMARK_CHECKPOINT_SHA256=a7741eca9cf158d51c7a55da432b0609382b16fe9134aa7e1308f09784f56215
)
EXTRA=(); for kv in "${WIN_ENV[@]}"; do EXTRA+=(--extra-env "$kv"); done

say "== fix-gate v2.1 captures start $(date -Is) =="
say "OUT=$OUT FIXED_TREE=$FIXED_TREE FIX_MANIFEST=$FIX_MANIFEST"
say "ref=$REF sha256=$REF_SHA capture_logits=$CAP_SHA"
say "diagnostic_v2=$(sha256sum "$V/diagnostic_v2.py"|cut -d' ' -f1) a1_check=$(sha256sum "$V/a1_check.py" 2>/dev/null|cut -d' ' -f1)"
say "FIX_MANIFEST sha256=$(sha256sum "$FIX_MANIFEST"|cut -d' ' -f1)"
# fixed-tree integrity against the re-issued manifest (no hardcoded fixed hashes)
"$PY" - "$FIXED_TREE" "$FIX_MANIFEST" <<'PYEOF' || REFUSE "fixed tree does not match FIX_MANIFEST (re-issue after any edit)" 9
import hashlib,json,sys
from pathlib import Path
tree=Path(sys.argv[1]); m=json.loads(Path(sys.argv[2]).read_text()); files=m.get("files",[])
if not files: print("MANIFEST has no files[] entries"); sys.exit(2)
bad=[]
for f in files:
    p=tree/f["file"]; got=hashlib.sha256(p.read_bytes()).hexdigest() if p.is_file() else None
    if got!=f["sha256"]: bad.append((f["file"],got,f["sha256"]))
if bad: print("TREE-INTEGRITY FAIL"); [print(" ",b) for b in bad]; sys.exit(9)
print(f"TREE-INTEGRITY OK ({len(files)}/{len(files)} files match manifest)")
PYEOF

# reference ids for teacher forcing (from the durable reference)
"$PY" - "$REF" "$OUT/ref_ids.json" <<'PYEOF' || REFUSE "could not export reference ids" 5
import json,sys,numpy as np
z=np.load(sys.argv[1]); ids=[int(v) for v in z["ids"]]
if len(ids)!=64: print(f"reference has {len(ids)} ids, expected 64"); sys.exit(2)
json.dump(ids, open(sys.argv[2],"w")); print("ref ids exported:", len(ids))
PYEOF

say "== FP32 teacher-forced control (must be BIT-IDENTICAL to the reference rows) =="
if ! JIT=0 taskset -c 4-7 "$PY" "$V/capture_logits.py" --tree "$REF_TREE" --checkpoint "$CKPT" \
     --input "$TOK" --tokens 64 --teacher-force "$OUT/ref_ids.json" \
     --out "$OUT/fp32_tf.npz" --report "$OUT/fp32_tf.report.json" "${EXTRA[@]}" 2>&1 | tee -a "$LOG"; then
  REFUSE "FP32 teacher-forced control capture failed" 7
fi
"$PY" "$V/diagnostic_v2.py" --ref "$REF" --teacher-fp16 "$OUT/fp32_tf.npz" --control \
  --json-out "$OUT/tf_control.json" 2>&1 | tee -a "$LOG" || REFUSE "teacher-forcing control FAILED (not bit-identical to ref): fix plumbing before trusting deltas" 8
say "== control PASS: teacher-forcing plumbing is bit-identical =="

capture(){ # out tag extra... (extra = --extra-env pairs / flags)
  local out=$1 tag=$2; shift 2
  say "== capture $tag -> $out"
  if ! JIT=0 taskset -c 4-7 "$PY" "$V/capture_logits.py" --tree "$FIXED_TREE" --checkpoint "$CKPT" \
       --input "$TOK" --tokens 64 --out "$out" --report "${out%.npz}.report.json" \
       "${EXTRA[@]}" --extra-env ONPU_ATTN_FP16_NPU=1 "$@" 2>&1 | tee -a "$LOG"; then
    REFUSE "capture $tag failed" 7
  fi
  "$PY" - "$out" <<'PYEOF' || REFUSE "capture $tag shape finite check failed" 7
import numpy as np,sys,hashlib
z=np.load(sys.argv[1]); lg=z["logits"]; raw=open(sys.argv[1],"rb").read()
print(f"  {sys.argv[1]}: logits {lg.shape} finite={bool(np.isfinite(lg).all())} sha256={hashlib.sha256(raw).hexdigest()}")
if lg.shape[0]!=64 or not np.isfinite(lg).all(): sys.exit(3)
PYEOF
}

# optional envelope: ENVELOPE_JSON provided, else create from an injected FP32 teacher-forced run
if [ -z "${ENVELOPE_JSON:-}" ]; then
  say "== envelope arm: FP32 + teacher-forced + injected N(0,1.9e-3) (runtime injection, no tree edit) =="
  if ! JIT=0 taskset -c 4-7 "$PY" "$V/capture_logits.py" --tree "$REF_TREE" --checkpoint "$CKPT" \
       --input "$TOK" --tokens 64 --teacher-force "$OUT/ref_ids.json" \
       --inject-attn-rms 1.9e-3 --inject-seed 20261110 \
       --out "$OUT/env_injected.npz" --report "$OUT/env_injected.report.json" "${EXTRA[@]}" 2>&1 | tee -a "$LOG"; then
    REFUSE "envelope capture failed" 7
  fi
  "$PY" "$V/diagnostic_v2.py" --ref "$REF" --envelope-from "$OUT/env_injected.npz" \
    --json-out "$OUT/envelope.json" 2>&1 | tee -a "$LOG" || REFUSE "envelope computation failed" 7
  ENVELOPE_JSON="$OUT/envelope.json"
fi
say "ENVELOPE_JSON=$ENVELOPE_JSON sha256=$(sha256sum "$ENVELOPE_JSON"|cut -d' ' -f1)"

# free-running FP16 capture (A2 step-0 + A5 structure diagnostics; informational otherwise)
capture "$OUT/fp16_free.npz" fp16_free
# teacher-forced FP16 captures (A3/A4 acceptance; two for determinism)
capture "$OUT/fp16_tf1.npz" fp16_tf1 --teacher-force "$OUT/ref_ids.json"
capture "$OUT/fp16_tf2.npz" fp16_tf2 --teacher-force "$OUT/ref_ids.json"

say "== A2 step-0 + A5 structure (informational) =="
"$PY" - "$REF" "$OUT/fp16_free.npz" <<'PYEOF' | tee -a "$LOG"
import json,sys,numpy as np
sys.path.insert(0,"%s")
sys.path.insert(0,"/home/orangepi/oNPU/analysis/minicpm3/prefill/attn-npu/verify")
import diagnostic_v2 as dv
ref,_=dv.load_capture(__import__("pathlib").Path(sys.argv[1])); free,free_ids=dv.load_capture(__import__("pathlib").Path(sys.argv[2]))
m=dv.capture_metrics(ref[:1],free[:1])
print("A2 step-0 d_max:",round(m["d_max"],6),"top1_match:",bool(np.argmax(ref[0])==np.argmax(free[0])))
print("A5 structure (free ids):",json.dumps(dv.structure_metrics(free_ids,np.load(sys.argv[1])["ids"])))
PYEOF

say "== teacher-forced acceptance (A3/A4) =="
set +e
"$PY" "$V/diagnostic_v2.py" --ref "$REF" --teacher-fp16 "$OUT/fp16_tf1.npz" \
  --teacher-repeat "$OUT/fp16_tf2.npz" --envelope "$ENVELOPE_JSON" \
  --json-out "$OUT/fix_gate_v2_1.json" 2>&1 | tee -a "$LOG"; RC=${PIPESTATUS[0]}
set -e
say "teacher-forced verdict rc=$RC (0=NOISE-CONSISTENT, 2=GREY, 1=BUG)"

if [ "${HELDOUT:-0}" = "1" ]; then
  say "== held-out (A6): 3 prompts x (FP32 free-run ref + FP16 teacher-forced) =="
  for p in "$HEADOUT"/h1_rotate64.tokens "$HEADOUT"/h2_reverse.tokens "$HEADOUT"/h3_shuffle_20261110.tokens; do
    n=$(basename "$p" .tokens); mkdir -p "$OUT/heldout"
    if ! JIT=0 taskset -c 4-7 "$PY" "$V/capture_logits.py" --tree "$REF_TREE" --checkpoint "$CKPT" --input "$p" \
         --tokens 64 --out "$OUT/heldout/${n}_ref.npz" --report "$OUT/heldout/${n}_ref.report.json" "${EXTRA[@]}" 2>&1 | tee -a "$LOG"; then REFUSE "heldout ref $n failed" 7; fi
    "$PY" - "$OUT/heldout/${n}_ref.npz" "$OUT/heldout/${n}_ids.json" <<'PYEOF' || REFUSE "heldout ids $n failed" 7
import json,sys,numpy as np
z=np.load(sys.argv[1]); json.dump([int(v) for v in z["ids"]], open(sys.argv[2],"w"))
PYEOF
    if ! JIT=0 taskset -c 4-7 "$PY" "$V/capture_logits.py" --tree "$FIXED_TREE" --checkpoint "$CKPT" --input "$p" \
         --tokens 64 --teacher-force "$OUT/heldout/${n}_ids.json" --out "$OUT/heldout/${n}_tf.npz" \
         --report "$OUT/heldout/${n}_tf.report.json" "${EXTRA[@]}" --extra-env ONPU_ATTN_FP16_NPU=1 2>&1 | tee -a "$LOG"; then REFUSE "heldout tf $n failed" 7; fi
    "$PY" "$V/diagnostic_v2.py" --ref "$OUT/heldout/${n}_ref.npz" --teacher-fp16 "$OUT/heldout/${n}_tf.npz" \
      --envelope "$ENVELOPE_JSON" --json-out "$OUT/heldout/${n}.json" 2>&1 | tee -a "$LOG" || true
  done
fi
if [ "$RC" = 0 ]; then exit 0; fi
if [ "$RC" = 2 ]; then exit 2; fi
exit 1
