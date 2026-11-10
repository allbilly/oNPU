# MiniCPM3-4B prefill: forecast table (measured + projected), 2026-11-11 04:15

All measured numbers are single-session warm-cache probe TTFT (128-token prompt, 64-token
generation, clocks pinned) or paired 55 °C soak medians. Projections are label-sum arithmetic
with the measured constant non-label offset (+25.6 ms). **Nothing projected here is claimed.**

## A. Measured progression (oNPU only)

| config (levers) | tree / bundle | TTFT (ms) | ids | how measured |
|---|---|---:|---|---|
| flags OFF (baseline) | clean tree | **1773.2 / 1736.8** | ✓ | arms BE-OFF-CLEAN2 / -CLEAN3 |
| + row-fold, value-row-major, row-paired attn (b1) | bit-exact-b1 | **1576.8 / 1581.8 / 1601.7** | ✓ | BE-FINAL / -FINAL2 / -FINAL4 |
| + quantize share (b1+b2) | bit-exact-b2/b3 | **1562.6** | ✓ | B1Q-ALL |
| + residual fuse (pooled, b4) | bit-exact-b4 | **1567.9** (fold on) vs **1587.0** (off) | ✓ | RFPOOL-A / -B |
| five-lever config, paired soak v2 median | soak2 | **1552.6** (range 1543.2–1565.7) | ✓ | soak2-prefill-paired-20261111-014615 |
| (reference) three-lever config, paired soak v1 median | soak-prefill-v1 | **1573.4** (range 1570.4–1575.3) | ✓ | soak-prefill-paired-20261110-222655 |

## B. Measured competitor (local RKLLM W8A8, same prompt/generation)

| cohort | median | range | spread |
|---|---:|---:|---:|
| 7-run, first window | **1447.3** | 1429.2–1560.4 | 9 % |
| 5-run, later window | **1580.0** | 1536.0–1654.0 | 8 % |
| soak v1 pairs | **1425.1** | 1415.5–1704.6 | 20 % |
| soak v2 pairs | **1529.2** | 1417.0–2109.1 | **49 %** |

RKLLM's best observed single-arm value is **1417.0 ms**; its paired medians are 1425–1529 ms.
So any claim must be robust against ~1417 ms, not against 1529 ms.

## C. Projected effect of the remaining levers (label arithmetic, not measured)

Baseline for projection: current five-lever config = **1552.6 ms** (1547 ms label sum + ~6 ms
constant). Host budget items from the RFPOOL-A profile.

| lever | mechanism | label Δ | projected TTFT | basis |
|---|---|---:|---:|---|
| **NPU MLA-projection prefill** (merged, ready to arm) | CPU absorbed q/v projections (258 ms / 124 calls) + their `E_40_128_*` companions (45 ms) move to grouped FP16 NPU matmuls (ABI 9 row-major); costs: fp32→fp16 pack 53.3, grouped NPU 26.0, copies +60.2 | **−163.5** | **≈1414** | measured pack timings + measured copy deltas; `rfproj/README.md` |
| FFN-site residual fold (pack route, in progress) | register the per-K-group dequantizers of the SwiGLU pack down output so the block residual folds into them | −24 to −34 | ≈1518–1528 | profile: `E_28toks2A256029` 24 ms + part of dequantize 34 |
| SwiGLU pack fusion (audit pending) | fold the pack's elementwise companions (`E_40960_4` 5.4 + part of `E_40_128_64_4` 26.8) into the pack | 0 to −20 | ≈1533–1553 | label arithmetic only |
| Attention issue-slot work (mostly closed) | 8-unit blocking, pointer hoist, pv8, vector-max all tried: −1 % … +66 % (negatives) | 0 to −20 | ≈1533–1553 | attn6/attn7/attn-round4 measurements |
| Copy reduction (not yet investigated) | 1558 copies / 52 ms across the prefill | 0 to −10 | ≈1543–1553 | label arithmetic only |
| **NPU projection + FFN fold combined** | the two above | **−187.5 to −197.5** | **≈1355–1365** | additive label deltas |

## D. Forecast scenarios against RKLLM

| scenario | oNPU TTFT | vs RKLLM 1417 (best) | vs RKLLM 1425 (v1 median) | vs RKLLM 1529 (v2 median) |
|---|---:|---|---|---|
| current (five levers, measured) | 1552.6 | **+135.6 slower** | +127.6 slower | +23.4 slower |
| + NPU projection (projected) | ≈1414 | **≈−3 (parity)** | ≈−11 (slight win) | ≈−115 (win) |
| + NPU projection + FFN fold (projected) | ≈1355–1365 | **−52…−62 (win)** | −60…−70 (win) | −164…−174 (win) |
| + all remaining host items ideal | ≈1320–1340 | −77…−97 (win) | — | — |

**Honest reading:** the NPU-projection lever alone is *at parity*, not a win, against RKLLM's best
case — it lands us at the boundary the prompt's margin of noise can flip either way. The FFN
residual fold is what would make the win robust (≥50 ms margin). Both are needed for a confident
claim; neither alone should be reported as "faster than RKLLM".

**Two caveats that could invalidate every projection above:**
1. **The NPU projection changes accumulation order** (NPU grouped FP16 CTA vs CPU ascending-k FP32),
   measured rel-to-peak 2.62e-4. **ids may differ**, so it is a numerics lever, not a bit-exact one.
   If it fails the ids gate it must pass the competitor-parity protocol (128-token wikitext, |ΔNLL|
   ≤ 0.05 nats vs RKLLM) before it counts — and it is *not* interchangeable with the bit-exact
   levers in the same claim.
2. **RKLLM variance** (49 % spread in soak v2) means a 5-pair cohort cannot resolve a ~10 ms gap;
   a win claim needs 7–9 pairs or a much larger margin.

## E. What is measured vs what is projected — summary

- Measured: every oNPU row in §A (ids gates green), every RKLLM row in §B.
- Projected (not measured): §C rows, §D scenarios. The NPU-projection merge is built and CPU-tested
  (`rfproj/`, 59 tests + offline probes green) but **has never run on hardware**.
