# MiniCPM3-4B prefill — CPU and NPU decomposition tables (2026-11-11, chatglm.md format)

Two ledgers, both measured, both reconciled against the same wall clock, in the shape used in
`~/oNPU/chatglm.md` §"RKLLM logical-GEMM dump". oNPU side comes from
`arms/F32W-ON/profile.jsonl` (`ONPU_REPLAY_PROFILE=1`, 4 trials, prefill line = the one with
`submits=932`); vendor side from `~/oNPU/analysis/minicpm3/rkllm-regs/vendor-timing/`
(3 × 12,890 ioctl records with `hw_elapse_time`) and `rkllm-regs/DISPATCH.md` (decoded task/regcmd
BOs). Every number is trace-measured; derived figures are marked EST.

Reference wall for both ledgers: **oNPU TTFT 1505.3 ms** (`F32W-ON`, all 7 bit-exact levers incl.
`ONPU_MLA_PROJ_F32W=1`, ids 64/64); **RKLLM prefill 1468.0 / 1446.1 / 1495.5 ms** (3 trials,
`vendor-timing/VERIFY.md` §2), soak v4 median **1410.8**.

---

## 1. oNPU prefill — CPU ledger (host work, 62 blocks)

All labels are `CPU:` (host kernels on the 4 A76 cores) unless stated. "calls" is the per-prefill
count. Sum is the label total; it is additive with the NPU and copy ledgers to ≈ wall.

| group | label | ms/prefill | calls | µs/call | share of host |
|---|---|---:|---:|---:|---:|
| **attention (fused)** | `rockchip_cpu_mla_fused_attn` | **471.15** | 62 | 7599 | 48.0 % |
| **projection** | `rockchip_cpu_mla_projection` | **204.94** | 124 | 1653 | 20.9 % |
| FFN pack | `rockchip_int8_swiglu_pack` | **77.44** | 62 | 1249 | 7.9 % |
| quantize | `rockchip_quantize` | 46.42 | 438 | 106 | 4.7 % |
| residual fold | `rockchip_dequantize_residual_add` | 32.99 | 124 | 266 | 3.4 % |
| layout/reshape | `E_128_640_4` | 29.85 | 310 | 96 | 3.0 % |
| projection companion | `E_40_128_64_4` | 27.07 | 62 | 437 | 2.8 % |
| rmsnorm | `rockchip_cpu_rmsnorm` | 16.49 | 125 | 132 | 1.7 % |
| MLA query head | `rockchip_mla_query_head_entry` | 14.14 | 62 | 228 | 1.4 % |
| dequantize | `rockchip_dequantize` | 13.96 | 190 | 73 | 1.4 % |
| ffn residual (unfolded rest) | `E_28toks2A256029` | 11.80 | 123 | 96 | 1.2 % |
| layout | `E_32_256_4_3`, `E_128_960_4` | 19.28 | 124 | 155 | 2.0 % |
| token staging | `r_toks_192_4`, `r_toks_64_4`, `E_toks_*` | 11.6 | | | 1.2 % |
| packing | `E_40960_4` | 5.15 | 124 | 42 | 0.5 % |
| argmax / misc | `gpt2_argmax`, `E_16_4`, `E`, `E_640_4` | 0.19 | | | 0.0 % |
| **host total** | | **982.5** | 2865 | | **100 %** |

Reading: **two kernels are 69 % of all host work** — fused attention (471, 48 %) and the MLA
projection (205, 21 %). After tonight's FP32-weight lever the projection is 204.94 ms = **76 % of
its 144.1 ms roofline**; attention is 471 ms = **33 % of its 289 ms attainable floor** (see the correction note). Everything
else (pack, quantize, residual, layout, copies) totals 277 ms and has no ≥30 ms single item.

## 2. oNPU prefill — NPU ledger (device work, 932 submits / 2802 tasks)

| group | label | ms/prefill | calls | µs/call | dom |
|---|---|---:|---:|---:|---|
| q_b / absorbed-q (largest) | `rockchip_int8_64_12288_2560` | **179.75** | 104 | 1728 | 0 |
| ffn down | `rockchip_int8_64_2560_4096` | 71.05 | 104 | 683 | 0 |
| o_proj | `rockchip_int8_64_2560_2560` | 37.83 | 104 | 364 | 0 |
| ffn up | `rockchip_int8_64_2560_2304` | 34.90 | 104 | 336 | 0 |
| q_b (domain 1 copy) | `ROCKCHIP:1:rockchip_int8_64_12288_2560` | 34.61 | 20 | 1731 | 1 |
| q_a | `rockchip_int8_128_3840_768` | 21.13 | 52 | 406 | 0 |
| gate | `rockchip_int8_64_768_2560` | 17.92 | 104 | 172 | 0 |
| kv_a | `rockchip_int8_64_512_2560` | 14.18 | 104 | 136 | 0 |
| kv_a (2) | `rockchip_int8_64_288_2560` | 11.72 | 104 | 113 | 0 |
| dom1 mirrors of down/o/up/gate/kv_a | `ROCKCHIP:1:…` | 28.9 | 100 | 289 | 1 |
| dom1 lm_head tail | `ROCKCHIP:1:rockchip_int8_1_24384_2560` | 5.93 | 3 | 1977 | 1 |
| dom1 q_a | `ROCKCHIP:1:rockchip_int8_128_3840_768` | 4.12 | 10 | 412 | 1 |
| head entry | `ROCKCHIP:1:rockchip_int8_1_320_2560` | 0.05 | 1 | 50 | 1 |
| **NPU total** | | **470.3** | 934 | | |

Domain split: **dom0 388.5 ms, dom1 81.9 ms**. Both are serialised into the same wall (blocking
submits), so the NPU phase costs the prefill **470.3 ms** of wall, i.e. 31.2 %.

## 3. oNPU prefill — copies

| direction | ms | calls |
|---|---:|---:|
| `COPY:ROCKCHIP->CPU` | 25.21 | 780 |
| `COPY:CPU->ROCKCHIP` | 8.08 | 416 |
| `COPY:ROCKCHIP:1->CPU` | 7.19 | 154 |
| `COPY:CPU->ROCKCHIP:1` | 1.56 | 84 |
| **copy total** | **42.04** | 1434 |

## 4. oNPU wall reconciliation (does the ledger explain the wall?)

| ledger | ms | share |
|---|---:|---:|
| CPU host | 982.5 | |
| NPU device | 470.3 | |
| copies | 42.0 | |
| **label sum** | **1494.9** | 100 % |
| **measured TTFT** | **1505.3** | |
| unexplained (scheduler/JIT staging/oracle) | **10.4** | 0.7 % |

The three ledgers are additive to within 0.7 %, which is the strongest check that this is a
*decomposition of physical cost* and not a bucket soup. (For contrast, the old 4-bucket rendering
that `chatglm.md` §"Real copy cost" warns about mixed NPU and CPU kernels into "copies"/"residual";
this table does not.)

---

## 5. Vendor RKLLM prefill — NPU ledger (from the decoded BO capture)

Source: `rkllm-regs/DISPATCH.md` §2–§3 + `vendor-timing/VERIFY.md` §2–§4. 12,890 submits per trial
= 124 cycles × [24 dom0 + 80 dom1]; 8 matmuls × 62 layers × 2 row-passes.

| layer-chunk phase | submit shape | submits/prefill | per-core NPU busy (total) |
|---|---|---:|---:|
| dom0 (compute) | 24 per cycle × 124 = 2,976 (2,967 captured) | 2,967 | **769.3 / 790.7 / 782.4 ms** per core (core1/2/4) |
| dom1 (weight-staging helpers) | 80 per cycle × 124 = 9,920 (+3 tail) | 9,923 | 89.1 / 87.8 / 91.8 ms per core |
| **vendor NPU phase (wall)** | 3 cores in parallel | 12,890 | **≈ 780 ms** (max per-core busy) |

Structure: **124 clean cycles** of `[dom0 x24 → dom1 x80]`, median cycle 11.31 ms (dom0 part
8.44, dom1 part 1.90), matching 62 layers × 2 row-passes of 64 rows. `hw_ns` per submit: dom0
median **173.5 µs**, dom1 median **23.6 µs**. Utilization **53–55 %**, i.e. the vendor NPU is idle
~45 % of its own prefill and its slowest per-core stream bounds the phase.

Decoded per-layer plan (8 matmuls × 3 cores = 24 chains): surface M=64 for k>2048 (rows split
14+50 inside a 2-task chain), M=256 for k=768/256; n split across cores as
{256,256,256} / {96,96,96} / {864,864,832} / {2144,2144,2112}. Every submit is **one single-core
ioctl** (`core_mask` ∈ {0x1,0x2,0x4}, never combined) — structurally worse than oNPU's
1-ioctl/3-task form, which is why oNPU's NPU phase is 470 ms against their 780.

## 6. Vendor RKLLM prefill — CPU ledger

**This ledger is nearly empty, and that is the whole answer to "did we dump it".**

| term | value | how it was obtained |
|---|---:|---|
| runner wall | 1468.0 / 1446.1 / 1495.5 ms | the three trials |
| outside-submit host | 12.1–31.8 ms | JSONL span vs wall |
| **host remainder** | **~644–712 ms** (≡ ~688 ms) | wall − mean per-core NPU busy |
| per-kernel host breakdown | **NONE** | not captured |
| per-thread host breakdown | **NONE** | not captured |
| host instruction/array trace | **NONE** | not captured |

What we *did* capture on the CPU side of the vendor: an OpenMP/spin split for **ChatGLM decode**
(`chatglm.md`: 167.41 core-ms/token, 70.6 % `libgomp` barrier spin, 21.1 % librkllmrt) — but that
is a different model and phase, and it does **not** transfer to MiniCPM3 prefill. For MiniCPM3
prefill the vendor CPU side is a **single scalar residual**: ~688 ms.

## 7. The two ledgers side by side — the actual verdict

| | oNPU (7 bit-exact levers) | RKLLM (vendor) | delta |
|---|---:|---:|---:|
| NPU phase | **470.3 ms** | **≈780 ms** | **oNPU −310 ms (better)** |
| host phase | **982.5 ms** | **≈688 ms** (residual only) | **oNPU +295 ms (worse)** |
| copies | 42.0 | included in residual | — |
| wall | 1505.3 | 1468.0 (soak median 1410.8) | **+37…+95 ms** |

The decomposition says the prefill gap is **exactly one trade**: the vendor spends +310 ms of NPU
time to save ~295 ms of host time by running MLA attention QK+PV as **FP16 CNA matmuls**, and its
softmax on the CPU. oNPU computes that attention in exact FP32 on the CPU instead. That lever
measured **1305.4 ms median vs 1462.5** — a −157 ms win — and is **CUT** for quality (4 distinct
tokens/128, period-1 attractor; `attn-npu/wiring/gate/debug/FINAL_VERDICT_task26.md`).

So: NPU ledger = dumped to registers and replayed (and we beat it). CPU ledger for the vendor =
a single number, because the capture hooks the **ioctl boundary**, not the vendor's compute. To
decompose their 688 ms we would need an LD_PRELOAD/perf capture *inside* librknnrt's host phase
(openable, but it would still only tell us **which** work they do — and we already know: FP16
attention on the NPU plus their CPU softmax). Replaying it means adopting their numerics.

## 8. What this decomposition implies for the forward plan

- Our host side is 982.5 ms with **two kernels at 69 %**: attention 471 (33 % of its floor — corrected) and
  projection 205 (76 % after tonight's f32w lever). Everything else is ≤77 ms per item.
- Their host side is 688 ms and *contains no attention at all* (it is on the NPU).
- Therefore **bit-exact parity is bounded by removing ~295 ms of host work that structurally
  cannot be removed** without moving attention to the NPU (numerics change).
- The residual arithmetic: projection at 100 % roofline saves another 60.8 ms (204.9 → 144.1),
  giving ~1444 ms ≈ parity with RKLLM's *median*, still behind its 1410 best. Attention at 100 %
  would be needed for a real win, and no measured attempt has moved it below 62 % of its floor.

> **CORRECTION (2026-11-11 late):** the attention efficiency figure in this document (62 % of a
> 306.1 ms roofline) used the **non-causal** MAC count. The kernel is causal-bounded: true work is
> 179.65 MMAC/call, so it runs at **33 % of its attainable floor (289 ms)** and holds **178.6 ms**
> of headroom. See `roofline-correction/README.md` and `PREFILL_FORECAST_CORRECTED.md`.

Sources: `arms/F32W-ON/profile.jsonl`, `arms/F32W-OFF/profile.jsonl`,
`~/oNPU/analysis/minicpm3/rkllm-regs/{DISPATCH.md,vendor-timing/VERIFY.md,vendor-timing/*.jsonl}`,
`../ROOFLINE_ACCOUNTING.md`, `../soak4-prefill-paired-20261111-065048/README.md`.
