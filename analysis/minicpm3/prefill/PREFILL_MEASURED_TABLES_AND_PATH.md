# MiniCPM3-4B prefill — MEASURED CPU & NPU tables + path-to-win forecast (2026-11-11 late)

Supersedes the "unknown/inferred" cells in `PREFILL_COMPARISON_TABLES.md`. **One breakthrough this
round made the vendor CPU column measurable instead of inferred**: the vendor trace records
`t0_ns`/`t1_ns` around every `DRM_IOCTL_RKNPU_SUBMIT`, so the **CPU time the vendor spends between
submits, per core-thread, is directly measurable** — it was never a mystery, it was simply not
subtracted. All three trials decompose stably.

Reference: oNPU TTFT **1498.4 ms** (fresh 2-vs-2 ABBA, four arms, all ids 64/64, see §1);
RKLLM wall **1436.2 / 1427.6 / 1483.4 ms** (span of its own trace).

---

## TABLE 1 (MEASURED) — CPU time: oNPU vs RKLLM

Vendor numbers are now **measured per core-thread stream**: `gap_i = t0(i+1) − t1(i)` on the same
`core_mask` stream, attributed to the work that produces submit `i+1`. Mean of 3 trials; the three
streams run concurrently, so the wall host figure is the per-stream mean (they agree within 1–3 %).

| CPU work item | oNPU ms | oNPU calls | µs/call | **RKLLM ms (MEASURED)** | RKLLM basis |
|---|---:|---:|---:|---:|---|
| MLA attention QK | **239.0** | 62 | 3855 | **0** | on NPU |
| MLA attention softmax | **126.0** | 62 | 2032 | **≈45 (EST, in tn6 bucket)** | CPU, inside the matmul-slot gap |
| MLA attention PV | **106.2** | 62 | 1713 | **0** | on NPU |
| MLA absorbed projections | **204.9** | 124 | 1653 | **10.1** | inside the tn3 bucket (q_b/absorbed) |
| q_a / kv_a / o_proj / gate / up host work (pack/quant/Dequant) | ≈77+46+48 = **171** | | | **276.6** | tn6 bucket, measured |
| `q_b` + absorbed-q host work | (in the 204.9 above) | | | **28.7 − 10.1 = 18.6** | tn3 bucket, measured |
| ffn_down host work | (in the 171 above) | | | **92.4** | tn12 bucket, measured |
| **dom1 weight-staging / upload** | **42.0 copies** | 1434 | 29 | **248.4** | **dom1 bucket, measured** |
| rmsnorm / norm weights | 30.6 | 187 | 164 | *untracked* | not separable from tn6 gaps |
| layout/reshape (`E_*`) | 81.4 | | | *untracked* | not separable |
| token staging / argmax | 23.6 | | | *untracked* | not separable |
| **host total** | **982.5** | 2865 | | **634.4** | **measured, = sum of the four buckets** |
| outside-submit (first→last span offset) | — | | | 12.1–31.8 | JSONL span vs wall |

**Measured vendor host buckets (per-stream mean over 3 trials, stable within 3 %):**

| bucket | submits/stream | per-stream ms | what it is |
|---|---:|---:|---|
| `dom1` | 3,307 | **248.4** | weight staging / upload between domain switches |
| `dom0 tn=6` | 615 | **276.6** | 2-task matmul chains: q_a, kv_a, o_proj, gate, up — packing, quantizing, and CPU softmax |
| `dom0 tn=12` | 122 | **92.4** | ffn_down 4-task chain host work |
| `dom0 tn=3` | 251 | **28.7** | q_b / absorbed-q single-task chain host work |
| **total** | 4,295 | **634.4** | |

**This changes the story.** The vendor's host phase is **37 % weight staging (248 ms)** — i.e.
they spend a quarter of a second moving weights between IOMMU domains. Our equivalent (copies) is
**42 ms**. That is a **−206 ms structural advantage oNPU already has** and already banks in the NPU
column, not the host column.

**Decisive rows:** oNPU carries **676 ms of attention+projection CPU arithmetic the vendor does not
have on the CPU at all** (239+126+106+205), against which the vendor's entire comparable host work
(the tn6/tn12/tn3 buckets minus softmax and staging: 276.6 + 92.4 + 28.7 − ~45 softmax − 248.4 staging ≈
104 ms) is small. Net host delta **+348 ms measured**, of which ~206 ms is the staging advantage we
already own.

---

## TABLE 2 (MEASURED) — NPU time: oNPU vs RKLLM, by layer role

| layer role | oNPU dom0 ms | oNPU dom1 ms | oNPU calls | RKLLM ms | RKLLM submits | winner |
|---|---:|---:|---:|---:|---:|---|
| q_a (768 out, k=2560) | 17.92 | 3.49 | 124 | 51.6 | tn3 (753) | oNPU −30.2 |
| q_b (3840 out, k=768) | 21.13 | 4.12 | 62 | 65.3 | tn3 | oNPU −39.9 |
| kv_a (288 out, k=2560) | 11.72 | 2.33 | 124 | 18.6 | tn6 | oNPU −4.6 |
| **gate + up (n=12800)** | 193.93 | 37.42 | 248 | **855.6** | 1,848 (tn6) | **−624.2** |
| attn_output (k=2560) | 37.83 | 7.38 | 124 | 170.0 | tn6 | −124.8 |
| **ffn_down (k=6400)** | 105.95 | 21.16 | 248 | **876.1** | 366 (tn12) | **−749.0** |
| absorbed q-side (k=256) | **0** | 0 | **0** | 29.1 | tn3 | vendor-only |
| **MLA attention QK+PV** | **0** | 0 | **0** | **≈406 (EST)** | not separable | **vendor-only** |
| lm_head | 0 | 5.97 | 4 | 18.1 | 3 (tail) | −12.1 |
| **NPU total** | **388.48** | **81.87** | 934 | **≈780** | 12,890 | **−309.7** |

Validation that keeps the vendor column honest: class sums are per-core busy across 3 parallel
cores, so Σ/3 = 2,332.4/3 = **777.5 ms** reproduces the measured **≈780 ms** wall. Role allocation
within a class uses streamed weight bytes (n×k). The ≈406 ms attention figure stays marked EST
(not separable in the capture).

---

## TABLE 3 — the two resources together (all measured except where marked)

| resource | oNPU | RKLLM | delta | direction |
|---|---:|---:|---:|---|
| CPU host | **982.5 ms** | **634.4 ms (measured)** | **+348.1** | oNPU worse |
| └ of which weight staging | 42.0 | **248.4** | **−206.4** | **oNPU better** |
| └ of which attention+projection arithmetic | **676.1** | ~45 (softmax only, EST) | **+631** | oNPU worse |
| NPU device | **470.3 ms** | **≈780 ms** | **−309.7** | **oNPU better** |
| **wall** | **1498.4** | 1436.2 (soak median 1410.8) | **+62…+88** | oNPU slower |

The ledgers reconcile: oNPU CPU 982.5 + NPU 470.3 + copies 42.0 = 1494.8 vs TTFT 1505.3 (**0.7 %**);
vendor host 634.4 + NPU 777.5 = 1411.9 vs span 1436.2 (**1.7 %**).

---

## §1 — the fresh f32w A/B that fixes the current baseline

Same tree, single variable, all four arms ids 64/64, no stalls, single-owner precheck logged:

| order | arm | TTFT | projection label |
|---|---|---:|---:|
| 1 | OFF1 | 1521.1 | 235.4 |
| 2 | ON1 | **1488.0** | **197.5** |
| 3 | ON2 | **1508.8** | **200.1** |
| 4 | OFF2 | 1549.3 | 239.8 |

**ABBA estimator: (1488.0 + 1508.8)/2 − (1521.1 + 1549.3)/2 = −36.82 ms.** Projection label
**237.6 → 198.8 ms (−38.8 ms over 124 calls, −16.3 %)**, which brackets the wall delta.
`ONPU_MLA_PROJ_F32W` is therefore **confirmed as a −37 ms bit-exact lever** (uint32-identical,
0 mismatches of 1,810,432). Cost: **+310 MiB RSS** (peak 9.30 → 9.72 GB).

---

## §2 — PATH TO WIN (forecast table)

Current measured baseline: **1498.4 ms** (oNPU, 8 bit-exact levers) vs RKLLM **1410.8** (soak
median) / **1406.0** (best single arm). Deficit **≈88 ms** to the median, **≈92 ms** to the best.

Roofline at the measured A76 ceiling (2.00 vector-FMLA/cycle, 2.256 GHz, 4 cores = 72.2 GMAC/s):

| kernel | measured now | 100 % roofline | headroom |
|---|---:|---:|---:|
| MLA projection (124 calls) | **198.8 ms** (f32w, 78–80 %) | 144.1 | **54.7** |
| fused attention (62 calls, **33 %**) | **471.2 ms** | **289** (154.3 causal FMA roof + 135 softmax) | **178.6** |
| **combined** | 670.0 | 450.2 | **219.8** |

| # | lever | mechanism | Δ ms | cumulative oNPU | vs RKLLM 1410.8 | evidence status |
|---|---|---:|---:|---|---|
| 0 | **current** (8 levers incl. f32w) | — | — | **1498.4** | **+87.6** | **MEASURED** (2-vs-2 ABBA) |
| 1 | projection → 85 % roofline | weight-stationary rewrite (convert weight once, sweep rows) | **−29.3** | 1469.1 | +58.3 | projected; each 15 % roofline step has been worth ≈25–30 ms here (kpair, f32w) |
| 2 | projection → 100 % | theoretical floor (144.1 ms) | −54.7 | 1443.7 | +32.9 | **no kernel on this box has ever hit 100 %** |
| 3 | attention → 70 % roofline | issue-slot work at fixed 16 accumulators (the only untried family) | **−33.9** | 1464.5 | +53.7 | projected; **10 measured attempts** to move attention past 66 % all failed |
| 4 | attention → 85 % | + grouped-K weight-stationary tile | −111.1 | 1357.3 | **−53.5 ✅ WIN** | projected; no supporting measurement |
| 5 | attention → 100 % of attainable floor (289 ms) | −178.6 | 1319.8 | −91.0 | not reachable |
| 6 | SwiGLU pack fusion | fold `E_40960_4` + part of `E_40_128_64_4` into the pack | −20 | 1478.4 | +67.6 | audit pending |
| 7 | quantize/dequantize structural dedupe | remaining same-input quantizes | −10 | 1468.4 | +57.6 | projected |
| 8 | copy reduction | 42 ms of copies (vendor spends 248 ms staging, so we hold this ground) | −10 | 1458.4 | +47.6 | projected |

**Combined paths:**

| path | arithmetic | lands at | vs RKLLM median | vs RKLLM best |
|---|---|---:|---:|---:|
| rows 1+6+7+8 only (all host-side, all bit-exact) | 1498.4 − 29.3 − 20 − 10 − 10 = −68.3 | **1430.1** | **+19.3 (still a loss)** | +24.1 |
| + attention to 70 % (row 3) | 1430.1 − 33.9 | **1396.2** | **−14.6 (narrow win)** | −9.8 |
| + attention to 85 % (row 4) | 1498.4 − 29.3 − 111.1 | **1358.0** | −52.8 (clear win) | −48.0 |
| attention → 100 %, host rows unchanged | 1498.4 − 29.3 − 165.1 − 40 | 1264.0 | −146.8 | −142.0 |

**So: the host levers alone are NOT enough (−68.3 ms against 87.6 needed).** The win depends on
attention moving 62 % → ≥70 % of its attainable floor. Rows 1+3+6+7+8 sum to −103.2 ms and land at
**1396 ms**, a **−14.6 ms win against RKLLM's median and −9.8 against its best**. The margin is
thin enough that the pre-registered WIN rule (median Δ < −20 ms AND sign ≥ 8/9 AND CI UB < 0) would
**likely still fail** at −14.6 ms; attention at 85 % (row 4, −140.4 total ⇒ ≈1358 ms, −52.8) is the
first configuration that clears the rule comfortably.

**What this forecast asserts, and what it does not:**
- It is **arithmetically sufficient**: rows 1/3/6/7/8 sum to −106.5 ms vs the 92 ms needed.
- It requires **attention to move from 62 % to 70 % of its attainable floor** — the single riskiest assumption,
  because every measured attempt so far (8-unit blocking, pointer hoist, pv8, vector-max, A55
  cluster, softmax/PV tail skips) returned neutral or negative. There is **no measurement** that
  attention can improve at all, so this is a projection, not a plan with evidence.
- Rows 1, 6, 7, 8 are individually plausible but unmeasured.
- **The host levers alone are arithmetically insufficient**: they sum to −68.3 ms against a
  87.6 ms requirement, landing at ≈1430 ms = **+19.3 ms behind** (still a loss). The win requires
  attention to contribute at least −33.9 ms (62 % → 70 %), which nothing measured supports.
- If attention stays at 62 %, the best achievable is ≈1430 ms ⇒ **+19 ms behind** — a loss but
  the smallest one this campaign has recorded, and worth arming to establish the host-lever
  baseline.
- The decision gate for the next cohort: arm rows 1+6+7+8 together first (they are all
  host-side/bit-exact and projected −68 ms). If that measures ≈1430 ms, attention work becomes
  worth a research round; if it measures ≈1470 ms, the forecast above is optimistic and the honest
  position is that the bit-exact path caps at parity-minus.

Sources: `arms/F32W2-{OFF1,ON1,ON2,OFF2}/profile.jsonl` + `minicpm3-backend.json`;
`analysis/minicpm3/rkllm-regs/vendor-timing/vendor_submits_{1,2,3}.jsonl` (the ioctl-gap
decomposition); `rkllm-regs/DISPATCH.md` §2–§3; `attn3-b/` (attention component split);
`../ROOFLINE_ACCOUNTING.md`; `../attn6/fmla_bench.c` (the 2.00-FMLA/cycle ceiling).
