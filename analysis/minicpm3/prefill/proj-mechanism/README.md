# The projection kernel's real mechanism (no roofline percentages)

Prompted by the correction that "projection @85 %" was a derived fraction, not a mechanism. Here is
the actual instruction-level accounting, from the **emitted assembly of the shipped kernel**
(`/tmp/kpair.s`, built earlier from the real tree source).

## Exact numbers

| quantity | value |
|---|---:|
| MACs per call | **83.89 MMAC** (query) / 83.89 (value); 167.77 per block, 10.40 GMAC per prefill |
| FMAs per call | **20.97 M** (= MMAC / 4, a vector FMLA does 4 lanes) |
| 4-core A76 FMA roof | 4 × 2.256 GHz × 2.0 FMLA/cycle = **18.05 GFMA/s** ⇒ **1.162 ms/call** |
| measured | **1.593 ms/call** (197.49 ms / 124) |
| ⇒ efficiency | **73 % of the FMA roof** |
| headroom at 100 % | **0.431 ms/call = 53.4 ms/prefill** |

(An earlier note of mine said "78–80 %" — that came from the subagent's harness on the *specialized*
`f32w8` kernel; production measures 1.593 µs/call, i.e. **73 %**. Use 73 %.)

## Instruction census of the inner 2-k step (count==8 full tile, `f32w` path)

Straight from `.LBB0_10` of the emitted asm:

```
ldr   q  (weight vector 0)        ┐
ldr   q  (weight vector 1)        │ 4 weight loads per 2-k step
ldr   q  (weight vector 2)        │ (f32w removes the 4 fcvtl that used to follow these)
ldr   q  (weight vector 3)        ┘
ldr   d  (x broadcast, row pair)  ┐ 8 x-broadcast loads (8 rows / 2 k-steps)
... 8 total                       ┘
fmla  v.4s, v.4s, v.s[0]          ┐
... 32 fmla                       ┘ 32 FMA
```

**12 loads / 32 FMA = 0.38 loads per FMA.** A76 issues ~2 loads/cycle and 2 FMLA/cycle, so
**6 load-cycles vs 16 FMA-cycles** — **loads are not the wall** (they use 37 % of the issue budget).

## What that means

The kernel is ~FMA-bound at 73 %. The remaining 27 % cannot be load slots, so it is one of:
1. **FMLA issue granularity** — `fmla v.4s,v.4s,v.s[i]` (broadcast form) is still a 4-lane FMA; if any
   of them dual-issue restrictions bite on A76 the effective rate drops. The measured `2.00 FMLA/cycle`
   ceiling (`attn6/fmla_bench.c`) was itself measured on the *broadcast* form, so this should already
   be accounted for.
2. **Dependency/scheduling bubbles** — 16 accumulators updated once per 2-k step is fine in principle
   (each acc has a long recurrence), but the **x-broadcast loads feed 4 FMAs each**, and if the
   scheduler cannot hoist them far enough ahead there are load-use stalls.
3. **Store traffic** — 16 M4 stores per (8 rows × 8 columns) tile at the end, plus the `w->out`
   write pattern; for a 128-row × 256-column output that is 256 M4 stores per head per call.
4. **Loop overhead** — the `for(c)` over `nope` and `for(key)` over the key blocks, plus the
   `count==8` fast path's own branch into the guarded variant for partial tiles.

## Honest conclusion

**The projection is at 73 % of the measured machine ceiling with only 53.4 ms of headroom, and there
is no identified mechanism that removes an FMA or halves a load.** That makes "projection @85 %"
**withdrawn**, exactly like the attention row: it was a fraction of a roof, not a change to the code.
If 85 % were reached it would be −28 ms, but **nobody has a way to get there** — the two delivered
wins (kpair, f32w) each removed real instructions (pointer addressing, then `fcvtl`), and **the
`fcvtl` removal was the last one visible in the asm.**

The genuinely remaining structural option would be to lower the *operation count*, not the efficiency:
the projection computes the full 83.89 MMAC because MLA needs it — no algebraic shortcut exists for
the absorbed projections (they are dense matmuls; the whole point of MLA's absorption is that they are
the cheap form already).

## What this changes

- Projection is **no longer a win-path row** in any forecast. It is a **ceiling at 73 %** unless someone
  finds an instruction to delete.
- The honest remaining budget is **host-only**: SwiGLU pack (~36 ms upper bound), static-layout flag
  (~0–10), quantize dedupe (~0–5), `E_128_640_4` layouts (~0–10) ⇒ **~46–61 ms** against a **+87.6 ms
  deficit**. Still short, and still no attention mechanism.

Sources: emitted asm `/tmp/kpair.s` (regenerate by compiling the tree's `rockchip_mla_cpu.c` as done
in `../l1-proj-kpair/`), `../arms/F32W2-ON1/profile.jsonl` (production labels),
`../attn6/fmla_bench.c` (the 2.00-FMLA/cycle ceiling).
