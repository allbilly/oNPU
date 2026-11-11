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

## 2. CPU ledger (host work, 62 blocks) — measured 2026-11-11

Source `analysis/minicpm3/prefill/arms/F32W-ON/profile.jsonl` (`ONPU_REPLAY_PROFILE=1`, prefill
line = the one with `submits=932`). Full tables: `analysis/minicpm3/prefill/PREFILL_DECOMPOSITION_20261111.md`.

| group | label | ms/prefill | calls | µs/call | share of host |
|---|---|---:|---:|---:|---:|
| **attention (fused)** | `rockchip_cpu_mla_fused_attn` | **471.15** | 62 | 7599 | 48.0 % |
| **projection** | `rockchip_cpu_mla_projection` | **204.94** | 124 | 1653 | 20.9 % |
| FFN pack | `rockchip_int8_swiglu_pack` | 77.44 | 62 | 1249 | 7.9 % |
| quantize | `rockchip_quantize` | 46.42 | 438 | 106 | 4.7 % |
| residual fold | `rockchip_dequantize_residual_add` | 32.99 | 124 | 266 | 3.4 % |
| layout/reshape | `E_128_640_4` | 29.85 | 310 | 96 | 3.0 % |
| projection companion | `E_40_128_64_4` | 27.07 | 62 | 437 | 2.8 % |
| rmsnorm | `rockchip_cpu_rmsnorm` | 16.49 | 125 | 132 | 1.7 % |
| MLA query head | `rockchip_mla_query_head_entry` | 14.14 | 62 | 228 | 1.4 % |
| dequantize | `rockchip_dequantize` | 13.96 | 190 | 73 | 1.4 % |
| ffn residual (unfolded rest) | `E_28toks2A256029` | 11.80 | 123 | 96 | 1.2 % |
| layout | `E_32_256_4_3`, `E_128_960_4` | 19.28 | 124 | 155 | 2.0 % |
| token staging | `r_toks_*`, `E_toks_*` | 11.6 | | | 1.2 % |
| packing | `E_40960_4` | 5.15 | 124 | 42 | 0.5 % |
| argmax / misc | `gpt2_argmax`, `E_16_4`, `E`, `E_640_4` | 0.19 | | | 0.0 % |
| **host total** | | **982.5** | 2865 | | **100 %** |

**Two kernels are 69 % of host work**: attention 471 ms (48 %) and the projection 205 ms (21 %).
Everything else is ≤77 ms per item. Roofline: at the measured A76 vector ceiling of
**2.00 FMLA/cycle** (2.256 GHz, 4 cores = 72.2 GMAC/s — `analysis/minicpm3/prefill/attn6/fmla_bench.c`)
attention is at **62 % of its 306.1 ms roofline** and the projection at **76 % of its 144.1 ms
roofline** (after the f32w lever; it was 61 % before).

## 3. NPU ledger (device work, 932 submits / 2802 tasks)

| group | label | ms/prefill | calls | µs/call | dom |
|---|---|---:|---:|---:|---|
| q_b / absorbed-q | `rockchip_int8_64_12288_2560` | **179.75** | 104 | 1728 | 0 |
| ffn down | `rockchip_int8_64_2560_4096` | 71.05 | 104 | 683 | 0 |
| o_proj | `rockchip_int8_64_2560_2560` | 37.83 | 104 | 364 | 0 |
| ffn up | `rockchip_int8_64_2560_2304` | 34.90 | 104 | 336 | 0 |
| q_b (dom1 mirror) | `ROCKCHIP:1:…12288_2560` | 34.61 | 20 | 1731 | 1 |
| q_a | `rockchip_int8_128_3840_768` | 21.13 | 52 | 406 | 0 |
| gate | `rockchip_int8_64_768_2560` | 17.92 | 104 | 172 | 0 |
| kv_a | `rockchip_int8_64_512_2560` | 14.18 | 104 | 136 | 0 |
| kv_a (2) | `rockchip_int8_64_288_2560` | 11.72 | 104 | 113 | 0 |
| dom1 mirrors + lm_head tail + q_a | `ROCKCHIP:1:…` | 39.0 | 134 | | 1 |
| **NPU total** | | **470.3** | 934 | | |

Domain split **dom0 388.5 / dom1 81.9 ms**, both serialised into the wall (blocking submits) ⇒
NPU phase = 31.2 % of prefill. Copies add **42.0 ms** (780 + 154 D2H, 416 + 84 H2D).

**Reconciliation** — CPU 982.5 + NPU 470.3 + copies 42.0 = **1494.8 ms** vs measured TTFT
**1505.3 ms** ⇒ only **0.7 % unexplained**. The three ledgers are additive, which is the check
that this is physical cost and not bucket soup.

## 4. Vendor RKLLM prefill — NPU ledger (decoded to the register word)

Source `analysis/minicpm3/rkllm-regs/` (3 trials × 12,890 submit records with `hw_elapse_time`,
plus decoded 40-byte task descriptors and 4.38 M regcmd words).

| phase | submits | per-core NPU busy |
|---|---:|---:|
| dom0 compute | 2,967 (24 × 124 cycles) | **769.3 / 790.7 / 782.4 ms** (cores 1/2/4) |
| dom1 weight-staging helpers | 9,923 (80 × 124 + 3 tail) | 89.1 / 87.8 / 91.8 ms |
| **NPU phase wall** | 12,890 | **≈780 ms**, utilisation **53–55 %** |

124 clean cycles `[dom0 x24 → dom1 x80]`, median cycle **11.31 ms** (dom0 8.44 + dom1 1.90),
matching 62 layers × 2 row-passes. Per-submit `hw_ns`: dom0 median **173.5 µs**, dom1 **23.6 µs**.
The decoded plan is 8 matmuls × 62 layers × 3 cores = 24 single-core chains per layer-chunk, with
A16/C4 surfaces (M=64, rows split 14+50 for k>2048) and n split per core as
{256,256,256} / {96,96,96} / {864,864,832} / {2144,2144,2112}. Every submit is **one single-core
ioctl** (`core_mask` ∈ {0x1,0x2,0x4}, never combined) — structurally worse than oNPU's one
ioctl / three tasks, which is why our NPU phase is 470 ms against their 780.

## 5. Vendor RKLLM prefill — CPU ledger: a single number, and that is the point

| term | value | how obtained |
|---|---:|---|
| runner wall | 1468.0 / 1446.1 / 1495.5 ms | the three trials |
| outside-submit host | 12.1–31.8 ms | JSONL span vs wall |
| **host remainder** | **≈688 ms** | wall − mean per-core NPU busy |
| per-kernel host breakdown | **NONE** | never captured |
| per-thread / instruction / array trace | **NONE** | never captured |

The vendor CPU side for MiniCPM3 prefill was never decomposed beyond the scalar residual. (For
ChatGLM **decode** we did get a CPU sample split — 167.41 core-ms/token, of which 70.6 % is
`libgomp` barrier spin, 21.1 % librkllmrt — but that is a different model and phase and does not
transfer. See [chatglm.md](chatglm.md).)

## 6. The two ledgers side by side — the verdict

| | oNPU (7 bit-exact levers) | RKLLM (vendor) | delta |
|---|---:|---:|---:|
| NPU phase | **470.3 ms** | **≈780 ms** | **oNPU −310 ms (better)** |
| host phase | **982.5 ms** | **≈688 ms** (residual only) | **oNPU +295 ms (worse)** |
| wall | **1505.3 ms** (soak median 1500.7) | **1468.0** (soak median 1410.8) | **+37…+95 ms** |

The prefill gap is **exactly one trade, not a replay failure**: the vendor spends +310 ms of NPU
time to save ~295 ms of host time by running MLA attention QK+PV as **FP16 CNA matmuls** (softmax
stays on the CPU). oNPU computes that attention in exact FP32 on the CPU.

That lever was implemented and measured: `ONPU_ATTN_FP16_NPU=1` gave prefill **1305.4 ms median
vs in-session RKLLM 1462.5** — a genuine **−157 ms win** — and is **CUT for quality**: 4 distinct
tokens/128 with a period-1 attractor against RKLLM's coherent 36, reproduced twice, a
block-0-exact hybrid still degenerates, cause certified as systematic FP16-rounding accumulation
over 62 layers (`analysis/minicpm3/prefill/attn-npu/wiring/gate/debug/FINAL_VERDICT_task26.md`).

**So a prefill win requires a numerics change that fails competitor parity.** That is the
boundary of the W8A8/bit-exact basis this benchmark is defined on, not a gap in effort.

---

## 7. The seven bit-exact levers (all default-OFF, all ids 64/64)

| # | lever | env | measured |
|---|---|---|---|
| 1 | row-fold + value-row-major + row-paired attention | `ONPU_INT8_ROW_FOLD` `ONPU_MLA_VALUE_ROWMAJOR` `ONPU_MLA_ATTN_ROWS=2` (`+ONPU_MLA_HEAD_BLOCK=4`) | 1773.2 → 1576.8 ms (−196) |
| 2 | quantize share | `ONPU_PREFILL_QUANT_SHARE` | −14 ms (quantize 562 → 438 calls) |
| 3 | FFN residual fold (SwiGLU-pack route) | `ONPU_PREFILL_RESIDUAL_FUSE` | −43.7 ms in one window, **−6 ms at paired median** ⇒ single-window A/Bs overstate |
| 4 | residual fold joins the parked pool | `@shared_program` on `_dequant_residual` | offline −113.8 ms/62 blocks, BITDIFF 0 |
| 5 | MLA projection k-pair kernel | `ONPU_MLA_PROJ_KPAIR` | **−25.0 ms ABBA** (label −21.7), 63 → 62 %/76 % roofline depends on tile |
| 6 | **FP32-prepacked projection weights** | `ONPU_MLA_PROJ_F32W` | label **236.1 → 204.9 ms (−31.2)**, wall **−23.2 ms** adjacent pair, uint32-identical ⇒ 76 % of roofline |
| 7 | (bundle) b1+b2+b4 combined arm | — | 1562.6 ms TTFT, ids 64/64 |

Bundles: `analysis/minicpm3/prefill/bit-exact-b1`, `-b2`, `-b3`, `-b4`, `l1-proj-kpair`,
`proj-f32w` (+ `f32w-hw` hardware A/B). Trees: `/home/orangepi/tg-exp-h1` (5 levers),
`tg-exp-h4` (soak-v4 config), `tg-exp-h5` (+ f32w).

**Honest caveat on lever 3 and 6:** the FFN fold's −43.7 ms came from a single-window A/B but the
paired medians moved only −6 ms (soak v2 1552.6 → soak v3 1546.8) — single-window A/Bs of ~40 ms
on this box are not trustworthy. The f32w hardware A/B is also incomplete: its fourth arm stalled
(109.9 s warmup, 2448 ms, decode 4.15 tok/s = whole-machine stall) and is void with evidence, so
only the adjacent pair counts and a fresh pair is required before it enters a soak.

## 8. Closed levers — measured negatives, do not retry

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

## 9. Where a win would have to come from (arithmetic, measured)

At the measured 2.00-FMLA/cycle ceiling the two dominant kernels hold:

| kernel | measured | 100 % roofline | headroom |
|---|---:|---:|---:|
| MLA projection (124 calls) | **204.9 ms** (f32w) | 144.1 ms | **60.8 ms** |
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

## 10. Evidence index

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
