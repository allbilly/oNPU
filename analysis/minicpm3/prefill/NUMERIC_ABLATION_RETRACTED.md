# RETRACTION: the "qk-only fp16 is numerically free (1e-7)" finding was a MODELLING ARTIFACT

Round 6. Rounds 4 and 5 reported that moving only the scores matmul to fp16 costs ~10⁻⁷ instead of the
all-fp16 build's ~4–5 × 10⁻⁴ (a "2265× improvement"), and I made that the lead candidate. **It is wrong.**
The corrected measurement is **3.2–4.7 × 10⁻⁴** — only **1.3–1.7×** better than all-fp16, not 2265×.

## How the error was caught

The tell was a **mathematical impossibility**: the absorbed and unabsorbed forms are algebraically
identical rearrangements of the same attention, yet my model said their *exact* outputs differed by
**1.4 relative** (141 %). Two correct exact implementations agree to ~1e-15. That 1.4 is proof of a bug in
my model, not a property of the model.

## The bug

The einsum

```python
v = np.einsum('cl,hnl->hcv', c_kv, vb)      # WRONG
```

contracted `c_kv`'s **column index** `c` together with the head while labelling the result axis `v` —
so the tensor I fed to `P @ v` had the **latent index** where the **key index** belonged. Sizes happened
to line up for `LATENT=256` and `CAP=128` in some variants, so it ran silently and produced a
self-consistent but **wrong** quantity. With the indices corrected:

```python
v = np.einsum('kl,hvl->hkv', c_kv, vb)      # key -> v, per head
```

the two exact forms agree to **7.2–8.2 × 10⁻¹⁶**, i.e. machine precision — the identity holds.

## The corrected ablation (final attention output, einsums verified)

| variant | seed 0 | seed 1 | seed 2 |
|---|---:|---:|---:|
| **unabsorbed all-fp16** (the CUT build) | 5.89 × 10⁻⁴ | 5.61 × 10⁻⁴ | 5.12 × 10⁻⁴ |
| **unabsorbed qk-only** | **3.25 × 10⁻⁴** | **4.64 × 10⁻⁴** | **4.45 × 10⁻⁴** |
| **absorbed qk-only** | **3.40 × 10⁻⁴** | **4.12 × 10⁻⁴** | **4.67 × 10⁻⁴** |
| unabsorbed vs absorbed, **exact** | 7.8 × 10⁻¹⁶ | 7.2 × 10⁻¹⁶ | 8.2 × 10⁻¹⁶ |

## What this kills and what survives

**Killed:**
- "qk-only is numerically free" — false.
- **The lead candidate of rounds 4–5 is withdrawn.** Building it would not have fixed the quality problem.
- "rounding inputs is free / rounding intermediates costs 3e-4" — the mechanism I stated was a
  consequence of the broken model and is **not supported**. With correct indices, rounding the *scores
  inputs* still propagates ~3–4 × 10⁻⁴ to the output, because `P` in the argmax-relevant region is
  sensitive to score perturbations regardless of where the error entered.
- `QK_ONLY_IS_EXACT.md` and `QK_ONLY_DESIGN_CONSTRAINT.md` are **superseded by this file**.

**Survives (measured on hardware, unaffected by this):**
- **Speed**: the all-fp16 lever reproduces at **1287.9 ms** (sd 1.5, 0/8 off-target clocks) vs RKLLM
  **1399.5** ⇒ **1.0867× faster**; decode **6.16** vs 5.90 tok/s.
- The lever is **prefill-only** (guard `rows==capacity && start==0`), so **decode is byte-exact FP32**.
- The degeneracy is a **period-2 limit cycle**, first token `1544` matches RKLLM, divergence at step 2.
- **The NPU has no F32 path** (`weight.half()`/`x.half()` everywhere) — so fp16-or-slower is a real
  hardware constraint, and RKLLM faces it too.

## The apparatus lesson

**Every ablation must first prove its own identity.** The cheap check — "do two algebraically equal
formulations agree to machine precision?" — would have caught this in round 4 and saved two rounds.
I had the check available and did not run it until the 1.4 contradiction forced me to.

**Rule adopted:** before trusting any numeric ablation, assert the *reference* identity holds
(e.g. absorbed == unabsorbed to ≤1e-14). A model that fails its own identity test produces confident,
stable, wrong numbers — exactly what the 1e-7 figure was: reproducible across 6 seeds, and meaningless.

## Where this leaves the objective

| requirement | state |
|---|---|
| speed parity prefill + decode | **achieved**: 1.0867× prefill, decode ahead (6.16 vs 5.90) |
| config similar to rkllm | **partial**: sampler lacks `repeat_penalty=1.1`/`ignore_eos=false`; NPU tiling differs |
| tokens ref to rkllm | **not achieved**: build degenerates after step 2 |
| use dumped vendor programs | **available**; the vendor's own pipeline is the remaining reference |

**The honest position: speed parity is done; quality parity is unsolved, and the numeric shortcut I
believed in does not exist.** Next candidates are the vendor-program port (its real DPU/CNA chain) and
the sampler match — not another fp16 stage permutation, because the ablation now shows they are all
within ~1.5× of each other on output error.
