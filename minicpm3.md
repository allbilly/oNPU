# MiniCPM3-4B: observations, hypotheses, and test ledger

## November 11 update — **decode WINS, prefill LOSES by 6.5 % (measured, pre-registered)**

Decode is qualified: soak-minicpm3-hb-v1 (55 °C cold start, n=3 pairs × 3 trials, 64 output
tokens, every arm at 55 °C, gate PASS) oNPU **6.0195 tok/s / 166.1 ms** vs local RKLLM
**5.8260 / 171.6 ms**, paired median ratio **1.0389 (+3.89 %)**, all ids bit-exact. Do not
re-litigate the decode path.

Prefill is the remaining deficit and it is now a *measured* result, not a projection.
Pre-registered 9-pair ABBA cohort (`analysis/minicpm3/prefill/soak4-prefill-paired-20261111-065048`,
registration committed before the first arm, single-owner gate logged every arm, all 9 pairs
accepted, ids 64/64 on every oNPU trial):

| arm | TTFT median | range |
|---|---:|---|
| oNPU (7 bit-exact levers) | **1500.7 ms** | 1498.9–1504.7 (0.4 % spread) |
| local RKLLM W8A8 | **1410.8 ms** | 1406.0–1449.4 |

Paired Δ median **+91.1 ms**, ratio **1.0650**, sign test **0/9** (exact binomial p = 0.0039),
bootstrap 95 % CI **[+66.6, +92.8]** ⇒ pre-registered verdict **LOSE**. oNPU is 6.5 % slower.

Trajectory of the campaign: **1773.2 → 1500.7 ms (−272 ms, −15.3 %)** across seven bit-exact
levers, and the deficit went 148.8 → 91.1 ms but never closed. The decomposition below explains
why: the vendor buys host time with NPU time, and that trade is a numerics change.

---

## 1. Workload contract

All MiniCPM3 comparisons: W8A8 only, 128 input tokens, 64 requested output tokens, context 512,
`--chunk-size 128 --tile-columns 24384`, NPU domains 3 × 3 GiB, clocks pinned CPU4/6 = 2256000,
NPU min = 1e9, DDR = 2112000. "Bit-exact" means identical `generated_ids` (64/64 against
`analysis/minicpm3/recorded_reference.json`, sha `69d2b997…`), never merely close logits. Fair
comparison = no speculative draft, no lower precision, no changed algorithm basis.

Never quote cross-window medians on this box: RKLLM's own median moved 1447.3 → 1580.0 ms
between windows, and in soak v2 its per-pair spread was **49 %** (1417–2109 ms). Only paired,
same-window numbers count.

---

## 2. TABLE 1 — CPU time: oNPU vs RKLLM

Both engines in one table. Vendor figures are trace-measured (`analysis/minicpm3/rkllm-regs/`);
oNPU figures from `analysis/minicpm3/prefill/arms/F32W-ON/profile.jsonl` (`ONPU_REPLAY_PROFILE=1`,
prefill line = `submits=932`). Full per-label detail: `analysis/minicpm3/prefill/PREFILL_COMPARISON_TABLES.md`.

| CPU work item | oNPU ms | oNPU calls | µs/call | RKLLM ms | RKLLM basis |
|---|---:|---:|---:|---:|---|
| MLA attention QK | **239.0** | 62 | 3855 | **0** | on NPU as FP16 CNA (decoded) |
| MLA attention softmax | **126.0** | 62 | 2032 | *unknown; must be on CPU* | inferred |
| MLA attention PV | **106.2** | 62 | 1713 | **0** | on NPU as FP16 CNA (decoded) |
| MLA absorbed projections | **204.9** | 124 | 1653 | *unknown; must be on CPU* | inferred |
| MLA query head entry | 14.1 | 62 | 228 | unknown | — |
| SwiGLU pack | 77.4 | 62 | 1249 | unknown | — |
| quantize | 46.4 | 438 | 106 | unknown | — |
| dequantize + residual fold | 47.9 | 314 | 153 | unknown | — |
| rmsnorm / norm weights | 30.6 | 187 | 164 | unknown | — |
| layout/reshape (`E_*`) | 81.4 | | | unknown | — |
| token staging / argmax | 23.6 | | | unknown | — |
| copies (in host ledger) | 42.0 | 1434 | 29 | n/a | — |
| **host total** | **982.5** | 2865 | | **≈688** | **wall − per-core NPU busy (scalar only)** |
| outside-submit host | — | | | 12.1–31.8 | JSONL span vs wall |

**Two cells are deliberately blank.** RKLLM's host phase was never decomposed past a scalar: the
capture hooks the ioctl boundary, not librknnlrt's host compute. Certain: it is ≈688 ms, it contains
no attention QK/PV matmuls (those are the 4,158 decoded dom0 submits), and softmax must be on the CPU
because no captured regcmd implements it. Everything else is uncaptured — filling those cells would
be invention.

**Decisive row:** oNPU carries **676 ms of attention+projection CPU work the vendor does not have on
the CPU at all** (239 + 126 + 106 + 205). The vendor has only its softmax there. That is the host
deficit, and it accounts for the +294.5 ms total gap.

## 3. TABLE 2 — NPU time: oNPU vs RKLLM

Aggregated by **layer role** on both sides. oNPU = `ROCKCHIP:` labels only (exact label→role map);
RKLLM = per-core `hw_elapse_time` written to the wall.

| layer role | oNPU dom0 ms | oNPU dom1 ms | oNPU calls | RKLLM ms | RKLLM submits | winner |
|---|---:|---:|---:|---:|---:|---|
| q_a (768 out, k=2560) | 17.92 | 3.49 | 124 | 51.6 | tn3-class (753) | oNPU −30.2 |
| q_b (3840 out, k=768) | 21.13 | 4.12 | 62 | 65.3 | tn3-class | oNPU −39.9 |
| kv_a (288 out, k=2560) | 11.72 | 2.33 | 124 | 18.6 | tn6-class | oNPU −4.6 |
| **gate + up (n=12800, k=2560)** | 193.93 | 37.42 | 248 | **855.6** | 1,848 (tn6) | **oNPU −624.2** |
| attn_output (2560 out, k=2560) | 37.83 | 7.38 | 124 | 170.0 | tn6-class | oNPU −124.8 |
| **ffn_down (2560 out, k=6400)** | 105.95 | 21.16 | 248 | **876.1** | 366 (tn12) | **oNPU −749.0** |
| absorbed q-side (5120 out, k=256) | **0** | 0 | **0 on NPU** | 29.1 | tn3-class | vendor-only |
| **MLA attention QK + PV** | **0** | 0 | **0 on NPU** | **≈406 (EST)** | not separable | **vendor-only trade** |
| lm_head | 0 | 5.97 | 4 | 18.1 | 3 (dom1 tail) | oNPU −12.1 |
| **NPU phase total** | **388.48** | **81.87** | 934 | **≈780** | 12,890 | **oNPU −309.7** |

Two rows are **zero on oNPU by construction and they are the point of the table**: the absorbed q-side
projection and MLA attention QK+PV both run on the *NPU* in the vendor engine (29.1 + ≈406 ms) and on
the *CPU* in oNPU (inside the 471 ms fused attention kernel and the 205 ms absorbed projection of
Table 1).

*How the vendor split was obtained.* Measured submit classes per trial: `dom0 tn=3` 753 submits /
94.4 ms, `dom0 tn=6` 1,848 / 1,096.9, `dom0 tn=12` 366 / 876.1, `dom1` 9,920 / 246.9, tail 3 / 18.1.
Class→role from the decoded BO templates: tn=3 = the two single-task M=256 chains (q_b + absorbed-q;
expected 744 ≈ 753), tn=6 = the five 2-task M=64 chains (q_a, kv_a, o_proj, gate, up; expected 1,860
≈ 1,848), tn=12 = the 4-task ffn_down chain (expected 372 ≈ 366) — all inside the capture's 9-submit
attach gap. Within-class allocation uses streamed weight bytes (n×k). **Validation:** the class sums
are per-core busy across three *parallel* cores, so Σ/3 = 2,332.4/3 = **777.5 ms** reproduces the
measured **≈780 ms** wall. The vendor's attention share is a residual estimate (EST) and is never
quoted as measured.

## 4. Both tables together

| resource | oNPU | RKLLM | delta | direction |
|---|---:|---:|---:|---|
| CPU (host, incl. copies) | **982.5 ms** | ≈688 ms | **+294.5** | oNPU worse |
| NPU (device) | **470.3 ms** | ≈780 ms | **−309.7** | **oNPU better** |
| **wall** | **1505.3 ms** | 1468.0 (soak median 1410.8) | **+37…+95** | oNPU slower |

The two deltas almost cancel: **+295 host against −310 NPU.** Neither engine is simply better — they
sit on opposite sides of one trade: *who computes MLA attention*. The vendor moved it to the NPU in
FP16; that lever measured **1305.4 vs 1462.5 ms (−157 ms)** and is CUT for quality (§6).

**Additive check on the oNPU side:** CPU 982.5 + NPU 470.3 + copies 42.0 = **1494.8** vs TTFT
**1505.3** ⇒ **0.7 % unexplained**. That is what makes these tables a decomposition of physical cost
rather than bucket soup.

## 5. The seven bit-exact levers (all default-OFF, all ids 64/64)

| # | lever | env | measured |
|---|---|---|---|
| 1 | row-fold + value-row-major + row-paired attention | `ONPU_INT8_ROW_FOLD` `ONPU_MLA_VALUE_ROWMAJOR` `ONPU_MLA_ATTN_ROWS=2` (`+ONPU_MLA_HEAD_BLOCK=4`) | 1773.2 → 1576.8 ms (−196) |
| 2 | quantize share | `ONPU_PREFILL_QUANT_SHARE` | −14 ms (quantize 562 → 438 calls) |
| 3 | FFN residual fold (SwiGLU-pack route) | `ONPU_PREFILL_RESIDUAL_FUSE` | −43.7 ms in one window, **−6 ms at paired median** ⇒ single-window A/Bs overstate |
| 4 | residual fold joins the parked pool | `@shared_program` on `_dequant_residual` | offline −113.8 ms/62 blocks, BITDIFF 0 |
| 5 | MLA projection k-pair kernel | `ONPU_MLA_PROJ_KPAIR` | **−25.0 ms ABBA** (label −21.7), 63 → 62 %/76 % roofline depends on tile |
| 6 | **FP32-prepacked projection weights** | `ONPU_MLA_PROJ_F32W` | label **236.1 → 204.9 ms (−31.2)**, wall **−23.2 ms** adjacent pair; offline after the final rebuild (guard-hoisted `f32w8`) **1.90 → 1.47 ms/call (−21…−24 %)**, 62 → **78–80 %** roofline. uint32-identical (0 of 1,810,432). **Costs +310 MiB RSS** |
| 7 | (bundle) b1+b2+b4 combined arm | — | 1562.6 ms TTFT, ids 64/64 |

Bundles: `analysis/minicpm3/prefill/bit-exact-b1`, `-b2`, `-b3`, `-b4`, `l1-proj-kpair`,
`proj-f32w` (+ `f32w-hw` hardware A/B). Trees: `/home/orangepi/tg-exp-h1` (5 levers),
`tg-exp-h4` (soak-v4 config), `tg-exp-h5` (+ f32w).

**Honest caveat on lever 3 and 6:** the FFN fold's −43.7 ms came from a single-window A/B but the
paired medians moved only −6 ms (soak v2 1552.6 → soak v3 1546.8) — single-window A/Bs of ~40 ms
on this box are not trustworthy. The f32w hardware A/B is also incomplete: its fourth arm stalled
(109.9 s warmup, 2448 ms, decode 4.15 tok/s = whole-machine stall) and is void with evidence, so
only the adjacent pair counts and a fresh pair is required before it enters a soak. That first A/B
also ran against a **half-patched tree**: the delivered version fixed two real defects afterwards
(`ONPU_MLA_CPU_FP16=1` at capacity 1 was fed the fp32 table and indexed it as `__fp16`; selector 3
could silently demote to an `__fp16`-indexed kernel on a bad shape) — so those four arms are
superseded and a fresh pair is required. The lever's **+310 MiB RSS cost** (162.5 → 487.6 MB packed
weights, peak RSS 9.30 → 9.72 GB) must be checked against the soak memory budget before promotion.

## 6. Closed levers — measured negatives, do not retry

| attempt | what it tried | result |
|---|---|---|
| 8-unit qk blocking (8 shapes) | more accumulators ⇒ fewer loads per FMA | +1.4 … +66 % slower, all bit-exact (armv8: 32 v-regs; `attn6/`) |
| pointer-increment addressing | hoist packed addressing | −1 %, inside noise; LLVM already strength-reduces (`attn7/`) |
| 8-column PV / vector-max softmax | wider PV, vector max pass | ≤1 %, bit-exact (`attn-round4/`) |
| causal softmax tail skip | stop max/sum at the causal end | bit-exact (fnv identical), **~0.4 ms/call ≈ −2 %**, inside the harness noise band (`attn-causal-smskip/`) |
| PV tail skip | shorten PV loops | **already exists** in `mla_pv_row2x2`; the zero-tail scan costs 0.0003 ms/call ⇒ 0.02 ms/prefill, no hidden win (`pv-rowskip/`) |
| idle A55 cluster as 4 extra workers | hybrid 8-worker pool | **1.7–2.3× slower** (A55 5.3–6× slower/core; DDR saturates at 2–4 threads: memcpy 23.9/13.2/7.6/3.5 GB/s for 1/2/4/8 threads; `cluster9/`) |
| NPU MLA-projection prefill | move projections to grouped FP16 NPU matmuls | **net-neutral** (+3.4 ms; grouped matmul task-bound at 111.6 ms/124 calls, pack 95 ms) **and changes ids** (`npu-proj-hw/`) |
| shared host pool for prefill | `ONPU_SHARED_HOST_POOL=1` | slower than per-call dispatch at this granularity (`RFPOOL-C`) |
| FP16 NPU attention | vendor-style FP16 QK+PV | **−157 ms speed win, CUT for quality** (`attn-npu/…/FINAL_VERDICT_task26.md`) |
| vendor A16/C4 M64 recipe | port the captured register recipe | analysed, not armed (`SDK_EXTENSION_REJECTED.md`, `K128_REJECTED.md`) |

## 7. Where a win would have to come from (arithmetic, measured)

At the measured 2.00-FMLA/cycle ceiling the two dominant kernels hold:

| kernel | measured | 100 % roofline | headroom |
|---|---:|---:|---:|
| MLA projection (124 calls) | **204.9 ms** (f32w); offline 124×1.47 ≈ 182 ms after the guard hoist | 144.1 ms | **60.8 ms** (≈38 ms if the offline per-call figure holds in production) |
| fused attention (62 calls) | **471.2 ms** | 306.1 ms | **165.1 ms** |
| combined | 676.1 ms | 450.2 ms | **225.9 ms** |

The measured deficit is **+91.1 ms**, i.e. only 40 % of that headroom is needed — so a win is
*arithmetically possible*. But:

- projection at **100 %** saves 60.8 ms ⇒ oNPU ≈ **1444 ms** = parity with RKLLM's *median*, still
  **+33 ms behind its best (1410.8)**;
- **every** tiling/addressing/cluster attempt to capture the attention headroom measured neutral
  or negative (§8), and no attempt has moved attention below 62 %.

So the only ≥90 ms single item left is a research-grade weight-stationary rewrite of the
projection kernel (keep the FP16→FP32-converted weight vector live across the row sweep instead of
converting per row) — and even that caps at parity. A defensible **win** needs both kernels at ≥85 %
of roofline, which nothing measured supports today.

## 8. Evidence index

- Decomposition tables: `analysis/minicpm3/prefill/PREFILL_DECOMPOSITION_20261111.md`
- Roofline accounting + the case study where a projection was off by 166 ms:
  `analysis/minicpm3/prefill/ROOFLINE_ACCOUNTING.md`, `PREFILL_FORECAST.md`
- Soaks: `soak-prefill-paired-20261110-222655` (v1, inconclusive), `soak3-prefill-paired-20261111-045856`
  (v2-equivalent, inconclusive + one protocol violation documented),
  `soak4-prefill-paired-20261111-065048` (**decisive LOSE**)
- Pre-registrations: `PREFILL_SOAK3_PREREGISTRATION.md`, `PREFILL_SOAK4_PREREGISTRATION.md`,
  `PREFILL_PAIRED_SOAK_PROTOCOL.md`
- Register/dispatch capture: `analysis/minicpm3/rkllm-regs/{DISPATCH.md,VERIFY.md,submits/,bo/}`
- Remaining-budget sheet and closed-lever list: `analysis/minicpm3/prefill/budget-20261111/`
- Strategy: `analysis/minicpm3/prefill/STRATEGIC_ACCOUNTING_20261111.md`
