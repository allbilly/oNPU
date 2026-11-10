# MiniCPM3-4B prefill — current measured decomposition (2026-11-10, latest)

Corrects the earlier budget: `PREFILL_BUDGET.md` §2/§6 used the *only* recorded
per-label prefill profile (`docs/benchmark-minicpm3-profile-v1.json`, Nov-2),
which was a NON-native 32-second prefill (label sum 32455 ms) — its NPU share was
scaled up to the 2407 ms cohort. On the current stack the native prefill replay
engages and the NPU phase is **~462 ms, not ~1486 ms**; host work dominates.
The "host-only can never beat RKLLM" conclusion from that budget does NOT hold
for the current stack; prefill is a host-optimisation problem now.

Profile: `prefill/profile-current/` (ONPU_REPLAY_PROFILE, full levers + MLA
head-block on; TTFT 1911 ms; label sum ≈ TTFT, prefill is additive).

| component | ms/prefill | note |
|---|---:|---|
| CPU MLA qk | 330.1 | 62 calls (40 heads, 128 rows, causal) |
| CPU MLA pv | 307.3 | 62 calls |
| CPU MLA projection | 255.7 | 124 calls (ONPU_MLA_PROJ_BLOCKED active) |
| CPU MLA softmax | 119.9 | 62 calls, fused |
| CPU swiglu pack | 76.4 | 62 calls |
| CPU quantize | 58.1 | 562 calls |
| CPU dequantize | 38.9 | 376 calls |
| other CPU (E_* labels, rmsnorm, …) | ~140 | E_28toks2A256029 36, E_64_40_16_4 29, E_40_128_16_2 29, E_40_128_64_4 27, E_40_128_16_4 18, E_128_640_4 14, rmsnorm 16, … |
| COPY | 51.4 | 703+ downloads, uploads |
| **NPU submits** | **461.7** | 932 submits/token (largest single label 64_12288_2560 208 ms) |
| label total | ~1950 | ≈ TTFT 1911 (additive) |

## Head-blocked MLA for prefill (measured A/B, same session)

`ONPU_MLA_HEAD_BLOCK=4` now also covers the multi-row prefill path (4 heads share
one packed-K load in qk and one cache load in pv; per-row causal masks and the
signed-zero/non-finite tail guard reproduced exactly; CPU suite parity with the
flag off, including the bit-exactness tests at capacity 17/128):

| label | off | on | delta |
|---|---:|---:|---:|
| CPU MLA qk | 330.2 | 286.9 | −43.3 |
| CPU MLA pv | 311.0 | 287.9 | −23.1 |
| TTFT (ms) | 1916.6 / 1918.1 | 1850.5 / 1853.1 | **−3.4%** |
| decode tok/s (same runs) | 5.842 / 5.782 | 6.011 / 6.029 | +2.8% |

## What remains to WIN prefill (oNPU ~1852 ms vs local RKLLM ~1461–1560 ms)

Ranked by measured size (need roughly −300…−390 ms):
1. MLA softmax 120 ms — vectorise the max/sum reductions with the same order
   (fused kernel, 40 heads × 128 rows × causal window).
2. MLA projections 255.7 ms — the blocked (8r×8c) kernel is at ~2.06 ms/call for
   128 rows; row/column blocking 16r×8c or 8r×16c reuses each FP16 weight
   vector for more rows.
3. qk/pv further: the prefill kernels are now ~51–57% of the 4-core FP32
   roofline; combining head-blocking with row-group blocking (4 heads × 2 rows)
   halves the remaining cache/K loads again.
4. E_* elementwise labels ~140 ms (E_28toks2A256029 36, E_64_40_16_4 29,
   E_40_128_16_2 29, E_40_128_64_4 27, …) — identify and fold the reshape/cast
   ones into neighbouring kernels.
5. swiglu pack 76 + quantize 58 + dequantize 39 = 173 ms — same fusion playbook
   as ChatGLM (wide raw pack), at prefill row counts.
6. copies 51 ms — borrow/alias for the prefill upload/download pattern.
7. NPU 462 ms — the prefill submits are already batched at m=64 rows; further
   gains need the SDK-style tiling work (unchanged, model-specific).
