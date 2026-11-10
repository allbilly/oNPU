#!/bin/bash
set -e
FLAGS="-O2 -mcpu=native -ffixed-x18 -fno-math-errno -fno-ident -pthread"
clang $FLAGS -DATTN_ROWS=2 "-DSUF=\"r2\"" attn_bench.c -o attn_r2
# (a) 4 heads x 2 rows, 32 acc, 16-key tile      -> spills
clang $FLAGS -DATTN_ROWS=2 -DU8H=4 -DU8R=2 -DU8K=16 "-DSUF=\"u8a\"" attn_bench.c -o attn_u8a
# (b) 2 heads x 4 rows, 32 acc, 16-key tile      -> spills
clang $FLAGS -DATTN_ROWS=2 -DU8H=2 -DU8R=4 -DU8K=16 "-DSUF=\"u8b\"" attn_bench.c -o attn_u8b
# (d) 2 heads x 4 rows, 64-key tile              -> spills
clang $FLAGS -DATTN_ROWS=2 -DU8H=2 -DU8R=4 -DU8K=64 "-DSUF=\"u8d\"" attn_bench.c -o attn_u8d
# (e) 4 heads x 2 rows, 64-key tile              -> spills
clang $FLAGS -DATTN_ROWS=2 -DU8H=4 -DU8R=2 -DU8K=64 "-DSUF=\"u8e\"" attn_bench.c -o attn_u8e
# (f) 4 heads x 2 rows, 8-key tile -> 16 accs, register-resident
clang $FLAGS -DATTN_ROWS=2 -DU8H=4 -DU8R=2 -DU8K=8 "-DSUF=\"u8f\"" attn_bench.c -o attn_u8f
# (g) 2 heads x 4 rows, 8-key tile -> 16 accs, register-resident
clang $FLAGS -DATTN_ROWS=2 -DU8H=2 -DU8R=4 -DU8K=8 "-DSUF=\"u8g\"" attn_bench.c -o attn_u8g
# POISON=1 builds (causal_safe disabled -> full-length path)
clang $FLAGS -DPOISON=1 -DATTN_ROWS=2 "-DSUF=\"r2p\"" attn_bench.c -o attn_r2p
clang $FLAGS -DPOISON=1 -DATTN_ROWS=2 -DU8H=2 -DU8R=4 -DU8K=64 "-DSUF=\"u8dp\"" attn_bench.c -o attn_u8dp
clang $FLAGS -DPOISON=1 -DATTN_ROWS=2 -DU8H=4 -DU8R=2 -DU8K=8 "-DSUF=\"u8fp\"" attn_bench.c -o attn_u8fp
# (h) 4 heads x 2 rows, 12-key tile -> 24 accs + 3 K regs = 27 regs (fits); loads/FMA 0.458 vs rows2 0.5
clang $FLAGS -DATTN_ROWS=2 -DU8H=4 -DU8R=2 -DU8K=12 "-DSUF=\"u8h\"" attn_bench.c -o attn_u8h
# (i) 5 heads x 2 rows, 16-key tile -> 20 accs + 4 K = 24 regs (fits); loads/FMA 0.45
clang $FLAGS -DATTN_ROWS=2 -DU8H=5 -DU8R=2 -DU8K=16 "-DSUF=\"u8i\"" attn_bench.c -o attn_u8i
