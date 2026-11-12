# RETRACTION of round 8: the sampler-parity commit was BROKEN (it did nothing) and is withdrawn

Round 9. Round 8 shipped `ONPU_REPEAT_PENALTY` / `ONPU_RESPECT_EOS` and a penalty applied inside
`greedy_forward`. **It was non-functional**, and the tree is now restored to the verified 12-file set.

## The bug in my own implementation

`greedy_forward` receives `tokens`, and I assumed it carried the full history. It does not. In
`generate` (`model.py:1118`), once the prompt is consumed the decode step passes **only the previously
generated token**:

```python
inp = (... if start_pos < prompt_len or out is None else out)
out = self(inp, sp, temp).realize()
```

So `tokens` is **1 wide during every decode step**, and my guard `int(tokens.max_shape[1]) > 1` meant the
penalty **never fired during generation** — precisely where it was needed. It would only have applied on
the prompt chunk, where the "history" is the prompt anyway, which is not what a repeat penalty means.

**So round 8's "verified" claim was wrong in the only way that matters:** I verified the *arithmetic*
(`rp=10` moved an argmax from token 0 to 2) on a hand-built tensor, not the *wiring*. The unit test passed
and the feature was inert. The 8 passing MLA tests could not have caught it either, because they never
enable the flag.

## Why it cannot be fixed in place

The penalty is **history-dependent and per-step**, but every generation path is a `TinyJit` graph that
returns **only the argmax**:

```python
greedy_forward        -> logits.argmax(-1, keepdim=True)
forward (temperature) -> Gumbel-max argmax(-1, keepdim=True)
sample_from_embeddings-> argmax(-1, keepdim=True)
```

Logits never leave the JIT, so no Python-side per-step transform can reach them. Making the penalty real
requires either (a) a new JIT variant that emits **logits** and doing the penalty + argmax outside it
(slower per step, and a capture-shape change), or (b) feeding the whole generated prefix back into the
graph every step (quadratic in tokens — unacceptable). **Neither is a small patch**, and I will not
present it as one again.

## What was done instead of leaving it

- The broken penalty block is **removed**.
- The two context vars, left with no consumer, are **removed** — a declared-but-unused flag is exactly the
  dead-fast-path trap `AGENTS.md` warns about, and shipping it would have been worse than not shipping it.
- `tinygrad/llm/model.py` sha256 = `8acade3f2d8732f910c9ec7b930baa536d959ca85b40de5fa1f82280a6c595c3`,
  **matching `wiring/merged/MANIFEST.md` exactly** — the tree is back to the verified 12-file set.

## Correct status of sampler parity

| item | RKLLM | oNPU | state |
|---|---|---|---|
| `repeat_penalty` | 1.1 | **none** | ❌ **not implemented** (withdrawn; needs a logits-emitting JIT) |
| `ignore_eos_token` | false | **none** | ❌ not implemented |
| `top_k=1` ⇒ argmax | — | greedy argmax | ✅ **equivalent** — with `top_k=1` and no penalty, RKLLM also takes the argmax, so `temperature=0.8` and `top_p=0.95` do **not** change its token choice |
| `skip_special_token` | true | raw ids, no template | differs |

**Important consequence:** because RKLLM runs `top_k=1`, **its sampler is effectively greedy — the same
as ours.** The real difference between the engines' token streams is therefore **not** the sampler at all;
it is the **weights/quantisation** (round 7's conclusion) and the **attention arithmetic** (fp16 vendor path
vs our exact path). That makes sampler parity a **low-value** item, and I should have ranked it that way
before spending a round on it.

## The apparatus lesson

**Verifying a unit-level arithmetic property does not verify a wiring.** My round-8 test exercised
`logits/mask` in isolation, on a tensor I constructed to have the property I wanted; the production path
never reaches that code. The check that would have caught it: assert the flag **changes the end-to-end
generated ids** (`rp=1.0` vs `rp=1.1` must differ on a repetition-prone prompt). I had that available and
did not run it.

**Rule adopted:** for any new flag, the gate is "does enabling it observably change the output on a
real model run?" — never "does the isolated arithmetic behave?"
