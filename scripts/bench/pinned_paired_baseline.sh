#!/usr/bin/env bash
set -uo pipefail
TREE=/home/orangepi/tg-exp-h5; PY=/home/orangepi/tinygrad/.venv/bin/python
M=/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023
CKPT=/home/orangepi/vlm-bench/baseline-20261021/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf
RKMODEL=/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/artifacts/MiniCPM3-4B_RK3588_w8a8.rkllm
TOKENS=$M/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens
OUT=${OUTDIR:-/home/orangepi/oNPU/analysis/minicpm3/prefill}/pinned-$(date +%Y%m%d-%H%M%S); mkdir -p "$OUT/rkllm" "$OUT/onpu"
WIN=(ONPU_MLA_CAUSAL_WORK=1 ONPU_MLA_FUSED_SOFTMAX=1 ONPU_CPU_MLA_PROJECTION_POOL=1
  ONPU_INT8_DECODE_NARROW_CBUF=0 ONPU_SWIGLU_K_SPLIT=0 ONPU_SHARED_HOST_POOL=0
  ONPU_MERGE_SUBMITS=2 ONPU_REPLAY_FAST_VALID=1 ONPU_BLOCK_DOMAIN_ORDER=1
  ONPU_MLA_HEAD_BLOCK=4 ONPU_MLA_PROJ_BLOCKED=1 ONPU_MLA_QK_SOFTMAX=1
  ONPU_MLA_FUSED_ATTN=1 ONPU_MLA_FUSED_QUERY=1 ONPU_CPU_RMS_ALL_WIDTHS=1
  ONPU_HOST_REALIZE_NORM_WEIGHTS=1 ONPU_NORM_QUANT_DECODE=1 ONPU_FFN_GROUP_POOL_ALL=1
  ONPU_FFN_DOWN_MERGE=1 ONPU_CPU_RMS_ALL_ROWS=1 ONPU_CPU_DECODE_POOL=1 ONPU_HOST_POOL_WFE=1
  ONPU_DECODE_HOST_WFE=0 ONPU_EXP2_SCALE_BITS=1 ONPU_INT8_ROW_FOLD=1 ONPU_MLA_VALUE_ROWMAJOR=1
  ONPU_MLA_ATTN_ROWS=2 ONPU_PREFILL_QUANT_SHARE=1 ONPU_PREFILL_RESIDUAL_FUSE=1
  ONPU_MLA_PROJ_KPAIR=1 ONPU_MLA_PROJ_F32W=1 ONPU_SWIGLU_BATCHED_PACK=1 ONPU_SWIGLU_CHANNEL_SCRATCH=1
  ONPU_CPU_TOKEN_INPUTS=1 ONPU_FFN_PACKED_UPLOAD=1 ONPU_REPLAY_BORROW_BATCH=1 ONPU_REPLAY_BORROW_OUTPUTS=1
  ONPU_REPLAY_NATIVE_FROM=1 ONPU_REPLAY_NATIVE_FROM_LARGE=1 ONPU_ZERO_PAD_VIEWS=1)
T(){ cat /sys/class/thermal/thermal_zone0/temp; }
gate(){ local t=$(( $(T)/1000 )); [ "$t" -le 60 ] || { echo "TEMP GATE FAIL ${t}C"; return 1; }
  [ "$(cat /sys/class/devfreq/dmc/cur_freq)" = 2112000000 ] || { echo "DDR NOT PINNED"; return 1; }
  [ "$(cat /sys/class/devfreq/fdab0000.npu/cur_freq)" = 1000000000 ] || { echo "NPU NOT PINNED"; return 1; }
  [ "$(cat /sys/devices/system/cpu/cpufreq/policy6/scaling_cur_freq)" = 2256000 ] || { echo "CPU6 NOT MAX"; return 1; }
  echo "  gate OK: ${t}C ddr=$(cat /sys/class/devfreq/dmc/cur_freq) npu=1GHz cpu6=2.256"; }
echo "=== PINNED PAIRED START $(date -Is) OUT=$OUT" | tee "$OUT/run.log"
gate || exit 9
run_rk(){ local f=$1; cat "$RKMODEL" > /dev/null
  ( cd /home/orangepi/vlm-bench/rkllm-target-reproduction-20261106 && "$PY" run_rkllm_bench.py \
    --model "$RKMODEL" --tokens "$TOKENS" --new-tokens 64 --warmups 3 --runs 5 \
    --runner official --report "$OUT/rkllm/$f.json" > "$OUT/rkllm/$f.log" 2>&1 ) || echo "RK FAIL $f"
  echo "  rkllm $f done temp $(( $(T)/1000 ))C ddr=$(cat /sys/class/devfreq/dmc/cur_freq)" | tee -a "$OUT/run.log"; }
gate && run_rk rkllm; gate && run_rk rkllm2; gate && run_rk rkllm3
gate || exit 9
( cd "$TREE"; env "${WIN[@]}" ONPU_REPLAY_PROFILE=1 ONPU_REPLAY_PROFILE_OUT="$OUT/onpu/profile.jsonl" \
  DEV=CPU HALF=1 JIT=1 CAPTURING=1 PARALLEL=8 CC=clang PYTHONPATH="$TREE" taskset -c 4-7 \
  "$PY" -m extra.rockchip.benchmark_inference --checkpoint "$CKPT" --input "$TOKENS" \
  --device CPU --precision int8 --prefill on --decode on --context 512 --tokens 64 --warmups 3 --runs 5 \
  --chunk-size 128 --tile-columns 24384 --fuse-projections --cpu-attention --native-replay --fused-qkv \
  --cpu-norm --split-down --cpu-fast-softmax --cache-cleaning --wake-helper --share-projection-weights \
  --cpu-pool --cpu-prefill-pool --fused-ffn --defer-weight-realization --file-backed-cpu-weights \
  --fused-swiglu-ffn --fused-swiglu-decode --trim-preparation-cache --cpu-mla-weights --cpu-mla-attention \
  --cpu-mla-projections --cpu-mla-pack-once --cpu-mla-decode-pool --report "$OUT/onpu/onpu.json" \
  > "$OUT/onpu/onpu.log" 2>&1 ) || echo ONPUFAIL
echo "  onpu done temp $(( $(T)/1000 ))C" | tee -a "$OUT/run.log"
echo "=== DONE $(date -Is) OUT=$OUT" | tee -a "$OUT/run.log"
