#!/usr/bin/env bash
# Paired interleaved oNPU vs RKLLM measurement.
#
# WHY: two independent RKLLM remeasures gave 4.8215 and 4.7300 tok/s (1.93%
# spread) because the board's throughput depends on thermal history, not just
# instantaneous clock. That between-run spread is a third of the 4.68% gap the
# project is trying to resolve, so any unpaired comparison is confounded.
#
# METHOD: alternate the engines A,B,A,B,... in one session so both see the same
# thermal trajectory. Report the per-pair difference (ratio within pair), which
# cancels a common drift. That is the only way to state the gap with an
# uncertainty that is not dominated by soak.
#
# Single-owner: refuses to run if another benchmark is active.
set -uo pipefail

ROOT=/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106
OUT=${TARGET_RUN_DIR:-$ROOT/runs/bridge-paired-20261108-v1}
TREE=${TREE:-/home/orangepi/tg-decode-all}
CKPT=/home/orangepi/vlm-bench/baseline-20261021/checkpoints/ChatGLM3-6B/chatglm3-6b.Q8_0.gguf
TOKENS=/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/chatglm-mapped-weights-v1/chatglm3-6b.tokens
RKMODEL=$ROOT/artifacts/chatglm3-6b-rk3588-w8a8-opt0.rkllm
PAIRS=${PAIRS:-4}
RUNS=${RUNS:-6}
ZONE=/sys/class/thermal/thermal_zone0/temp

mkdir -p "$OUT/logs"
say() { echo "[$(date -Is)] $*" | tee -a "$OUT/bridge.log"; }
freq() { echo "$(( $(cat /sys/class/devfreq/fdab0000.npu/cur_freq 2>/dev/null || echo 0)/1000000 ))MHz"; }

busy() {
  local p
  for p in $(pgrep -x python3 2>/dev/null; pgrep -x python 2>/dev/null); do
    tr '\0' ' ' < "/proc/$p/cmdline" 2>/dev/null | grep -q benchmark_inference && return 0
  done
  return 1
}

if busy; then say "ABORT: another benchmark is running"; exit 1; fi
exec 9>"$OUT/.lock"; flock -n 9 || { say "ABORT: bridge already running"; exit 1; }

clocks_ok() {
  [ "$(cat /sys/class/devfreq/fdab0000.npu/min_freq 2>/dev/null)" = "1000000000" ] || return 1
  [ "$(cat /sys/devices/system/cpu/cpufreq/policy6/scaling_cur_freq 2>/dev/null)" = "2256000" ] || return 1
}
if ! clocks_ok; then
  say "ABORT: clocks not pinned. Run: sudo /home/orangepi/oNPU/scripts/prepare_clocks_rk3588.sh"
  exit 1
fi

run_onpu() { # $1 = tag
  local d="$OUT/$1"; mkdir -p "$d"
  say "  onpu start ($(freq), $(($(cat $ZONE)/1000))C)"
  ( cd "$TREE" && env ONPU_WIDE_RAW_SWIGLU=1 ONPU_NPU_DOMAINS=3 ONPU_NPU_DOMAIN_BYTES=3221225472 \
      ONPU_BENCHMARK_CHECKPOINT_SHA256=ff3a1fdb079623ce66db88c005d7cc4c03aa0640e01cac5418cdaa2e9271973b \
      ONPU_EVIDENCE_RUN=bridge DEV=CPU HALF=1 JIT=1 CAPTURING=1 PARALLEL=0 DEBUG=0 PROFILE=0 VIZ=0 \
      PYTHONPATH=$TREE PYTHONDONTWRITEBYTECODE=1 \
      taskset -c 4-7 /home/orangepi/tinygrad/.venv/bin/python -m extra.rockchip.benchmark_inference \
        --checkpoint "$CKPT" --input "$TOKENS" --device CPU --prefill on --decode on \
        --context 512 --tokens 64 --warmups 2 --runs "$RUNS" --precision int8 --tile-columns 24576 \
        --chunk-size 128 --fuse-projections --cpu-attention --native-replay --fused-qkv --cpu-norm \
        --split-down --cpu-fast-softmax --cache-cleaning --wake-helper --share-projection-weights \
        --cpu-pool --cpu-prefill-pool --fused-ffn --defer-weight-realization --file-backed-cpu-weights \
        --fused-swiglu-ffn --report "$d/backend.json" > "$d/backend.log" 2>&1 )
  say "  onpu done rc=$? ($(freq), $(($(cat $ZONE)/1000))C)"
}

run_rkllm() { # $1 = tag
  local d="$OUT/$1"; mkdir -p "$d"
  say "  rkllm start ($(freq), $(($(cat $ZONE)/1000))C)"
  ( cd "$ROOT" && env -u LD_PRELOAD /home/orangepi/tinygrad/.venv/bin/python run_rkllm_bench.py \
      --model "$RKMODEL" --tokens "$TOKENS" --new-tokens 64 --warmups 2 --runs "$RUNS" \
      --runner greedy --report "$d/rkllm-greedy.json" > "$d/run.log" 2>&1 )
  say "  rkllm done rc=$? ($(freq), $(($(cat $ZONE)/1000))C)"
}

say "=== paired bridge: $PAIRS pairs, $RUNS measured runs each ==="
for i in $(seq 1 "$PAIRS"); do
  # Alternate the order so a monotonic drift does not favour one engine.
  if (( i % 2 == 1 )); then
    run_onpu  "p${i}-onpu";  run_rkllm "p${i}-rkllm"
  else
    run_rkllm "p${i}-rkllm"; run_onpu  "p${i}-onpu"
  fi
done
say "=== bridge complete ==="
say "analyse with: python3 /home/orangepi/oNPU/scripts/score_bridge.py $OUT"
