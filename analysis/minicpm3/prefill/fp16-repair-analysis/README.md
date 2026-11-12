# FP16 precision repair — what was tried, what it proved, and what it did NOT

Round 2 of the objective attempted the repair named by the CUT verdict (`c_kv` hi+lo expansion,
"~+54 ms"). **The partial-repair experiment could not be run to completion**, and the reason is
informative. This file records it honestly rather than reporting a half-built lever as a result.

## What was attempted

Added `ONPU_ATTN_FP16_NPU_FIX` to `rockchip_mla_npu_attn.py`: when set (`k`/`v`/`kv`), recompute the
named expansion operand as an **exact f32 CPU matmul** instead of the fp16 NPU matmul, leaving the QK/PV
NPU stages intact. Exact f32 copies of `attn_k_b`/`attn_v_b` were held alongside the packed weights.

Four failures, each instructive:

| attempt | failure | cause |
|---|---|---|
| 1 | `IndexError: dim=3 out of range` | wrong permute rank on the batched f32 result |
| 2 | `RuntimeError: cannot dot (128,256) and (64,256)` | weight orientation: needs `permute(0,2,1)` |
| 3 | `AssertionError: usage of device CPU disallowed` | per-head Python loop emitted 40 graph nodes |
| 4 | same device assert | single batched matmul still escapes the capture context |
| 5 | `RuntimeError: cycle detected in assign graph` | an f32 CPU matmul **inside the captured @function** creates a dependency cycle |

**Attempt 5 is the real blocker, and it is structural:** the prefill graph is captured/traced under
`ALLOW_DEVICE_USAGE=0` with a symbolic token dim; inserting a fresh CPU-side f32 matmul into that graph
both violates the device gate and creates an assign-graph cycle. A partial repair therefore cannot be
bolted on inside the hook — it needs either (a) a **pre-computed** exact expansion cached at `prepare`
time (no graph node added per call), or (b) the repair done on the **NPU** as a second fp16 term
(`lo = fp16(x - fp16(x))`, two chained matmuls summed), which the verdict itself proposed.

**The tree was restored to the verified 12-file set and the hash re-checked:**
`rockchip_mla_npu_attn.py` sha256 = `dce81c87e9b7188cc430b7dab0009b850bbc3df8ec8528b25973752f61c049fb`,
**matching `manifest.json` exactly**. No half-applied lever was left behind.

## What the offline analysis DID establish

Measured per-stage fp16 rounding, using MiniCPM3's real MLA dimensions (40 heads, latent 256, nope 64,
v 64, rope 32):

| stage | relative error |
|---|---:|
| expansion `k_nope = c_kv @ W_kb` | **3.8 × 10⁻⁴** |
| expansion `v = c_kv @ W_vb` | **4.1 × 10⁻⁴** |
| scores `q @ [k_nope\|k_rope]ᵀ` | **3.7 × 10⁻⁴** |

and the end-to-end effect of those errors on a **single** layer's top-1 choice:

| trial | top-1 agreement with exact | logit rel err |
|---|---:|---:|
| 0 | 100.0 % | 3.8 × 10⁻⁴ |
| 1 | 100.0 % | 3.9 × 10⁻⁴ |
| 2 | 100.0 % | 4.2 × 10⁻⁴ |
| 3 | 100.0 % | 4.8 × 10⁻⁴ |
| 4 | **99.2 %** | 3.5 × 10⁻⁴ |

**⇒ one layer of fp16 attention is nearly harmless** (0–0.8 % top-1 change). That is *consistent* with
the verdict's iid-noise control (N(0,1.9e-3) → 64/64 ids preserved) and *inconsistent* with "fp16 is
intrinsically too lossy". **So the failure must come from accumulation across 62 layers × 64 decode steps,
not from any single layer's precision.** That is exactly what the verdict calls "the systematic component
… accumulated through cache/hidden states over 62 layers".

**Which means: repairing one of the four rounding points cannot be expected to fix it.** The expansion
fix removes ~1/4 of the per-layer rounding; the other three (scores, prob→ctx, and the residual re-rounds)
continue to compound. A partial repair should *slow* the drift, not stop it — and there is no path from
"slow" to "coherent 36-distinct-token continuation" without also fixing the accumulation mechanism.

## Honest options for the next round

| # | option | why it is more promising than a partial repair |
|---|---|---|
| **A** | **Pre-compute the exact expansion at `prepare` time** (cache `k_nope`/`v_exp` as f32 once per layer) and only *read* it in the hook — adds **no graph node per call**, so no cycle | dodges the structural blocker entirely; cost is one extra f32 buffer per layer |
| **B** | **NPU hi+lo as two chained fp16 matmuls** (`hi=fp16(x)`, `lo=fp16(x-hi)`, result `= hi@W + lo@W`) | the verdict's own proposal; stays inside the existing NPU plan, no CPU node |
| **C** | **QK-only FP16** (`TWO_PROGRAMS_PLAN.md` §1c): PV and expansion exact, only scores via fp16 NPU | removes 3 of 4 rounding points at once — the *largest* precision reduction for one change |
| D | Accept the exact-FP32 build (+68.1 ms behind) | the status quo; fails the objective |

**Recommendation: C.** It removes more rounding than A and B combined for a single change, is already
architecturally supported (`_run(..., qk:bool)`, FP16 gate is `... and not qk`), and its error path routes
through the contractive softmax. A and B are narrower repairs of one stage each.

## What is verified and unchanged

- **Speed**: FP16 lever reproduces at **1287.9 ms** (sd 1.5, 0/8 off-target clocks) vs RKLLM **1399.5**
  ⇒ **1.0867× faster**; decode **6.16** vs 5.90 tok/s. (`FP16_LEVER_REPRODUCED.md`)
- **Token behaviour of that build**: period-2 limit cycle (`73440 ↔ 1217`), first token `1544`
  **matches RKLLM**, divergence starts at step 2.
- **The exact-FP32 build's first token is `59320`** — *worse* agreement with the rival than the fp16 build.
