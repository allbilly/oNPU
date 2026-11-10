#!/usr/bin/env bash
# task-29: two-capture determinism + v2 diagnostic runner for a FIXED FP16-attention build.
# Hardware: single-owner; run only with the window closed, clocks pinned. NO PACK_CHECK.
# Deliverables referenced: FIX_GATE.md (criteria), QUALITY_STATUS_20261110.md (v2 runner/preconditions).
set -uo pipefail
REFUSE(){ echo "REFUSING: $*" >&2; exit "${2:-4}"; }
[ "${WINDOW_CLOSED:-0}" = "1" ] || REFUSE "set WINDOW_CLOSED=1 only after the Lead posts 'window closed'" 2
[ ! -e /home/orangepi/oNPU/.hw-lock ] || REFUSE "/home/orangepi/oNPU/.hw-lock exists (window active)" 1
[ -n "${FIXED_TREE:-}" ] || REFUSE "set FIXED_TREE=/home/orangepi/<fixed-fp16-build-tree>" 5
PY=/home/orangepi/tinygrad/.venv/bin/python
V=$(cd "$(dirname "$0")" && pwd)
OUT=${OUT:-/tmp/minicpm/fixgate-$(date +%Y%m%d-%H%M%S)}
if [ -e "$OUT" ] && [ -n "$(ls -A "$OUT" 2>/dev/null)" ]; then REFUSE "OUT=$OUT exists and is not empty (use a fresh OUT)" 3; fi
mkdir -p "$OUT"; LOG="$OUT/capture.log"
say(){ echo "$*" | tee -a "$LOG"; }

# --- preconditions -----------------------------------------------------------
REF=${REF:-$V/ref/ref_fp32.norm.npz}
if [ ! -f "$REF" ] && [ -z "${REF_EXPLICIT:-}" ]; then REF=/tmp/minicpm/gate2/ref_fp32.norm.npz; fi
REF_SHA=afdc0ff83486af683cc1e06865b936d5382976d0edf31a1a58a17258e1896cb6
CAP_SHA=a87ef7d92943d93b4cec02fe5487db27eb91b9a8e198f5eaad5e3d0064dd8599
NORM_SHA=fd01dfe95bd152805aac650b00ec1f023c86d5338469733cedb27bcd47bec9d0
HARNESS_SHA=f9d6a3fec6af88c23f317321bbc9af95b48d8d9c95f98371b02364e318e502e9
[ -f "$REF" ] || REFUSE "reference capture $REF missing - see QUALITY_STATUS v2 regeneration rule" 5
[ "$(sha256sum "$REF" | cut -d' ' -f1)" = "$REF_SHA" ] || REFUSE "reference sha256 mismatch (expected $REF_SHA) - if regenerated, update runner and record provenance" 5
[ "$(sha256sum "$V/capture_logits.py" | cut -d' ' -f1)" = "$CAP_SHA" ] || REFUSE "capture_logits.py sha256 mismatch" 5
[ "$(sha256sum "$V/normalize_capture.py" | cut -d' ' -f1)" = "$NORM_SHA" ] || REFUSE "normalize_capture.py sha256 mismatch" 5
[ "$(sha256sum "$V/quality_harness.py" | cut -d' ' -f1)" = "$HARNESS_SHA" ] || REFUSE "quality_harness.py sha256 mismatch" 5
[ -n "${FIX_MANIFEST:-}" ] || REFUSE "set FIX_MANIFEST=<re-issued manifest.json with the fixed tree hashes>" 5
[ -f "$FIX_MANIFEST" ] || REFUSE "FIX_MANIFEST=$FIX_MANIFEST does not exist" 5
CPU6=$(cat /sys/devices/system/cpu/cpufreq/policy6/scaling_cur_freq 2>/dev/null || echo missing)
NPUMIN=$(cat /sys/class/devfreq/fdab0000.npu/min_freq 2>/dev/null || echo missing)
[ "$CPU6" = "2256000" ] || REFUSE "CPU6 not pinned at 2256000 (got $CPU6); run sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh" 6
[ "$NPUMIN" = "1000000000" ] || REFUSE "NPU min_freq not 1000000000 (got $NPUMIN); pin clocks first" 6

CKPT=/home/orangepi/vlm-bench/baseline-20261021/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf
TOK=/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens
REF_TREE=/home/orangepi/tg-exp-stream
HEADOUT=/home/orangepi/oNPU/analysis/minicpm3/prefill/attn-npu/verify/heldout
WIN_ENV=(
  ONPU_MLA_CAUSAL_WORK=1 ONPU_MLA_FUSED_SOFTMAX=1 ONPU_CPU_MLA_PROJECTION_POOL=1
  ONPU_SWIGLU_PREFILL_ROWS=4 ONPU_FFN_PACKED_UPLOAD=1 ONPU_INT8_NATURAL2304=1
  ONPU_INT8_SDK_PREFILL=0 ONPU_NPU_DOMAINS=3 ONPU_NPU_DOMAIN_BYTES=3221225472
  ONPU_CPU_TOKEN_INPUTS=1 ONPU_ZERO_PAD_VIEWS=1
  ONPU_REPLAY_BORROW_OUTPUTS=1 ONPU_REPLAY_BORROW_BATCH=1
  ONPU_REPLAY_NATIVE_FROM=1 ONPU_REPLAY_NATIVE_FROM_LARGE=1
  ONPU_INT8_DECODE_NARROW_CBUF=0 ONPU_SWIGLU_K_SPLIT=0 ONPU_SHARED_HOST_POOL=0
  ONPU_MERGE_SUBMITS=2 ONPU_REPLAY_FAST_VALID=1 ONPU_BLOCK_DOMAIN_ORDER=1
  ONPU_MLA_HEAD_BLOCK=4 ONPU_MLA_PROJ_BLOCKED=1 ONPU_MLA_QK_SOFTMAX=1
  ONPU_MLA_FUSED_ATTN=1 ONPU_MLA_FUSED_QUERY=1
  ONPU_CPU_RMS_ALL_WIDTHS=1 ONPU_HOST_REALIZE_NORM_WEIGHTS=1
  ONPU_NORM_QUANT_DECODE=1 ONPU_FFN_GROUP_POOL_ALL=1 ONPU_FFN_DOWN_MERGE=1
  ONPU_CPU_RMS_ALL_ROWS=1 ONPU_CPU_DECODE_POOL=1 ONPU_HOST_POOL_WFE=1
  ONPU_DECODE_HOST_WFE=0 ONPU_EXP2_SCALE_BITS=1
  ONPU_BENCHMARK_CHECKPOINT_SHA256=a7741eca9cf158d51c7a55da432b0609382b16fe9134aa7e1308f09784f56215
)
EXTRA=(); for kv in "${WIN_ENV[@]}"; do EXTRA+=(--extra-env "$kv"); done

# --- provenance --------------------------------------------------------------
say "== fix-gate captures start $(date -Is) =="
say "OUT=$OUT"; say "FIXED_TREE=$FIXED_TREE"; say "REF=$REF sha256=$REF_SHA"
say "capture_logits.py $CAP_SHA"; say "normalize_capture.py $NORM_SHA"; say "quality_harness.py $HARNESS_SHA"
say "diagnostic_v2.py $(sha256sum "$V/diagnostic_v2.py" | cut -d' ' -f1)"
say "FIX_MANIFEST=$FIX_MANIFEST sha256=$(sha256sum "$FIX_MANIFEST" | cut -d' ' -f1)"
"$PY" - "$FIXED_TREE" "$FIX_MANIFEST" <<'PYEOF' || REFUSE "fixed tree does not match FIX_MANIFEST (re-issue the bundle after any tree edit)" 9
import hashlib,json,sys
from pathlib import Path
tree=Path(sys.argv[1]); m=json.loads(Path(sys.argv[2]).read_text())
files=m.get("files",[])
if not files: print("MANIFEST has no files[] entries"); sys.exit(2)
bad=[]
for f in files:
    p=tree/f["file"]; got=hashlib.sha256(p.read_bytes()).hexdigest() if p.is_file() else None
    if got!=f["sha256"]: bad.append((f["file"],got,f["sha256"]))
if bad:
    print("TREE-INTEGRITY FAIL"); [print(" ",b) for b in bad]; sys.exit(9)
print(f"TREE-INTEGRITY OK ({len(files)}/{len(files)} files match manifest)")
PYEOF
for f in tinygrad/llm/kernels/rockchip_mla_npu_attn.py tinygrad/runtime/support/rockchip_mla_npu_pack.py \
         tinygrad/runtime/support/rockchip_mla_npu_pack.c tinygrad/llm/kernels/rockchip.py \
         tinygrad/runtime/ops_rockchip.py tinygrad/llm/kernels/rockchip_replay.py \
         tinygrad/llm/model.py tinygrad/llm/kernels/rockchip_mla_attention.py; do
  [ -f "$FIXED_TREE/$f" ] && say "tree-file $(sha256sum "$FIXED_TREE/$f")" || say "tree-file MISSING $f"
done
say "reference-tree files (FP32 arm): $(sha256sum "$REF_TREE/tinygrad/llm/model.py" | cut -d' ' -f1) model.py, $(sha256sum "$REF_TREE/tinygrad/llm/kernels/rockchip_mla_attention.py" | cut -d' ' -f1) rockchip_mla_attention.py"

capture(){ # out tag tree [extra arms env...]
  local out=$1 tag=$2 tree=$3; shift 3
  say "== capture arm=$tag tree=$tree out=$out"
  if ! JIT=0 taskset -c 4-7 "$PY" "$V/capture_logits.py" --tree "$tree" --checkpoint "$CKPT" --input "$TOK" \
       --tokens 64 --out "$out" --report "${out%.npz}.report.json" "${EXTRA[@]}" "$@" 2>&1 | tee -a "$LOG"; then
    REFUSE "capture $tag failed" 7
  fi
  "$PY" - "$out" <<'PYEOF' || REFUSE "capture $tag shape check failed" 7
import numpy as np,sys,hashlib
z=np.load(sys.argv[1]); lg=z["logits"]; ids=z["ids"] if "ids" in z.files else None
raw=open(sys.argv[1],"rb").read(); print(f"  {sys.argv[1]}: logits {lg.shape} finite={bool(np.isfinite(lg).all())} ids={None if ids is None else ids.shape} sha256={hashlib.sha256(raw).hexdigest()}")
if lg.shape[0]==128: print("  WARNING: 128 rows (warmup included) - normalize with normalize_capture.py and rerun diagnostics"); sys.exit(3)
if lg.shape[0]!=64: sys.exit(3)
PYEOF
}

capture "$OUT/fp16_1.npz" fp16_1 "$FIXED_TREE" --extra-env ONPU_ATTN_FP16_NPU=1
capture "$OUT/fp16_2.npz" fp16_2 "$FIXED_TREE" --extra-env ONPU_ATTN_FP16_NPU=1

# --- diagnostics (CPU-light; independent first, then shipped harness) --------
say "== independent numpy diagnostic (task-29 D) =="
set +e
"$PY" "$V/diagnostic_v2.py" --ref "$REF" --fp16 "$OUT/fp16_1.npz" --repeat "$OUT/fp16_2.npz" \
  --json-out "$OUT/diagnostic_v2.json" 2>&1 | tee -a "$LOG"; DV=${PIPESTATUS[0]}
say "== shipped harness v2 =="
"$PY" "$V/quality_harness.py" --logits "$REF" "$OUT/fp16_1.npz" --v2 --repeat "$OUT/fp16_2.npz" \
  --json-out "$OUT/quality-gate.json" 2>&1 | tee -a "$LOG"; QH=${PIPESTATUS[0]}
set -e
say "RCS: diagnostic_v2=$DV quality_harness=$QH (0=NOISE-CONSISTENT, 2=GREY, 1=BUG)"
say "== captures/diagnostics done $(date -Is) =="

if [ "${HELDOUT:-0}" = "1" ]; then
  say "== held-out prompts (6 captures: 3 prompts x FP32 reference/HF16 fixed; budget ~30-60 min) =="
  for p in "$HEADOUT"/h1_rotate64.tokens "$HEADOUT"/h2_reverse.tokens "$HEADOUT"/h3_shuffle_20261110.tokens; do
    n=$(basename "$p" .tokens)
    for arm in ref fp16; do
      tree=$REF_TREE; extra=(); [ "$arm" = "fp16" ] && { tree=$FIXED_TREE; extra=(--extra-env ONPU_ATTN_FP16_NPU=1); }
      if ! JIT=0 taskset -c 4-7 "$PY" "$V/capture_logits.py" --tree "$tree" --checkpoint "$CKPT" --input "$p" \
           --tokens 64 --out "$OUT/heldout/${n}_${arm}.npz" --report "$OUT/heldout/${n}_${arm}.report.json" \
           "${EXTRA[@]}" "${extra[@]}" 2>&1 | tee -a "$LOG"; then REFUSE "held-out capture $n/$arm failed" 7; fi
    done
    "$PY" "$V/diagnostic_v2.py" --ref "$OUT/heldout/${n}_ref.npz" --fp16 "$OUT/heldout/${n}_fp16.npz" \
      --json-out "$OUT/heldout/${n}.json" 2>&1 | tee -a "$LOG" || true
  done
fi
say "NEXT: FIX_GATE.md stages S1-S6; acceptance only if both diagnostics say NOISE-CONSISTENT + structure healthy + held-out pass + Q4 bound."
if [ "$DV" = 0 ] && [ "$QH" = 0 ]; then exit 0; fi
if [ "$DV" = 2 ] || [ "$QH" = 2 ]; then exit 2; fi
exit 1
