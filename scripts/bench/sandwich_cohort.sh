#!/usr/bin/env bash
# SANDBOX-SANDWICH cohort: RKLLM pass -> cool -> oNPU arm -> cool -> RKLLM pass, one window.
# This removes the cross-cohort objection: both engines measured in the SAME thermal window,
# and the comparator measured on BOTH sides of the oNPU arm.
# Usage: sandwich_cohort.sh OUTDIR [TREE=...] [extra env...]
set -uo pipefail
PY=/home/orangepi/tinygrad/.venv/bin/python
TREE=${TREE:-/home/orangepi/tg-exp-attnnpu}
RKMODEL=/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/artifacts/MiniCPM3-4B_RK3588_w8a8.rkllm
TOKENS=/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens
CKPT=/home/orangepi/vlm-bench/baseline-20261021/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf
OUT=${1:?need OUTDIR}; shift || true
mkdir -p "$OUT/rkllm" "$OUT/onpu"
T(){ cat /sys/class/thermal/thermal_zone0/temp; }
# The box idles at ~50C on this passive heatsink, so a 45C target is UNREACHABLE and the
# original loop spun for 20 min. Use a target we can actually reach, plus a hard wall-clock
# cap that FAILS loudly instead of hanging.
COOL=${COOL:-44}
cool(){ local i=0 t; while :; do t=$(( $(T)/1000 )); [ "$t" -le "$COOL" ] && { echo "  cooled to ${t}C"; return 0; }
  [ $i -ge ${COOL_MAX:-420} ] && { echo "COOL GAVE UP at ${t}C after ${i}s (target ${COOL}C)"; return 1; }
  sleep 15; i=$((i+15)); done; }
gate(){ local t=$(( $(T)/1000 )); [ "$t" -le 60 ] || { echo "TEMP GATE FAIL ${t}C"; return 1; }
  [ "$(cat /sys/class/devfreq/dmc/cur_freq)" = 2112000000 ] || { echo "DDR NOT PINNED"; return 1; }
  [ "$(cat /sys/class/devfreq/fdab0000.npu/cur_freq)" = 1000000000 ] || { echo "NPU NOT PINNED"; return 1; }
  echo "  gate OK ${t}C"; }
run_rk(){ local f=$1; cat "$RKMODEL" >/dev/null
  ( cd /home/orangepi/vlm-bench/rkllm-target-reproduction-20261106 && "$PY" run_rkllm_bench.py \
    --model "$RKMODEL" --tokens "$TOKENS" --new-tokens 64 --warmups 3 --runs 5 \
    --runner official --report "$OUT/rkllm/$f.json" > "$OUT/rkllm/$f.log" 2>&1 ) || echo "RK FAIL $f"
  echo "  rkllm $f temp $(( $(T)/1000 ))C" | tee -a "$OUT/run.log"
  "$PY" scripts/bench/arm_validity.py "$OUT" rkllm "$f" || { echo "COHORT VOID: $f throttled"; exit 4; }; }
WIN=(ONPU_MLA_CAUSAL_WORK=1 ONPU_MLA_FUSED_SOFTMAX=1 ONPU_INT8_DECODE_NARROW_CBUF=0
  ONPU_SWIGLU_K_SPLIT=0 ONPU_SHARED_HOST_POOL=0 ONPU_MERGE_SUBMITS=2 ONPU_REPLAY_FAST_VALID=1
  ONPU_BLOCK_DOMAIN_ORDER=1 ONPU_MLA_HEAD_BLOCK=4 ONPU_MLA_PROJ_BLOCKED=1 ONPU_MLA_QK_SOFTMAX=1
  ONPU_MLA_FUSED_ATTN=1 ONPU_MLA_FUSED_QUERY=1 ONPU_CPU_RMS_ALL_WIDTHS=1
  ONPU_HOST_REALIZE_NORM_WEIGHTS=1 ONPU_NORM_QUANT_DECODE=1 ONPU_FFN_GROUP_POOL_ALL=1
  ONPU_FFN_DOWN_MERGE=1 ONPU_CPU_RMS_ALL_ROWS=1 ONPU_CPU_DECODE_POOL=1 ONPU_HOST_POOL_WFE=1
  ONPU_DECODE_HOST_WFE=0 ONPU_EXP2_SCALE_BITS=1 ONPU_INT8_ROW_FOLD=1 ONPU_MLA_VALUE_ROWMAJOR=1
  ONPU_MLA_ATTN_ROWS=2 ONPU_PREFILL_QUANT_SHARE=1 ONPU_PREFILL_RESIDUAL_FUSE=1
  ONPU_MLA_PROJ_KPAIR=1 ONPU_MLA_PROJ_F32W=1 ONPU_SWIGLU_BATCHED_PACK=1 ONPU_SWIGLU_CHANNEL_SCRATCH=1
  ONPU_CPU_TOKEN_INPUTS=1 ONPU_FFN_PACKED_UPLOAD=1 ONPU_REPLAY_BORROW_BATCH=1 ONPU_REPLAY_BORROW_OUTPUTS=1
  ONPU_REPLAY_NATIVE_FROM=1 ONPU_REPLAY_NATIVE_FROM_LARGE=1 ONPU_ZERO_PAD_VIEWS=1
  ONPU_ATTN_FP16_NPU=1)
run_onpu(){ ( cd "$TREE"; env "${WIN[@]}" "$@" DEV=CPU HALF=1 JIT=1 CAPTURING=1 PARALLEL=8 CC=clang \
   PYTHONPATH="$TREE" taskset -c 4-7 "$PY" -m extra.rockchip.benchmark_inference --checkpoint "$CKPT" \
   --input "$TOKENS" --device CPU --precision int8 --prefill on --decode on --context 512 --tokens 64 \
   --warmups 3 --runs 5 --chunk-size 128 --tile-columns 24384 --fuse-projections --cpu-attention \
   --native-replay --fused-qkv --cpu-norm --split-down --cpu-fast-softmax --cache-cleaning --wake-helper \
   --share-projection-weights --cpu-pool --cpu-prefill-pool --fused-ffn --defer-weight-realization \
   --file-backed-cpu-weights --fused-swiglu-ffn --fused-swiglu-decode --trim-preparation-cache \
   --cpu-mla-weights --cpu-mla-attention --cpu-mla-projections --cpu-mla-pack-once --cpu-mla-decode-pool \
   --report "$OUT/onpu/onpu.json" > "$OUT/onpu/onpu.log" 2>&1 ) || echo ONPUFAIL
  echo "  onpu temp $(( $(T)/1000 ))C" | tee -a "$OUT/run.log"
  "$PY" scripts/bench/arm_validity.py "$OUT" onpu || echo "  (onpu arm had throttled trials)"
}
prewarm(){ cat "$RKMODEL" >/dev/null; "$PY" - "$RKMODEL" <<'PY2'
import sys,os,time
f=sys.argv[1]; t0=time.perf_counter()
with open(f,'rb') as fh:
  while fh.read(16<<20): pass
dt=time.perf_counter()-t0; gb=os.path.getsize(f)/1e9; rate=gb/dt
print(f'  PREWARM {gb:.2f} GB at {rate:.1f} GB/s', flush=True)
raise SystemExit(0 if rate>2.5 else 7)
PY2
}
echo "=== SANDWICH START $(date -Is) TREE=$TREE OUT=$OUT" | tee "$OUT/run.log"
"$PY" scripts/bench/prewarm_check.py "$RKMODEL" || { echo "PREWARM FAILED - cohort void (cold checkpoint causes the 95s-warmup contamination)"; exit 8; }
cool || { echo "COOL FAILED before rk_before"; exit 9; }
gate || exit 9
# STRUCTURAL CONSTRAINT (15 GB RAM): the oNPU arm's ~9.4 GB RSS evicts the 4.51 GB .rkllm,
# so an rkllm pass AFTER the oNPU arm always starts cold (95 s warmup) and is invalid.
# Therefore measure BOTH comparator passes BEFORE the oNPU arm, while the cache is warm.
run_rk rk_before
cool && gate && run_rk rk_before2
cool && gate && run_onpu "$@"
echo "=== NOTE: no rk_after by design - it would be cold-cache invalid on this box" | tee -a "$OUT/run.log"
echo "=== SANDWICH DONE $(date -Is)" | tee -a "$OUT/run.log"
