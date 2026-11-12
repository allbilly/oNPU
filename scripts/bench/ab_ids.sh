#!/usr/bin/env bash
# A/B the generated ids with ONE flag changed: ONPU_ATTN_FP16_NPU 0 vs 1.
# Both arms run back-to-back on a clean box, same env otherwise, same tree.
# This isolates the lever as the only difference, killing the cross-cohort confound.
set -uo pipefail
PY=/home/orangepi/tinygrad/.venv/bin/python
TREE=/home/orangepi/tg-exp-attnnpu
CKPT=/home/orangepi/vlm-bench/baseline-20261021/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf
TOKENS=/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens
OUT=${1:?OUTDIR}
mkdir -p "$OUT"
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
  ONPU_REPLAY_NATIVE_FROM=1 ONPU_REPLAY_NATIVE_FROM_LARGE=1 ONPU_ZERO_PAD_VIEWS=1)
arm(){ local f=$1 flag=$2 jit=${3:-1}
 local PROF_ENV="ONPU_REPLAY_PROFILE=1 ONPU_REPLAY_PROFILE_OUT=$OUT/profile_$f.jsonl ONPU_REPLAY_DUMP_DTYPES=$OUT/dt_$f.jsonl"
 ( cd "$TREE"; env "${WIN[@]}" "ONPU_ATTN_FP16_NPU=$flag" $PROF_ENV DEV=CPU HALF=1 JIT=$jit CAPTURING=1 PARALLEL=8 CC=clang \
   PYTHONPATH="$TREE" taskset -c 4-7 "$PY" -m extra.rockchip.benchmark_inference --checkpoint "$CKPT" \
   --input "$TOKENS" --device CPU --precision int8 --prefill on --decode on --context 512 --tokens 64 \
   --warmups 3 --runs 1 --chunk-size 128 --tile-columns 24384 --fuse-projections --cpu-attention \
   --native-replay --fused-qkv --cpu-norm --split-down --cpu-fast-softmax --cache-cleaning --wake-helper \
   --share-projection-weights --cpu-pool --cpu-prefill-pool --fused-ffn --defer-weight-realization \
   --file-backed-cpu-weights --fused-swiglu-ffn --fused-swiglu-decode --trim-preparation-cache \
   --cpu-mla-weights --cpu-mla-attention --cpu-mla-projections --cpu-mla-pack-once --cpu-mla-decode-pool \
   --report "$OUT/$f.json" > "$OUT/$f.log" 2>&1 ) || echo "ARMFAIL $f"
 echo "$f done ($(date +%H:%M:%S))"; }
echo "=== AB_IDS START $(date -Is) OUT=$OUT" | tee "$OUT/run.log"
arm exact 0 1
arm fp16  1 1
echo "=== AB_IDS DONE $(date -Is)" | tee -a "$OUT/run.log"
