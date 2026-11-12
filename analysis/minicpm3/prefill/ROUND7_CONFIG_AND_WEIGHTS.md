# Round 7: the sampler match cannot fix quality, and the token reference is blocked on weights

Two retractions and one firm conclusion. Both retractions are mine; the conclusion is measured.

## RETRACTION 1 — `repeat_penalty` cannot break a 2-cycle (so it is config fidelity only)

The objective asks for "most config similar to rkllm", and RKLLM's runner sets
`top_k=1, top_p=0.95, temperature=0.8, repeat_penalty=1.1, ignore_eos_token=false`, while oNPU's
`Model.generate(tokens, chunk_size, temperature)` has **no repeat penalty at all**. I intended to add it
as a quality fix. **Simulated the actual cycle first:**

```
no penalty : 73440, 1217, 73440, 1217, ...
rep 1.1    : 73440, 1217, 73440, 1217, ...
```

**A repeat penalty divides/multiplies the logit of every token in history. In a 2-cycle both members
are already in history, so both are penalised *identically* and their ORDER is preserved.** The penalty
cannot break a 2-cycle.

⇒ Adding `repeat_penalty` is worth doing **for config fidelity** (the objective asks for it, and it is a
real missing feature of `Model.generate`), but it is **not a quality fix**. I am not going to sell it as
one.

**Also a practical blocker:** the greedy path is a **TinyJit graph returning only the argmax**
(`greedy_forward → logits.argmax(-1, keepdim=True)`), so logits never leave the JIT and a
history-dependent per-step operation cannot be inserted without restructuring capture. That is a real
piece of work, not a one-line change.

## RETRACTION 2 — "fp16 is numerically closer to RKLLM than exact" was a one-sample over-read

Round 3 claimed this from the **first token alone** (`fp16 1544 == rkllm 1544`, exact `59320`). Measured
over the full 64-token sequence:

| build | positions matching RKLLM | common tokens | distinct/64 |
|---|---:|---:|---:|
| exact FP32 | **2 / 64** | **9** | **22** |
| fp16 | 1 / 64 | 1 | 4 |

**By position agreement AND by diversity, the EXACT build is closer to RKLLM, not the fp16 build.**
The first-token match was coincidence, and I turned it into a mechanism claim. **Withdrawn.**

## The firm conclusion — the token reference is blocked on weights, not implementation

| engine | artifact | source |
|---|---|---|
| oNPU | `MiniCPM3-4B.Q8_0.gguf` | `mradermacher/MiniCPM3-4B-GGUF` |
| RKLLM | `MiniCPM3-4B_RK3588_w8a8.rkllm` | **`HanzoHuang/…` third-party, toolkit 1.3.0, `optimization_level` unstated** |

Neither build tracks the other beyond 1–2 tokens, and **the two engines are running different
quantisations of possibly different source weights**. **No sampler, tiling, or kernel change can make
ids agree** — the difference is upstream in the weights.

⇒ "Tokens ref to rkllm" requires an **in-house conversion of MiniCPM3 to RKLLM w8a8 from our own
checkpoint (A1)**. That is the only path, and its feasibility is now known:

| fact | evidence |
|---|---|
| LFM conversion **succeeded** with toolkit 1.3.1 (`w8a8, normal, optimization_level=0`, 3 cores) | `benchmark.md:422` — took **2 h 08 m** QEMU wall |
| **MiniCPM3 conversion FAILED** — exit **137**, host-global OOM killer terminated QEMU during model load | `benchmark.md:349` — no artifact, no provenance, receipt `complete:false` |
| no memory-safe/native conversion route established | `benchmark.md:349` |

**So A1 is a 2-hour QEMU job that has already OOM-killed once on this box (a 4B model vs LFM's 450M).**
It is not a quick fix, and proposing it without saying that would be dishonest.

## What is actually true about the objective right now

| requirement | state | evidence |
|---|---|---|
| **beat RKLLM on prefill speed** | ✅ **achieved** — 1287.9 ms vs 1399.5 ⇒ **1.0867×** | pinned cohort, sd 1.5, 0/8 off-target clocks |
| **beat RKLLM on decode speed** | ✅ **achieved** — 6.16 vs 5.90 tok/s | same cohort |
| config similar to rkllm | ⚠️ **partial** — sampler lacks `repeat_penalty=1.1`, `ignore_eos`; NPU tiling differs | this round |
| **tokens ref to rkllm** | ❌ **blocked** — different weights; needs A1 (2 h QEMU, previously OOM) | this round |
| use dumped vendor programs | ⚠️ **available, unexploited** — the vendor's DPU/CNA chain is decoded but not ported | `DOM1_HELPERS.md` |

**Speed parity — the objective's core "on par or beat on prefill and decode" — is met, measured, and
reproducible.** The remaining gap is quality/token-identity, and its cause is upstream of code.

## The three genuine options left

| # | option | cost | prospect |
|---|---|---|---|
| **A1** | convert MiniCPM3 → RKLLM w8a8 from our checkpoint | ~2 h QEMU, **OOM risk** (failed before) | only route to real token comparability |
| **A2** | add `repeat_penalty`/`ignore_eos` to `Model.generate` | medium (JIT restructure) | config fidelity only; **no quality gain** |
| **A3** | port the vendor DPU+CNA attention chain | large | the last untried *quality* idea, since the vendor's own chain produces coherent text |

**Recommendation:** A3 is the only option with a plausible path to quality parity, because the vendor
runs the same fp16 hardware and gets coherent output — but it is the largest piece of work. A1 is the only
route to *token* parity, and it is blocked on memory. **The user should choose**, because these are
different 2-hour investments and neither is a quick win.
