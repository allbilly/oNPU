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

One canonical run per column: oNPU = `analysis/minicpm3/prefill/arms/F32W2-ON1/profile.jsonl`
(wall 1488.0 ms, 8 bit-exact levers); RKLLM = the three `vendor_submits_{1,2,3}.jsonl` trials.
Full working tables: `analysis/minicpm3/prefill/PREFILL_TABLE_CPU_NPU.md`.

**Vendor CPU is measured, not inferred** — `gap_i = t0(i+1) − t1(i)` on the same `core_mask`
thread-stream is exactly the host work between submits (stable ≤3 % across 3 trials).

| CPU work item | oNPU ms | calls | µs/call | RKLLM ms | RKLLM basis |
|---|---:|---:|---:|---:|---|
| MLA attention **QK** | **207.1** | 62 | 3340 | **0** | on NPU |
| MLA attention **softmax** | **122.1** | 62 | 1969 | **≈45 (EST)** | CPU, in the tn6 gap |
| MLA attention **PV** | **138.4** | 62 | 2232 | **0** | on NPU |
| MLA **absorbed projection** | **197.5** | 124 | 1593 | **10.1** | in the tn3 gap |
| SwiGLU pack / quantize / dequant / layout / rmsnorm / staging | 304.2 | | | *inside buckets* | not separable |
| └ covers q_a, kv_a, o_proj, gate, up host work | (in above) | | | **276.6** | **tn6, measured** |
| └ covers ffn_down host work | (in above) | | | **92.4** | **tn12, measured** |
| └ covers q_b / absorbed-q host work | (in above) | | | **28.7** | **tn3, measured** |
| **weight staging + copies** | **42.1** | 1434 | 29 | **248.4** | **dom1, measured** |
| **host total** | **969.3** | 2865 | | **634.4** | **measured (Σ four buckets)** |

**Measured vendor host buckets:** `dom1` **248.4** (weight staging across IOMMU switches) ·
`dom0 tn=6` **276.6** · `dom0 tn=12` **92.4** · `dom0 tn=3` **28.7**.

**What it says.** oNPU is **+334.9 ms worse** on total host, but **−206.3 ms better** on weight
staging (42 vs 248 — the vendor spends 37 % of its host moving weights between domains). The rest is
the **665.1 ms of attention+projection arithmetic** we do on the CPU that they do on the NPU.

## 3. TABLE 2 — NPU time, oNPU vs RKLLM, by layer role

| layer role | oNPU dom0 | oNPU dom1 | calls | RKLLM ms | submits | winner |
|---|---:|---:|---:|---:|---:|---|
| q_a | 17.92 | 3.49 | 124 | 51.6 | tn3 | −30.2 |
| q_b | 21.13 | 4.12 | 62 | 65.3 | tn3 | −39.9 |
| kv_a | 11.72 | 2.33 | 124 | 18.6 | tn6 | −4.6 |
| **gate + up (n=12800)** | 193.93 | 37.42 | 248 | **855.6** | 1,848 | **−624.2** |
| attn_output | 37.83 | 7.38 | 124 | 170.0 | tn6 | −124.8 |
| **ffn_down (k=6400)** | 105.95 | 21.16 | 248 | **876.1** | 366 | **−749.0** |
| absorbed q-side | **0** | 0 | **0 on NPU** | 29.1 | tn3 | vendor-only |
| **MLA attention QK+PV** | **0** | 0 | **0 on NPU** | **≈406 (EST)** | not separable | **vendor-only** |
| lm_head | 0 | 5.97 | 4 | 18.1 | 3 | −12.1 |
| **NPU total** | **388.48** | **81.87** | 934 | **≈780** (777.5 = Σ/3) | 12,890 | **−311.2** |

Cross-check that keeps the vendor column honest: its three measured submit classes map 1:1 onto
the decoded chain templates (`tn=3` 753 ≈ 744 expected; `tn=6` 1,848 ≈ 1,860; `tn=12` 366 ≈ 372,
all inside the 9-submit attach gap), and since the classes are per-core busy over three parallel
cores, Σ/3 = **777.5 ms** reproduces the measured **≈780 ms** wall. The ≈406 ms attention share is
a residual and stays **EST**.

**What it says.** oNPU wins **every comparable NPU role**, ~2× each, because dispatch is 1 ioctl / 3
tasks versus their one single-core ioctl per matrix. The two zero rows on our side (absorbed
q-side, attention QK+PV) are the same work shown as CPU cost in Table 1.

## 4. Both tables together

| resource | oNPU | RKLLM | delta | direction |
|---|---:|---:|---:|---|
| **CPU (host)** | **969.3 ms** | **634.4 ms (measured)** | **+334.9** | oNPU worse |
| ├ weight staging | 42.1 | 248.4 | **−206.3** | **oNPU better** |
| └ attention+projection arithmetic | **665.1** | ≈45 (softmax only, EST) | **+620** | oNPU worse |
| **NPU (device)** | **466.3 ms** | **777.5 ms** | **−311.2** | **oNPU better** |
| **wall** | **1488.0 ms** | 1436.2 (soak median 1410.8) | +52…+77 | oNPU slower |

Reconciliation: oNPU 969.3 + 466.3 + 42.1 = 1477.7 vs 1488.0 (**0.7 %**); vendor 634.4 + 777.5 =
1411.9 vs 1436.2 (**1.7 %**). **+335 host against −311 NPU** — the counters nearly cancel, and
neither engine is simply better. They sit on opposite sides of one question: *who computes MLA
attention*. The vendor's answer is FP16 CNA matmuls on the NPU; that lever measured
**1305.4 vs 1462.5 (−157 ms)** and is **CUT for quality**.

## 5. PATH TO WIN — forecast from the corrected roofline

Baseline **1498.4 ms** (8 bit-exact levers incl. f32w; fresh 2-vs-2 ABBA OFF 1521.1/1549.3,
ON 1488.0/1508.8 ⇒ **−36.8 ms**) vs RKLLM **1410.8** median / **1406.0** best. **Deficit ≈88 ms.**

Corrected rooflines at the measured A76 ceiling (2.00 vector-FMLA/cycle × 2.256 GHz × 4 cores =
72.2 GMAC/s). Attention's denominator is the **causal** MAC count — see §8's correction note:

| kernel | measured | attainable floor | headroom |
|---|---:|---:|---:|
| MLA projection (124 calls) | **197.5 ms** (78–80 %) | 144.1 | **53.4** |
| fused attention (62 calls, **33 %**) | **467.6 ms** | **289** = 154.3 causal FMA roof + 135 irreducible softmax | **178.6** |
| combined | 665.1 | 433.1 | **232.0** |

| # | lever | Δ ms | lands at | vs 1410.8 | basis |
|---|---|---:|---:|---|---|
| 0 | current (8 levers) | — | **1498.4** | **+87.6** | MEASURED |
| 1 | host: pack fusion + quant dedupe + copies | **−40** | 1458.4 | +47.6 | labels 26.6 + 5.1 ms identified |
| 2a | projection → 85 % | −28.0 | 1470.4 | +59.6 | each 15 % step has been worth 25–30 ms here |
| 2b | projection → 100 % (floor 144.1) | −53.4 | 1445.0 | +34.2 | never achieved by any kernel here |
| 3a | attention → 60 % of floor (482 ms) | −14.1 | 1484.3 | +73.5 | — |
| 3b | **attention → 70 %** (413 ms) | **−54.7** | 1443.7 | +32.9 | pivot: 33 % today, register-bound at 16 accs |
| 3c | attention → 80 % (361 ms) | −106.4 | 1392.0 | **−18.8** | projected |
| 3d | attention → 100 % of floor (289 ms) | −178.6 | 1319.8 | −91.0 | hardware floor |

(Rows 2a/2b and 3a–3d are **alternatives inside their lever**, not cumulative with each other.)

**Combined paths:**

| path | lands at | vs median | vs best | verdict |
|---|---:|---:|---:|---|
| host only (−40) | 1458.4 | +47.6 | +52.4 | LOSS |
| host + proj@85 % | 1430.4 | +19.6 | +24.4 | LOSS (closest yet) |
| **host + proj@85 % + attn@70 %** | **1375.7** | **−35.1** | **−30.3** | **WIN, clears the −20 ms rule** |
| host + proj@85 % + attn@80 % | 1324.0 | −86.8 | −82.0 | strong win |

**What the forecast concludes.** The host levers alone are **arithmetically insufficient**
(−40 ms against 87.6 needed). Projection to 100 % alone is not enough either (+34.2 behind).
**Attention is the lever that decides it**: at 70 % of its floor combined with the host work and an
85 % projection, the win is **−35.1 ms** with margin; attention at 80 % *alone* is −18.8 ms, a win
that would not clear the −20 ms rule by itself. **Next action:** arm rows 1+2a first (all bit-exact,
host-side, projected −68 ms ⇒ ≈1430 ms) and measure; that fixes whether the optimistic branch is
real before committing to attention research.

## 5b. Where attention's 178.6 ms actually is (attn9 depth scan)

Attention's headroom is now **attributed**, not just quantified
(`analysis/minicpm3/prefill/attn9/README.md`). Method: INSTR variant with
`-DSKIP_SOFTMAX -DSKIP_PV`, scanning depth 64/128/256 at production geometry.

| nope | full fused | qk-only | implied sm+pv |
|---:|---:|---:|---:|
| 64 | 5.930 | 1.357 | 4.573 |
| 128 | 6.402 | 2.257 | 4.145 |
| 256 | 7.520 | 3.362 | 4.156 |

`qk = 0.689 + 0.01044 × nope` ⇒ **20 % fixed overhead** (loops/guards/score writes) +
**marginal at 44 % of the FMA roof**; whole qk = **39 % of its 1.317 ms roof**.
**sm+pv is flat at ≈4.16 ms** (≈2.2 ms softmax transcendentals + PV) and cannot be tiled away.

⇒ of the 178.6 ms headroom: **~2.0 ms/call qk, ~0.9 pv, ~0 softmax**, and **43 ms/prefill is pure
fixed qk overhead** — the cheapest attention slice and the only one that needs no new register
economics. Its first candidate (`mla_fast_causal`, skipping the redundant per-row causal safety scan
when `start==0 && rows==capacity`) is **bit-exact (identical 5 MB output)** but **could not be
measured**: the harness noise floor in that window was **2.235 ms/call with the same binary**
(kswapd0 active, 13 GB concurrent cache scan), 18× the expected effect. Recorded as default-OFF,
unquoted, to be bundled with a larger arm.

## 6. The eight bit-exact levers (all default-OFF, all ids 64/64)

| # | lever | env | measured |
|---|---|---|---|
| 1 | row-fold + value-row-major + row-paired attention | `ONPU_INT8_ROW_FOLD` `ONPU_MLA_VALUE_ROWMAJOR` `ONPU_MLA_ATTN_ROWS=2` (`+ONPU_MLA_HEAD_BLOCK=4`) | 1773.2 → 1576.8 ms (−196) |
| 2 | quantize share | `ONPU_PREFILL_QUANT_SHARE` | −14 ms (quantize 562 → 438 calls) |
| 3 | FFN residual fold (SwiGLU-pack route) | `ONPU_PREFILL_RESIDUAL_FUSE` | −43.7 ms in one window, **−6 ms at paired median** ⇒ single-window A/Bs overstate |
| 4 | residual fold joins the parked pool | `@shared_program` on `_dequant_residual` | offline −113.8 ms/62 blocks, BITDIFF 0 |
| 5 | MLA projection k-pair kernel | `ONPU_MLA_PROJ_KPAIR` | **−25.0 ms ABBA** (label −21.7); on the scaled projection tile this is one roofline step (~61 % → ~63 %) |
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

## 7. Closed levers — measured negatives, do not retry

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

## 8. What has been tried and closed (why §5's row 3 is the risk)

Every attempt to move the fused attention kernel's efficiency has been measured, and none succeeded:
8-unit qk blocking (8 shapes, +1.4…+66 % slower, armv8 32-v-register ceiling); pointer-increment
addressing (−1 %, inside noise); 8-column PV and vector-max softmax (≤1 %); causal softmax tail skip
(bit-exact but ~0.4 ms/call ≈ −2 %); PV tail skip (already implemented; the zero-tail scan is
0.0003 ms/call); the idle A55 cluster as 4 extra workers (1.7–2.3× **slower** — A55 is 5.3–6× slower
per core and DDR saturates at 2–4 threads). The projection kernel, by contrast, has moved twice:
kpair (−25 ms) and f32w (−36.8 ms), 61 % → 78–80 % of roofline. So §5's projection rows are backed by
precedent and its attention row is not.

## 9. Evidence index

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
