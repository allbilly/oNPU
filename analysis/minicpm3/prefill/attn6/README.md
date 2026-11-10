# attn6 — 8-unit qk blocking for the fused MLA prefill kernel

Status: **NEGATIVE, no tree change delivered.** `/home/orangepi/tg-exp-attn6` is
byte-identical to `/home/orangepi/tg-exp-be-clean` (verified: recursive `diff -r
--brief` empty; content sha256 of both trees = `8fb11c11...731f84e`). CPU-only;
no NPU/benchmark command was run.

## What was tried

The 8-unit hypothesis: today a block is 2 heads x 2 rows = 4 output units, each
unit accumulating 4 M4 columns from a shared 16-key K tile. Covering 8 output
units per block halves the K-vector loads (and K bytes streamed) per MAC.

`rockchip_mla_attention.c` in this directory carries a generic
`mla_qk_softmax_part_u8()` parameterised by `-DU8H` (heads), `-DU8R` (rows),
`-DU8K` (key-tile width), reachable only under `MLA_ATTN_ROWS>=2 &&
MLA_HEAD_BLOCK==4`; `-DU8H=0` compiles it away so the shipped `rows2` kernel is
built unchanged. Weighted value stays exactly `mla_pv_row2x2` per 2-head x 2-row
group (candidate (c): only qk is re-blocked, so pv is bit-exact by construction).

### Variants measured (all with the attn3-b harness method)

| id | shape | accs | key tile | K loads / FMA | spills |
|---|---|---|---:|---:|---:|
| rows2 (shipped) | 2h x 2r | 16 | 16 | 0.50 | 0 |
| u8a (a) | 4h x 2r | 32 | 16 | 0.375 | **32 str/ldr q per c** |
| u8b (b) | 2h x 4r | 32 | 16 | 0.375 | **32 str/ldr q per c** |
| u8d (d) | 2h x 4r | 32 | 64 | 0.375 | spills |
| u8e | 4h x 2r | 32 | 64 | 0.375 | spills |
| u8h | 4h x 2r | 24 | 12 | 0.458 | 68 stack q rw |
| u8f | 4h x 2r | 16 | 8 | 0.625 | 0 |
| u8g | 2h x 4r | 16 | 8 | 0.625 | 0 |

## Results (ms/call, min-of-N interleaved, `taskset -c 4-7`)

Box was shared for most of the session (Lead's `benchmark_inference`, then a
teammate's `/tmp/rfbench/bench4`), so absolute values drift; the *ratio* to
rows2 measured in the same window is the reliable quantity. Quiet-window
min-of-10 (load 0.08): **rows2 = 7.649 ms** (reproduces the 466 ms / 62-call
production label).

| variant | best observed | vs rows2 in same window |
|---|---:|---:|
| rows2 | 7.649 / 8.299 / 8.339 | — |
| u8g (2h4r K8) | 8.395 / 8.430 | **+1.4 %** (closest, still slower) |
| u8b (2h4r K16) | 9.739 / 9.992 / 10.002 | +27 % |
| u8f (4h2r K8) | 9.749 / 11.439 | +22 % |
| u8a (4h2r K16) | 11.657 | +52 % |
| u8h (4h2r K12) | 11.694 | +40 % |
| u8d (2h4r K64) | 11.466 / 11.834 | +55 % |
| u8e (4h2r K64) | 12.939 | +66 % |
| u8i (5h2r K16, 20 accs) | n/a | **invalid** — pv loop leaves 1 head/block unpaired (bug in that variant only) |

Noise floor: rows2 itself ranged **7.649-8.514** across rounds in a quiet
window (+-11 %), and up to 8.8-21.9 in a contended one. A candidate smaller
than ~10 % of the label is not resolvable here — but every 8-unit variant is
*outside* that band on the slow side, and the two register-resident ones (u8f,
u8g) that are inside the band are slower or equal, never ahead.

## Why it cannot win — measured, not guessed

1. **The A76 vector pipe does 2.00 FMLA/cycle, not 4.** Direct microbenchmark
   (`fmla_bench.c`, 4 independent accumulators, 160 M FMA, 3 reps):
   **2.00 FMLA/cycle @ 2.256 GHz** (35.97 GFLOP/s) every time. The qk stage is
   6.64 M M4-FMA per worker, so its *pure FMA* floor is 3.32 M cycles = **1.47
   ms/call** against a measured qk slice of 3.85 ms — qk is at 38 % of the FMA
   roofline, i.e. issue/overhead-bound, not FMA-bound. Blocking cannot attack
   the binding constraint.
2. **The blocking trade is `overhead per FMA = 1/U + 4/K`** (U = output units
   per block, K = key tile). rows2 (U=4,K=16) = 0.50. The only 8-unit shape that
   improves it is (U=8,K=16) = 0.375; **(U=8,K=8) = 0.625 is worse than rows2**,
   and (U=8,K=12) = 0.458 is a marginal gain.
3. **The profitable shape does not fit the register file.** (U=8,K=16) needs
   U*K/4 = 32 M4 accumulators plus 4 K registers plus broadcasts against 32
   v-registers. Clang proves it: **32 `str q` + 32 `ldr q` to the stack on every
   c iteration**, `stack_q_rw = 105` in the hot loop, fmla density collapses to
   19.2 % (rows2: 0 spills, 16 accs resident). The smaller-tile shapes that do
   fit (K=8) pay *more* broadcast overhead than rows2. There is no 8-unit shape
   that both fits 32 v-registers and beats rows2's load ratio.

This is a hard ISA/port ceiling, not a tuning artifact: no amount of
accumulator reuse or sub-chunking makes 32 accumulators resident on armv8, and
shrinking the key tile to fit re-inflates the broadcast overhead past the win.

## Exactness evidence (all variants, regardless of speed)

Every variant is bit-identical to the shipped rows2 kernel:

- 10 geometries (start,rows = 0/2, 0/3, 0/4, 0/7, 0/8, 0/16, 0/32, 0/64,
  64/64, 384/128): **identical FNV-1a hash of the whole 5 MB output buffer**
  (e.g. `87bd1a43` at 0/128, `9fe7d353` at 384/128) and **`cmp` identical**
  over all 60 (variant,geometry) pairs, 0 mismatches.
- `serial-vs-pool identical=1` for every run (pool result == serial result).
- **POISON=1** tail case (plants 1e16 in cache+packed so `causal_safe` fails and
  both kernels run the full key range, evaluating `mla_tail_needed`): poison
  hashes differ from clean ones (`659f1649` vs `3d86ffa3` at 0/2), proving the
  branch really executed, and `cmp` is identical across rows2/u8d/u8f at
  0/2, 0/128, 64/64, 384/128; no NaN/Inf/signed-zero appeared in the output.
- `u8i` (5-head shape) is the one exception and it is a **bug in that variant's
  pv pairing**, not an arithmetic difference: with H=5 the `h+=2` pv loop drops
  the 5th head of every block. Reported as invalid, not as a negative result.

## Files

- `rockchip_mla_attention.c` — shipped kernel + the parameterised `u8` path
  (compiled out at `U8H=0`). Proven: with `-DU8H=0` the built `.text` section
  hashes **`9941de9a...62e7d631f`, identical to a build against the pristine
  shipped `attn3-b/rockchip_mla_attention.c`** — so the added code is
  unconditionally compiled out and can never change production behaviour.
- `attn_bench.c` — attn3-b harness plus `POISON=1` and `INSTR6`.
- `rockchip_mla_attention_instr6.c` — u8-aware `SKIP_QK`/`SKIP_SOFTMAX`/`SKIP_PV`
  probes for component attribution.
- `fmla_bench.c` — the FMLA-throughput roofline measurement.
- `build6.sh`, `build_instr.sh`, `quiet_ab.sh`, `ab.sh`, `chk.sh`, `census.py`
  — builds, interleaved timing, and the assembly spill census.
- `attn_out_*.bin` — 5 MB output buffers used for the `cmp` proofs.
