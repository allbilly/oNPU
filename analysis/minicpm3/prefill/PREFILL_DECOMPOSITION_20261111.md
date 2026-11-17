# MiniCPM3-4B prefill — historical oNPU decomposition (2026-11-11)

**Historical oNPU profile; not a valid cross-engine phase comparison.** Its oNPU labels come from
`arms/F32W-ON/profile.jsonl` (`ONPU_REPLAY_PROFILE=1`, 4 trials, prefill line = the one with
`submits=932`). The old vendor host residual and role-by-role timing allocation are not supported by
the trace boundaries. Use `PREFILL_TABLE_CPU_NPU.md` for the re-derived vendor measurements and
`FINAL_SPEED_VERDICT.md` for the shipped-build timing result.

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

Reading: the two named kernels total **676.09 ms**, or **68.8 %** of this historical oNPU CPU-label
total: fused attention (471.15 ms) and MLA projection (204.94 ms). The remaining CPU labels total
**306.41 ms** (`982.5 − 471.15 − 204.94`); the separately reported copy ledger is **42.04 ms**.
The former roofline-relative efficiency claims are removed: the displayed model floors do not
support those percentages, and they are not a current savings budget.

## 2. oNPU prefill — NPU ledger (profile counter: 932 submits / 2802 tasks)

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
| **NPU total** | | **470.3** | 934 captured NPU label calls | | |

Domain split: **dom0 388.5 ms, dom1 81.9 ms**. Both are serialised into the same wall (blocking
submits), so the NPU phase costs the prefill **470.3 ms** of wall, i.e. 31.2 %.
The profile row records **932 submits / 2,802 tasks**, while `minicpm3-backend.json`'s captured-call
and native-label counters each total **934 NPU calls**. The retained artifacts do not explain the
two-call difference; keep the submit/task and label-call counters distinct.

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

## 5. Vendor trace facts — separate estimators, no host/device reconciliation

The three raw traces each contain 12,890 submit event rows. Trial 2's summary counters disagree with
its event rows; see `rkllm-regs/vendor-timing/VERIFY.md`. Re-derived mean per-core inter-submit gap
sums are **634.359 / 630.002 / 673.973 ms** (mean **646.111 ms**); mean per-core `hw_ns` busy is
**777.483 ms**; mean JSONL span is **1449.062 ms**. Gap sum plus busy estimate leaves
**25.468 ms** unallocated. None of these quantities is a complete vendor host-phase total, and the
gap buckets do not identify individual CPU operations. Derivation and per-trial values:
`PREFILL_TABLE_CPU_NPU.md`.

The decoded plan establishes that the vendor uses NPU matmuls for its attention path, but does not
provide a measured per-operation attention-time allocation. The current exact-FP32 result remains a
loss across five strict-clock cohorts (**+64.7…+183.7 ms**); the experimental FP16-attention timing
win remains unapproved because its output defect is unexplained. See `FINAL_SPEED_VERDICT.md` and
`CACHE_IDENTICAL_CONTRADICTION.md`.

## 6. Disposition of the old forecast

The old host-remainder comparison, class-to-role timing allocation, and combined roofline path are
withdrawn as decision evidence. Rejected: subtracting per-core driver-busy time from a runner wall
does not measure host CPU time. The current profile ledger is in `PREFILL_TABLE_CPU_NPU.md`; no
projected savings are counted as measured or as a current path to parity.

Sources: `arms/F32W-ON/profile.jsonl`, `arms/F32W-OFF/profile.jsonl`,
`rkllm-regs/DISPATCH.md`, `rkllm-regs/vendor-timing/VERIFY.md`,
`rkllm-regs/vendor-timing/vendor_submits_{1,2,3}.jsonl`,
`PREFILL_TABLE_CPU_NPU.md`, `FINAL_SPEED_VERDICT.md`.
