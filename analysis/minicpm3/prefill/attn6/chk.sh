#!/bin/bash
# $1=H $2=R $3=K
FLAGS="-O2 -mcpu=native -ffixed-x18 -fno-math-errno -fno-ident -pthread"
clang $FLAGS -DATTN_ROWS=2 -DU8H=$1 -DU8R=$2 -DU8K=$3 "-DSUF=\"x\"" -S attn_bench.c -o /tmp/chk.s 2>/dev/null
echo "H=$1 R=$2 K=$3  u8_fn_symbols=$(grep -c '^mla_qk_softmax_part_u8:' /tmp/chk.s)  pv2x2_def=$(grep -c '^mla_pv_row2x2:' /tmp/chk.s)  bl_to_u8=$(grep -c 'bl\s*mla_qk_softmax_part_u8' /tmp/chk.s)  bl_to_rows2=$(grep -c 'bl\s*mla_qk_softmax_part_rows2' /tmp/chk.s)"
