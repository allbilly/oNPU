# The FP16 build's PREFILL logits are numerically almost identical to the exact build

Round 14. Measured the FP16-attention build's logits across all 128 prompt positions and compared
against both the exact build and the deterministic RKLLM reference. **This overturns the 62-layer
accumulation story and reframes the quality problem.**

## First: I found and fixed a bug in my own instrument

The first FP16 dump came out **bit-identical to the exact dump**, which was suspicious. Cause:
`onpu_logits_dump.py` built the model but **never called `configure_prefill`** — so `ONPU_ATTN_FP16_NPU`
was set in the environment yet no hook was ever installed. The dump was measuring the exact build twice.

Fixed, then re-run, and verified: `configure_prefill installed hook on 62 MLA block(s)`.

**That is a repeat of the round-8/9 fault mode: an environment variable set but not plumbed to anything.**
The check that catches it is printing the installation count — which the benchmark runner does and my
dump script did not.

## The real three-way comparison (hook installed, 62 blocks)

| pair | max │Δ│ | mean │Δ│ | rms | top-1 agreement |
|---|---:|---:|---:|---:|
| exact vs RKLLM | 4.1088 | 0.2984 | 0.3873 | **118/128 (92.2 %)** |
| fp16 vs RKLLM | 4.1098 | 0.2984 | 0.3873 | **118/128 (92.2 %)** |
| **fp16 vs exact** | **0.0064** | **0.000543** | **0.0007** | **128/128 (100 %)** |

## What this establishes

1. **The FP16 attention lever changes the prefill logits by mean │Δ│ 0.0005 and max │Δ│ 0.0064.** On a
   logit scale spanning ~37, that is **~0.0015 %** — numerically negligible.
2. **Top-1 is identical at all 128 positions**, including the last one (`59320` both ways).
3. **Both builds sit at exactly the same distance from RKLLM** (mean 0.2984, 92.2 % agreement).
4. **⇒ The FP16 lever does not explain the degenerate output.** Its prefill logits are indistinguishable
   from the exact build's to within 0.006.

## Why this contradicts the earlier accumulation theory

Rounds 3–6 argued the 2-cycle came from fp16 rounding compounding across 62 layers. If that were true,
the *prefill logits* would show a systematic divergence accumulating layer by layer — dozens of logits
of drift by the final position. Instead the drift is **0.0025 at position 127**.

**⇒ The prefill is essentially unaffected.** So the degeneracy must arise **after** the prefill context —
i.e. in the **decode loop**, not from the prefill attention replacement.

## Which points at a concrete, previously-invisible suspect

The hook is **prefill-only** (guard `rows==capacity && start==0`). Decode is therefore exact FP32 in
*both* builds. Yet the two builds produce different token streams (`59320…` vs `1544, 59324, 73440…`).
If both prefill logits and decode arithmetic are identical, the generated ids should be identical too.

**They are not.** So something *other* than the logits differs between the two runs. Candidates, in
order of suspicion:

| # | candidate | why plausible |
|---|---|---|
| 1 | **the hook mutates persistent state** (`cache_k`, `self._cached_tokens`, or a prepared buffer) during prefill, affecting the first decode step | prefill logits are fine but decode input differs |
| 2 | **the lever's softmax pack allocates/initialises scratch that decode reuses** | same class of bug as the earlier zeroing issue |
| 3 | the generated ids I compared came from **different runs with different `repeat_penalty`/flags**, not from the same configuration | needs checking: were the two id streams produced by otherwise-identical flags? |

**Candidate 3 is the cheapest to test and I have not verified it.** The `1544…` ids came from
`fp16-repro-20261112-173823` (which sets `ONPU_ATTN_FP16_NPU=1` plus the full WIN env), while `59320…`
came from `base55b-20261112-061207` (exact build, same WIN env). Those *should* be comparable — but the
sandwich2 arm had a contaminated 95 s warmup, so I should re-derive the ids from a clean arm rather than
assume.

## Honest status

| claim | state |
|---|---|
| fp16 prefill logits ≈ exact (max 0.0064) | **measured, verified after fixing my own bug** |
| fp16 build's text degenerates | **measured earlier** (4 distinct/64) |
| "fp16 rounding compounds over 62 layers" | **now contradicted for the prefill** — drift is 0.0025 |
| cause of degeneracy | **unidentified**; the logits say it is not the prefill attention numerics |

**Next action: re-generate the two id streams from ONE clean cohort** with identical flags except
`ONPU_ATTN_FP16_NPU`, and compare ids directly. If they differ while both logits dumps agree, the cause
is state leakage in the hook, not precision — and that is a bug to find, not a precision trade to accept.
