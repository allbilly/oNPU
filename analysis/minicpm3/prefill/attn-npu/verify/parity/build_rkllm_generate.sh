#!/usr/bin/env bash
# Build the RKLLM parity continuation generator (CPU-only compile).
set -euo pipefail
RT=/home/orangepi/qwen3-bench/runtime-1.3.1
HERE=$(cd "$(dirname "$0")" && pwd)
g++ -O2 -std=c++17 -I"$RT" "$HERE/rkllm_generate.cpp" -L"$RT" -Wl,-rpath,"$RT" -lrkllmrt -o "$HERE/rkllm_generate"
echo "built $HERE/rkllm_generate"
