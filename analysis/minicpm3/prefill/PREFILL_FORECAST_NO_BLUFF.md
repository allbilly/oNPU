# MiniCPM3 prefill — forecast and path to win, NO BLUFF (rev 5, 2026-11-12 00:50)

Written mid-soak-v6 (4 of 7 pairs in). Every row is tagged. **Nothing here is a fraction of a roof.**

## What the live data says (read this first)

| cohort | oNPU median | RKLLM median | deficit |
|---|---:|---:|---:|
| soak v4 (Nov-11 06:50) | 1500.8 | 1410.8 | **+91.1** |
| soak v5 (Nov-11 16:47) | 1477.5 | 1427.3 | **+54.7** |
| **soak v6 (in flight, 4/7 pairs)** | **1469.6** | **1401.3** | **+67.6** (clean pairs) |

**Two things moved, in opposite directions, and they must be reported separately:**

- **oNPU improved −7.9 ms** (1477.5 → 1469.6). The batched-pack lever is doing what the ABBA
  predicted (−5.91). That is a **lever** result.
- **RKLLM improved −26.0 ms** (1427.3 → 1401.3). The rival drifted, not because of anything I did.
- **Net: the phase deficit grew +12.9 ms** (54.7 → 67.6). That is a **phase** result.

**My pre-registered lever rule (`7bc4941`) is confounded and I am saying so before reporting the
verdict.** It required this cohort's oNPU median to drop ≥ 4.0 ms **and** its median pair delta to drop
≥ 4.0 ms vs soak v5. The oNPU leg passes (−7.9); the delta leg fails (+67.6). **The delta leg is
measuring rival drift, not my lever.** The correct lever test is the oNPU leg alone (within-cohort,
same tree, one flag pair), and the correct phase test is the delta — they must not share a statistic.
That is a design defect in my own pre-registration, recorded here rather than quietly reinterpreted.

**Also recorded, not excused:** soak-v6 **pair 1's RKLLM arm started at 59 °C**, outside the declared
54–56 °C start gate, and read **1548.6 ms** — 121 ms above the other three rival arms
(1398.5/1399.5/1403.0). It is flagged as **contaminated** and excluded from the clean-column numbers
above; the full-cohort median including it is +61.7. Both are shown; neither is chosen after the fact.

## The measured state, with mechanism-level detail

| item | ms | evidence |
|---|---:|---|
| **deficit (clean pairs)** | **+67.6** | 3 uncontaminated soak-v6 pairs |
| CPU subtotal (oNPU) | 949.6 | labels, `A3-BATCHED` profile |
| attention (fused) | 456.0 | label |
| projection | 196.5 | label |
| pack (now batched) | 71.6 | label |
| quantize | 46.6 | label |
| `E_*`/`r_toks` elementwise+layout | **102.9** | labels |
| dequantize + residual fold | 46.2 | labels |
| rmsnorm | 16.0 | label |
| copies | 37.2 | labels |
| NPU phase | 466.3 | profile |
| label-sum reconciliation | 1450.6 vs wall 1460.8/1465.4 | **0.9 % inside** |

## The path table — every row tagged, every tag decides whether it counts

| # | candidate | Δ ms | tag | counts? | why |
|---|---|---:|---|---|---|
| 0 | current | — | **MEASURED** | yes | soak v6 clean pairs |
| 1 | batched-pack lever (already in) | **−7.9** | **MEASURED** | yes | oNPU median 1477.5 → 1469.6; byte-identical proven |
| 2 | projection → 85 % of roofline | **0** | **WITHDRAWN** | **no** | `144.1/0.85` is arithmetic. Measured 73 %; **12 loads / 32 FMA = 38 % of the issue budget ⇒ loads are not the wall**, and `fcvtl` was the last deletable instruction |
| 3 | attention → 70 % / 80 % of floor | **0** | **WITHDRAWN** | **no** | 10 measured structural negatives; the serial cross-lane passes cannot be reordered without changing bits |
| 4 | `E_*`/`r_toks` layout tuning | **0** | **MEASURED-IRREDUCIBLE** | **no** | runs at **24–28 GB/s = 102–117 %** of the measured 23.9 GB/s copy ceiling |
| 5 | eliminate the 64 KB pack scratch (two-pass) | **0** | **DISPROVEN** | **no** | kernel streams at **4.0 GB/s** ⇒ issue-bound on ~40 vector ops/element; the rewrite **adds** 0.208 ms of raw re-read |
| 6 | `ONPU_SWIGLU_PACK_STATIC_LAYOUT=1` | **+220** | **MEASURED NEGATIVE** | **no** | both orders; it silently disables `ONPU_PREFILL_RESIDUAL_FUSE` |
| 7 | `ONPU_MLA_ATTN_DIRECT_VALUE` | **0** | **MEASURED** | **no** | label 28.31 → 29.11; query arrives as a `COPY` |
| 8 | fast-causal scan skip | **0** | **MEASURED** | **no** | the scan is 2.30 ms/prefill, below noise |
| 9 | move float work to the NPU | **0** | **STRUCTURALLY IMPOSSIBLE** | **no** | INT8→INT32 is order-independent, which is *why* it is exact; every remaining item is ordered float accumulate |
| 10 | port vendor A16/C4 registers | **0** | **NO UPSIDE** | **no** | oNPU is **1.67× faster** on its own device phase (466.3 vs 777.5) |
| 11 | quantize duplicate audit | 0…−5 | **UNPROFILED** | **no (HYPOTHESIS)** | no mechanism yet |
| 12 | `E_128_640_4` 5-calls/block classification | 0…−10 | **UNREAD** | **no (HYPOTHESIS)** | no mechanism yet |
| — | **only known large lever** | **−157.1** | **MEASURED but CUT** | **no — quality** | FP16 NPU attention: 4 distinct tokens/128, period-1 attractor vs rival's coherent 36 |

**Sum of rows that genuinely count and are available: −7.9 (already banked). Nothing else.**

## The gap arithmetic, stated plainly

```
deficit (clean, measured)        +67.6 ms
banked lever (already in)         −7.9      (oNPU leg; already reflected)
remaining open HYPOTHESIS rows    −0…−15     (rows 11-12, no mechanism yet)
                                 ---------
best case remaining              ≈ +52 … +67 ms behind
```

**There is no path in this table that reaches a win on the bit-exact basis.** That is the honest
answer, and it is the third consecutive forecast to reach it. The 178.6 ms of "attention headroom" and
53.4 ms of "projection headroom" I previously sold as paths were **withdrawn** (rows 2–3) because
nobody — including ten measured attempts — has an instruction to delete that realises them.

## What would actually have to be true for a win

Only these, and each is a research project, not a tuning step:

| route | requirement | status |
|---|---|---|
| **A** | delete ≥68 ms of real host instructions | none found; the deletable set is exhausted (pointer addressing, `fcvtl`, then nothing visible in the asm) |
| **B** | delete FLOPs algebraically | MLA absorption is already the cheap form; attention is dense causal |
| **C** | change numerics to FP16 on the device | **−157.1 ms measured and it would win** — but it fails competitor parity (4 distinct tokens/128 vs 36 coherent) and is **CUT** |
| **D** | find a bit-exact replacement for the sigmoid's `fdiv` (204,800/call) | **not proven possible**; a reciprocal-multiply is not exact. This is the single remaining large unknown |

**Route D is the only untested large idea.** If a correctly-rounded bit-exact reciprocal existed for
this specific input range, the pack's cost would fall materially. I have not shown one exists, so it
carries **no number**.

## The apparatus lesson this round forced (going into the skill)

**A lever test and a phase test must not share a statistic.** The lever moves one engine; the phase
delta moves both. When the rival drifts −26 ms in the same window, a working −7.9 ms lever *increases*
the phase deficit. Pre-register them as **two separate rules on two separate statistics**, or the
verdict will flip on environmental drift rather than on the change.
