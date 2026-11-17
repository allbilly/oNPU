#!/usr/bin/env bash
# Retime one scoreboard model on the current stack.
# Usage: retime_model.sh <key> [OUTDIR]
#   key = the short name used in SCOREBOARD.md (e.g. qwen2-0.5b, lfm25vl)
# Protocol: 128 in / 64 out / ctx 512 / int8 / 3 warmups + 5 runs, same as the soaks.
set -uo pipefail
PY=/home/orangepi/tinygrad/.venv/bin/python
TREE=${TREE:-/home/orangepi/tg-decode-all}
CK=/home/orangepi/vlm-bench/baseline-20261021
MAIN=$CK/main-task-20261023

declare -A CKPT=(
 [qwen2-0.5b]="$CK/Qwen2-0.5B-Instruct-Q8_0.gguf"
 [minicpm4-0.5b]="$CK/checkpoints/MiniCPM4-0.5B/MiniCPM4-0.5B.Q8_0.gguf"
 [tinyllama-1.1b]="$CK/tinyllama-1.1b-chat-v1.0.Q8_0.gguf"
 [qwen2.5-1.5b]="$CK/qwen2.5-1.5b-instruct-q8_0.gguf"
 [rwkv7]="$CK/checkpoints/RWKV7-1.5B/RWKV7-Goose-World3-1.5B-HF.Q8_0.gguf"
 [internlm2]="$CK/checkpoints/InternLM2-1.8B/internlm2-chat-1_8b.Q8_0.gguf"
 [gemma2]="$CK/checkpoints/Gemma2-2B/gemma-2-2b-it-Q8_0.gguf"
 [gemma3n]="$CK/checkpoints/Gemma3n-2B/google_gemma-3n-E2B-it-Q8_0.gguf"
 [telechat2]="$CK/checkpoints/TeleChat2-3B/TeleChat2-3B-f16.gguf"
 [phi3]="$CK/checkpoints/Phi3-3.8B/Phi-3-mini-4k-instruct-Q8_0.gguf"
 [qwen3vl]="$CK/checkpoints/Qwen3-VL-2B/Qwen3VL-2B-Instruct-Q8_0.gguf"
 [deepseek-ocr]="$CK/checkpoints/DeepSeekOCR-3B(A570M)/DeepSeek-OCR-Q8_0.gguf"
 [qwen35-0.8b]="$CK/checkpoints/Qwen3.5-0.8B/Qwen3.5-0.8B-Q8_0.gguf"
 [qwen35-2b]="$CK/checkpoints/Qwen3.5-2B/Qwen3.5-2B-Q8_0.gguf"
 [qwen35-4b]="$CK/checkpoints/Qwen3.5-4B/Qwen3.5-4B-Q8_0.gguf"
 [gemma4]="$CK/checkpoints/Gemma4-E2B/google_gemma-4-E2B-it-Q8_0.gguf"
 [lfm25vl]="$CK/checkpoints/LFM2.5-VL-450M/LFM2.5-VL-450M-Q8_0.gguf"
 [spark25]="$CK/checkpoints/Spark-X2.5-1.7B/Spark-X2.5-1.7B-Q8_0.gguf"
 [minicpm3]="$CK/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf"
 [chatglm3]="$CK/checkpoints/ChatGLM3-6B/chatglm3-6b.Q8_0.gguf"
)
declare -A TOK=(
 [qwen2-0.5b]=$CK/qwen2-0.5b.tokens
 [minicpm4-0.5b]=$CK/minicpm4-0.5b.tokens
 [tinyllama-1.1b]=$CK/tinyllama-1.1b.tokens
 [qwen2.5-1.5b]=$CK/qwen2.5-1.5b.tokens
 [rwkv7]=$CK/rwkv7-1.5b.tokens
 [internlm2]=$CK/internlm2-1.8b.tokens
 [gemma2]=$CK/gemma2-2b-normfix.tokens
 [gemma3n]=$CK/gemma3n-e2b.tokens
 [telechat2]=$CK/telechat2-3b.tokens
 [phi3]=$CK/phi3-3.8b.tokens
 [qwen3vl]=$CK/qwen3vl-2b.tokens
 [deepseek-ocr]=$CK/deepseek-ocr-3b.tokens
 [qwen35-0.8b]=$CK/qwen35-0.8b.tokens
 [qwen35-2b]=$CK/qwen35-2b.tokens
 [qwen35-4b]=$CK/qwen35-4b.tokens
 [gemma4]=$CK/gemma4-e2b.tokens
 [lfm25vl]=$CK/lfm25vl-450m.tokens
 [spark25]=$CK/spark25-1.1b.tokens
 [minicpm3]=$CK/minicpm3-4b.tokens
 [chatglm3]=$CK/chatglm3-6b.tokens
)
# Per-model extra CLI flags, only where the model needs them.
declare -A EXTRA=(
 [minicpm3]="--cpu-mla-weights --cpu-mla-attention --cpu-mla-projections --cpu-mla-pack-once --cpu-mla-decode-pool"
 [rwkv7]="--cpu-recurrent-scan --cpu-rwkv-weights"
 [gemma4]="--cpu-gelu --cpu-erf-gelu"
 [gemma3n]="--cpu-gelu"
 [phi3]="--cpu-gelu"
 [deepseek-ocr]="--cpu-erf-gelu"
)

key=${1:?need model key}; OUT=${2:-/home/orangepi/oNPU/analysis/retime-20261113/$key}
mkdir -p "$OUT"
cp=${CKPT[$key]:-}; tk=${TOK[$key]:-}
[ -f "$cp" ] || { echo "NO CHECKPOINT for $key"; exit 2; }
[ -f "$tk" ] || { echo "NO TOKENS for $key"; exit 2; }
TARGET_PROMPT_TOKENS=128
REPORT="$OUT/report.json"
[ ! -e "$REPORT" ] || { echo "REFUSING to overwrite existing report: $REPORT"; exit 2; }
[ ! -e "$OUT/run.log" ] || { echo "REFUSING to overwrite existing log: $OUT/run.log"; exit 2; }
[ -f "$TREE/extra/rockchip/benchmark_inference.py" ] || {
  echo "NO benchmark runner in TREE=$TREE"
  exit 2
}
input_tokens=$(python3 - "$tk" <<'PY'
from pathlib import Path
import sys
print(len(Path(sys.argv[1]).read_text().split()))
PY
)
[ "$input_tokens" -eq "$TARGET_PROMPT_TOKENS" ] || {
  echo "INVALID prompt: $tk has $input_tokens tokens, expected exactly $TARGET_PROMPT_TOKENS"
  exit 2
}

# validity gates that need no root: NPU + DDR pinned, performance governor
gate(){ local bad=0
  [ "$(cat /sys/class/devfreq/fdab0000.npu/cur_freq)" = 1000000000 ] || { echo "GATE: NPU not 1 GHz"; bad=1; }
  [ "$(cat /sys/class/devfreq/dmc/cur_freq)" = 2112000000 ] || { echo "GATE: DDR not pinned"; bad=1; }
  [ "$(cat /sys/devices/system/cpu/cpufreq/policy6/scaling_governor)" = performance ] || { echo "GATE: CPU6 not performance"; bad=1; }
  [ "$(cat /sys/devices/system/cpu/cpufreq/policy4/scaling_governor)" = performance ] || { echo "GATE: CPU4 not performance"; bad=1; }
  local t=$(( $(cat /sys/class/thermal/thermal_zone0/temp)/1000 ))
  [ "$t" -le 60 ] || { echo "GATE: temp ${t}C > 60C"; bad=1; }
  # another run in flight?
  [ -e /home/orangepi/oNPU/.hw-lock ] && { echo "GATE: hw-lock present"; bad=1; }
  return $bad; }
gate || exit 3

echo "=== $key : $(basename "$cp") at $(date -Is)"
echo "    temp $(($(cat /sys/class/thermal/thermal_zone0/temp)/1000))C  mem $(free -m | awk '/^Mem:/{print $7}')MB avail"
( cd "$TREE"
  env ONPU_MLA_CAUSAL_WORK=1 ONPU_MLA_FUSED_SOFTMAX=1 ONPU_CPU_MLA_PROJECTION_POOL=1 \
      ONPU_SWIGLU_PREFILL_ROWS=4 ONPU_FFN_PACKED_UPLOAD=1 ONPU_INT8_NATURAL2304=1 ONPU_INT8_SDK_PREFILL=0 \
      ONPU_NPU_DOMAINS=3 ONPU_NPU_DOMAIN_BYTES=3221225472 ONPU_CPU_TOKEN_INPUTS=1 ONPU_ZERO_PAD_VIEWS=1 \
      ONPU_REPLAY_BORROW_OUTPUTS=1 ONPU_REPLAY_BORROW_BATCH=1 ONPU_REPLAY_NATIVE_FROM=1 \
      ONPU_REPLAY_NATIVE_FROM_LARGE=1 ONPU_INT8_DECODE_NARROW_CBUF=0 ONPU_SWIGLU_K_SPLIT=0 \
      ONPU_SHARED_HOST_POOL=0 ONPU_MERGE_SUBMITS=2 ONPU_REPLAY_FAST_VALID=1 ONPU_BLOCK_DOMAIN_ORDER=1 \
      ONPU_MLA_HEAD_BLOCK=4 ONPU_MLA_PROJ_BLOCKED=1 ONPU_MLA_QK_SOFTMAX=1 ONPU_MLA_FUSED_ATTN=1 \
      ONPU_MLA_FUSED_QUERY=1 ONPU_SWIGLU_BATCHED_PACK=1 ONPU_SWIGLU_CHANNEL_SCRATCH=1 \
      ONPU_EXP2_FAST_PATH=1 ONPU_EXP2_SCALE_BITS=1 ONPU_CPU_DECODE_POOL=1 ONPU_HOST_POOL_WFE=1 \
      ONPU_CPU_RMS_ALL_ROWS=1 ONPU_GROUPED_DECODE_DOWN=1 ONPU_INT8_REUSE_ACTIVATION=1 \
      DEV=CPU HALF=1 JIT=1 CAPTURING=1 PARALLEL=0 PYTHONPATH="$TREE" \
  taskset -c 4-7 "$PY" -m extra.rockchip.benchmark_inference \
    --checkpoint "$cp" --input "$tk" --device CPU --precision int8 --prefill on --decode on \
    --context 512 --tokens 64 --warmups 3 --runs 5 --chunk-size 128 --tile-columns 24576 \
    --fuse-projections --cpu-attention --native-replay --fused-qkv --cpu-norm --split-down \
    --cpu-fast-softmax --cache-cleaning --wake-helper --share-projection-weights --cpu-pool \
    --cpu-prefill-pool --fused-ffn --defer-weight-realization --file-backed-cpu-weights \
    --fused-swiglu-ffn --fused-swiglu-decode --trim-preparation-cache --cpu-q8-embedding \
    ${EXTRA[$key]:-} \
    --report "$REPORT" > "$OUT/run.log" 2>&1
) ; rc=$?
echo "    exit=$rc  temp_now=$(($(cat /sys/class/thermal/thermal_zone0/temp)/1000))C"
if [ "$rc" -ne 0 ]; then exit "$rc"; fi
"$PY" /home/orangepi/oNPU/scripts/bench/qualify_retime_report.py \
  "$REPORT" "$tk" "$TREE/extra/rockchip/benchmark_inference.py" \
  --target "$TARGET_PROMPT_TOKENS" --warmups 3 --runs 5 || exit 4
python3 - "$REPORT" <<'PY'
import json,sys,statistics
d=json.load(open(sys.argv[1]))
pre=[r['first_token_ms'] for r in d['trials'] if not r.get('warmup')]
dec=[r['decode_tps'] for r in d['trials'] if not r.get('warmup')]
ids=[r.get('generated_ids') for r in d['trials'] if not r.get('warmup')]
print(f"    QUALIFIED prompt_tokens={len(d['input_ids'])} cache={d['qualification']['cache_state']}")
print(f"    prefill {statistics.median(pre):.1f} ms   decode {statistics.median(dec):.3f} tok/s"
      f"   ids_len={len(ids[0]) if ids and ids[0] else 'n/a'} distinct={len(set(ids[0])) if ids and ids[0] else 'n/a'}"
      f"   npu_end={d['trials'][-1].get('clocks_after',{}).get('/sys/class/devfreq/fdab0000.npu/cur_freq')}")
PY
