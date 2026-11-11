#!/bin/bash
# Build the 8-unit qk variants (analysis only).
set -e
cd "$(dirname "$0")"
FLAGS="-O2 -mcpu=native -ffixed-x18 -fno-math-errno -fno-ident -pthread"
for V in 1 2; do
  clang $FLAGS -DATTN_ROWS=4 -DONPU8_VAR=$V "-DSUF=\"u8v$V\"" -DKFILE='"rockchip_mla_attention_8u.c"' attn_bench.c -o attn_u8v$V
done
