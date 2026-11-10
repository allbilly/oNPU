#!/bin/bash
set -e
FLAGS="-O2 -mcpu=native -ffixed-x18 -fno-math-errno -fno-ident -pthread"
# qk-only = SKIP_SOFTMAX + SKIP_PV ; softmax-only = SKIP_QK + SKIP_PV  (attn3-b method)
clang $FLAGS -DINSTR6 -DSKIP_SOFTMAX -DSKIP_PV -DATTN_ROWS=2 "-DSUF=\"qk_r2\"" attn_bench.c -o attn_qk_r2
clang $FLAGS -DINSTR6 -DSKIP_SOFTMAX -DSKIP_PV -DATTN_ROWS=2 -DU8H=4 -DU8R=2 -DU8K=16 "-DSUF=\"qk_a\"" attn_bench.c -o attn_qk_a
clang $FLAGS -DINSTR6 -DSKIP_SOFTMAX -DSKIP_PV -DATTN_ROWS=2 -DU8H=2 -DU8R=4 -DU8K=16 "-DSUF=\"qk_b\"" attn_bench.c -o attn_qk_b
clang $FLAGS -DINSTR6 -DSKIP_QK -DSKIP_PV -DATTN_ROWS=2 "-DSUF=\"sm_r2\"" attn_bench.c -o attn_sm_r2
