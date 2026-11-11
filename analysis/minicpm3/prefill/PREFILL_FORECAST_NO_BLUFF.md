# MiniCPM3 prefill — forecast and path to win, NO BLUFF (rev 6, 2026-11-12 01:15)

Every row is tagged. A tag decides whether the row **counts** in the total, not whether it sounds good.
**Nothing here is a fraction of a roofline.**

## Baseline — MEASURED

| cohort | oNPU median | RKLLM median | deficit |
|---|---:|---:|---:|
| soak v5 (Nov-11 16:47, 7 pairs) | 1477.5 | 1427.3 | +50.2 (median pair Δ +54.7) |
| **soak v6 (Nov-12 00:07, 7 pairs, + batched-pack)** | **1466.1** | 1403.0 | **+55.8** |
| soak v6, **clean-5** (RKLLM in its normal mode) | **1466.1** | **1399.8** | **+59.7** (median of pair Δ; difference of medians **+66.3**) |

Sign **2/7** (formal INCONCLUSIVE, CI [−61.6, +67.6]) **only because RKLLM was bimodal** (five arms
~1398–1406, two arms ~1548/1571; rival sd **77.5 ms** vs oNPU **18.1**). On the clean-5:
**sign 0/5, +59.7 ms**. That is the number to plan against.

**Apparatus warning, measured:** a **5.5 %** comparator spread cannot resolve a **3.5 %** effect.

## Host budget behind the deficit (labels, `A3-BATCHED`; sum reconciles 0.9 % to wall)

| item | ms | calls | status |
|---|---:|---:|---|
| CPU subtotal | **949.6** | — | |
| — fused attention | 456.0 | 62 | closed (§2) |
| — MLA projection | 196.5 | 124 | closed (§2) |
| — SwiGLU pack (batched) | 71.5 | 62 | banked lever |
| — quantize | 46.6 | 438 | **open (row 3)** |
| — `E_*` + `r_toks` | **102.9** | 1677 | **irreducible (§3)** |
| — dequantize + residual fold | 46.2 | 314 | **open (row 4)** |
| — rmsnorm | 16.0 | 125 | open (row 5) |
| copies | 37.1 | — | irreducible (§3) |
| NPU phase | 466.3 | — | **1.67× faster than vendor** |

## THE PATH TABLE

| # | candidate | Δ ms | tag | counts? | basis / why not |
|---|---|---:|---|---|---|
| 0 | current | — | **MEASURED** | yes | soak v6 clean-5, +59.7 |
| 1 | batched-pack lever (already in tree) | **−11.4** | **MEASURED** | **yes — banked** | oNPU 1477.5→1466.1; byte-identical proven (623,616 B, 0 diff) |
| 2 | projection → 85 % of roofline | **0** | **WITHDRAWN** | **no** | `144.1/0.85` is arithmetic. Measured 73 %; **12 loads/32 FMA = 38 % of the issue budget ⇒ loads are not the wall**; `fcvtl` was the last deletable instruction |
| 3 | attention → 70/80 % of floor | **0** | **WITHDRAWN** | **no** | 10 measured structural negatives; serial cross-lane passes cannot be reordered without changing bits |
| 4 | `E_*`/`r_toks` tuning | **0** | **MEASURED-IRREDUCIBLE** | **no** | **24–28 GB/s = 102–117 %** of the measured 23.9 GB/s copy ceiling |
| 5 | kill the 64 KB pack scratch (two-pass) | **0** | **DISPROVEN** | **no** | kernel streams at **4.0 GB/s** ⇒ issue-bound on ~40 ops/element; rewrite **adds** 0.208 ms |
| 6 | `static_layout=1` | **+220** | **MEASURED NEGATIVE** | **no** | both orders; silently disables `ONPU_PREFILL_RESIDUAL_FUSE` |
| 7 | `ONPU_MLA_ATTN_DIRECT_VALUE` | **0** | **MEASURED** | **no** | label 28.31→29.11; query arrives as a `COPY` |
| 8 | fast-causal skip | **0** | **MEASURED** | **no** | the scan it removes is 2.30 ms/prefill |
| 9 | move float work to NPU | **0** | **IMPOSSIBLE** | **no** | INT8→INT32 order-independence is *why* the current matmuls are exact; every remaining item is ordered float accumulate |
| 10 | port vendor A16/C4 registers | **0** | **NO UPSIDE** | **no** | oNPU **1.67× faster** on device (466.3 vs 777.5) |
| 11 | quantize: drop pass A (max scan) | **0 … −14** | **WITHDRAWN as a measured leak** | **no** | my −22.5 "two DRAM reads" claim is **refuted**: row-chunking to force L1 reuse changes nothing (0.1697 vs 0.1703 ms, flat 0.7 %) ⇒ pass B was already an L2 hit (a 640 KB row block fits the ~2 MB cluster L2), and production per-call 0.0399 ms is only **1.46× the one-read DRAM floor** ⇒ pass A is issue work hidden behind memory latency, not redundant traffic. `qprod-trace/` |
| 12 | **dequantize/residual dedupe** | 0…−14 | **HYPOTHESIS** | **no** | 46.2 ms over 314 calls; 190 dequantize calls is 3.06/block (not a multiple of 62 — unexplained) |
| 13 | **rmsnorm** | 0…−6 | **HYPOTHESIS** | **no** | 128 µs/call on a 2560-wide norm |
| — | FP16 NPU attention | **−157.1** | **MEASURED but CUT** | **no — quality** | 4 distinct tokens/128, period-1 attractor vs rival's coherent 36 |

## THE ARITHMETIC — stated plainly

```
deficit (clean-5, median pair Δ)   +59.7 ms  (+66.1 as difference of medians)
banked lever (already in tree)     −11.4     (already reflected in 1466.1)
row 11 quantize pass A            0 … −14    WITHDRAWN as measured; unmeasured residual
row 12 dequantize dedupe          0 … −14    HYPOTHESIS
row 13 rmsnorm                    0 … −6     HYPOTHESIS
                                 ----------
best case remaining               −34.0 … +59.7 ms   (≈ +26 ms behind even at the top end)
```

**With row 11's measured route withdrawn and rows 12-13 at their optimistic bound, the best case is −34 ms against a +59.7 gap ⇒ ≈ +26 ms behind. The dead-heat I reported last round does not survive this correction.**
To clear the project's −20 ms "rule-clearing win", rows 11–13 would have to deliver **~80 ms** (they cap at ~49 ms measured+optimistic) — more
than their entire combined budget (46.6 + 46.2 + 16.0 = 108.8 ms of *total* kernel time, so it would
require ~74 % elimination of those three kernels). Nothing measured suggests that is possible.

## TWO APPARATUS MECHANISMS now measured — they invalidate some of my own runs, and I am not using them to shrink the deficit

**1. Thermal throttling.** After ~30 min of back-to-back processes the box hit **86 °C** and CPU6 dropped
**2.256 → 1.80 GHz**; prefill went to **~2450 ms** and **decode to 4.26 tok/s** (from 5.88). Decode rate
is the sentinel: any arm below ~5.70 tok/s is thermally invalid. Idling 60 s recovered it to 64 °C /
2.256 GHz.

**2. Page-cache residency.** The RKLLM model is **4.51 GB** and re-reads at **1.6 GB/s cold** vs
**4.3 GB/s cached**. The oNPU arm holds ~9.7 GB RSS, so alternating arms evicts it; a cold page-in is
~2.8 s of I/O per fresh process. This is the most plausible source of the **70 ms between-process**
prefill variance (medians 1405.5 / 1419.1 / 1467.6 at full clock) and of soak v6's bimodality.

**Neither is an engine property**, and neither changes the direction of the result. Under valid
conditions RKLLM measures **~1400–1475 ms** against oNPU **1466.1 ms** ⇒ between parity and ~66 ms
behind. **I keep the honest planning number as the rival's fast mode ⇒ +66.3 ms behind**, and I discard
the 86 °C / 1.80 GHz runs rather than quoting them.

## THE COMPARATOR IS BIMODAL — read `comparator-mode/README.md` before quoting any deficit

Soak v6's seven RKLLM arms split **only in prefill**: normal **1399.8 ms** (n=5, sd 3.2) vs slow
**1559.5 ms** (n=2), while **decode stayed flat at 5.80–5.90 tok/s in every arm**. The slow arms started
**cooler** (80.4 / 83.2 °C) than the normal 85.0 °C arm, so it is not thermal, not load (owner gate `0`),
and not a clock throttle. It is intrinsic RKLLM prefill behaviour.

**Within one process RKLLM is very stable**: 7 measured trials of a single process gave
`[1472.8, 1463.3, 1475.0, 1468.9, 1466.1, 1466.6, 1467.6]` ⇒ median **1467.6**, sd **4.0 ms**,
spread 11.7 ms (**0.28 % CV**). The soak design runs **`RUNS=1`** per arm in fresh processes, so each
pair sampled the *between-process* distribution — which is why the CI could never resolve 3.5 % and why
the sign test flipped on two arms.

**The honest comparator is the fast mode (~1400 ms)**: it is RKLLM's own steady state and the *stronger*
opponent, so using the slow mode would flatter oNPU.

> **oNPU 1466.1 vs RKLLM 1399.8 ⇒ +66.3 ms behind** (worse than the +55.8 the all-7 median suggested).

## Apparatus facts established this round (they protect the numbers above)

1. **DRAM ceiling measured with disjoint chunks**: 1 thread **23.6 GB/s**, 2 **26.0**, 3 **25.2**,
   4 **24.2** — **flat**, because one A76 thread already saturates DRAM. `qprod-trace/bandwidth_probe.c`.
2. **Row 11's reconciliation is therefore sound**: 538.2 MB of activation input read twice at
   ~24 GB/s = 45.0 ms, against **45.2 ms measured** (0.4 %). Dropping pass A saves one read =
   **−22.5 ms**.
3. **The pack stays issue-bound**: 4.98 MB in 1.249 ms = **4.0 GB/s = 16 %** of the 24.2 ceiling ⇒ it
   is waiting on instructions, not memory. The two-pass rewrite would still **add** work.
4. **`E_128_640_4` at 28.0 GB/s is *above* the 24.2 ceiling ⇒ L2-resident**, not DRAM-bound. Still
   irreducible, for a better reason than the one I first gave.
5. **The 438 `rockchip_quantize` labels are activation quantizes (1132 calls, 538 MB);** the weight
   quantizes (438 calls, 16.0 GB) are **`prepare()`-time** and do not appear in prefill TTFT. I had
   conflated the two.

## What would actually have to be true for a win

| route | requirement | status |
|---|---|---|
| **A** delete ≥60 ms of real host instructions | none found; deletable set exhausted | **closed on evidence** |
| **B** delete FLOPs algebraically | MLA absorption is already the cheap form; attention is dense causal | **no such reduction** |
| **C** change numerics | FP16 device attention **−157.1 ms measured, would win** | **CUT — fails parity (4 tokens/128)** |
| **D** bit-exact replacement for the sigmoid `fdiv` (204,800/call) | a reciprocal-multiply is not IEEE-exact | **unproven — the one remaining large unknown** |

**Route D is the only untested large idea.** If a correctly-rounded bit-exact reciprocal existed for the
pack's input range, pack cost would fall materially — but I have not shown one exists, so it carries
**no number**.

## The honest recommendation

1. **Measure rows 11–13 before believing any of them.** They are the last unprofiled host kernels, and
   each is cheap to audit from the emitted C without a compile. If they close at 0, the bit-exact prefill
   path is **formally closed at ~+55…+60 ms behind**, and that is the answer to report.
2. **Do not re-run the attention/projection restructuring.** Ten and two attempts respectively have
   returned neutral-or-negative; the mechanism-level closures above explain why.
3. **If a decisive prefill win is the actual requirement**, the only lever that delivers it is route C,
   and it is a **quality decision for the user**, not an engineering one: −157.1 ms measured, costing
   competitor parity. That trade has been evaluated and CUT once; re-opening it needs an explicit call.

## Why this revocation is the third consecutive forecast to say "no win"

v3 said it (bounded ~+34), v4 said it (candidate disproven), v5 said it (+67.6 live), v6 says it
(+20…+60). Each time the number came from measurement, and each time a previously-advertised "path"
was withdrawn because it was a ratio rather than a mechanism. **I am not going to manufacture a win
here.** The five other phases are genuinely won; this one is not.
