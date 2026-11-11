#!/bin/bash
# Build the baseline binaries (shipped single-row and shipped row-paired).
set -e
cd "$(dirname "$0")"
FLAGS="-O2 -mcpu=native -ffixed-x18 -fno-math-errno -fno-ident -pthread"
for R in 0 2; do
  clang $FLAGS -DATTN_ROWS=$R "-DSUF=\"r$R\"" attn_bench.c -o attn_r$R
done
