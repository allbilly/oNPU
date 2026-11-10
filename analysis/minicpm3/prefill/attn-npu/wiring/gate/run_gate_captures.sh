#!/usr/bin/env bash
# Quality-gate capture bundle for the MLA FP16 NPU-attention prefill lever (verifier v2 gate, QUALIFICATION §3.6).
# HARDWARE RUN: single-owner; run ONLY after the Lead posts "window closed".
#
# Guards (refuse, do not guess):
#   WINDOW_CLOSED=1   explicit acknowledgement (required; .hw-lock is absent while the window is active)
#   .hw-lock absent   no lock file may exist
#   OUT fresh         timestamped default dir; refuses a pre-existing non-empty OUT (no stale npz mixing)
#   tree integrity    all 12 candidate-tree files must match wiring/merged/manifest.json hashes
# Protocol: reference arm = FP32 exact attention (flag unset); candidate arm = cleaned FP16 tree,
# ONPU_ATTN_FP16_NPU=1, SAME everything else. JIT=0 eager greedy hook (no native-replay npz by design).
# FP16 captured TWICE for determinism (D1); PACK_CHECK (boundedness smoke) on the first FP16 capture only.
# Everything is appended to $OUT/capture.log; clocks are recorded before/after (pin evidence).
set -euo pipefail
[ "${WINDOW_CLOSED:-0}" = "1" ] || { echo "REFUSING: set WINDOW_CLOSED=1 only after the Lead posts 'window closed'" >&2; exit 2; }
[ ! -e /home/orangepi/oNPU/.hw-lock ] || { echo "REFUSING: /home/orangepi/oNPU/.hw-lock exists (hardware window active)" >&2; exit 1; }

PY=/home/orangepi/tinygrad/.venv/bin/python
V=/home/orangepi/oNPU/analysis/minicpm3/prefill/attn-npu/verify
W=/home/orangepi/oNPU/analysis/minicpm3/prefill/attn-npu/wiring
OUT=${OUT:-/tmp/minicpm3-gate-$(date +%Y%m%d-%H%M%S)}
CKPT=/home/orangepi/vlm-bench/baseline-20261021/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf
TOK=/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens
REF_TREE=/home/orangepi/tg-exp-stream
FP16_TREE=/home/orangepi/tg-exp-attnnpu
if [ -e "$OUT" ] && [ -n "$(ls -A "$OUT" 2>/dev/null)" ]; then
  echo "REFUSING: OUT=$OUT already exists and is not empty (use a fresh OUT to avoid stale npz mixing)" >&2; exit 3
fi
mkdir -p "$OUT"
LOG="$OUT/capture.log"
say () { echo "$*" | tee -a "$LOG"; }
clocks () {
  say "-- clocks ($1) --"
  for f in /sys/devices/system/cpu/cpufreq/policy4/scaling_cur_freq /sys/devices/system/cpu/cpufreq/policy6/scaling_cur_freq \
           /sys/class/devfreq/fdab0000.npu/min_freq /sys/class/devfreq/fdab0000.npu/cur_freq /sys/class/devfreq/dmc/cur_freq; do
    say "   $f = $(cat "$f" 2>/dev/null || echo missing)"
  done
}
say "== gate captures start $(date -Is) =="
say "OUT=$OUT"; say "REF_TREE=$REF_TREE"; say "FP16_TREE=$FP16_TREE"
say "checkpoint=$CKPT ($(stat -c%s "$CKPT" 2>/dev/null || echo missing) B)"
say "tokens=$TOK sha256=$(sha256sum "$TOK" | cut -d' ' -f1)"
say "capture_logits.py sha256=$(sha256sum "$V/capture_logits.py" | cut -d' ' -f1)"
say "quality_harness.py sha256=$(sha256sum "$V/quality_harness.py" | cut -d' ' -f1)"
clocks before

# Candidate-tree integrity: must match the audited merged manifest (refuse otherwise; re-issue bundle on change).
"$PY" - "$FP16_TREE" "$W/merged/manifest.json" <<'PYEOF' 2>&1 | tee -a "$LOG"
import hashlib,json,sys
from pathlib import Path
tree=Path(sys.argv[1]); m=json.loads(Path(sys.argv[2]).read_text())
bad=[]
for f in m['files']:
    p=tree/f['file']; got=hashlib.sha256(p.read_bytes()).hexdigest() if p.is_file() else None
    if got!=f['sha256']: bad.append((f['file'],got,f['sha256']))
if bad:
    print('TREE-INTEGRITY FAIL'); [print(' ',b) for b in bad]; sys.exit(9)
print(f'TREE-INTEGRITY OK ({len(m["files"])}/{len(m["files"])} files match manifest)')
PYEOF

# Reference-arm pin (log-only; tg-exp-stream is the verified FP32 stack, not a refusal guard).
say "== reference-tree pin (tg-exp-stream) =="
for f in tinygrad/llm/model.py tinygrad/llm/kernels/rockchip_mla_attention.py tinygrad/llm/kernels/rockchip.py \
         tinygrad/runtime/ops_rockchip.py tinygrad/llm/kernels/rockchip_replay.py extra/rockchip/benchmark_inference.py; do
  if [ -f "$REF_TREE/$f" ]; then say "   ref-pin $(sha256sum "$REF_TREE/$f")"; else say "   ref-pin MISSING $f"; fi
done
for f in tinygrad/llm/kernels/rockchip_mla_npu_attn.py tinygrad/runtime/support/rockchip_mla_npu_pack.py; do
  if [ -e "$REF_TREE/$f" ]; then say "   WARNING reference tree unexpectedly contains FP16 wiring: $f"; else say "   ref-absent OK: $f"; fi
done

# Hardware-arm env (scripts/probe_prefill_deepk_ab.sh WIN_ENV), identical for BOTH arms.
WIN_ENV=(
  ONPU_MLA_CAUSAL_WORK=1 ONPU_MLA_FUSED_SOFTMAX=1 ONPU_CPU_MLA_PROJECTION_POOL=1
  ONPU_SWIGLU_PREFILL_ROWS=4 ONPU_FFN_PACKED_UPLOAD=1 ONPU_INT8_NATURAL2304=1
  ONPU_NPU_DOMAINS=3 ONPU_NPU_DOMAIN_BYTES=3221225472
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
  ONPU_DECODE_HOST_WFE=0 ONPU_EXP2_SCALE_BITS=1 ONPU_INT8_SDK_PREFILL=0
  ONPU_BENCHMARK_CHECKPOINT_SHA256=a7741eca9cf158d51c7a55da432b0609382b16fe9134aa7e1308f09784f56215
)
EXTRA_ENV=(); for kv in "${WIN_ENV[@]}"; do EXTRA_ENV+=(--extra-env "$kv"); done

capture () { # tree outfile tree-tag extra... (--extra-env pairs)
  local tree=$1 out=$2 tag=$3; shift 3
  say "== capture arm=$tag tree=$tree out=$out extra=$*"
  JIT=0 taskset -c 4-7 "$PY" "$V/capture_logits.py" \
    --tree "$tree" --checkpoint "$CKPT" --input "$TOK" --tokens 64 \
    --out "$out" --report "${out%.npz}.report.json" "${EXTRA_ENV[@]}" "$@" 2>&1 | tee -a "$LOG"
}

# 1) FP32 exact-attention reference (ONPU_ATTN_FP16_NPU unset by construction)
capture "$REF_TREE" "$OUT/ref_fp32.npz" ref_fp32
clocks after-ref

# 2) FP16 candidate #1 (+ PACK_CHECK boundedness smoke; zero production cost, off in timing arms)
capture "$FP16_TREE" "$OUT/fp16.npz" fp16-c1 --extra-env ONPU_ATTN_FP16_NPU=1 --extra-env ONPU_MLA_NPU_PACK_CHECK=1

# 3) FP16 candidate #2 (determinism; no PACK_CHECK)
capture "$FP16_TREE" "$OUT/fp16b.npz" fp16-c2 --extra-env ONPU_ATTN_FP16_NPU=1

clocks after
sha256sum "$OUT"/ref_fp32.npz "$OUT"/fp16.npz "$OUT"/fp16b.npz | tee -a "$LOG"
say "== captures done $(date -Is) =="
say "NEXT (verifier): $PY $V/quality_harness.py --logits $OUT/ref_fp32.npz $OUT/fp16.npz --v2 --repeat $OUT/fp16b.npz --json-out $OUT/quality-gate.json"
say "IMPORTANT: ids equality is NOT required by v2; differing ids are expected. The first-token flip is judged by D3 (reference margin m[0])."
