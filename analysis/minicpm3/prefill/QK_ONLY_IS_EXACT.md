# The stage ablation that solves the quality problem: **QK-only fp16 is numerically FREE**

**Status (2026-11-14): the numerical “free” conclusion in this historical Round-4 title is
retracted.** `NUMERIC_ABLATION_RETRACTED.md` owns the corrected result; this file does not establish
that QK-only FP16 is exact or solves the output-quality problem.

Round 4. C1' (M=64 row chunking) was **wrong and is withdrawn before building it** — chunking rows
changes which rows are processed together, not how many terms any output sums (the accumulation is over
`c`, depth 96, either way). The vendor chunks because its A16/C4 output surface holds 64 rows, a **tiling**
constraint, not a precision choice.

The stage ablation below found something much better.

## The ablation

Same realistic MLA geometry (40 heads, capacity 128, latent 256, nope 64, rope 32, v 64), causal mask,
fp16-class operands. Measured **relative error of the attention context** vs the all-exact chain:

| which stages are fp16 | context rel error |
|---|---:|
| **all fp16 (the CUT build)** | **4.31 × 10⁻⁴** |
| expansion only | 3.21 × 10⁻⁴ |
| **qk only** | **1.88 × 10⁻⁷** ← three orders better |
| prob only | 1.84 × 10⁻⁴ |
| ctx only | 3.21 × 10⁻⁴ |
| exp + qk | 3.21 × 10⁻⁴ |
| qk + prob + ctx | 3.72 × 10⁻⁴ |
| expansion exact, rest fp16 | 3.72 × 10⁻⁴ |

**Replicated across 6 independent seeds: qk-only gives 1.83–2.31 × 10⁻⁷ every time.**

## Why QK is special — the mechanism

- The scores matmul is `q @ [k_nope|k_rope]ᵀ`. **Both operands are already fp16-representable** (q comes
  from a fp16-class path; k_nope/k_rope are fp16-class). So the fp16 input is **exact** — there is no
  new rounding at the input.
- The only error is the 96-term accumulation, and the CNA's **fp32 accumulator** holds its relative error
  at ~10⁻⁷, i.e. at the level of the output rounding itself.
- By contrast the **expansion** multiplies `c_kv` by `W_kb` and must **re-round an intermediate** to fp16
  for the next matmul. Rounding an *intermediate* (not an input) is what costs 3.2 × 10⁻⁴.

**⇒ So the precision hierarchy is not "fp16 bad / fp32 good" — it is "fp16 rounds inputs (free) vs fp16
rounds intermediates (costly)".** QK is the one stage that only rounds inputs.

## What this means for the per-layer flip probability

Round 3 measured that a **single** layer of the all-fp16 chain flips top-1 on **0.8 %** of trials, and
showed that across **62 layers** the chance of at least one systematic flip is **≥39 %** — and since
flips are systematic (same-direction rounding, not iid) the real figure is higher. One flip anywhere
re-seeds greedy decoding, which is why the first token matches RKLLM and divergence begins at step 2.

With QK-only at 1.9 × 10⁻⁷ — **2 265× smaller** than the current 4.31 × 10⁻⁴ — the per-layer flip
probability drops from ~0.8 % toward ~0 %, so the 62-layer accumulation stops being a problem:

```
all-fp16 : per-layer rel 4.31e-4 -> P(>=1 flip over 62 layers) >= 39%
qk-only  : per-layer rel 1.88e-7 -> ~2265x smaller; expected flips over 62 layers ≈ 0
```

## The design that follows

| stage | precision | where |
|---|---|---|
| expansion `k_nope`, `v` | **exact f32** | CPU (as today) |
| **scores `q @ [k\|rope]ᵀ`** | **fp16** | **NPU** ← the only changed stage |
| softmax | exact f32 | CPU (as today) |
| `ctx = P @ v` | **exact f32** | CPU (as today) |

This is strictly **closer to the exact build than QK-only-with-exact-expansion tests above** (1.88e-7) and
it is the only fp16 move that is numerically free.

## Speed — the honest uncertainty

The scores matmul is **~53 % of attention FLOPs** (qk 95.11 of 179.65 MMAC), and attention is **461 ms**
of the exact build's CPU time, so qk ≈ **240 ms**. If the fused CPU attention kernel's qk portion is
FLOP-bound, moving it to the NPU removes up to that much host work for a small device cost. **But** the
fused kernel is memory/L3-bound on K re-reads (167.8 MB/call), so the realised saving may be well below
240 ms and must be **measured**, not assumed.

**Gate before any timing claim:** build QK-only, then check
1. **numeric**: ids match the exact build **64/64** (the decisive gate);
2. **timing**: a gate-passing pinned cohort vs RKLLM 1399.5 ms.

## Status of the round

- **C1' withdrawn** (with the reason) before writing code — saved a wasted build.
- **QK-only identified as numerically free** (2 × 10⁻⁷, 6 seeds), with the mechanism explained.
- This is now the **lead candidate**, replacing hi+lo `c_kv` (3.2e-4 residual) and row chunking (no effect).
- **Speed parity from round 1 still stands**: all-fp16 1287.9 ms vs RKLLM 1399.5 ⇒ **1.0867×**.
