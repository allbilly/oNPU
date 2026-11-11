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

## 2. TABLE 1 — CPU time: oNPU vs RKLLM (MEASURED)

The vendor CPU column was previously inferred. **It is now measured**: the vendor trace records
`t0_ns`/`t1_ns` around every submit, so `gap_i = t0(i+1) − t1(i)` on the same `core_mask` stream is
exactly the CPU time the vendor spends between submits. Decomposition is stable across all 3 trials
(within 3 %). Long form: `analysis/minicpm3/prefill/PREFILL_MEASURED_TABLES_AND_PATH.md`.

**Measured vendor host buckets (per-stream mean, 3 trials):**

| bucket | submits/stream | per-stream ms | what it is |
|---|---:|---:|---|
| `dom1` | 3,307 | **248.4** | **weight staging / upload across domain switches** |
| `dom0 tn=6` | 615 | **276.6** | 2-task matmul chains (q_a, kv_a, o_proj, gate, up): packing, quantizing, CPU softmax |
| `dom0 tn=12` | 122 | **92.4** | ffn_down 4-task chain host work |
| `dom0 tn=3` | 251 | **28.7** | q_b / absorbed-q chain host work |
| **host total** | 4,295 | **634.4** | equals wall − per-core NPU busy |

| CPU work item | oNPU ms | calls | µs/call | RKLLM ms | RKLLM basis |
|---|---:|---:|---:|---:|---|
| MLA attention QK | **239.0** | 62 | 3855 | **0** | on NPU |
| MLA attention softmax | **126.0** | 62 | 2032 | **≈45 (EST, inside tn6)** | CPU, in the matmul-slot gap |
| MLA attention PV | **106.2** | 62 | 1713 | **0** | on NPU |
| MLA absorbed projections | **204.9** | 124 | 1653 | **10.1** | inside tn3 |
| pack/quant/dequant for gate+up, q_a, kv_a, o_proj | ≈171 | | | **276.6** | tn6, measured |
| ffn_down host work | (in the 171) | | | **92.4** | tn12, measured |
| q_b/absorbed host work | (in the 204.9) | | | **18.6** | tn3, measured (28.7 − 10.1) |
| **weight staging / copies** | **42.0** | 1434 | 29 | **248.4** | dom1, measured |
| rmsnorm + layout + staging (`E_*`) | 135.6 | | | *untracked* | not separable from tn6 |
| **host total** | **982.5** | 2865 | | **634.4** | measured |

**Two things fall out of the measurement:**
1. **The vendor spends 248 ms (37 % of their host) staging weights** between IOMMU domains; oNPU's
   equivalent is **42 ms**. We already hold a **−206 ms structural advantage** here.
2. oNPU carries **676 ms of attention+projection arithmetic the vendor does not have on the CPU at
   all** (239+126+106+205), against ≈104 ms of comparable vendor host work (tn6+tn12+tn3 minus
   softmax and staging). **Net host delta +348 ms**, and the staging advantage is already banked.

## 3. TABLE 2 — NPU time: oNPU vs RKLLM, by layer role

| layer role | oNPU dom0 ms | oNPU dom1 ms | calls | RKLLM ms | RKLLM submits | winner |
|---|---:|---:|---:|---:|---:|---|
| q_a | 17.92 | 3.49 | 124 | 51.6 | tn3 (753) | −30.2 |
| q_b | 21.13 | 4.12 | 62 | 65.3 | tn3 | −39.9 |
| kv_a | 11.72 | 2.33 | 124 | 18.6 | tn6 | −4.6 |
| **gate + up (n=12800)** | 193.93 | 37.42 | 248 | **855.6** | 1,848 | **−624.2** |
| attn_output | 37.83 | 7.38 | 124 | 170.0 | tn6 | −124.8 |
| **ffn_down (k=6400)** | 105.95 | 21.16 | 248 | **876.1** | 366 (tn12) | **−749.0** |
| absorbed q-side | **0** | 0 | **0 on NPU** | 29.1 | tn3 | vendor-only |
| **MLA attention QK+PV** | **0** | 0 | **0 on NPU** | **≈406 (EST)** | not separable | **vendor-only** |
| lm_head | 0 | 5.97 | 4 | 18.1 | 3 | −12.1 |
| **NPU total** | **388.48** | **81.87** | 934 | **≈780** | 12,890 | **−309.7** |

Validation: class sums are per-core busy over 3 parallel cores, so Σ/3 = 2,332.4/3 = **777.5** reproduces
the measured **≈780 ms** wall. Vendor attention share is a residual estimate, marked EST.

## 4. Both tables together

| resource | oNPU | RKLLM | delta | direction |
|---|---:|---:|---:|---|
| CPU host | **982.5 ms** | **634.4 ms (measured)** | **+348.1** | oNPU worse |
| └ weight staging | 42.0 | **248.4** | **−206.4** | **oNPU better** |
| └ attention+projection arithmetic | **676.1** | ≈45 (softmax only, EST) | +631 | oNPU worse |
| NPU device | **470.3 ms** | **≈780 ms** | **−309.7** | **oNPU better** |
| **wall** | **1498.4 ms** | 1436.2 (soak median 1410.8) | **+62…+88** | oNPU slower |

Reconciliation: oNPU 982.5 + 470.3 + 42.0 = 1494.8 vs TTFT 1505.3 (**0.7 %**); vendor 634.4 +
777.5 = 1411.9 vs span 1436.2 (**1.7 %**). Neither engine is simply better — they sit on opposite
sides of one trade: *who computes MLA attention*.

## 5. PATH TO WIN — forecast from the measured tables

Baseline **1498.4 ms** (oNPU, 8 bit-exact levers incl. f32w, fresh 2-vs-2 ABBA: OFF 1521.1/1549.3,
ON 1488.0/1508.8 ⇒ **−36.8 ms**) vs RKLLM **1410.8** median / **1406.0** best. **Deficit ≈88 ms.**

Roofline at the measured A76 ceiling (2.00 vector-FMLA/cycle, 2.256 GHz, 4 cores = 72.2 GMAC/s):

| kernel | measured | 100 % roofline | headroom |
|---|---:|---:|---:|
| MLA projection (124 calls) | **198.8 ms** (78–80 %) | 144.1 | **54.7** |
| fused attention (62 calls, **33 %**) | **471.2 ms** | **154.3** (causal FMA roof) + 135 irreducible softmax = **289 floor** | **178.6** |
| combined | 670.0 | 450.2 | **219.8** |

| # | lever | Δ ms | cumulative | vs RKLLM 1410.8 | status |
|---|---|---:|---:|---|---|
| 0 | current (8 levers) | — | **1498.4** | **+87.6** | MEASURED |
| 1 | projection → 85 % roofline (weight-stationary) | −29.3 | 1469.1 | +58.3 | projected; each 15 % roofline step has been worth 25–30 ms (kpair, f32w) |
| 2 | projection → 100 % | −54.7 | 1443.7 | +32.9 | no kernel here has ever hit 100 % |
| 3 | **attention → 70 %** (issue-slot work at fixed 16 accumulators) | **−33.9** | 1464.5 | +53.7 | **the risk: 10 measured attempts to pass 66 % all failed** |
| 4 | attention → 85 % | −111.1 | 1357.3 | **−53.5 ✅** | projected; no supporting measurement |
| 5 | attention → 100 % | −165.1 | — | — | not reachable |
| 6 | SwiGLU pack fusion | −20 | — | — | audit pending |
| 7 | quantize/dequantize dedupe | −10 | — | — | projected |
| 8 | copy reduction | −10 | — | — | projected |

| path | lands at | vs median | vs best |
|---|---:|---:|---:|
| rows 1+6+7+8 (host-side only) | **1430.1** | **+19.3 (loss)** | +24.1 |
| + attention 70 % (row 3) | **1396.2** | **−14.6 (narrow win)** | −9.8 |
| + attention 85 % (row 4) | **1358.0** | −52.8 (clear win) | −48.0 |

**Conclusion of the forecast:** the host levers alone are **arithmetically insufficient** (−68.3 ms
against 87.6 needed). A win requires attention to move 62 % → ≥70 % of its *attainable floor*. At −14.6 ms the win
is thinner than the pre-registered rule demands (median Δ < −20 ms **and** sign ≥ 8/9 **and** CI UB < 0),
so **attention at 85 % is the first configuration that clears it comfortably.** Next action: arm rows
1+6+7+8 together (all bit-exact and host-side, projected −68 ms) and measure; that establishes whether
the forecast's optimistic branch is real before any attention research round.

## 6. The seven bit-exact levers (all default-OFF, all ids 64/64)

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
