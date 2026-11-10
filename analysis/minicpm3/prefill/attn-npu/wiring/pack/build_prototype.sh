#!/usr/bin/env bash
# Rebuild npu-fuse's C prototype dumps used as the independent ground truth.
set -euo pipefail
SRC="${1:-/home/orangepi/oNPU/analysis/minicpm3/prefill/attn-npu/attn_pack_bench_check.c}"
OUT="${2:-/tmp/attnpack}"
mkdir -p "$OUT/checkout"
clang -O3 -mcpu=native -pthread -ffp-contract=off -o "$OUT/attn_pack_bench_check" "$SRC" -lm
"$OUT/attn_pack_bench_check" --check "$OUT/checkout"
echo "dumps in $OUT/checkout"
