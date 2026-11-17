# MiniCPM3-4B prefill — native-replay profile and optimization history (2026-11-10)

This records an intermediate-stack native-replay profile and successive optimizations. Its
component timings are profile attribution, not a decomposition of the later paired cohorts.
For the current build-qualified verdict use `benchmark.md` and `FINAL_SPEED_VERDICT.md`.
The profile measured a ~462 ms NPU phase; later raw-path and SDK-style experiments did not
establish a faster NPU implementation.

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
| **NPU submits** | **461.7** | 932 profile submit events / 2,802 tasks (largest single label 64_12288_2560 208 ms) |
| label total | ~1950 | ≈ TTFT 1911 (additive) |

The profile counter is **932 submits / 2,802 tasks** (`profile.jsonl`, record 0). Counting its
`ROCKCHIP:` labels gives **934 NPU label calls**; `minicpm3-backend.json` records 934 captured
program calls for prefill. The two-call difference is unresolved. Keep submit-event and label-call
counters separate; the 932 figure is not a label-call count.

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
7. NPU 462 ms in this profile — the tested bit-exact 128-row K-split added 150 ms
   of NPU time, and the existing SDK-path extension did not produce a valid faster
   run. See `K128_REJECTED.md` and `SDK_EXTENSION_REJECTED.md`.

## Update (2026-11-10, round 9): qk + softmax fused (ONPU_MLA_QK_SOFTMAX=1)

The prefill qk kernel used to write a padded FP32 score buffer (40 heads x 128
rows x 639 stride = 13 MB, only 2.6 MB used) and the fused softmax kernel then
read and rewrote it. The new `ONPU_MLA_QK_SOFTMAX=1` path computes each row's
scores into a small local buffer inside the qk kernel and runs the exact softmax
there, so the padded score buffer is never written or read.

Measured (prefill probe, bit-exact ids 59320,0; decode untouched):
- qk+softmax pair: 286.9 + 118.8 = 405.7 ms -> **346.5 ms** (-59 ms)
- TTFT: 1850.5/1853.1 -> **1799.5/1799.3 ms (-2.8%)**
- prefill trajectory: 2407 recorded -> 2300 -> 1911 -> 1850 -> **1799 ms**

New ranking of the remaining host work (TTFT ~1799 vs local RKLLM ~1450-1500):
1. fuse pv into the same kernel (probabilities would never reach memory either:
   the 13 MB probability buffer write + read, est. -50..-70 ms),
2. E_* layout folding (~140 ms: q_nope pad copy 27, residual f16->f32 casts 36,
   rope rotations 58, misc 36),
3. padded-score/probability stride reduction (tail traffic ~1.3 GB/prefill).
qk compute itself is now closer to its ~164 ms FMA floor; pv (292 ms) is the
next compute item.

## Update (2026-11-10, round 10): full attention fusion (ONPU_MLA_FUSED_ATTN=1)

The weighted value is now fused into the same prefill kernel: the padded
probability matrix (13 MB padded, 2.6 MB used) is never written or read either,
and the attention pair collapses into one label. The weighted-value row math is
shared: the reference pv kernel and the fused kernel call the same noinline
`mla_pv_row4` helper, so the FP order is identical by construction.

Measured (prefill probe, bit-exact: 64/64 generated ids match the recorded
reference; decode unchanged):
- attention pair: qk+softmax 346.5 + pv 292.3 = 638.8 ms -> **553.0 ms** (-85.8)
- TTFT: 1799.5/1799.3 -> **1699.8/1712.4 ms (-5.2%)**
- prefill trajectory: 2407 recorded -> 2300 -> 1911 -> 1850 -> 1799 -> **1706 ms**

Remaining host work (~1706 vs local RKLLM ~1461.6; need ~-245 ms):
1. E_* layout folding (~140 ms measured: q_nope pad copy 27, residual f16->f32
   casts 36, rope rotations 58, misc 36),
2. the residual other-host items (swiglu pack 76, quantize 57, dequantize 39,
   copies ~50, rmsnorm 16),
3. padded-score/probability tail traffic in the remaining buffers,
4. NPU phase 462 ms in this profile; the bit-exact K-split and SDK-path extension
   did not yield a faster measured NPU phase.

## Update (2026-11-10, round 11): fused query split (ONPU_MLA_FUSED_QUERY=1)

One kernel reads the q_b projection output (rows x 40x96) and writes the padded
head-major q_nope (40,capacity,64) and the RoPE-rotated q_rope (40,capacity,32),
replacing the reshape/transpose copy, the q_nope pad (capacity_input) and the two
rope elementwise ops. The rotation reproduces the reference expression order and
the pad zeros match the pad_to contract.

Measured (prefill probe): TTFT 1699.8/1712.4 -> **1683.9/1685.1 ms**; the E_ rope
and q_nope pad labels disappear. Exactness: CPU uint32 equality of both outputs
(maxdiff 0.0) and 64/64 generated ids identical to the recorded reference.

Prefill trajectory: 2407 recorded -> 2300 -> 1911 -> 1850 -> 1799 -> 1706 -> **1684 ms**.

At this stage, the measured host candidates were f16->f32 residual cast (39 ms,
source not yet localised), E_* layout reshapes (~55 ms), SwiGLU pack (76),
quantize (57), dequantize (39), copies (~50), and projection (255, near peak).
The ~462 ms NPU profile did not establish available headroom: the tested K-split
was slower, and the SDK-path extension did not produce a valid faster run.
