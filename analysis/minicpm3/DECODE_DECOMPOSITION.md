# MiniCPM3-4B decode decomposition (from the recorded decode capture)

Source profile: `/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs/prof-minicpm-prefill/profile.jsonl`
(contains 122 decode replay tokens at submits=438 despite the directory name; Nov-6 tree,
q-split-era code). Re-analysed by `analyze_profile.py` (CPU only); full JSON in
`prof-minicpm-prefill-analysis.json`. This is the model-specific counterpart of the
ChatGLM3 decomposition in `~/oNPU/analysis/stream_diag/`.

## Headline table

| quantity | measured | note |
|---|---:|---|
| submits/token | **438** | 62 blocks x 7 + 4 head submits |
| tasks/token | 1314 | 3.000 tasks/submit (all 3-core matmuls) |
| replay calls/token | 3870 | NPU 438 + host/copies rest |
| **IOMMU domain switches/token** | **44** (43 internal + 1 token wrap) | runs 0,1,0,1,...; 310 submits in domain 0, 128 in domain 1 |
| NPU label total | 138.43 ms | 79.5% of labels |
| CPU label total | 35.09 ms | dominated by CPU MLA |
| COPY total | 0.71 ms | **876 copies/token** (438 uploads + 438 downloads; corrected 2026-11-10 by copy-trim — the four COPY labels total 310+310+128+128 = 876 calls/token, the 0.71 ms stands; see `COPY_CENSUS.md`) |
| label total | 174.24 ms | matches the recorded 174.22 |
| clean wall (recorded) | 185.86 ms | 1000/5.381 tok/s |
| **wall minus labels (recorded)** | **11.62 ms** | outside the replay; harness/valid/JIT/model.generate |

## Per-block NPU submit order (7 per block, verified adjacent/host boundaries)

`768_2560` -> `288_2560` -> [CPU dequant/quant + copies] -> `3840_768` -> [CPU MLA: projection,
qk, softmax, pv] -> `2560_2560` -> [CPU dequant/quant] -> `12800_2560` -> [CPU swiglu pack +
quant] -> `2560_4096` -> `2560_2304`

Two **adjacent same-domain NPU pairs per block** (no host call between them):
`[768_2560, 288_2560]` and `[2560_4096, 2560_2304]`; the rest are separated by real host work.
Head of the token: 4 adjacent same-domain submits `[320_2560, 24384_2560, 24384_2560, 24384_2560]`.

Merge census (`merge_candidates` in the JSON): 311 adjacent NPU runs, sizes {1:186, 2:124, 4:1}
-> **126 merge groups** at ONPU_MERGE_SUBMITS=2 -> predicted **438 -> 312 submits/token**
(-126 ioctls). At the measured 23-36 us per removed submit this is **-2.9 .. -4.5 ms/token**
(-4.36 ms at the fitted 34.6 us/submit). All merged pairs are plain INT8 m=1 3-task plans, the
same primitive already hardware-proven on ChatGLM (differing geometries are fine).

## Block-order lever (ONPU_BLOCK_DOMAIN_ORDER)

The recorded placement splits the 3.99 GB of packed weights over two IOMMU domains and the
execution order alternates domains every ~10 submits -> 44 switches/token. The block-major
placement patch (same one that removed 107/111 switches on ChatGLM) applies to this model's
recipe as-is (`fused_groups=62`, `share_projection_weights=true`, standalone `RockchipLinear`
members present), expected **44 -> ~3 switches/token**. At the ChatGLM-measured effective
~23 us/switch that is **~0.9-1.0 ms/token**.

## Host budget (largest single block)

| CPU label | ms/token |
|---|---:|
| `CPU:rockchip_cpu_mla_pv` | 9.500 |
| `CPU:rockchip_cpu_mla_qk` | 9.492 |
| `CPU:rockchip_cpu_mla_projection` | 7.315 |
| `CPU:rockchip_int8_swiglu_pack` | 3.207 |
| `CPU:E_640_4` | 1.276 |
| `CPU:rockchip_quantize` | 1.011 |
| `CPU:rockchip_cpu_mla_softmax` | 0.893 |
| `CPU:E_40_9_16_2` | 0.743 |
| `CPU:rockchip_dequantize` | 0.642 |
| `CPU:r_640_4` | 0.311 |
| `CPU:E_192_4` | 0.228 |
| `CPU:E_9_16_2` | 0.143 |

CPU MLA = qk 9.49 + pv 9.50 + projection 7.31 + softmax 0.89 = **27.19 ms**, matching the
recorded 27.17. Owned by host-attn (task-13). The 11.6 ms wall-minus-labels is owned by
jit-trim (task-14); this analysis only feeds it (`6.27 ms` gap in
the profiled warmup trial, profile overhead included).

## Expected effect of the model-agnostic levers (bit-exact)

| arm | change | expected |
|---|---|---:|
| `ONPU_MERGE_SUBMITS=2` | 438 -> 312 submits | -2.9 .. -4.5 ms |
| `ONPU_BLOCK_DOMAIN_ORDER=1` | 44 -> ~3 domain switches | -0.8 .. -1.2 ms |
| `ONPU_REPLAY_FAST_VALID=1` | skip the replay guard walk | -0.3 .. -0.9 ms (scales with 438 plans) |
| all three | | **-4.0 .. -6.6 ms** -> ~179-182 ms, 5.50-5.58 tok/s (from 185.9 / 5.38) |

Still needed beyond these: CPU MLA (27.2 ms, host-attn) and the harness gap (11.6 ms, jit-trim).
