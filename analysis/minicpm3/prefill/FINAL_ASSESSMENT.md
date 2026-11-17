# MiniCPM3-4B prefill — final assessment (2026-11-10, session 4 / round 13)

**Status (2026-11-14): superseded historical assessment.** Its ≈−13% comparison combines different
cohorts. Current shipped exact-FP32 results lose by +64.7…+183.7 ms across five strict-clock cohorts;
the default-OFF FP16 timing win has unexplained output divergence and is not quality-qualified.

## Where it stands
TTFT **1683.9/1685.1 ms** (bit-exact) vs the recorded local RKLLM **1461.6 ms**
=> **≈ −13%**, the only benchmark phase still behind. Trajectory this session:
2407 (recorded cohort) -> 2300 -> 1911 -> 1850 -> 1799 -> 1706 -> 1684 ms.

## What is left, and why it is not enough
The measured prefill budget is now: NPU 462 + fused attention 559 + projection
257 + host remainder ~400 (quantize 57, swiglu pack 76, dequantize 51, rmsnorm
16, residual adds ~40, copies ~50, other) + latency/misc. To beat RKLLM the TTFT
must drop by **~222 ms**.

Remaining identified levers (all measured, none >~30 ms each):
| lever | est. |
|---|---|
| f32 copy elimination (quantize input .contiguous(), E_128_640_4 14 ms) | 14 |
| down-output copies (E_40960_4 etc.) | ~14 |
| cache-store/k-side elementwise (E_64_40_16_4 29 ms) | ~29 |
| fold residual add into producer dequantize | ~8 |
| reduce quantize/swiglu-pack call count | ~20 |
| copy trimming | ~20 |
| **total optimistic** | **~105** |

Even realising every one of them leaves the prefill ~1570-1580 ms, still ~7-8%
behind. The projection kernel is at the 4-core FP32 peak (257 ms for ~10.4 GMAC),
and the NPU phase (462 ms) was empirically shown to be at a local optimum for the
raw INT8 path: the 128-row K-split variant is bit-exact but **slower** (225.8 vs
209.6 ms on the joint gate+up; a balanced 1280+1280 split would still add
+12.6 MB/layer of int32 output traffic and ~35 ms of host adds).

**Conclusion:** closing the last ~222 ms needs the SDK M128/A16-C4 NPU tiling
port for k=2560/4096/2304 (m=128 with proper weight reuse would cut the NPU phase
from ~462 to ~250-300 ms). That is a multi-week, register-level, model-specific
port — the one item explicitly out of scope for this session. Everything else in
`benchmark.md` is won and verified.
