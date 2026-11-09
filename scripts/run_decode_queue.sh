#!/usr/bin/env bash
# RESUMABLE decode-fix queue. Skips completed arms, so a reboot costs one arm.
# Re-invoke the same command after any interruption.
set -uo pipefail

ROOT=/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106
M=/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023
OUT=${TARGET_RUN_DIR:-$ROOT/runs/chatglm-allfix-r3-20261110-v1}
ZONE=/sys/class/thermal/thermal_zone2/temp
CKPT="$M/../checkpoints/ChatGLM3-6B/chatglm3-6b.Q8_0.gguf"
TOKENS="$M/staged/chatglm-mapped-weights-v1/chatglm3-6b.tokens"
TREE=${TREE:-/tmp/opencode/tg-per2}
RKMODEL="$ROOT/artifacts/chatglm3-6b-rk3588-w8a8-opt0.rkllm"
COOL_TO=${COOL_TO:-45}
ABORT_TEMP=${ABORT_TEMP:-74}

mkdir -p "$OUT/logs"
say() { echo "[$(date -Is)] $*" | tee -a "$OUT/queue.log"; }

complete() {
  local f="$OUT/$1/backend.json"; [ -f "$f" ] || return 1
  python3 -c "import json,sys;d=json.load(open('$f'));sys.exit(0 if d.get('complete') and len(d.get('trials',[]))>=13 else 1)" 2>/dev/null
}
rk_complete() {
  local f="$OUT/$1/rkllm-greedy.json"; [ -f "$f" ] || return 1
  python3 -c "
import json,sys
d=json.load(open('$f'))
rows=[r for r in (d.get('measured') or d.get('runs') or []) if not r.get('warmup')]
sys.exit(0 if len(rows)>=10 else 1)" 2>/dev/null
}
mem_ok() { awk '/MemAvailable/{print ($2>6000000)}' /proc/meminfo | grep -q 1; }

cool() {
  local t0=$SECONDS t
  while (( SECONDS-t0 < 1200 )); do
    t=$(( $(cat "$ZONE" 2>/dev/null || echo 1000)/1000 ))
    (( t < COOL_TO )) && { say "cooled ${t}c"; return 0; }
    (( t > ABORT_TEMP )) && { say "ABORT-TEMP ${t}c"; return 1; }
    sleep 10
  done
  say "COOL TIMEOUT $(( $(cat "$ZONE")/1000 ))c"; return 1
}

lock() {
  local w=0
  while fuser /tmp/rk3588_abba_orchestrator.lock >/dev/null 2>&1 \
     || pgrep -f "python -m extra.rockchip.benchmark_inference" >/dev/null \
     || pgrep -f qwen3-bench/rkllm_bench >/dev/null; do
    sleep 15; w=$((w+15)); (( w > 3600 )) && { say "ABORT: busy >1h"; return 1; }
  done
  exec 9>/tmp/rk3588_abba_orchestrator.lock
  flock -n 9 || { say "ABORT: lost race"; return 1; }
}
unlock() { exec 9>&- 2>/dev/null; }

onpu() {
  local name=$1 width=$2 dtile=$3 extra=$4 dir="$OUT/$1"
  complete "$name" && { say "$name SKIP complete"; return 0; }
  mkdir -p "$dir"
  mem_ok || { say "$name SKIP low-ram"; return 1; }
  lock || return 1
  cool || { unlock; return 1; }
  say "$name tile=$width dtile=$dtile extra=${extra:-none} start=$(( $(cat "$ZONE")/1000 ))c"
  cd "$TREE" || { unlock; return 1; }
  # shellcheck disable=SC2086
  env ONPU_WIDE_RAW_SWIGLU=1 ONPU_NPU_DOMAINS=3 ONPU_NPU_DOMAIN_BYTES=3221225472 \
    ONPU_BENCHMARK_CHECKPOINT_SHA256=ff3a1fdb079623ce66db88c005d7cc4c03aa0640e01cac5418cdaa2e9271973b \
    ONPU_EVIDENCE_RUN=chatglm-allfix-r3 DEV=CPU HALF=1 JIT=1 CAPTURING=1 PARALLEL=0 \
    DEBUG=0 PROFILE=0 VIZ=0 PYTHONPATH=$TREE PYTHONDONTWRITEBYTECODE=1 $extra \
    taskset -c 4-7 /home/orangepi/tinygrad/.venv/bin/python -m extra.rockchip.benchmark_inference \
      --checkpoint "$CKPT" --input "$TOKENS" --device CPU --prefill on --decode on \
      --context 512 --tokens 64 --warmups 3 --runs 10 --precision int8 --tile-columns "$width" \
      $( [ "$dtile" = none ] || echo "--decode-tile-columns $dtile" ) \
      --chunk-size 128 --fuse-projections --cpu-attention --native-replay --fused-qkv --cpu-norm \
      --split-down --cpu-fast-softmax --cache-cleaning --wake-helper --share-projection-weights \
      --cpu-pool --cpu-prefill-pool --fused-ffn --defer-weight-realization --file-backed-cpu-weights \
      --fused-swiglu-ffn --report "$dir/backend.json" > "$dir/backend.log" 2>&1
  local rc=$?
  say "$name rc=$rc end=$(( $(cat "$ZONE")/1000 ))c"
  unlock; return $rc
}

rk() {
  local name=$1 dir="$OUT/$1"
  rk_complete "$name" && { say "$name SKIP complete"; return 0; }
  mkdir -p "$dir"
  mem_ok || { say "$name SKIP low-ram"; return 1; }
  lock || return 1
  cool || { unlock; return 1; }
  say "$name RKLLM start=$(( $(cat "$ZONE")/1000 ))c"
  cd "$ROOT" || { unlock; return 1; }
  /home/orangepi/tinygrad/.venv/bin/python "$ROOT/run_rkllm_bench.py" \
    --model "$RKMODEL" --tokens "$TOKENS" --new-tokens 64 --warmups 3 --runs 10 \
    --runner greedy --report "$dir/rkllm-greedy.json" > "$dir/backend.log" 2>&1
  local rc=$?
  say "$name rc=$rc end=$(( $(cat "$ZONE")/1000 ))c"
  unlock; return $rc
}

say "=== start tree=$TREE out=$OUT cool=${COOL_TO}c abort=${ABORT_TEMP}c"
onpu A-control             24576 none  ""
onpu B-pertile             24576 13696 ""
onpu C-width9312            9312 none  ""
onpu D-width11648          11648 none  ""
onpu E-11648-downgrp       11648 none  "ONPU_GROUPED_DECODE_DOWN=1"
onpu F-11648-downgrp-reuse 11648 none  "ONPU_GROUPED_DECODE_DOWN=1 ONPU_INT8_REUSE_ACTIVATION=1"
onpu G-pertile-2           24576 13696 ""
onpu H-control-2           24576 none  ""
rk I-rkllm-a
rk J-rkllm-b
say "=== COMPLETE ==="
