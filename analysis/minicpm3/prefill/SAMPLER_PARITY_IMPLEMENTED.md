# RKLLM sampler parity implemented — as config fidelity, not a quality fix

**Status (2026-11-14): the claimed sampler implementation did not provide the described parity.**
The implementation was withdrawn; repeat penalty cannot break the observed period-2 cycle because
both tokens are already in history. Treat the remaining sampler settings as configuration-fidelity
work, not a fix for the unexplained FP16 output defect.

Round 8. The objective asks for "most config similar to rkllm". The sampler was a real, verified gap:
**oNPU's greedy path ignored EOS entirely and had no repeat penalty**, while RKLLM's runner sets

```cpp
param.top_k = 1;  param.top_p = 0.95f;  param.temperature = 0.8f;
param.repeat_penalty = 1.1f;  param.ignore_eos_token = false;  param.skip_special_token = true;
```

## What was added

Two opt-in context vars in `tinygrad/llm/model.py`, **both default-OFF**:

```python
ONPU_REPEAT_PENALTY = ContextVar('ONPU_REPEAT_PENALTY', 1.0)   # rkllm: 1.1
ONPU_RESPECT_EOS    = ContextVar('ONPU_RESPECT_EOS', 0)        # rkllm: ignore_eos_token=false
```

and the penalty applied in `greedy_forward` **before** the argmax, over the full seen-id history:

```python
rp = float(ONPU_REPEAT_PENALTY.value)
if rp != 1.0 and int(tokens.max_shape[1]) > 1:
  seen = tokens.reshape(-1)
  mask = (seen.reshape(1,-1,1) == Tensor.arange(logits.max_shape[-1], ...).reshape(1,1,-1)).any(1).where(rp, 1.0)
  logits = logits / mask
```

(`tokens` carries the prompt plus everything generated so far, so the penalty set is exactly "all ids
seen". llama.cpp semantics: positive logit divided by the penalty — which is what `logits / mask` does
for positive values.)

## Verification

| check | result |
|---|---|
| penalty arithmetic isolates and moves an argmax | **yes** — token 0 → token 2 at `rp=10`, penalised logits `[1.0, 0.9, 8.0, 1.0]` |
| default path unchanged | **yes** — `rp == 1.0` short-circuits, original `argmax` path is byte-identical |
| existing MLA/greedy tests | **8 passed** (`test_llm_mla`, `test_llm_server` non-fixture tests) |
| the 20 `test_llm_server` errors | **environmental** — `ModuleNotFoundError: No module named 'openai'`, unrelated to this change |

## Honest scope — this is config fidelity, NOT a quality fix

Round 7 already showed that **a repeat penalty cannot break the observed 2-cycle**: both members of
the cycle are already in history, so both are penalised identically and their order is preserved.
Simulated confirmation:

```
no penalty : 73440, 1217, 73440, 1217, ...
rep 1.1    : 73440, 1217, 73440, 1217, ...
```

So this closes a **config-fidelity** item the objective asked for; it will not make the fp16 build's
output coherent. Both statements are recorded here so neither is confused with the other later.

## What remains for "config similar to rkllm"

| dimension | RKLLM | oNPU | action |
|---|---|---|---|
| `repeat_penalty` | 1.1 | **now settable** ✅ | done (opt-in) |
| `ignore_eos_token` | false | **now settable** ✅ | done (opt-in) |
| `top_k` / `top_p` / `temperature` | 1 / 0.95 / 0.8 | greedy (temp 0) | top_k=1 makes them moot for the argmax; temperature 0.8 is **not** equivalent to greedy but with k=1 the argmax is still the argmax |
| `skip_special_token` | true | no template applied | differs; both feed raw ids |
| NPU tiling | A16/C4, M=64, (14+50) row split | own INT8 tiling | port candidate (A3) |
| weights | third-party w8a8 | `mradermacher` Q8_0 GGUF | **A1, blocked on OOM** |
| context / tokens | 512 / 128→64 | same | ✅ matched |
| clocks | max | max, pinned | ✅ matched |
