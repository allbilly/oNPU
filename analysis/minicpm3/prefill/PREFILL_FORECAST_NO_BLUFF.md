# MiniCPM3 prefill — win forecast, no bluff (rev 4, 2026-11-11 23:30)

Baseline: **measured, pre-registered** soak v5. Every row is tagged **MEASURED**,
**COUNTED** (arithmetic from captured emitted C), or **HYPOTHESIS (counts 0)**.

## Baseline

| | value |
|---|---:|
| oNPU (h5: 7 levers + f32w) | **1477.5 ms** (median of 7) |
| RKLLM same cohort | **1427.3 ms** |
| **deficit** | **+54.7 ms** (median of pair deltas), ratio 1.039, sign **0/7** (p=0.0156), CI [+36.1, +61.0] ⇒ **LOSE** |

Two pre-registered cohorts: **16/16 pairs favour RKLLM** (v4 0/9, v5 0/7).

## Rows

| # | candidate | Δ ms | evidence | status |
|---|---|---:|---|---|
| 0 | current | — | **MEASURED** (soak v5) | **+54.7 LOSS** |
| 1 | pack: two-pass scratch-free rewrite (kill the 64 KB per-worker buffer) | **0 / −46.8** | **COUNTED bytes; HYPOTHESIS for the cause** | **best real candidate — see §1** |
| 2 | pack: `channel_scratch=True` (row-major vs column-major scratch) | 0 | **COUNTED: same 64 KB size, layout only** | no expected gain |
| 3 | quantize duplicate payloads | 0…−5 | **UNPROFILED** | open |
| 4 | `E_128_640_4` (5/block) | 0…−10 | **C NOT READ** | open |
| — | `ONPU_SWIGLU_PACK_STATIC_LAYOUT=1` | **+218.5 / +229.9** | **MEASURED both orders** | **NEGATIVE — closed** |
| — | "3-segment ternary split, ≤ −5.6 ms" | **0** | **WITHDRAWN — wrong kernel** (§2) | closed |
| — | projection → 85 % | **0** | **WITHDRAWN** (12 loads/32 FMA = 38 % of issue budget; `fcvtl` was the last deletable instruction) | closed |
| — | attention → 70/80 % | **0** | **WITHDRAWN** (10 measured negatives) | closed |
| — | direct-value / fast-causal / `E_40960_4` | **0** | **MEASURED 0** | closed |
| — | NPU migration / vendor registers | **0** | **no bit-exact migration exists; already 1.67× faster** | closed |

## §1 The one real candidate: the pack's 64 KB scratch buffer

**First, a correction that invalidates three rounds of my pack analysis.** The profiled label is
`CPU:rockchip_int8_swiglu_pack`, and the kernel behind it in the soak path is
`rockchip_gelu_ffn._program` (label map at `rockchip_gelu_ffn.py:331`), reached with
`ONPU_SWIGLU_PREFILL_ROWS=4` and `ONPU_FFN_PACKED_UPLOAD=1`. **`rockchip_int8_ffn_pack`
(`rockchip_int8.py:1021`) — the kernel I analysed for three rounds — appears ZERO times in any prefill
profile.** Its "ternary split" was therefore never a real opportunity.

The real kernel declares, from the captured source:

```c
float batch_values[4][4096] __attribute__((aligned(16)));   /* group 0: 64 KB */
float batch_values[4][768];                                  /* group 1: 12 KB */
```

**64 KB per worker = exactly one A76 L1D.** With 4 workers that is 256 KB of hot scratch against
64 KB-per-core L1, so `raw`, `sw` and the output stream all contend with it.

Measured cost: **77.45 ms / 62 calls = 1.249 ms/call** for **622,592 elements** (128 × 4864) at
**18.1 cycles/element = 72.4 cycles per 4-lane vector** on 4 cores.

Exact traffic accounting:

| stream | MB per call |
|---|---:|
| raw INT32 in (group0 4.19 + group1 0.79) | **4.98** |
| int8 body out | 0.62 |
| fp16 header out | 1.25 |
| **necessary total** | **6.85** |
| floor at 23.9 GB/s (measured single-thread copy) | **0.287 ms** |

**Measured 1.249 ms is 4.4× above that floor.**

The scratch exists because the int8 scale needs the **max over the whole 4096-wide row**, which must
precede quantization — so the activations are buffered. A **two-pass** rewrite removes the buffer:
pass A computes the max (reads raw once, no scratch), pass B recomputes the activation and quantizes.

**Cost of the rewrite:** one extra raw read = **4.98 MB = 0.208 ms/call** (17 % of the kernel).
**Bound if the cache hypothesis is right:** floor + extra read = 0.495 ms/call ⇒ **−0.754 ms/call =
−46.8 ms/prefill**.

**But the cause is a HYPOTHESIS.** This box's L1 is 64 KB/core and the buffer is exactly 64 KB, which
makes it plausible; nobody has measured it. **So row 1 counts 0 in the path arithmetic until a
chunked/two-pass variant is byte-proven and A/B'd.** Given I have been wrong twice today by quoting
unmeasured mechanisms, that is the only honest treatment.

## §2 Why the previous pack claims are void

| claim | why it died |
|---|---|
| "13.93 MB/call at 11.2 GB/s, 47 % wasted DRAM" | wrong kernel *and* wrong cache assumption |
| "−36.5 ms from removing `values[]`" | same |
| "≤ −5.6 ms from splitting the 3-segment ternary" | wrong kernel (absent from every profile) |
| "`static_layout` worth 0…−10 ms" | **measured +218…+230 ms** and it silently disables `ONPU_PREFILL_RESIDUAL_FUSE` |

The A1/A2 hardware result stands on its own; the corrected explanation is stronger: `static_layout`
governs `_ffn_pack`'s rendering, a kernel **not executed in prefill**, which is exactly why the pack
label barely moved (76.69 vs 77.08) while the wall moved +220 ms.

## §3 Honest arithmetic of the gap

| | ms |
|---|---:|
| deficit | **+54.7** |
| row 1 at its full bound | −46.8 |
| rows 3+4 at their optimistic bound | −15.0 |
| **remaining if everything lands** | **−7.1 (a win by 7 ms)** |
| row 1 fails (pack is `exp2`-bound, not cache-bound) | **+54.7 → still a loss** |

**This is the first budget in several rounds that can reach a win** — but only if row 1's
hypothesis is true, and only at the *optimistic* end of every range. It is not a promise; it is the
first non-zero large candidate since the roofline rows were withdrawn.

## §4 Next actions

1. **Verify row 1's cause before building it**: capture the real kernel's emitted asm
   (`rockchip_gelu_ffn._program` with the soak env) and census the inner loop. If the loop is
   `exp2`-bound (7-step Horner × 4 lanes dominating), the cache hypothesis is false and row 1 closes at
   0. This costs no hardware time.
2. If it *is* memory/cache-bound, build the two-pass variant with `ONPU_SWIGLU_PACK_TWO_PASS` default
   OFF, prove byte equality of the int8 payload + fp16 header + scales, then A/B.
3. Rows 3 and 4 with a profile diff and the same emitted-C capture trick.
4. Re-soak: **best case ≈1431 (−4 vs RKLLM best)**; realistic ≈1450–1465 (**+25…+40 behind**).

## §5 The two questions, unchanged because the evidence has not moved

**Move more prefill work to the NPU?** NPU is 68.7 % idle, phases serialise, async impossible
(`CONFIG_ROCKCHIP_RKNPU_FENCE` unset; `JOB_NONBLOCK` never fills `task_counter`; no completion query).
Our NPU matmuls are INT8→INT32 (order-independent — that is *why* they are exact); everything left is
float accumulation ⇒ **no bit-exact migration exists**. The one measured migration gave −157 ms and
broke quality (4 distinct tokens/128).

**Use the dumped vendor registers?** **No GEMM upside — oNPU is 1.67× faster there** (466.3 vs
777.5 ms), and INT32 accumulation makes their tiling recipe irrelevant. Their value is diagnostic and
as the reference for the option we cannot take.
