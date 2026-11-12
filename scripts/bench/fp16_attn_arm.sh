#!/usr/bin/env bash
# One FP16-NPU-attention prefill arm on /home/orangepi/tg-exp-attnnpu (the CUT lever tree).
# Usage: fp16_attn_arm.sh OUTDIR [extra ONPU_ flags...]
# Requires clocks pinned (sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh).
set -uo pipefail
TREE=/home/orangepi/tg-exp-attnnpu
PY=/home/orangepi/tinygrad/.venv/bin/python
CKPT=/home/orangepi/vlm-bench/baseline-20261021/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf
TOKENS=/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens
OUT=${1:?need OUTDIR}; shift || true
mkdir -p "$OUT"
T(){ cat /sys/class/thermal/thermal_zone0/temp; }
# shipped winning decode/prefill flags (same block the baseline cohort used)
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
( cd "$TREE"; env "${WIN[@]}" "$@" DEV=CPU HALF=1 JIT=1 CAPTURING=1 PARALLEL=8 CC=clang PYTHONPATH="$TREE" taskset -c 4-7 \
  "$PY" -m extra.rockchip.benchmark_inference --checkpoint "$CKPT" --input "$TOKENS" \
  --device CPU --precision int8 --prefill on --decode on --context 512 --tokens 64 --warmups 3 --runs 5 \
  --chunk-size 128 --tile-columns 24384 --fuse-projections --cpu-attention --native-replay --fused-qkv \
  --cpu-norm --split-down --cpu-fast-softmax --cache-cleaning --wake-helper --share-projection-weights \
  --cpu-pool --cpu-prefill-pool --fused-ffn --defer-weight-realization --file-backed-cpu-weights \
  --fused-swiglu-ffn --fused-swiglu-decode --trim-preparation-cache --cpu-mla-weights --cpu-mla-attention \
  --cpu-mla-projections --cpu-mla-pack-once --cpu-mla-decode-pool --report "$OUT/onpu.json" \
  > "$OUT/onpu.log" 2>&1 ) || echo ARMFAIL
echo "arm done temp $(( $(T)/1000 ))C"
