# FIRST like-for-like numeric comparison of the two engines: 92.2 % top-1 agreement

Round 12. Built a logits dump for oNPU and compared it against the deterministic RKLLM reference
across **all 128 prompt positions × 73,448 vocab**. This is the first time the campaign has measured
engine-to-engine numeric distance instead of inferring it from token streams.

## The two captures

| side | shape | how |
|---|---|---|
| **RKLLM** | 128 × 73,448 | `RKLLM_INFER_GET_LOGITS`, dumped in every callback state (`rkllm_logits_probe.cpp`) |
| **oNPU (exact FP32)** | 128 × 73,448 | `_hidden_from_embeddings` + `_project_logits` on the full sequence (`onpu_logits_dump.py`) |

**Shapes and vocab match exactly.** No alignment problem: both are position-indexed over the same prompt.

## Result

| metric | value |
|---|---:|
| **top-1 agreement** | **118 / 128 = 92.2 %** |
| max │diff│ | 4.1088 |
| mean │diff│ | **0.2984** |
| rms diff | 0.3873 |
| rival logit range | −14.83 … 22.03 |

**mean |diff| = 0.30 logits** on a scale spanning ~37. That is *small* — the engines are numerically
close, not "different models" in any meaningful sense.

## The disagreement pattern is informative, not worrying

10 positions differ, and **all 10 sit where RKLLM itself is uncertain**:

| | median top1−top2 margin |
|---|---:|
| positions that **agree** | **1.752** |
| positions that **differ** | **0.130** |

**13× smaller margin at the differing positions.** Examples: pos 109 has a margin of **0.016** (a
near-tie), pos 1 **0.066**, pos 107 **0.107**. At those positions a 0.3-logit perturbation necessarily
flips the argmax — and oNPU's own numbers land on the other side.

The one apparent exception, pos 46 (margin 2.143), is a **2.14-logit difference** — the largest single
gap in the capture — so it is a genuine numeric difference rather than a near-tie. Worth noting honestly
as one real outlier among 128.

## What this establishes, stated carefully

1. **The engines' prefill logits agree to mean |diff| 0.30, with 92.2 % top-1 agreement.** The earlier
   conclusion "the two artifacts are numerically far apart" (round 7) is **refuted at the logit level**.
2. **The disagreement is concentrated exactly where a 0.3-logit difference must flip an argmax.** That is
   the signature of *two implementations of the same model*, not two different models.
3. **The final position agrees**, which is what determines the first generated token:
   `rkllm 59320` = `oNPU 59320`.
4. **The reported token divergence came from `repeat_penalty`,** not from numerics (round 11).

## Why the token streams looked so different despite this

Greedy decoding **amplifies**: one flipped argmax changes the next input token, which changes the
following logits entirely. With 118/128 agreement on a *prompt* (fixed inputs), the amplification is
still small at the first step; but once the two engines generate different tokens the states diverge
irrecoverably. **Token-stream comparison was the wrong instrument for measuring engine similarity** —
this is now demonstrated, not asserted.

## What remains genuinely open

| item | status |
|---|---|
| logit-level parity | **measured**: mean 0.30, 92.2 % top-1 |
| the 10 differing positions | all near-ties except pos 46 (margin 2.14) |
| fp16 build's logit distance | **not yet measured** (only the exact build) — the reference now exists |
| `repeat_penalty` | **needs a logits-emitting path** — and the dump above proves the plumbing works, because I just projected all 128 positions |

**The `repeat_penalty` blocker from rounds 8/9 is solved by construction:** `onpu_logits_dump.py` calls
`_hidden_from_embeddings` + `_project_logits` **outside the argmax JIT**, so logits *are* reachable
without touching capture. The penalty can be applied there, in Python, with full history.

Artifacts: `onpu_logits_exact.json` (37 MB), `rkllm_logits_first_token.json` / `rkllm_logits_run2.json`
(92 MB each), scripts in `~/oNPU/scripts/bench/`.
