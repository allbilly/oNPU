#!/bin/bash
# Sequential architecture probe for llama.cpp (CPU only).
# One model at a time. Never concurrent. Writes raw logs into logs/.
set -u
BIN=/home/orangepi/rkllama/ggml-org_llama.cpp/build/bin/llama-perplexity
OUT=/home/orangepi/oNPU/analysis/quality-ref-20261113
LOGS=$OUT/logs
mkdir -p "$LOGS"

B=/home/orangepi/vlm-bench/baseline-20261021

models=(
"LFM2.5-VL-450M|$B/checkpoints/LFM2.5-VL-450M/LFM2.5-VL-450M-Q8_0.gguf"
"MiniCPM4-0.5B|$B/checkpoints/MiniCPM4-0.5B/MiniCPM4-0.5B.Q8_0.gguf"
"Qwen2-0.5B|$B/Qwen2-0.5B-Instruct-Q8_0.gguf"
"Qwen3-0.6B|/home/orangepi/oNPU/.data/models/72717a59205944dc-Qwen3-0.6B-Q8_0.gguf"
"Qwen3.5-0.8B|$B/checkpoints/Qwen3.5-0.8B/Qwen3.5-0.8B-Q8_0.gguf"
"TinyLLAMA-1.1B|$B/tinyllama-1.1b-chat-v1.0.Q8_0.gguf"
"RWKV7-1.5B|$B/checkpoints/RWKV7-1.5B/RWKV7-Goose-World3-1.5B-HF.Q8_0.gguf"
"Spark-X2.5-1.7B|$B/checkpoints/Spark-X2.5-1.7B/Spark-X2.5-1.7B-Q8_0.gguf"
"Qwen3-VL-2B|$B/checkpoints/Qwen3-VL-2B/Qwen3VL-2B-Instruct-Q8_0.gguf"
"Qwen2.5-1.5B|$B/qwen2.5-1.5b-instruct-q8_0.gguf"
"InternLM2-1.8B|$B/checkpoints/InternLM2-1.8B/internlm2-chat-1_8b.Q8_0.gguf"
"Qwen3.5-2B|$B/checkpoints/Qwen3.5-2B/Qwen3.5-2B-Q8_0.gguf"
)

for entry in "${models[@]}"; do
  name="${entry%%|*}"
  gguf="${entry##*|}"
  log="$LOGS/${name}.log"
  echo "===== $name  ($gguf)" | tee -a "$OUT/arch_probe_summary.txt"
  free -g | sed -n '2p' | tee -a "$OUT/arch_probe_summary.txt"
  start=$(date +%s)
  ( cd "$HOME/rkllama/ggml-org_llama.cpp" && \
    /usr/bin/time -v "$BIN" -m "$gguf" -p 1 -n 1 --no-warmup -t 4 > "$log" 2>&1 )
  rc=$?
  end=$(date +%s)
  echo "exit=$rc wall=$((end-start))s" | tee -a "$OUT/arch_probe_summary.txt"
  grep -E "error|Error|unsupported|unknown model architecture|arch|failed|architectures" "$log" | head -6 | tee -a "$OUT/arch_probe_summary.txt"
  grep -E "Maximum resident set size" "$log" | tee -a "$OUT/arch_probe_summary.txt"
  echo | tee -a "$OUT/arch_probe_summary.txt"
done
echo "ALL DONE"
