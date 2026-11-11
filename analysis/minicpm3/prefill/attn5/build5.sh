#!/bin/bash
set -e
FLAGS="-O2 -mcpu=native -ffixed-x18 -fno-math-errno -fno-ident -pthread"
build() { # $1 suffix $2 defines
  clang $FLAGS $2 "-DSUF=\"$1\"" attn_bench.c -o attn_$1
}
build r2b   "-DATTN_ROWS=2 -DMLA_ATTN_VEC_MAX=0" 
