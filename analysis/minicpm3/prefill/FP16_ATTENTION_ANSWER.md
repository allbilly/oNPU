# "Why not FP16 NPU attention — isn't RKLLM doing the same?"

The user is right about the premise and wrong about the conclusion, and the distinction matters.

## The premise is CORRECT: RKLLM does exactly this

Measured from RKLLM's own register/dispatch capture (`rkllm-regs/DISPATCH.md`): the vendor runs MLA
attention **QK and PV as FP16 CNA matmuls on the NPU** (≈250 ms of device time), with the softmax on
CPU. That is precisely the lever `ONPU_ATTN_FP16_NPU` implements. So "isn't RKLLM doing the same?" —
**yes, it is.** Our lever copies the vendor's own arithmetic basis.

## Why it is still CUT: the same prompt, both engines

Parity prompt `r1_wikitext`, 128-token greedy continuation, in-session measurements:

| engine | distinct ids /128 | longest run | text |
|---|---:|---:|---|
| **oNPU with FP16 NPU attention** | **4 / 128** | **123** | period-1 attractor |
| **RKLLM W8A8 (same prompt)** | **36 / 128** | **2** | coherent: *" The Doctor " of the television series Doctor Who…* |

oNPU's FP16 build emits `[1496, 59320, 72, 72, 72, 73440, 73440, …]` — one token repeated 123 times.
TTFT was **1333.2 ms** (a real −157 ms win against RKLLM 1462.5).

## Why the same arithmetic gives opposite outcomes

**The vendor does not run attention-only in FP16.** Its whole prefill chain is a matched FP16/CNA
pipeline, tuned as a unit. Our build is **W8A8 INT8 everywhere else** (joint/down projections,
projections, quantize, decode) with **exactly one stage switched to FP16** — so the activations entering
and leaving attention are INT8-quantised and the attention result is FP16-rounded, and the two
rounding regimes compound across 62 layers. Certified root cause: **systematic FP16-rounding
accumulation**, not a wiring bug — device plans check out (QK/PV 1e-7…2.6e-4, softmax pack
bit-identical), operands are fp16-class, rounding-point emulation predicts 2.7e-4 per block, and
**flag-OFF is bit-identical to the FP32 reference**.

Two independent controls confirm it is the numerics:
- an **iid N(0, 1.9e-3) noise injection** keeps 64/64 reference ids — so it is not "any perturbation",
  it is *this* rounding pattern;
- a **CPU-emulated FP16 chain** (same rounding points, no NPU plans) also degenerates — so it is not
  NPU plan execution either.

## So the honest answer

**RKLLM is doing the same thing, and that is exactly why we cannot copy it in isolation.** To use FP16
attention we would have to move the *whole* numeric basis to vendor-style FP16 — which breaks the
project's declared fair-comparison contract (**W8A8 only; bit-exact = identical `generated_ids`**), not
just this one stage. The lever is kept documented as a **measured speed win + quality NO-GO** so it is
not retried as if it were unexplored.

**If the user is willing to change the contract** (compare FP16-basis oNPU vs W8A8 RKLLM, declared as a
different precision), then this lever is the only mechanism found in the entire campaign that wins —
**−157.1 ms** — and the forecast's +90.5…+99.0 ms deficit disappears. That is a **decision**, not an
engineering obstacle, and it is the single highest-leverage question left in this phase.
