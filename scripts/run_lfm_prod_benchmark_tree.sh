#!/usr/bin/env bash
# LFM2.5-VL text decoder with the production dense/LFM profile from
# onpu/rockchip_options.py (dense base + LFM25_450M overrides), at current clocks.
set -uo pipefail
ROOT=/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106
M=/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023
OUT="${TARGET_RUN_DIR:-$ROOT/runs/onpu-lfm-production}"
mkdir -p "$OUT"
cd /home/orangepi/tg-decode-all
# dense base
ONPU_SWIGLU_PREFILL_ROWS=4 ONPU_INT8_EXPERT_DEPTHS=0 ONPU_INT8_NATURAL2304=1 \
ONPU_INT8_DECODE_NARROW_CBUF=0 ONPU_NPU_DOMAINS=1 ONPU_NPU_DOMAIN_BYTES=3221225472 \
ONPU_CPU_TOKEN_INPUTS=1 ONPU_ZERO_PAD_VIEWS=1 \
ONPU_REPLAY_BORROW_OUTPUTS=1 ONPU_REPLAY_BORROW_BATCH=1 ONPU_REPLAY_NATIVE_FROM=1 \
ONPU_SHARED_HOST_POOL=1 ONPU_PREFILL_CPU_TUNING=1 ONPU_CPU_PREFILL_LAYOUT=1 \
ONPU_REPLAY_NATIVE_FROM_LARGE=1 ONPU_CPU_DECODE_POOL=1 ONPU_EXP2_FAST_PATH=1 ONPU_EXP2_SCALE_BITS=1 \
ONPU_FFN_PACKED_UPLOAD=1 ONPU_ASYNC_IRQ_WAKE=1 ONPU_SWIGLU_PACK_STATIC_LAYOUT=1 ONPU_CPU_GQA_PREFILL=0 \
ONPU_INT8_SDK_PREFILL=1 ONPU_INT8_SMALL_DEPTH=0 ONPU_NORM_QUANT=0 ONPU_HOST_POOL_WFE=0 ONPU_DECODE_HOST_WFE=0 \
ONPU_SWIGLU_C4_PREFETCH=16 ONPU_SWIGLU_CHANNEL_SCRATCH=1 ONPU_SWIGLU_BATCHED_PACK=1 ONPU_SWIGLU_K_SPLIT=1 \
ONPU_STATIC_PREFILL=1 ONPU_SHORTCONV_STATIC_PREFILL=1 \
ONPU_REPLAY_EXTRA_PACK_ALIAS=1 ONPU_REPLAY_EXTRA_PACK_NATIVE_CLEAN=0 \
ONPU_BENCHMARK_CHECKPOINT_SHA256=263aca93039e22140d55e046831c700c796affa8143d7638581c488a30c712bc \
DEV=CPU HALF=1 JIT=1 CAPTURING=1 PARALLEL=0 \
PYTHONPATH=/home/orangepi/tg-decode-all \
taskset -c 4-7 /home/orangepi/tinygrad/.venv/bin/python -m extra.rockchip.benchmark_inference \
  --checkpoint "$M/../checkpoints/LFM2.5-VL-450M/LFM2.5-VL-450M-Q8_0.gguf" \
  --input "$M/staged/w8a8-sweep-v1/inputs/lfm25-vl-450m.txt" \
  --device CPU --precision int8 --prefill on --decode on \
  --context 512 --tokens 64 --warmups 3 --runs 3 \
  --chunk-size 128 --tile-columns 24576 \
  --fuse-projections --cpu-attention --native-replay --fused-ffn --fused-qkv \
  --cpu-norm --split-down --cpu-pool --cpu-fast-softmax --cache-cleaning --wake-helper \
  --cpu-prefill-pool --share-projection-weights --fused-swiglu-ffn \
  --scalar-decode-loop --cpu-q8-embedding \
  --report "$OUT/lfm-backend.json" > "$OUT/lfm-backend.log" 2>&1 || echo "lfm prod failed"
ls -l "$OUT"
