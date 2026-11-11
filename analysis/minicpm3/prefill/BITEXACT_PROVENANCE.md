# What "bit-exact" actually compares to — provenance, and its limits

Written 2026-11-11 in response to a direct question: *"wt bit exactness are u comparing to? to
tinygrad fp32 ref or rkllm?"* The honest answer is **neither**, and the record must say so.

## What the reference is

`analysis/minicpm3/recorded_reference.json` (sha `69d2b997…`):

| field | value |
|---|---|
| `reference_ids` | 64 token ids, `[59320, 0, 1345, 28191, 1377, 1358, 2017, 59320, …]` |
| `recorded.clean_cohort.dir` | `runs/clean-minicpm-onpu-20261106` |
| that run's TTFT / decode | **2407.2 ms** / 5.3807 tok/s |

**So the reference is a frozen oNPU run from 2026-11-06** — our own earlier output. "Bit-exact" in
this campaign means **"we still reproduce the output our own stack produced on that date"**.

It is **not**:
- a tinygrad FP32 reference — no FP32 logits/token reference exists for this checkpoint in-tree;
- an RKLLM comparison — **RKLLM does not emit token ids at all** in this benchmark harness
  (`benchmark.md` states this for the ChatGLM cohort: "RKLLM did not save token IDs, so there is no
  cross-engine token-equality claim").

## What this does and does not establish

**Establishes (real value):**
- Any "bit-exact" lever that keeps 64/64 ids provably **did not change the computation's observable
  output** — no drift, no silent numerics change, across 62 layers × 128 tokens.
- It is a strong *regression* gate: it catches exactly the class of change that produced the FP16
  attention failure (4 distinct tokens/128) and the FFN-fold divergence.
- It is reproducible: every arm records `generated_ids`, and the gate is checked on every trial.

**Does not establish:**
- **Agreement with any independent implementation.** Our output could be wrong in the same way the
  06-Nov run was wrong, and 64/64 would still pass.
- **Correctness of the arithmetic basis.** W8A8 INT8 quantization, the FP32 attention order and the
  softmax polynomial are all *our* choices; a 64/64 match says nothing about whether those choices
  match llama.cpp, HF FP16, or the vendor.

## What independent evidence exists (and what it covers)

| check | covers | does NOT cover |
|---|---|---|
| llama.cpp CPU, same Q8 checkpoint, 16 WikiText-2 windows / 1,024 targets: **NLL 2.3654802, PPL 10.6491** (`benchmark.md`, Nov-2) | text-likelihood agreement with an independent engine | token ids, prefill/decode speed, W8A8 numerics |
| llama.cpp CPU screen, 1,024 natural targets: **NLL Δ −0.05808**, 95 % CI [−0.11445, −0.01523] | NLL drift between our two configs | token-level equality |
| Competitor-parity protocol (DeepSeekOCR): PPL ratio 1.002935 vs decoded GGUF, 1.004585 vs llama.cpp | the *numerics* basis, for that model only | MiniCPM3 token ids |

**Gap to state plainly:** MiniCPM3 has a PPL/NLL agreement check, but **no token-id agreement check
against an independent engine**, because the independent engine available here (llama.cpp) is not run
in a token-id-comparable configuration. That is a limitation of the evidence, not of the result.

## Consequences for how the campaign's claims must be phrased

1. "Bit-exact" must **always** be written as "bit-exact against the recorded oNPU reference
   (`69d2b997…`)" — never as "matches RKLLM" or "matches an FP32 reference".
2. A lever that keeps 64/64 ids is **safe**, not **validated**. The distinction matters for the FP16
   attention lever: it was rejected on **quality** (4 distinct tokens/128), which is an independent
   argument, not a bit-exactness argument — and that rejection stands regardless of this provenance
   discussion.
3. Any claim of win/parity is a **speed** claim under W8A8 with unchanged observable output. It is
   not a claim that our numerics equal anyone else's.
4. The right upgrade, if this ever matters for the task: add a token-id comparison against
   llama.cpp running the **same Q8 checkpoint in a token-greedy configuration**; that is the missing
   independent check. It is feasible (the binary and checkpoint are on this box) but has not been
   done, and I will not claim it exists.
