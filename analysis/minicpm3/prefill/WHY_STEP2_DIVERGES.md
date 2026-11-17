# Why the FP16 build diverges at step 2 — and what that means for the repair

**Status (2026-11-14): the Round-3 cause attribution is superseded.** Later evidence shows matching
prefill top-1 logits and bit-identical cache tensors; divergence is post-prefill, but its cause
remains unidentified. Do not treat this as the current explanation.

Round 3 finding. This reframes the whole quality problem and it changes the plan.

## The observation

| build | hook active | ids |
|---|---|---|
| exact FP32 (shipped) | no | **22 distinct/64, max run 2**, first `59320` |
| FP16 attention | **prefill only** | **4 distinct/64**, period-2 cycle `73440 ↔ 1217`, first `1544` |
| RKLLM | (its own pipeline) | **29 distinct/64, max run 1**, **no adjacent repeats**, first `1544` |

Exact build is stable across **six** independent cohorts (identical `22/64, max run 2, [59320, 0, 1345]`).

## The structural fact that constrains everything

The hook's guard is explicit (`rockchip_mla_npu_attn.py:87`):

```python
if (rows!=self.capacity or _static_start(start)!=0 ...): return None
```

`rows == capacity` is **128**, `start == 0`. **Decode passes `rows=1`, so the hook can never fire
in decode.** Therefore:

> **Decode is byte-exact FP32 in the FP16 build.** The only thing the lever changes is the
> **prefill context** that seeds the first decode step.

## So the divergence is a *seed mismatch*, not an ongoing precision leak

After step 0 the two builds have different histories, and greedy decoding of a badly-seeded context can
lock into a short cycle while a well-seeded one wanders normally. That explains the observed shape
exactly: **first token matches RKLLM (`1544`), then the cycle sets in from step 2.**

**⇒ The failure is BINARY, not gradual.** The prefill context is either close enough that the argmax
sequence matches, or it is not. There is no "partially correct" midpoint to tune toward.

## This kills the "partial repair" strategy — and validates the reframe

My round-2 offline analysis measured, per stage, fp16 rounding of **3.7–4.1 × 10⁻⁴**, and showed a
**single** layer changes top-1 by only **0–0.8 %**. Combined with this round's finding:

- repairing **one of four** rounding points cannot guarantee the *zero* argmax flips that the binary
  criterion requires — it only reduces the probability of a flip;
- the verdict's iid-noise control (N(0,1.9e-3) → 64/64 ids kept) shows **noise of the same magnitude is
  tolerated**, so the problem is not magnitude but **bias/structure** — the fp16 rounding is
  *systematic*, and systematic error at step 0 is what flips a near-tie.

## The right success criterion (not a timing test)

> **Does the candidate reproduce the exact build's `generated_ids` 64/64?**
> Anything less is a failure — 63/64 is a fail, because one flipped early token re-seeds the cycle.

That is a much cheaper and more decisive gate than coherence scoring, and it is exactly what the
objective's "tokens ref to rkllm" needs (modulo RKLLM's own different weights).

## What the evidence says to try next, in rank order

| # | candidate | logic |
|---|---|---|
| **C1** | **QK-only FP16** — scores via fp16 NPU, expansion+PV exact | removes the *scores* rounding (the stage that directly sets the argmax through softmax) while keeping the residual-feeding PV exact. **Half the fp16 exposure of the CUT lever.** |
| **C2** | FP16 expansion only, scores+PV exact | this is the *cheapest speed win* but touches the argmax least directly |
| **C3** | exact F32 `grouped_matmul` on NPU — does the runtime support F32 CNA? | if yes, this is precision-free and removes the whole problem; **must check before building anything** |
| D | keep exact FP32 (+68.1 ms behind) | status quo |

**C3 is the highest-value unknown and costs one grep:** if the grouped NPU path can emit F32 plans,
there is no precision sacrifice at all and the lever becomes shippable. Round 2 showed
`grouped_matmul` hard-codes `x = x.half()` (`rockchip.py:189`) — so today it cannot. **But the vendor
itself runs FP16 CNA, so F32 may simply not exist on this hardware for these shapes** — which is why the
final answer may genuinely be "FP16 or slower".

## Also discovered: a real config gap the objective asks us to close

`Model.generate(tokens, chunk_size=32, temperature=0.0)` has **no `repeat_penalty`**, while RKLLM's
runner sets `repeat_penalty=1.1`, `top_k=1`, `top_p=0.95`, `ignore_eos_token=false`. RKLLM shows
**zero adjacent repeats** where our fp16 build shows a 2-cycle. **Matching the sampler is a config item
the objective explicitly requests and is currently missing.** It cannot repair a precision problem, but
it is the difference between "same config" and "not same config", and it may independently break
2-cycles.
