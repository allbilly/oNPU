#!/usr/bin/env bash
# MiniCPM3-4B PREFILL-only native per-label profile probe (Lead runs; ~3-5 min).
#
# Purpose: replace every EST in PREFILL_BUDGET.md with a measured per-label split
# of the recorded ~2407 ms prefill (q-split 2300 ms) on the current recipe.
# The probe keeps the exact recorded recipe (run_onpu_minicpm_only.sh) and only
# adds ONPU_REPLAY_PROFILE + ONPU_REPLAY_PROFILE_OUT, shrinks the request to
# tokens=2 (1 prefill + 1 decode step) and uses 3 warmups (native replay for
# prefill only engages after the warmup calls; the clean cohort used 3).
#
# Outputs:
#   $OUT/minicpm3-backend.json   trials (first_token_ms per call), submit counts,
#                                native_execution.runs, placement
#   $OUT/profile.jsonl           one cumulative snapshot per native replay run;
#                                prefill rows have submits ~= 934, decode rows 438
#
# Expected shape of the result:
#   - prefill rows present in profile.jsonl (if native prefill engaged; if absent
#     the script still yields TTFT per call and the native_execution.runs field)
#   - label sum ~= TTFT (prefill is additive; no CPU/NPU overlap)
#   - top labels should be ROCKCHIP:rockchip_int8_64_12288_2560 (~780 ms over the
#     whole phase) then the CPU MLA projection/qk/pv labels and copies.
#
# Env: TREE=<stack tree> (default tg-exp-stream; use /home/orangepi/tinygrad to
# match the Nov-6 recorded tree), OUT=<dir>, CAUSAL=0 for the optional second
# arm that disables the MLA causal-work shortcut (measures the attention share).
set -uo pipefail
TREE="${TREE:-/home/orangepi/tg-exp-stream}"
OUT="${OUT:-/home/orangepi/oNPU/analysis/minicpm3/prefill/profile-run}"
CAUSAL="${CAUSAL:-1}"
M=/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023
PY=/home/orangepi/tinygrad/.venv/bin/python
mkdir -p "$OUT"
rm -f "$OUT/profile.jsonl"

cd "$TREE"
ONPU_REPLAY_PROFILE=1 ONPU_REPLAY_PROFILE_OUT="$OUT/profile.jsonl" \
ONPU_MLA_CAUSAL_WORK="$CAUSAL" ONPU_MLA_FUSED_SOFTMAX=1 ONPU_CPU_MLA_PROJECTION_POOL=1 \
ONPU_SWIGLU_PREFILL_ROWS=4 ONPU_FFN_PACKED_UPLOAD=1 \
ONPU_INT8_NATURAL2304=1 ONPU_INT8_SDK_PREFILL=0 \
ONPU_NPU_DOMAINS=3 ONPU_NPU_DOMAIN_BYTES=3221225472 \
ONPU_CPU_TOKEN_INPUTS=1 ONPU_ZERO_PAD_VIEWS=1 \
ONPU_REPLAY_BORROW_OUTPUTS=1 ONPU_REPLAY_BORROW_BATCH=1 \
ONPU_REPLAY_NATIVE_FROM=1 ONPU_REPLAY_NATIVE_FROM_LARGE=1 \
ONPU_INT8_DECODE_NARROW_CBUF=0 ONPU_SWIGLU_K_SPLIT=0 ONPU_SHARED_HOST_POOL=0 \
ONPU_HOST_POOL_WFE=1 ONPU_DECODE_HOST_WFE=0 ONPU_EXP2_SCALE_BITS=1 \
ONPU_BENCHMARK_CHECKPOINT_SHA256=a7741eca9cf158d51c7a55da432b0609382b16fe9134aa7e1308f09784f56215 \
DEV=CPU HALF=1 JIT=1 CAPTURING=1 PARALLEL=8 CC=clang \
PYTHONPATH="$TREE" \
taskset -c 4-7 "$PY" -m extra.rockchip.benchmark_inference \
  --checkpoint "$M/../checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf" \
  --input "$M/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens" \
  --device CPU --precision int8 --prefill on --decode on \
  --context 512 --tokens 2 --warmups 3 --runs 2 \
  --chunk-size 128 --tile-columns 24384 \
  --defer-weight-realization --file-backed-cpu-weights --share-projection-weights \
  --fuse-projections --cpu-attention --native-replay --fused-ffn --fused-qkv \
  --cpu-norm --split-down --cpu-pool --cpu-prefill-pool --cpu-fast-softmax \
  --cache-cleaning --wake-helper \
  --cpu-mla-weights --cpu-mla-attention --cpu-mla-projections --cpu-mla-pack-once \
  --cpu-mla-decode-pool --trim-preparation-cache \
  --fused-swiglu-ffn --fused-swiglu-decode \
  --report "$OUT/minicpm3-backend.json" > "$OUT/minicpm3-backend.log" 2>&1
rc=$?
echo "benchmark rc=$rc  (report/log/profile in $OUT)"
ls -l "$OUT"

"$PY" /home/orangepi/oNPU/analysis/minicpm3/prefill/analyze_prefill_profile.py \
  --report "$OUT/minicpm3-backend.json" --profile "$OUT/profile.jsonl"
exit $rc
