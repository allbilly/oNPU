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
| **NPU MLA-projection prefill** — **MEASURED 2026-11-11 04:25, projection was WRONG** | CPU absorbed q/v projections (258 ms) move to grouped FP16 NPU (ABI 9); real costs: grouped NPU **111.6** (0.9 ms/call, task-bound: 40 tasks/call), pack/layout **95** (not 53), copies **+50.7** | **+3 (net-neutral)** | **1568.5 (measured)** | hardware A/B, `npu-proj-hw/README.md`; ids differ ⇒ numerics lever |
| **FFN-site residual fold — MEASURED 2026-11-11 04:42, bit-exact WIN** | registers the per-K-group dequantizers of the SwiGLU-pack down route so the block residual folds in; also adds a row-major layout descriptor for the (ChatGLM-style) grouped split-linear route | **−42 label / −43.7 TTFT (in-window A/B)** | **≈1509–1522** | hardware same-tree A/B both ids 64/64; `ffn-fold/README.md` |
| SwiGLU pack fusion (audit pending) | fold the pack's elementwise companions (`E_40960_4` 5.4 + part of `E_40_128_64_4` 26.8) into the pack | 0 to −20 | ≈1533–1553 | label arithmetic only |
| Attention issue-slot work (mostly closed) | 8-unit blocking, pointer hoist, pv8, vector-max all tried: −1 % … +66 % (negatives) | 0 to −20 | ≈1533–1553 | attn6/attn7/attn-round4 measurements |
| Copy reduction (not yet investigated) | 1558 copies / 52 ms across the prefill | 0 to −10 | ≈1543–1553 | label arithmetic only |
| ~~NPU projection + FFN fold combined~~ | **withdrawn**: the NPU-projection term is measured net-neutral, so the combination is ≈ the FFN fold alone | −24 to −34 | ≈1518–1528 | measurement supersedes projection |

## D. Forecast scenarios against RKLLM

| scenario | oNPU TTFT | vs RKLLM 1417 (best) | vs RKLLM 1425 (v1 median) | vs RKLLM 1529 (v2 median) |
|---|---:|---|---|---|
| current (five levers, measured) | 1552.6 | **+135.6 slower** | +127.6 slower | +23.4 slower |
| + NPU projection (**measured**) | 1568.5 | +151.5 slower | +143.5 slower | +39.3 slower |
| + FFN residual fold (**measured** −43.7 ms) | ≈1509 | +92 slower | +84 slower | **−20 (win vs v2 median)** |
| + all remaining host items ideal | ≈1320–1340 | −77…−97 (win) | — | — |

> **CASE STUDY — the projection in this table was wrong by 166 ms and the arm proved it.**
> The NPU-projection lever was projected at −163.5 ms label-level (≈1414 ms TTFT, parity with
> RKLLM's best). The hardware arm measured **1568.5 ms vs 1566.4 control (+3.4 ms, net-neutral)**,
> with `generated_ids` differing from the reference (so it is also a numerics lever, not bit-exact).
> Offline pack/copy measurements were real; what they missed is that the **grouped matmul is
> task-bound**: 40 tasks per call at k=64/k=256 stream only ~2.6 MB per call, and 124 calls cost
> 111.6 ms (predicted 26 ms), plus the pack materialised 95 ms (predicted 53 ms). Recorded in
> `npu-proj-hw/README.md`; the lever needs a task-granularity redesign before it can be reconsidered.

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

## D2. Best measured configuration to date — soak v3 says NO WIN (pre-registered)

Soak v3 (`soak3-prefill-paired-20261111-045856`, pre-registered `78f577a` before the first arm,
7 ABBA pairs, candidate = five levers + FFN fold, all ids 64/64): 6 pairs accepted (one rejected by
the temperature gate), **median Δ +111.0 ms**, ratio 1.0782, sign 1/6, CI [−22.9, +229.9]
⇒ **PARITY/INCONCLUSIVE**. Post-hoc sensitivity excluding the two contaminated pairs: median +107.8,
CI [−74.0, +139.5] ⇒ still inconclusive.

| | oNPU | RKLLM |
|---|---:|---:|
| soak v2 (5 levers) median | 1552.6 | 1529.2 |
| soak v3 (6 levers) median | **1546.8** | 1419.5 (fast sub-cohort 1414–1428) |

Two hard lessons recorded:
1. **The FFN fold did not reproduce end-to-end**: its same-window A/B was −43.7 ms but the paired
   medians moved only −6 ms. Single-window A/Bs of ~40 ms on this box are not trustworthy; only
   paired soaks count.
2. **The remaining gap is ≈+108…+120 ms to RKLLM's *fast* sub-cohort** (1414.2/1418.3/1420.5 ms),
   not the ~+30 ms the noisy soak-v2 median suggested.

## E. What is measured vs what is projected — summary

- Measured: every oNPU row in §A (ids gates green), every RKLLM row in §B.
- Projected (not measured): §C rows, §D scenarios. The NPU-projection merge is built and CPU-tested
  (`rfproj/`, 59 tests + offline probes green) but **has never run on hardware**.
