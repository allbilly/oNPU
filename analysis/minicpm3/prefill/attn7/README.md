# attn7 — pointer-increment addressing in the rows2 fused attention kernel (NEGATIVE)

Hypothesis (from the attn6 finding that qk is issue-bound at 38 % of the 2.00-FMLA/cycle A76
roofline): replace the indexed packed addressing `w->packed + (size_t)c*pstride + key` inside the
inner `c` loop with a pointer that increments by `pstride` per iteration, removing the per-iteration
multiply/add.

Variant: `rockchip_mla_attention_hoist.c` (base = shipped `tg-exp-be-clean` C, only the two packed
addressing loops changed to pointer increments; everything else byte-identical).

Exactness: `cmp` of the 5 MB output buffer vs the shipped rows2 kernel at rows=128/start=0/
context=512 — **identical** (bit-exact, as expected: same loads, same order).

Timing (taskset -c 4-7, min of 7×20 calls, idle box):

| run | shipped rows2 | pointer-hoist |
|---|---:|---:|
| 1 | 7.943 | 7.859 |
| 2 | 7.997 | 7.837 |
| 3 | 7.887 | 7.836 |

Delta ≈ **−1.0 %**, i.e. inside the ±8 % run-to-run drift and far below the 10 % bar for wiring.
Conclusion: LLVM already strength-reduces the indexed addressing (the inner loop uses `ld1r` with
post-increment for the broadcast and folded address arithmetic), so there is nothing to hoist.
**Not wired; no hardware arm.** The remaining qk overhead must be attacked elsewhere (e.g. fewer
instructions per FMA by restructuring the 16-FMA/1-load pattern), and the measured A76 ceiling
(2.00 FMLA/cycle) means the theoretical qk floor is 1.47 ms/call against 3.85 measured.

Files: `rockchip_mla_attention_hoist.c`, `attn_bench_hoist.c`, `attn_r2h`, `attn_r2`,
`base.c` (shipped source), `base.bin`/`hoist.bin` (the `cmp` proof).
