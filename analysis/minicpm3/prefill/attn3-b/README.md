# attn3-b — offline harness for the FUSED MLA attention kernel + projection re-tiling

Status: **no tree change delivered** (both areas investigated, three candidates
measured, none beat the shipped code; see "Results"). Everything here is CPU-only,
no NPU command was run, and `/home/orangepi/tg-exp-attn3` is byte-identical to
`/home/orangepi/tg-exp-be-clean` (hardlink copy, never edited).

## Why this harness exists

`attn3/README.md` described the measurement method for the *qk-only* kernel. This
directory builds a harness for the **fused qk+softmax+pv** kernel
(`rockchip_cpu_mla_fused_attn`, the 466 ms label), which is what production runs,
and for the CPU MLA projection kernel.

`attn_bench.c` compiles the real emitted kernel (same defines the driver emits:
`MLA_CAUSAL_WORK 1`, `MLA_FP16 0`, `MLA_HEAD_BLOCK 4`, `MLA_ATTN_ROWS 0|2|4`,
`MLA_FUSED_QK_SOFTMAX 1`, plus the exact `rockchip_exp2_vector` from
`_vector_exp2_source()` with default flags) and drives `mla_execute_qk_softmax`
through a 4-pthread pool that models `AttentionPool.prefill`
(`mla_parallel_fn(fn, args, 0)`, worker called as `fn(args, 0, group)`).

Geometry: heads=40, capacity=128, context=512, width=288, nope=256, rope=32,
values=256, stride=context+capacity-1=639, scale=1/sqrt(96), causal, start=0.

```
./build_attn.sh                            # attn_r0 (shipped) + attn_r2 (row-paired)
taskset -c 4-7 ./attn_r0 check 0 128       # -> attn_out_r0.bin
taskset -c 4-7 ./attn_r2 check 0 128       # -> attn_out_r2.bin
cmp attn_out_r0.bin attn_out_r2.bin        # identical => uint32 bit-exact
taskset -c 4-7 ./attn_r2 bench 0 128       # min-of-7 x 20 calls, ms/call
```

Harness self-check: pool result == serial result (`serial-vs-pool identical=1`),
and shipped vs row-paired emit the same FNV-1a hash of the whole output buffer.

## Results (this box, contended: load ~2.1; use ratios, not absolutes)

| variant | ms/call | x62 prefill |
|---|---:|---:|
| shipped (`ATTN_ROWS=0`) | 9.185 | 569.5 |
| row-paired (`ATTN_ROWS=2`, shipped in tree) | 7.691 | 476.8 |

This reproduces the lab delta (attn3 README: 8.72-8.86 -> 7.19-7.25, -17.5%;
here -16.3%) and the production label (466 ms / 62 = 7.52 ms/call).

### Component split (compile-time skips in `rockchip_mla_attention_instr.c`)

| piece | ms/call | share | x62 |
|---|---:|---:|---:|
| qk dot products (c loop) | 3.85 | ~45% | 239 |
| exact softmax pass (max, exp2, div) | 2.03 | ~25% | 126 |
| weighted value (`mla_pv_row2x2`) | 2.37 | ~30% | 147 |

`SKIP_SOFTMAX` alone is NOT a valid probe (un-normalised scores defeat the pv
zero-tail shortcut and it measures *slower*); use `SKIP_PV`+`SKIP_SOFTMAX` for
qk-only and `SKIP_QK`+`SKIP_PV` for softmax-only, as done above.

## Negative results (measured here)

1. **Projection, in-loop `count` branch hoisting** (`proj_bench.c`, variants
   `blocked8` / `blocked8b`). The shipped `project_part_blocked` inner loop does
   carry 16 branch instructions/iteration (`cmp w6,#N; b.lt` for each
   `if(count>N)`) plus 8 indexed `ldr s` + 2 `ldr d` + 2 `fcvtl` + 16 element-form
   `fmla` — the broadcast is already free (`fmla v.4s,v.4s,v26.s[0]`, no `dup`).
   Specialising the full 8-row block removed the branches but lost more to row
   pointer spilling / serialised address adds (`ldp` reloads from the stack,
   `add x3,x2,x26` chains): +2.4% to +6.4% on the query shape, -4% on the value
   shape. Net: not a win. Bit-exact in all cases (uint32 equality, 0 mismatches).
2. **Attention, compact packed stride.** `packed` is `width x (((context+15)&~15)+4)`
   = 288 x 516 floats = 594 KB, but only `start+rows`=128 keys are used, so the
   live data is 288 x 132 = 152 KB. Compacting the stride to
   `((capacity+15)&~15)+4` = 132 is bit-identical (same FNV hash) but **slower**
   (8.297 vs 7.645 ms/call, +8.5%). The K re-read is therefore not the qk
   bottleneck; the hypothesis is refuted.
3. Divide in the softmax pass is already vectorised (`fdiv v2.4s`) — no gain there.
4. **Attention, 8-column weighted value** (`rockchip_mla_attention_pv8.c`,
   `mla_pv_row2x2_8c`, selected by `MLA_ATTN_ROWS >= 4`). `mla_pv_row2x2` is
   *load-slot* bound: per key it issues 1 `vld` + 4 `ldr s` + 4 `fma`, i.e. 5
   loads for 4 FMAs, ~6.4 MAC/cycle. Doing two adjacent 4-column value vectors
   per key sweep gives 6 loads for 8 FMAs (~8 MAC/cycle). It is **bit-exact**
   (identical FNV hash and `cmp`-identical 5 MB output vs `rows2`; the signed-zero
   / non-finite tail guard is evaluated per 4-column half exactly as before), but
   timing could not resolve it: interleaved repeats gave rows2 8.089 / 7.697 /
   7.645 and pv8 7.961 / 8.568 / 8.285 ms/call. **The box was contended during
   this session (load avg ~2.1); deltas below ~10% are not resolvable.** Re-run
   both binaries in a clean window (`taskset -c 4-7 ./attn_r2 bench 0 128` vs
   `./attn_pv8 bench 0 128`) before believing or discarding this variant.

## Measurement caveat (important)

Everything above was taken with `load average ~2.1` on the box. The shipped-vs-
row-paired ratio (-16.3% vs the lab's -17.5%) is stable, but each individual
config drifts +-8% between runs, so a candidate smaller than ~10% of a label
needs an uncontended window (and ideally clock pinning) to judge. This is why no
tree change was landed: none of the candidates showed a delta larger than that
noise floor.

## What to try next (ranked, with the caveat that (1) is unmeasured)

1. **8-unit qk blocking** (2 heads x 4 rows or 4 heads x 2 rows, 32 M4
   accumulators): halves K loads per MAC (loads/MAC scales as 1/units). Register
   pressure is the risk (32 acc + 4 K + 1 broadcast = 37 vs 32 v-regs); a 2-row
   pv (unchanged `mla_pv_row2x2` called twice) keeps it bit-exact by construction
   because each output's ascending-c/key order is untouched. This is the only
   remaining structural lever with a >10% qk upside.
2. **Softmax max pass** (part of the 2.03 ms): the scalar max is a 128-long
   dependent `fcmp/fcsel` chain per (row,head) = 4 per row-pair. Four independent
   vector `fmax` accumulators over 32 chunks is exact for finite scores (guarded
   by `causal_safe`, which bounds |q|,|k| <= 2^50 so no score can be Inf/NaN, and
   the mask is -inf). Upside ~0.2-0.3 ms/call, i.e. ~15-20 ms/prefill.
3. Projection: the blocked kernel is at ~58% of the FP32 FMA roofline and the
   remaining loss is `dup`/`fcvtl` pressure on the FP pipes; the only clean win
   left would be packing 8 output channels per k so one `ldr q` + two `fcvtl`
   replaces 2x(`ldr d`+`fcvtl`), which needs a new prepared-table layout
   (bit-exact, but it changes `prepare()` and the packed bytes).
