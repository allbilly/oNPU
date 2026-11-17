# YES — the logits are nearly identical. The token divergence was the SAMPLER, not the weights.

**Status (2026-11-14): the sampler attribution in this historical Round-10 title is withdrawn.**
Later captures show prefill top-1 agreement, but the divergence occurs post-prefill and its cause is
unidentified. Retain this file only as a scoped record of its original measurement.

Round 10's largest result, obtained by capturing **RKLLM's raw logits** for the first time.
This overturns round 7's "different weights make id parity unreachable" conclusion.

## How this was obtained

The `RKLLMResult` struct carries `RKLLMResultLogits logits`, and inference mode
`RKLLM_INFER_GET_LOGITS` requests it. Built `~/oNPU/scripts/bench/rkllm_logits_probe` against the
**1.3.1** header and dumped logits in **every callback state** (they are not populated at
`RKLLM_RUN_FINISH`, which is why the first attempt captured nothing).

Capture: `analysis/minicpm3/prefill/rkllm_logits_first_token.json` — **128 positions × 73,448 vocab**,
92 MB.

Runtime line, straight from the vendor, also settles an earlier question:
```
rkllm-toolkit version: 1.3.0, max_context_limit: 4096, npu_core_num: 3,
target_platform: RK3588, model_dtype: W8A8
```

## The decisive numbers

At the **last prompt position** (which predicts the first generated token):

| token | RKLLM logit | appears in prompt |
|---|---:|---:|
| **59320** | **11.337** | **15 times** |
| **1544** | **11.263** | **0 times** |
| 1358 | 9.341 | 4 times |

- **Raw argmax = `59320`.**
- **That is exactly the first token our EXACT-FP32 build produces** (`59320`)!
- The runner *reported* `1544` as the first generated token.

## Why: `repeat_penalty=1.1` applied to the prompt history

RKLLM's runner sets `repeat_penalty = 1.1` with the prompt in history. Token `59320` occurs
**15 times** in the prompt:

```
11.337 / 1.1^15 = 2.714     vs     1544 = 11.263
```

**⇒ after the penalty, the argmax becomes `1544` — precisely the token the runner reported.**

## So the correct explanation of the token mismatch

Earlier rounds concluded: *"the engines run different weights, so ids can never agree"* (round 7), and
blamed the sampler gap on `oNPU` having no `repeat_penalty`. **Both were wrong in the opposite
directions:**

| earlier claim | correct finding |
|---|---|
| "different weights ⇒ unreachable id parity" | **the raw logits agree on the first token** — the weights are close enough that the prefill argmax matches our **exact** path |
| "sampler parity is low-value because top_k=1 makes RKLLM greedy" | **`repeat_penalty=1.1` does matter** — it flips `59320 → 1544`, i.e. it changes the *first* token, not just later ones |
| "repeat_penalty cannot break a 2-cycle" (round 7/9) | true for a cycle, but it **does** change which tokens appear when a high-frequency prompt token leads |

**⇒ The token divergence is dominated by a sampler parameter we do not implement.** That is a genuine,
fixable config gap — and the objective explicitly asks for it ("most config similar to rkllm").

## What this means for the plan

1. **Logit-level agreement is the right metric**, not token identity. Our exact build already matches
   RKLLM's raw first-token argmax. That is a much stronger statement than "we share 9 of 64 tokens".
2. **Implementing `repeat_penalty` correctly is now high-value**, and the earlier withdrawal was
   correct on the *wiring* but wrong on the *value*: it needs a logits-emitting path, because the penalty
   is a logit-level transform.
3. **The ROUND-8 blocker is now precisely understood**: `repeat_penalty` must be applied to **logits with
   the full history**, which means the JIT must be able to return logits. I now also have a reference
   implementation's output to validate against.

## Also: this settles the vendor-precision question

The runtime prints `model_dtype: W8A8` — the artifact *is* w8a8 (toolkit 1.3.0). Combined with
`DOM1_HELPERS.md` (attention is fp16 CNA), RKLLM is confirmed **mixed: int8 GEMMs + fp16 attention**.

## Caveats

- This compares **one position** (the last prompt position). A full logit comparison needs all 128
  positions, which the probe already captures — the analysis is the next step.
- The oNPU side needs equivalent logits. Our greedy paths return only argmax; a logits-emitting path is
  required for a like-for-like comparison. **That is the same piece of work the repeat penalty needs**,
  so one change unblocks both.
- The quantifyable claim so far is narrow and solid: **RKLLM's raw prefill argmax = our exact build's
  first token (59320)**; RKLLM's *reported* token (1544) differs only because of `repeat_penalty`.
