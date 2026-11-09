#!/usr/bin/env bash
# RESUMABLE decode-fix queue (v4). Skips completed arms; safe to re-invoke after a
# reboot. Single-width arms are DROPPED (they break the prefill raw-SwiGLU gate).
set -uo pipefail

ROOT=/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106
M=/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023
OUT=${TARGET_RUN_DIR:-$ROOT/runs/chatglm-decode-v4-20261110-v1}
# soc-thermal is the zone that carries the 75C/85C passive trips and the
# devfreq cooling maps; zone2 (bigcore1) has only a 115C critical trip.
ZONE=/sys/class/thermal/thermal_zone0/temp
CKPT="$M/../checkpoints/ChatGLM3-6B/chatglm3-6b.Q8_0.gguf"
TOKENS="$M/staged/chatglm-mapped-weights-v1/chatglm3-6b.tokens"
TREE=${TREE:-/home/orangepi/tg-decode-all}
RKMODEL="$ROOT/artifacts/chatglm3-6b-rk3588-w8a8-opt0.rkllm"
COOL_TO=${COOL_TO:-58}
ABORT_TEMP=${ABORT_TEMP:-88}

mkdir -p "$OUT/logs"
say() { echo "[$(date -Is)] $*" | tee -a "$OUT/queue.log"; }

tree_ok() {
  # An arm is only valid on a tree that actually contains the flags it sets.
  local missing=0
  grep -q "decode_tile_columns" "$TREE/tinygrad/llm/kernels/rockchip.py" 2>/dev/null || { say "TREE LACKS per-phase patch"; missing=1; }
  grep -q "ONPU_GROUPED_DECODE_DOWN" "$TREE/tinygrad/llm/kernels/rockchip_int8.py" 2>/dev/null || { say "TREE LACKS grouped-down"; missing=1; }
  grep -q "ONPU_INT8_REUSE_ACTIVATION" "$TREE/tinygrad/llm/kernels/rockchip_int8.py" 2>/dev/null || { say "TREE LACKS reuse-activation"; missing=1; }
  grep -rq "ONPU_ZERO_PAD_VIEWS" "$TREE/tinygrad/llm/kernels/rockchip_padding.py" 2>/dev/null || { say "TREE LACKS zero-pad-views"; missing=1; }
  grep -rq "ONPU_REPLAY_BORROW_OUTPUTS" "$TREE/tinygrad/llm/kernels/rockchip_replay.py" 2>/dev/null || { say "TREE LACKS borrow-outputs"; missing=1; }
  grep -rq "ONPU_EXP2_FAST_PATH" "$TREE/tinygrad/llm/kernels/rockchip_cpu.py" 2>/dev/null || { say "TREE LACKS exp2-fast-path"; missing=1; }
  [ "$missing" = 0 ]
}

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

# Clock pinning: /home/orangepi/rkllm/scripts/fix_freq_rk3588.sh (vendor) or
# /home/orangepi/oNPU/scripts/prepare_clocks_rk3588.sh (corrected for this SoC).
# Both need root. Without pinning, max_freq is a live thermal cap that drops to
# 800MHz under load, which silently mixes clock states within one arm.
CLOCK_PREP=/home/orangepi/oNPU/scripts/prepare_clocks_rk3588.sh
npu_at_1g() { [ "$(cat /sys/class/devfreq/fdab0000.npu/max_freq 2>/dev/null)" = "1000000000" ]; }
clocks_pinned() {
  # All three must hold, or the arm measures a mixed clock state.
  # CPU6 oscillated 408MHz..2256MHz under ondemand, a 5.5x swing.
  local npu dmc c4 c6
  npu=$(cat /sys/class/devfreq/fdab0000.npu/cur_freq 2>/dev/null)
  dmc=$(cat /sys/class/devfreq/dmc/cur_freq 2>/dev/null)
  c4=$(cat /sys/devices/system/cpu/cpufreq/policy4/scaling_cur_freq 2>/dev/null)
  c6=$(cat /sys/devices/system/cpu/cpufreq/policy6/scaling_cur_freq 2>/dev/null)
  [ "$npu" = "1000000000" ] && [ "$dmc" = "2112000000" ] \
    && [ "$c4" = "2256000" ] && [ "$c6" = "2256000" ]
  local rc=$?
  if [ $rc -ne 0 ]; then
    say "CLOCKS NOT PINNED: npu=$npu dmc=$dmc cpu4=$c4 cpu6=$c6"
    say "  run: sudo $CLOCK_PREP"
  fi
  return $rc
}
clock_report() {
  say "  clocks: npu=$(cat /sys/class/devfreq/fdab0000.npu/cur_freq 2>/dev/null)"\
"$( [ "$(cat /sys/class/devfreq/fdab0000.npu/cur_freq 2>/dev/null)" = "1000000000" ] || echo " <-- NOT PINNED")"\
"  dmc=$(cat /sys/class/devfreq/dmc/cur_freq 2>/dev/null)"\
"  soc=$(( $(cat /sys/class/thermal/thermal_zone0/temp 2>/dev/null || echo 0)/1000 ))C"
}
wait_npu_1g() {
  # max_freq is clamped to 800MHz under sustained thermal load and restored on
  # cooling. thermal_zone2 has no passive trip, so this is the only visible signal.
  local t0=$SECONDS
  while (( SECONDS-t0 < 1800 )); do
    npu_at_1g && { say "npu max_freq=1GHz"; clock_report; return 0; }
    sleep 15
  done
  say "ABORT: npu max_freq stuck at $(cat /sys/class/devfreq/fdab0000.npu/max_freq 2>/dev/null)"
  return 1
}

cool() {
  # Wait for COOL_TO. Only abort if the temperature is not FALLING (a runaway),
  # not merely because the previous arm left it hot.
  local t0=$SECONDS t prev=9999 trend=0
  while (( SECONDS-t0 < 300 )); do
    t=$(( $(cat "$ZONE" 2>/dev/null || echo 1000)/1000 ))
    (( t < COOL_TO )) && { say "cooled ${t}c"; return 0; }
    (( t >= prev )) && trend=$((trend+1)) || trend=0
    prev=$t
    (( t > ABORT_TEMP && trend >= 6 )) && { say "ABORT-TEMP runaway ${t}c (no fall in 60s)"; return 1; }
    sleep 10
  done
  say "cool timeout, proceeding at $(( $(cat "$ZONE")/1000 ))c"; return 0
}

PIDF=/tmp/rk3588_queue.pid
lock() {
  if [ -f "$PIDF" ]; then
    local other; other=$(cat "$PIDF" 2>/dev/null)
    if [ -n "$other" ] && kill -0 "$other" 2>/dev/null && [ "$other" != "$$" ]; then
      say "another queue (pid $other) owns the hardware"; return 1
    fi
    rm -f "$PIDF"
  fi
  echo $$ > "$PIDF"
  local w=0
  # Match only real python processes: pgrep -f also matches shell cmdlines that
  # merely CONTAIN the pattern (including this script's launcher).
  bench_up() {
    local p
    for p in $(pgrep -x python3 2>/dev/null; pgrep -x python 2>/dev/null); do
      tr '\0' ' ' < "/proc/$p/cmdline" 2>/dev/null | grep -q "benchmark_inference" && return 0
    done
    for p in $(pgrep -x rkllm_bench 2>/dev/null); do return 0; done
    return 1
  }
  while bench_up; do
    sleep 15; w=$((w+15)); (( w > 3600 )) && { say "ABORT: benchmark busy >1h"; return 1; }
  done
  return 0
}
unlock() { :; }

onpu() {
  local name=$1 width=$2 dtile=$3 extra=$4 dir="$OUT/$1"
  complete "$name" && { say "$name SKIP complete"; return 0; }
  mkdir -p "$dir"
  tree_ok || { say "$name ABORT: tree missing required features"; return 1; }
  mem_ok || { say "$name SKIP low-ram"; return 1; }
  lock || return 1
  cool || { unlock; return 1; }
  wait_npu_1g || { unlock; return 1; }
  clocks_pinned || { unlock; return 1; }
  say "$name tile=$width dtile=$dtile extra=${extra:-none}"
  {
    echo "arm=$name"
    echo "tree=$TREE"
    echo "tree_head=$(git -C "$TREE" rev-parse HEAD 2>/dev/null || echo nogit)"
    echo "tile_columns=$width"
    echo "decode_tile_columns=$dtile"
    echo "extra_env=$extra"
    echo "date=$(date -Is)"
    # prove each requested flag is actually present in this tree
    for f in $extra; do
      k=${f%%=*}
      n=$(grep -rl "$k" --include=*.py --include=*.c "$TREE/tinygrad" 2>/dev/null | wc -l)
      echo "flag_check $k present_in=$n files"
    done
  } > "$dir/arm-manifest.txt"
  cd "$TREE" || { unlock; return 1; }
  # shellcheck disable=SC2086
  env ONPU_WIDE_RAW_SWIGLU=1 ONPU_NPU_DOMAINS=3 ONPU_NPU_DOMAIN_BYTES=3221225472 \
    ONPU_BENCHMARK_CHECKPOINT_SHA256=ff3a1fdb079623ce66db88c005d7cc4c03aa0640e01cac5418cdaa2e9271973b \
    ONPU_EVIDENCE_RUN=chatglm-decode-v4 DEV=CPU HALF=1 JIT=1 CAPTURING=1 PARALLEL=0 \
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
  # Clock integrity: a trial that ended at 800 MHz is not a 1 GHz data point.
  if [ -f "$dir/backend.json" ]; then
    python3 - "$dir/backend.json" "$name" <<'PYEOF' 2>&1 | tee -a "$OUT/queue.log"
import json,sys
d=json.load(open(sys.argv[1]))
t=[x for x in d.get("trials",[]) if not x.get("warmup")]
K="/sys/class/devfreq/fdab0000.npu/cur_freq"
ok=[x for x in t if x["clocks_before"].get(K)=="1000000000" and x["clocks_after"].get(K)=="1000000000"]
# Group measured trials by the NPU clock they finished at. The rknpu driver
# lowers cur_freq below min_freq on thermal load, bypassing devfreq, so we
# cannot pin it away; instead require one bucket with enough trials and always
# compare arms within the same bucket.
import collections, statistics
buckets = collections.defaultdict(list)
for x in t:
    buckets[x["clocks_after"].get(K)].append(x["decode_tps"])
n = len(t)
best = max(buckets.items(), key=lambda kv: len(kv[1]))
k, vals = best
print(f"  CLOCK-GATE {sys.argv[2]}: {n} trials in {len(buckets)} clock bucket(s)")
for clk, v in sorted(buckets.items(), key=lambda kv: -len(kv[1])):
    print(f"    {clk}: n={len(v)} median={statistics.median(v):.4f}")
if len(vals) >= 6:
    print(f"  CLOCK-GATE OK: using {k} bucket (n={len(vals)}, median {statistics.median(vals):.4f})")
elif n >= 6:
    print(f"  CLOCK-GATE WARN: no bucket has 6 trials; largest is {k} n={len(vals)}")
else:
    print(f"  CLOCK-GATE INVALID: only {n} measured trials total")
PYEOF
  fi
  unlock; return $rc
}

rk() {
  local name=$1 dir="$OUT/$1"
  rk_complete "$name" && { say "$name SKIP complete"; return 0; }
  mkdir -p "$dir"
  mem_ok || { say "$name SKIP low-ram"; return 1; }
  lock || return 1
  cool || { unlock; return 1; }
  # RKLLM reference rows must be taken under the SAME pinned clocks as oNPU,
  # or the comparison is not matched-cohort. Its runner records clocks but
  # does not pin them.
  wait_npu_1g || { unlock; return 1; }
  clocks_pinned || { unlock; return 1; }
  say "$name RKLLM start"
  cd "$ROOT" || { unlock; return 1; }
  /home/orangepi/tinygrad/.venv/bin/python "$ROOT/run_rkllm_bench.py" \
    --model "$RKMODEL" --tokens "$TOKENS" --new-tokens 64 --warmups 3 --runs 10 \
    --runner greedy --report "$dir/rkllm-greedy.json" > "$dir/backend.log" 2>&1
  local rc=$?
  say "$name rc=$rc"
  unlock; return $rc
}

# single-instance guard: refuse to start a second queue
if [ -f "$PIDF" ]; then
  other=$(cat "$PIDF" 2>/dev/null)
  if [ -n "$other" ] && [ "$other" != "$$" ] && kill -0 "$other" 2>/dev/null; then
    echo "ABORT: queue already running as pid $other" >&2
    exit 1
  fi
fi
echo $$ > "$PIDF"

say "=== v5 start tree=$TREE out=$OUT cool=${COOL_TO}c abort=${ABORT_TEMP}c"
# A and H bracket thermal drift. Each of B/E/F/G1/G2 differs from A by exactly ONE
# feature, all of which exist only on the current working tree.
onpu A-control               24576 none  ""
# SDK-decode: emit the A16/C4 register recipe that matches RKLLM's captured
# decode task on 104/104 command words (see int8_sdk_decode_body). This is the
# only lever with a register-level explanation for the streaming-rate gap.
onpu S-sdkdecode             24576 none  "ONPU_INT8_SDK_DECODE=1"
onpu S2-sdkdecode-repeat     24576 none  "ONPU_INT8_SDK_DECODE=1"
# E/F target the 12.287 ms host gap (55% of the deficit) by cutting 227 submits
# toward RKLLM's 113. These are the highest-value arms and they have NEVER run
# correctly: v4 set the flag on a tree that did not contain it.
onpu E-downgrp               24576 none  "ONPU_GROUPED_DECODE_DOWN=1"
# The only two genuinely-first-time arms left. exp2 accelerates the CPU SwiGLU
# sigmoid, which is 2.248 ms of the 10.704 ms CPU phase, so a win here feeds the
# host-overlap pathway directly rather than the (unbounded) rate lever.
onpu M-exp2                  24576 none  "ONPU_EXP2_FAST_PATH=1"
# The only overlap mechanism oNPU already has, never A/B'd. It changes the CPU
# pool's idle from spin to WFE, freeing the core that would otherwise burn
# cycles waiting. This targets the 10.704 ms CPU phase that the forecast says
# must be hidden for parity (13.441 of 19.766 ms host).
onpu W-wfe                   24576 none  "ONPU_DECODE_HOST_WFE=1"
onpu N-exp2-scale0           24576 none  "ONPU_EXP2_FAST_PATH=1 ONPU_EXP2_SCALE_BITS=0"
# closing control
onpu H-control-2             24576 none  ""
rk I-rkllm-a
rk J-rkllm-b
say "=== COMPLETE ==="
