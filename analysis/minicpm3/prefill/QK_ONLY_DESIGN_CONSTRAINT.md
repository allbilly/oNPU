# CORRECTION + design constraint: the "free" QK accuracy exists ONLY in the unabsorbed form

**Status (2026-11-14): the Round-5 numerical constraint was superseded by
`NUMERIC_ABLATION_RETRACTED.md`.** Use that file for the corrected measurement; do not rely on this
document's earlier “free accuracy” result as a current precision conclusion.

Round 5. Round 4's conclusion was right in the number but **incomplete in a way that matters**, found by
re-measuring with realistic fp32 inputs and then by testing the *absorbed* form our shipped code actually
uses.

## Re-measurement with realistic fp32 inputs — the 1e-7 survives

Round 4 used `q = f16(...)`, i.e. operands already fp16, so it measured accumulation error only. Redone
with genuine fp32 operands rounded once by the pack:

| form | stage fp16 | context rel error |
|---|---|---:|
| unabsorbed | all fp16 (the CUT build) | 4.3–5.4 × 10⁻⁴ |
| unabsorbed | **qk only, inputs rounded** | **9.8 × 10⁻⁸ – 1.03 × 10⁻⁷** |
| unabsorbed | qk only, exact inputs | 7.7 × 10⁻⁸ – 9.4 × 10⁻⁸ |
| unabsorbed | expansion only | 3.4–4.3 × 10⁻⁴ |

**So the round-4 result is confirmed: qk-only is ~10⁻⁷ even when the pack rounds the inputs.**

## The constraint round 4 missed — and it is decisive

Our shipped exact build uses the **absorbed** MLA form. Tested directly:

| form | scores matmul | context rel error |
|---|---|---:|
| **absorbed** | **fp16** | **2.9–3.5 × 10⁻⁴** |

**The absorbed form does NOT get the free accuracy.** Why:

```
unabsorbed : scores = q @ [k_nope | k_rope]ᵀ      q and k_nope are both INPUTS  → fp16 rounds inputs → cancels → 1e-7
absorbed   : scores = (q @ W_kb) @ [c_kv | k_rope]ᵀ   q_abs is an INTERMEDIATE → fp16 rounds an intermediate → 3e-4
```

`q_abs = q @ W_kb` is an intermediate that must be re-rounded to fp16 for the scores matmul, and — exactly
like the expansion — **rounding an intermediate costs 3 × 10⁻⁴**, while rounding *inputs* is nearly free
because the per-element error cancels over the 96-term sum and again over the 128-key softmax average.

**⇒ The accuracy win is available ONLY in the unabsorbed form.** Which means it requires materialising
`k_nope = c_kv @ W_kb` — the expansion stage — and the expansion is exactly the stage whose fp16 rounding
costs 3.2 × 10⁻⁴. **So the expansion must be computed in EXACT f32.**

## The design that follows, and it already exists

| stage | precision | implementation |
|---|---|---|
| expansion `k_nope`, `v` | **exact f32** | **`CPUMLAProjections.query/value` — already shipped exact kernels** |
| **scores `q @ [k_nope\|k_rope]ᵀ`** | fp16 | NPU (the only new fp16 stage) |
| softmax | exact f32 | `rockchip_mla_softmax` — shipped |
| `ctx = P @ v` | exact f32 | shipped |

**Nothing new has to be invented for the exact stages — `CPUMLAProjections` and `rockchip_mla_softmax`
are the shipped exact implementations.** The only new piece is routing the scores matmul to the fp16 NPU
in the unabsorbed layout. This is genuinely "use our own better program where we have one".

**Cost of the exact expansion on CPU:** `62 × (128·256·64 + 128·256·64) × 2 = 520.1 M MAC`. That is
small relative to the projection's existing 195.5 ms budget, but it is **not free** and must be measured.

## Why this is still a win, not a wash

The exact build spends **461 ms of CPU** on attention, of which the qk matmul is ~**240 ms** (53 % of
179.65 MMAC). Moving the scores to the fp16 NPU deletes that host work for a small device cost, **and now
we know it costs ~10⁻⁷ in accuracy — i.e. it should pass the 64/64 gate**, which the all-fp16 build could
not.

**Honest caveat:** the fused CPU attention kernel is L3-bound on K re-reads (167.8 MB/call), so removing
the qk FLOPs may save materially less than 240 ms. **Measure, do not assume.**

## Round-5 status

| item | state |
|---|---|
| round-4 number (qk-only ≈1e-7) | **confirmed** with realistic fp32 inputs, 3 seeds |
| round-4 conclusion (qk-only is the best candidate) | **UPHELD, but only in the unabsorbed form** |
| absorbed-form shortcut | **falsified** — costs 3e-4 |
| exact expansion implementation needed | **already exists** (`CPUMLAProjections`) |
| speed parity (round 1) | **stands**: all-fp16 1287.9 ms vs RKLLM 1399.5 ⇒ **1.0867×** |

*Recorded rather than quietly patched, because the absorbed/unabsorbed distinction is the difference
between a candidate that should pass the quality gate and one that cannot.*
