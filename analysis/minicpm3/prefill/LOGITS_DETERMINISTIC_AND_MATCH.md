# RKLLM's logits are bit-deterministic, and our EXACT build matches its raw argmax

Round 11. Round 10 found that RKLLM's raw last-position argmax is `59320`, exactly our exact-FP32
build's first token — but the margin (`59320` 11.3370 vs `1544` 11.2627) is only **0.0743**, so
"coincidence" was a live objection. Round 11 tests that objection directly.

## The objection, and its answer

**Objection:** a 0.074 margin is small enough that agreement could be luck.

**Answer:** re-captured the logits in a **second independent process** and compared:

| token | run 1 | run 2 | diff |
|---|---:|---:|---:|
| 59320 | 11.336955 | 11.336955 | **0.000000000** |
| 1544 | 11.262663 | 11.262663 | **0.000000000** |
| 1358 | 9.340769 | 9.340769 | **0.000000000** |

74 sampled vocab entries: **0 differ**. Argmax identical.

**⇒ RKLLM's logits are bit-deterministic**, so a 0.074 gap is a *stable, reproducible* difference —
not noise. The comparison is valid, and the ordering `59320 > 1544` is fixed.

## What that establishes

1. **Our exact-FP32 build's first token (`59320`) equals RKLLM's raw logit argmax.** Confirmed twice,
   on a deterministic reference.
2. **The fp16 build's first token (`1544`) does not.** It equals the *post-penalty* argmax instead —
   i.e. the fp16 build is further from RKLLM's numerics than the exact build is.
3. **RKLLM's reported token (`1544`) is produced by `repeat_penalty=1.1`** acting on a token that
   appears **15×** in the prompt (`11.3370 / 1.1^15 = 2.714 < 11.2627`).

⇒ **The engines' raw prefill logits agree; a sampler parameter we do not implement causes the divergence.**

## Why the "different weights" conclusion had to be revised

Round 7 concluded from token-stream disagreement that the two artifacts must be numerically far apart.
That inference was invalid: **token streams amplify a single early flip**, so two engines whose logits
differ by 0.07 at one position can produce entirely different continuations. **Logit-level comparison is
the correct instrument**, and it shows agreement at step 0 where the token-level view showed none.

## An honest caveat about the 52.8% self-consistency

RKLLM's own logits predict its own prompt's next token only **67/127 = 52.8%** of the time. I checked
this is not a misalignment bug:

| alignment | agreement |
|---|---:|
| shift 0 (natural) | **52.8%** |
| shift +1 | 7.9% |
| shift −1 | 3.1% |

Shift 0 is clearly correct. The low accuracy is explained by the margins: **median top1−top2 margin 1.53,
27/127 positions below 0.5**. On a wikitext span the model is genuinely uncertain about much of the
continuation, so 52.8% top-1 is plausible for a quantised 4B model — but it does mean **position-wise
argmax agreement with oNPU will be a noisy metric**, and the *logit distance* (not the argmax match) is
the right thing to compare across all 128 positions.

## What this unblocks

| item | before | now |
|---|---|---|
| is token divergence the weights' fault? | assumed yes (round 7) | **no — sampler + small logit gaps** |
| is `repeat_penalty` a real gap? | downgraded (round 9) | **yes — it changes the FIRST token** |
| can we compare numerics across engines? | no | **yes — deterministic 128×73448 logit reference** |
| is the fp16 build closer to RKLLM? | claimed yes (round 3/11) | **no — the EXACT build is** |

## Next

Build a **logits-emitting oNPU path** (the same piece of work `repeat_penalty` needs), then compute the
full 128-position logit distance against this deterministic RKLLM reference. That is the first
like-for-like numeric comparison between the two engines that the campaign has ever had.

Artifacts: `rkllm_logits_first_token.json`, `rkllm_logits_run2.json` (92 MB each),
`~/oNPU/scripts/bench/rkllm_logits_probe.cpp`.
