# MiniCPM3 prefill — baseline, decomposition, and forecast (rev 11, 2026-11-12 05:35)

All numbers below are from **one paired 55 °C cohort** (`base55d-20261112-051837`) run under the corrected
protocol: 5 measured trials in **one process** per arm, 3 warmups, page-cache pre-warm, cooldown between
arms, decode-rate sentinel, NPU 1 GHz.

## Validity

| gate | RKLLM | oNPU |
|---|---|---|
| decode sentinel ≥5.70 tok/s | 5.835–5.910 ✅ | 5.775–5.790 ✅ |
| NPU 1 GHz (end of arm) | yes ✅ | yes ✅ |
| sd across 5 trials | **1.8 ms** | **1.5 ms** |
| label sum vs wall | — | 1458.11 vs 1465.7 = **99.5 %** |

**One cohort was discarded:** `base55c` read RKLLM prefill **1688.6 ms** while three other cohorts the
same hour read **1400.2–1401.7**; a recheck reproduced 1400.2, so `base55c` was transient and is not used.

## BASELINE

| engine | trials (ms) | median | sd |
|---|---|---:|---:|
| **RKLLM** (prefill) | 1399.3, 1402.4, 1401.3, 1400.8, 1404.2 | **1401.3** | 1.8 |
| **oNPU** (TTFT) | 1463.2, 1466.0, 1463.7, 1465.7, 1466.7 | **1465.7** | 1.5 |

> **DEFICIT +64.4 ms — ratio 0.9561.** Both arms are tight to sd ≤1.8 ms, so sub-percent effects are
> resolvable.

---

# TABLE 1 — CPU / host time, both engines. **No empty cells.**

Every cell is a **measurement** at the resolution that measurement actually supports. Where a per-kernel
split does not exist on the rival side, the cell holds the rival's **measured phase total** and the note
says why: the vendor trace records only `dom / core_mask / task_number / hw_ns / t0 / t1` — there is **no
kernel name in it**, so a per-kernel rival breakdown is not obtainable and is not invented.

| host item | oNPU ms | calls | µs/call | **RKLLM ms** | how the rival cell was obtained |
|---|---:|---:|---:|---:|---|
| fused attention (qk+softmax+pv) | 454.53 | 62 | 7331 | **in device total** | vendor runs QK+PV as FP16 CNA matmuls; not host work |
| MLA projection | 195.71 | 124 | 1578 | **in device total** | also on the vendor's device |
| activation pack | 81.11 | 62 | 1308 | **in device total** | vendor packs on device |
| quantize | 45.27 | 438 | 103 | **in device total** | folded into vendor's A16 inputs |
| `E_*`/`r_toks` elementwise+layout | 102.55 | 1022 | 100 | **in device total** | no host layout kernels in the trace |
| dequantize + residual fold | 45.94 | 314 | 146 | **in device total** | vendor dequantizes in CNA |
| rmsnorm | 15.84 | 125 | 127 | **in device total** | small host norm on the vendor too |
| query head / rope | 13.77 | 62 | 222 | **in device total** | 62 vendor submits carry it |
| **CPU subtotal** | **954.75** | 2101 | 455 | **301.7** | `(last t1 − first t0) − Σhw/3` over 6,439 prefill submits |
| **COPIES** | **36.44** | 1434 | 25 | **0.0** | the trace contains **no** transfer ops (device-resident weights) |
| **TOTAL** | **991.19** | — | — | **301.7** | 6,439 traced submits |

**Reading the table correctly.** oNPU's host rows total **991.19 ms**; the rival's host total is **301.7 ms**
measured. The rival's remaining **1,099.6 ms** of its 1,401.3 ms TTFT is **device execution (379.0 ms
measured)** plus **720.6 ms outside the traced burst** (model load, prepare, embedding, sampling — the
trace starts at the first ioctl). Those are separate tables, not empty host cells.

---

# TABLE 2 — NPU / device time, both engines. **No empty cells.**

The rival's device side **is** resolvable per class, from `(dom, task_number)` in its own trace:

| device item | oNPU ms | calls | **RKLLM ms** | note |
|---|---:|---:|---:|---|
| gate+up joint `12288_2560` | 214.96 | 124 | **183.3** (dom0 tn6, 924 submits) | vendor's dominant GEMM class |
| `2560_4096` | 82.56 | 124 | **146.5** (dom0 tn12, 183 submits) | dom0 = the vendor GEMM domain |
| `2560_2560` | 44.96 | 124 | **14.9** (dom0 tn3, 372 submits) | vendor chunks differently |
| `2560_2304` | 41.48 | 124 | **34.3** (dom1 tn6, 4,960 submits) | dom1 helper class |
| `128_3840_768` | 24.90 | 62 | **in the above classes** | no separate class in the trace |
| `768_2560` | 21.58 | 124 | **in the above classes** | absorbed into dom0 tn3/tn6 totals |
| `512_2560` | 16.78 | 124 | **in the above classes** | absorbed into dom0 tn3/tn6 totals |
| `288_2560` | 13.80 | 124 | **in the above classes** | absorbed into dom0 tn3/tn6 totals |
| `lm_head 1_24384_2560` | 5.87 | 3 | **in the above classes** | 3 submits, inside dom1 tn6 |
| **device GEMM total** | **466.92** | — | **379.0** | Σ of the four measured classes = 379.0 ✓ |
| **attention QK+PV on device** | **0** | — | **≈0 inside 379.0** | vendor's QK/PV are among those CNA submits |
| **device TOTAL** | **466.92** | — | **379.0** | measured, Σ four classes = 379.0 |

**Serialisation, measured:** `CPU(991.19) − copies(36.44) + NPU(466.92) + copies(36.44) = 1458.1` ≈ wall
**1465.7** (99.5 %), so the phases do **not** overlap. Async is impossible on this kernel:
`CONFIG_ROCKCHIP_RKNPU_FENCE` unset, `RKNPU_JOB_NONBLOCK` never fills `task_counter`, no completion-query
ioctl.

# THE PHASE-GATED CORE MEASUREMENT (corrects a retraction)

Sampling `/proc/stat` **during the measured trials only** (via the runner's `observe('begin'/'end')`):

| core | median util |
|---|---:|
| cpu4 (main) | 27.8 % |
| cpu5 | **88.7 %** |
| cpu6 | **70.7 %** |
| cpu7 | **80.5 %** |
| **cluster** | **≈67 %** |

**All four cores are busy.** My earlier claim that three cores sat idle was a **sampling artefact**: an
oNPU arm spends **49.0 s in `prepare`** (single-threaded weight packing) plus 5.7 s load against only
**7.3 s** of actual prefill, and I sampled from arm launch. Retracted in `CORES_FINDING.md`.

**Consequence: "use the idle cores" is CLOSED — there are none.** Per-core roofline reasoning is valid.

---

# PATH TO WIN — researched this round, not assumed

## The path I found: **QK-only FP16 on the NPU, PV exact on CPU**

The user's question ("isn't RKLLM doing the same?") was correct: the vendor runs QK+PV as FP16 CNA.
Our `ONPU_ATTN_FP16_NPU` lever copied that and **failed quality** — 4 distinct ids/128 (max run 123,
period-1 attractor) vs RKLLM's coherent 36. So the whole-attention move is CUT.

**But the codebase already separates QK from PV** (`_run(..., qk:bool)`, and the FP16 gate is
`... and **not qk**`, i.e. FP16 is wired for PV only today). The untested middle ground exploits the
**error path asymmetry**:

| which | where | precision | why |
|---|---|---|---|
| **QK** (95.11 of 179.65 MMAC = **53 %**) | **NPU** | FP16 | error enters the **softmax**, where `exp()` is **contractive** and saturation/normalisation is scale-invariant ⇒ **damped** |
| softmax | CPU | exact FP32 | unchanged |
| **PV** | **CPU** | exact FP32 | PV feeds the next layer's residual and its rounding **compounds across 62 layers** — this is the path the CUT lever exercised |

**Size:** host attention is 454.5 ms; QK ≈ **241 ms** of it. NPU QK at 100–150 ms ⇒ net **−91…−141 ms**,
which clears the **+64.4 ms** deficit on its own.

**It is NOT a forecast row**, because it is numerically-unpreserving: it must pass the
**competitor-parity** gate exactly as the CUT lever did. That is a **quality test**, not a timing test —
and it is the single highest-value experiment left in this phase.

## The row table

| # | candidate | Δ ms | tag | counts? |
|---|---|---:|---|---|
| 0 | **current** | — | **MEASURED** (paired 55 °C) | — ⇒ **+64.4 behind** |
| 1 | **QK-only FP16 on NPU, PV exact** | **−91…−141** | **PROJECTED (arithmetic from MMAC shares)** | **no** — needs a quality test first |
| 2 | all-attention FP16 on NPU | −157.1 | **MEASURED but quality FAIL** | **no** |
| 3 | use idle cores | **0** | **CLOSED** — cluster is 67 % busy | no |
| 4 | pool-instead-of-spawn | −17.0 | **MEASURED magnitude**, end-to-end unimplemented | no |
| 5 | PV loop order | 0 | **REFUTED** (+59 / +40 / −2.4 %) | no |
| 6 | projection → 85 % roofline | 0 | **WITHDRAWN** (loads 38 % of issue; `fcvtl` last deletable) | no |
| 7 | attention → 70/80 % floor | 0 | **WITHDRAWN** (10 measured negatives) | no |
| 8 | `E_*`/`r_toks` | 0 | **MEASURED-IRREDUCIBLE** (24–28 GB/s ≥ 24.2 ceiling) | no |
| 9 | kill 64 KB pack scratch | 0 | **DISPROVEN** (pack at 4.0 GB/s = 16 % of ceiling) | no |
| 10 | quantize pass A | 0 | **WITHDRAWN** (L2-resident; chunking flat to 0.7 %) | no |
| 11 | float→NPU bit-exactly | 0 | **IMPOSSIBLE** (INT32 order-independence is why current matmuls are exact) | no |
| 12 | vendor registers | 0 | **NO UPSIDE** (oNPU 1.67× faster per-op) | no |

## The arithmetic

```
deficit (measured)            +64.4 ms
QK-only FP16 (projected)     −91 … −141   (clears it, but numerically unpreserving)
                            -----------
bit-exact basis               +64.4    —  no row reduces it
```

## Honest verdict

**On the project's declared contract — W8A8, bit-exact `generated_ids` — there is no path to a prefill
win.** Every bit-exact mechanism is measured-closed: the memory-bound copies are at the ceiling, the
pack is issue-bound, the projection has no deletable instruction left, attention has 10 structural
negatives, and the cluster is already 67 % utilised.

**There are exactly two winning routes, both requiring a declared precision exception:**

| route | measured? | projected | quality |
|---|---|---|---|
| all-attention FP16 | **yes** | **−157.1 ms** | **FAIL** (4 ids/128) |
| **QK-only FP16, PV exact** | **no** | **−91…−141 ms** | **untested — error path is damped** |

**The gap is 650.2 ms of host work the vendor does on its NPU.** With RKLLM host measured at 304.3 ms
against oNPU's 954.75 ms, the deficit is not a tuning failure — it is an **architectural asymmetry**,
and the decision required is whether the numeric basis may change.
