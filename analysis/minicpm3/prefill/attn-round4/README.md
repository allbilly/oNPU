# attn-round4 — quiet-window results for the fused-attention candidates (2026-11-11)

All CPU-only, box idle (load ~0.5), `taskset -c 4-7` (production pool cores), harness =
`../attn3-b/attn_bench.c` / `../attn5/attn_bench.c` (real emitted kernel + 4-thread pool, min-of-7 × 20 calls).
Purpose: re-measure the two candidates that the earlier contended session could not resolve, and
record the numbers as committed evidence.

## 1. 8-column weighted value (`mla_pv_row2x2_8c`, `attn_pv8`) — NO WIN

| run | rows2 ms/call | pv8 ms/call |
|---|---:|---:|
| 1 | 8.020 | 8.089 |
| 2 | 8.427 | 7.766 |
| 3 | 8.037 | 8.332 |

Deltas are inside run-to-run drift (±8 %); no consistent direction. Bit-exact (`cmp`-identical output
vs rows2 in the earlier session). **Verdict: no measurable win on an idle box → not wired.**

Row scaling (same binaries, quiet box, serial 4 threads): rows=8 0.155/0.150, rows=32 0.870/0.830,
rows=64 2.655/2.628 ms/call (rows2/pv8) — again within noise.

## 2. Vectorised exact softmax max-pass (`ONPU_MLA_ATTN_VEC_MAX`) — BIT-EXACT, NO WIN

Implemented in `/home/orangepi/tg-exp-attn5` (`tinygrad/llm/kernels/rockchip_mla_attention.{c,py}`):
four independent `float32x4` `vmaxq_f32` accumulators over 16-key chunks + tree reduction
(arm_neon), used only when the existing `causal_safe` guard proves the score row has no NaN/Inf
(otherwise the original sequential chain runs). Exactness: outputs `cmp`-identical to the
sequential version at rows=128, start=0, context=512, both with finite inputs and with
`POISON=1` NaN tails; same FNV hash `87bd1a43`; `serial-vs-pool identical=1`.

| run | seq max ms/call | vec max ms/call |
|---|---:|---:|
| 1 | 8.001 | 8.002 |
| 2 | 8.045 | 7.977 |
| 3 | 8.164 | 8.038 |
| 4 | 7.852 | 7.904 |

**Verdict: exact but timing-neutral (≤1 %).** The max pass was already a small part of the 126 ms
softmax label and the compiler already vectorises much of it; not wired, no hardware arm spent.

## Consequence for the remaining lever list

The fused-attention label (466 ms) is **not** reducible by the two cheap structural candidates
(qk re-blocked to 8 units is the last untested one; see `attn6` work). The projection (259 ms) and
the swiglu pack (77 ms) remain the other host targets, plus the residual-fold (needs the pool.
parallelisation fix).
