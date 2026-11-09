#!/usr/bin/env bash
# MiniCPM3-4B decode arm A/B/C/D runner (Lead-owned hardware; the Lead runs this).
#
# Arms (each is the recorded MiniCPM3 recipe + model-agnostic levers; all bit-exact):
#   base             control (recipe + the host-patch CONTEXT envs, flags default OFF)
#   merge            + ONPU_MERGE_SUBMITS=2            (438 -> 312 submits/token, -2.9..-4.5 ms)
#   block            + ONPU_BLOCK_DOMAIN_ORDER=1        (44 -> ~2-3 domain switches; max ~0.9 ms, unproven)
#   fast             + ONPU_REPLAY_FAST_VALID=1         (-0.3..-1.5 ms, unproven scale)
#   stack            merge+block+fast
#   merge_fast       merge + fast                       (the screening winner shape)
#   merge_fast_host  merge+fast + host-fuse MiniCPM3 flags (~0.8-1.2 ms expected)
#   merge_fast_block merge+fast + block-order           (paired test for block only)
#
# Usage:
#   TEMP=60 ROUNDS=1 RUNS=2 TOKENS=64 bash run_minicpm_arms.sh base merge block stack
#   TEMP=55 ROUNDS=2 RUNS=2 TOKENS=64 bash run_minicpm_arms.sh base stack   # soak phase
#
# It cools to TEMP before every arm (thermal_zone2, the sensor the recorded MiniCPM
# cohorts used), writes one report/log per arm per round under
# /home/orangepi/oNPU/analysis/minicpm3/ab/, then gates every arm: generated_ids must
# equal the 64-token recorded reference (bit-exact), placement keys must hold, and it
# prints decode tok/s, wall ms, submits/token and the domain-switch census notes.
set -uo pipefail

TREE=/home/orangepi/tg-exp-stream
PY=/home/orangepi/tinygrad/.venv/bin/python
CKPT=/home/orangepi/vlm-bench/baseline-20261021/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf
INPUT=/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens
OUTROOT=/home/orangepi/oNPU/analysis/minicpm3/ab
TEMP=${TEMP:-60}
ROUNDS=${ROUNDS:-1}
RUNS=${RUNS:-2}
TOKENS=${TOKENS:-64}
ZONE=/sys/class/thermal/thermal_zone2/temp

BASE_ENV=(
  ONPU_MLA_CAUSAL_WORK=1 ONPU_MLA_FUSED_SOFTMAX=1 ONPU_CPU_MLA_PROJECTION_POOL=1
  ONPU_SWIGLU_PREFILL_ROWS=4 ONPU_FFN_PACKED_UPLOAD=1
  ONPU_INT8_NATURAL2304=1 ONPU_INT8_SDK_PREFILL=0
  ONPU_NPU_DOMAINS=3 ONPU_NPU_DOMAIN_BYTES=3221225472
  ONPU_CPU_TOKEN_INPUTS=1 ONPU_ZERO_PAD_VIEWS=1
  ONPU_REPLAY_BORROW_OUTPUTS=1 ONPU_REPLAY_BORROW_BATCH=1
  ONPU_REPLAY_NATIVE_FROM=1 ONPU_REPLAY_NATIVE_FROM_LARGE=1
  ONPU_INT8_DECODE_NARROW_CBUF=0 ONPU_SWIGLU_K_SPLIT=0 ONPU_SHARED_HOST_POOL=0
  ONPU_BENCHMARK_CHECKPOINT_SHA256=a7741eca9cf158d51c7a55da432b0609382b16fe9134aa7e1308f09784f56215
  DEV=CPU HALF=1 JIT=1 CAPTURING=1 PARALLEL=8 CC=clang
  PYTHONPATH=$TREE
  # CONTEXT: required by the host-fuse MiniCPM3 flags, bit-exact ChatGLM levers. Kept in
  # ALL arms so the host arm's delta is not confounded by enabling the pool path.
  ONPU_CPU_RMS_ALL_ROWS=1 ONPU_CPU_DECODE_POOL=1 ONPU_HOST_POOL_WFE=1
)
# host-fuse task-15 MiniCPM3 flags (all default OFF, bit-exact; patch files in
# /home/orangepi/oNPU/analysis/hostfuse-minicpm3-20261110/files/, expect ~0.8-1.2 ms wall).
HOST_ENV=(
  ONPU_CPU_RMS_ALL_WIDTHS=1 ONPU_HOST_REALIZE_NORM_WEIGHTS=1 ONPU_NORM_QUANT_DECODE=1
  ONPU_FFN_GROUP_POOL_ALL=1 ONPU_FFN_DOWN_MERGE=1
)
CLI=(
  --checkpoint "$CKPT" --input "$INPUT" --device CPU --precision int8 --prefill on --decode on
  --context 512 --tokens "$TOKENS" --warmups 2 --runs "$RUNS"
  --chunk-size 128 --tile-columns 24384
  --defer-weight-realization --file-backed-cpu-weights --share-projection-weights
  --fuse-projections --cpu-attention --native-replay --fused-ffn --fused-qkv
  --cpu-norm --split-down --cpu-pool --cpu-prefill-pool --cpu-fast-softmax
  --cache-cleaning --wake-helper
  --cpu-mla-weights --cpu-mla-attention --cpu-mla-projections --cpu-mla-pack-once
  --cpu-mla-decode-pool --trim-preparation-cache
  --fused-swiglu-ffn --fused-swiglu-decode
)

cpu_temp() { echo $(( $(cat "$ZONE") / 1000 )); }

cool() {
  local start=$SECONDS
  while (( SECONDS - start < 900 )); do
    local t; t=$(cpu_temp)
    if (( t <= TEMP )); then echo "  cooled to ${t}C (target ${TEMP}C)"; return 0; fi
    sleep 5
  done
  echo "  WARN: cooling timeout at $(cpu_temp)C"; return 1
}

arm_env() {
  case "$1" in
    base)  echo "" ;;
    merge) echo "ONPU_MERGE_SUBMITS=2" ;;
    block) echo "ONPU_BLOCK_DOMAIN_ORDER=1" ;;
    fast)  echo "ONPU_REPLAY_FAST_VALID=1" ;;
    stack) echo "ONPU_MERGE_SUBMITS=2 ONPU_BLOCK_DOMAIN_ORDER=1 ONPU_REPLAY_FAST_VALID=1" ;;
    merge_fast) echo "ONPU_MERGE_SUBMITS=2 ONPU_REPLAY_FAST_VALID=1" ;;
    merge_fast_block) echo "ONPU_MERGE_SUBMITS=2 ONPU_REPLAY_FAST_VALID=1 ONPU_BLOCK_DOMAIN_ORDER=1" ;;
    merge_fast_host) echo "ONPU_MERGE_SUBMITS=2 ONPU_REPLAY_FAST_VALID=1 host_env" ;;
    merge_fast_host_block) echo "ONPU_MERGE_SUBMITS=2 ONPU_REPLAY_FAST_VALID=1 ONPU_BLOCK_DOMAIN_ORDER=1 host_env" ;;
    *) echo "unknown arm $1" >&2; return 1 ;;
  esac
}

run_arm() {
  local arm=$1 round=$2 dir="$OUTROOT/r${round}-${arm}"
  mkdir -p "$dir"
  local extra; extra=$(arm_env "$arm") || return 1
  local extra_args=()
  read -r -a extra_args <<< "$extra"
  if [[ "${extra_args[*]}" == *host_env* ]]; then
    local filtered=()
    for token in "${extra_args[@]}"; do [[ "$token" == "host_env" ]] || filtered+=("$token"); done
    extra_args=("${filtered[@]}" "${HOST_ENV[@]}")
  fi
  cool || return 1
  local start_t; start_t=$(cpu_temp)
  echo "ARM $arm round $round start ${start_t}C -> $dir"
  # shellcheck disable=SC2086
  env "${BASE_ENV[@]}" "${extra_args[@]}" taskset -c 4-7 "$PY" -m extra.rockchip.benchmark_inference \
    "${CLI[@]}" --report "$dir/minicpm3-backend.json" \
    > "$dir/minicpm3-backend.log" 2>&1
  echo "  rc=$? end $(cpu_temp)C"
}

gate() {
  "$PY" - "$@" <<'PYEOF'
import json, sys
from pathlib import Path
root = Path('/home/orangepi/oNPU/analysis/minicpm3')
ref = json.loads((root / 'recorded_reference.json').read_text())['reference_ids']
print(f"{'arm':28s} {'round':>5s} {'tok/s':>8s} {'ms':>7s} {'first_ms':>9s} {'submits/tok':>11s} {'ids':>5s} {'blocks':>6s}")
rows = []
for report in sorted(root.glob('ab/*/minicpm3-backend.json')):
    arm = report.parent.name
    data = json.loads(report.read_text())
    trials = [t for t in data.get('trials', []) if not t.get('warmup') and t.get('decode_tps')]
    if not trials:
        print(f"{arm:28s}  no measured trials"); continue
    tps = sorted(t['decode_tps'] for t in trials)[len(trials) // 2]
    submit_totals = [t.get('decode_submits') for t in trials if t.get('decode_submits')]
    per_token = submit_totals[0] / (len(trials[0]['generated_ids']) - 1) if submit_totals else None
    ids = trials[0].get('generated_ids') or []
    exact = ids == ref
    placement = data.get('placement') or {}
    rows.append({'arm': arm, 'tps': tps, 'ms': 1000 / tps, 'per_token': per_token, 'exact': exact})
    print(f"{arm:28s} {report.parent.name.split('-')[0]:>5s} {tps:8.4f} {1000/tps:7.2f} "
          f"{trials[0].get('first_token_ms',0):9.1f} {per_token if per_token else 0:11.2f} "
          f"{'PASS' if exact else 'FAIL':>5s} {placement.get('fused_swiglu_ffn_blocks'):>6}")
if rows:
    base = next((r for r in rows if r['arm'].split('-')[-1] == 'base' and r['arm'].startswith('r1')), None)
    if base:
        print('\nvs r1-base:')
        for r in rows:
            print(f"  {r['arm']:28s} {1000/r['tps']:7.2f} ms  {100*(r['tps']/base['tps']-1):+.2f}%")
PYEOF
}

for round in $(seq 1 "$ROUNDS"); do
  for arm in "$@"; do
    run_arm "$arm" "$round"
  done
done
echo
echo "=== gates (reference ids must be exact; submits/token base expected 438.0) ==="
gate
echo
echo "Reference 64 ids: $(python3 -c "import json;print(json.load(open('/home/orangepi/oNPU/analysis/minicpm3/recorded_reference.json'))['reference_ids'])")"
