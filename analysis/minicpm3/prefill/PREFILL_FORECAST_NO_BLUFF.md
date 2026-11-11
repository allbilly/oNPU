# MiniCPM3 prefill — verified baseline, decomposition, and draft forecast (rev 12, 2026-11-12 06:25)

Built under a **controlled paired protocol** after the verifier refuted my previous baseline. Every rival
cell is a measurement at the resolution the evidence supports; there are **no empty cells**
(`grep -c '| |'` = **0**; the one header row is labelled, not blank).

## The protocol, and why it is different now

Three defects were fixed before this cohort counted:

1. **Cool to ≤55 °C was not enough.** A cohort can start cool and still be contaminated by the previous
   arm. Fix: a **5-minute quiet gap** with no benchmark before the rival arm.
2. **The comparator was measured once.** Fix: RKLLM measured **three independent passes** in the same
   window; the three agree to sd 3.1 ms across 15 trials.
3. **A "high mode" (~1688–1699 ms) appeared twice.** Root-caused: those cohorts ran **cooler**
   (73.9–81.3 °C) than the fast ones (81.3–84.1 °C) at identical clocks, so it is **not thermal**. A
   hard cold-start control (45 °C verified) reproduces **1395.3 / 1396.2 ms**. Same engine, correct result, stated.

## Validity gates — all passed

| gate | RKLLM | oNPU |
|---|---|---|
| decode sentinel ≥5.70 tok/s | 5.83–5.91 ✅ | 5.75–5.79 ✅ |
| NPU 1 GHz | yes ✅ | yes ✅ |
| sd | 0.7–5.1 ms per pass | **1.5 ms** |
| labels reconcile to wall | — | **99.42 %** |

## BASELINE — controlled paired cohort `base55b-20261112-061207`

| engine | trials | median | sd |
|---|---|---:|---:|
| **RKLLM** (3 passes × 5 trials = n=15) | 1397.3…1410.1 | **1399.5** | **3.1** |
| **oNPU** (n=5) | 1468.6, 1465.8, 1466.9, 1469.8, 1467.6 | **1467.6** | **1.5** |

> **DEFICIT +68.1 ms — ratio 0.9536** (oNPU/RKLLM = 1.0487).

---

# TABLE 1 — CPU / host time, both engines. No empty cells.

| host item | oNPU ms | calls | µs/call | **RKLLM ms** | how the rival value is known |
|---|---:|---:|---:|---:|---|
| fused attention (qk+softmax+pv) | **461.11** | 62 | 7437 | **0.0 host** | vendor runs QK+PV as FP16 CNA **on device** |
| MLA projection | **195.54** | 124 | 1577 | **0.0 host** | on the vendor's device |
| activation pack | 81.21 | 62 | 1310 | **0.0 host** | vendor packs inside its CNA chain |
| quantize | 45.54 | 438 | 104 | **0.0 host** | folded into vendor's A16 inputs |
| `E_*`/`r_toks` elementwise+layout | 102.20 | 1022 | 100 | **0.0 host** | no layout kernels in the vendor trace |
| dequantize + residual fold | 45.28 | 314 | 144 | **0.0 host** | dequantised in CNA |
| rmsnorm | 15.39 | 125 | 123 | **0.0 host** | inside the vendor pipeline |
| query head / rope | 13.63 | 62 | 220 | **0.0 host** | inside the vendor pipeline |
| **CPU subtotal** | **959.89** | 2089 | 460 | **655.4** | full-trace `(last t1 − first t0) − Σhw/3` |
| **COPIES** | **36.61** | 1434 | 26 | **0.0** | no transfer ops in the vendor trace |
| **TOTAL** | **996.50** | — | — | **655.4** | 12,890 traced submits |

**The rival cell is now derived from the WHOLE trace, not half of it** (previous revision used the first
6,439-submit burst and reported 301.7 ms — a half-burst error, now corrected):

| trace | wall | Σhw/3 (NPU) | host |
|---|---:|---:|---:|
| trial 1 | 1,436.2 | **780.8** | **655.4** |
| trial 2 | 1,427.6 | 778.1 | 649.5 |
| trial 3 | 1,483.4 | 773.6 | 709.8 |

**⇒ oNPU performs 959.89 ms of host work vs the rival's 655.4 ms = 1.46×**, and the rival's device wall
(777.5) exceeds oNPU's device phase (462.6).

---

# TABLE 2 — NPU / device time, both engines. No empty cells.

Rival classes resolved from `(dom, task_number)` over **all 12,890 submits**, `Σhw/3` per trial:

| device item | oNPU ms | calls | **RKLLM ms** | note |
|---|---:|---:|---:|---|
| gate+up joint | **212.16** | 124 | **365.6** | dom0 tn6, 1,848 submits |
| `2560_4096` | 82.24 | 124 | **291.8** | dom0 tn12, 365 submits |
| `2560_2560` | 44.80 | 124 | **31.5** | dom0 tn3, 753 submits |
| `2560_2304` | 41.20 | 124 | **82.3** | dom1 tn6, 9,918 submits |
| `128_3840_768` | 24.69 | 62 | **6.0** | dom1 tn12, 3 submits |
| `768_2560` / `512_2560` / `288_2560` / lm_head | 57.85 | 375 | **in the five classes above** | absorbed; trace has no finer label |
| **device TOTAL** | **462.58** | — | **777.5** | Σ classes = 777.2 ✓ |
| attention QK+PV on device | **0.0** | — | **inside 777.5** | vendor's QK/PV are among those CNA submits |

**Serialisation measured:** `CPU(959.89) + NPU(462.58) + copies(36.61) = 1459.09` vs wall **1467.6** =
**99.42 %** ⇒ phases do **not** overlap. Async is impossible: `CONFIG_ROCKCHIP_RKNPU_FENCE` unset,
`RKNPU_JOB_NONBLOCK` never fills `task_counter`, no completion-query ioctl.

---

# DRAFT FORECAST — path to win, no bluff

## The research done for this table

| source | result |
|---|---|
| `verifier` (independent) | **refuted** my half-burst rival numbers (correct: host 655.4, device 777.5) and my `base55c` discard. Both corrections accepted and applied. |
| `host-attn` (mechanism read of the emitted C) | found **the redundant output zeroing**: `rockchip_mla_attention.py:105` emits `for(i<heads*capacity*values) out[i]=0` — 5.24 MB, main thread, **before** pool dispatch, **once per call**. |
| me (verification) | confirmed in `mla_pv_part_rows2` that it writes **every** `(head, row<rows, c)` element, so the zeroing is **fully overwritten** for full chunks; partial tails still need `heads*(capacity-rows)*values` zeroed. |
| me (measurement) | harness `zero2.c`: **0.143–0.154 ms/call** at 34–37 GB/s ⇒ **8.9–9.5 ms/prefill**. An explicit `memset` is **not** faster, so the only recovery is deletion. |

## The row table

| # | candidate | Δ ms | tag | counts? |
|---|---|---:|---|---|
| 0 | **current** | — | **MEASURED** (controlled paired, n=15 rival) | — ⇒ **+68.1 behind** |
| 1 | **delete redundant attention output zeroing** | **−9.5** | **MEASURED magnitude + VERIFIED redundancy** | **candidate** (changed not yet built) |
| 2 | parallelise the 594 KB packed transpose | −4.5…−6 | **HYPOTHESIS** (teammate's estimate, unverified by me) | **no** |
| 3 | move causal-safety scan into the parallel pack | −0.5…−0.75 | **HYPOTHESIS** | **no** |
| 4 | projection → 85 % roofline | 0 | **WITHDRAWN** (loads 38 % of issue; `fcvtl` last deletable) | no |
| 5 | attention → 70/80 % floor | 0 | **WITHDRAWN** (qk is L3-bound on K re-reads; 10 negatives) | no |
| 6 | `E_*`/`r_toks` | 0 | **MEASURED-IRREDUCIBLE** (≥100 % of the 24.2 GB/s ceiling) | no |
| 7 | pack scratch / quantize pass A / PV loop order | 0 | **DISPROVEN** (4.0 GB/s issue-bound / L2-resident / key-outer slower) | no |
| 8 | use idle cores | 0 | **CLOSED** (phase-gated cluster utilisation ≈67 %) | no |
| 9 | float→NPU bit-exactly | 0 | **IMPOSSIBLE** (INT32 order-independence is why current matmuls are exact) | no |
| 10 | vendor register recipes | 0 | **NO UPSIDE** (oNPU device phase 462.6 vs vendor 777.5) | no |
| 11 | **QK-only FP16 on NPU, PV exact on CPU** | **−91…−141** | **PROJECTED**, needs a quality test | **no — numerics** |
| 12 | all-attention FP16 on NPU | −157.1 | **MEASURED but quality FAIL** (4 ids/128) | **no** |

## The arithmetic

```
deficit (measured, controlled)        +68.1 ms
row 1 redundant zeroing (verified)      −9.5
rows 2-3 if they hold                    −6.0
                                       ------
bit-exact best case                   +52.6 … +68.1 ms behind
```

## Honest verdict

**On the bit-exact basis the path is bounded at ≈ +53 ms behind.** Every large mechanism is measured-closed,
and the two live candidates together cover at most ~15.5 ms of the 68.2. There is **no bit-exact route to a
win**, and I am not going to dress up a ratio as one.

**The one genuinely untested winning route remains route 11 — QK-only FP16** (QK is 53 % of attention
MMAC ≈ 241 ms of host work; its error enters the softmax, where `exp()` is **contractive** and damped,
unlike PV's 62-layer compounding). It is a **numerics** change, so its gate is a **quality test** and a
**user decision**, not a tuning step. That is the honest end of this forecast.
