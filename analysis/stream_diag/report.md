# stream-diag: NPU streaming / submit model, re-derived from artifacts

Artifact: `per_kernel_model.json` (regenerate: `/home/orangepi/tinygrad/.venv/bin/python
/home/orangepi/tg-exp-stream/scripts/analyze_profile_stream.py --arm narrow_cbuf --arm base`).
Source: `/home/orangepi/oNPU/analysis/arms_cbuf/20261109-202029/r[1-4]-narrow_cbuf/*.profile.jsonl`,
988 clean decoded-token deltas (prefill replay lines excluded). `narrow_cbuf` = shipped
configuration. No NPU was run by this analysis.

## 1. Per-submit counters (measured, exact)

- **171 submits/token**, **513 tasks/token**, **3.000 tasks per submit** in every
  artifact. `submits` = blocking PC ioctls (`stats[0]++` once per plan ioctl,
  `stats[1]+=plan.tasks`): `tinygrad/llm/kernels/rockchip_replay.py:631-637`.
- Unprofiled shipped soak-v13: `decode_submits = 10773` over 63 decode steps = **171.0**.
- Composition: 28 layers x 6 submits (qkv 4608, attn_out 4096, gate+up 24576,
  gate+up tail 2816, grouped ffn_down, ffn_down tail 1536) = 168, + lm_head
  (15872 + 2x24576) = **171**.
- Every submit is one ioctl carrying exactly 3 tasks, one per core:
  `_matmul_parts` (`ops_rockchip.py:97-103`), `RockchipMatmul.prepare`
  (`ops_rockchip.py:180-181,202,218-226`), submit `task_number=self.tasks` at
  `ops_rockchip.py:249-254`. A 3-group `RockchipGroupedMatmul` call is also one
  ioctl with 3 tasks (`active=3 if cores==3 and groups>=3`, `ops_rockchip.py:352-370`).

**Verdict on the "merge the 3 n-parts" lever: REFUTED. 0.00 ms.** The 3 n-parts
are already 3 tasks inside one blocking ioctl; a grouped 3-group call has the same
1 ioctl / 3 tasks. Neither submit nor task count can change, so the fitted
fixed-cost term cannot change. (If they had been 3 submits, merging would be worth
114 x 34.6 us = 3.94 ms, not the ~1.4 ms claimed; the current per-submit fixed cost
is 34.6 us, not 5.25 us.)

## 2. Per-kernel table (shipped `narrow_cbuf`, ms per decoded token)

| label | calls | MB/call | ms/token | us/call | GB/s |
|---|---:|---:|---:|---:|---:|
| `ROCKCHIP:rockchip_int8_1_24576_4096` | 24 | 100.663 | 76.307 | 3179.4 | 31.66 |
| `ROCKCHIP:1:rockchip_grouped_int8_3_1_4096_4096_3` | 22 | 50.332 | 35.670 | 1621.4 | 31.04 |
| `ROCKCHIP:rockchip_int8_1_4608_4096` | 25 | 18.874 | 15.937 | 637.5 | 29.61 |
| `ROCKCHIP:1:rockchip_int8_1_24576_4096` | 4 | 100.663 | 12.765 | 3191.2 | 31.54 |
| `ROCKCHIP:1:rockchip_int8_1_4096_4096` | 21 | 16.777 | 11.930 | 568.1 | 29.53 |
| `ROCKCHIP:2:rockchip_grouped_int8_3_1_4096_4096_3` | 6 | 50.332 | 9.710 | 1618.4 | 31.10 |
| `ROCKCHIP:rockchip_int8_1_2816_4096` | 24 | 11.534 | 9.224 | 384.3 | 30.01 |
| `ROCKCHIP:2:rockchip_int8_1_24576_4096` | 2 | 100.663 | 6.314 | 3156.9 | 31.89 |
| `ROCKCHIP:1:rockchip_int8_1_4096_1536` | 22 | 6.291 | 4.764 | 216.6 | 29.05 |
| `ROCKCHIP:2:rockchip_int8_1_4096_4096` | 7 | 16.777 | 3.967 | 566.7 | 29.61 |
| `ROCKCHIP:2:rockchip_int8_1_15872_4096` | 1 | 65.012 | 2.045 | 2045.1 | 31.79 |
| `ROCKCHIP:1:rockchip_int8_1_4608_4096` | 3 | 18.874 | 1.918 | 639.4 | 29.52 |
| `ROCKCHIP:1:rockchip_int8_1_2816_4096` | 4 | 11.534 | 1.538 | 384.4 | 30.01 |
| `ROCKCHIP:2:rockchip_int8_1_4096_1536` | 6 | 6.291 | 1.299 | 216.5 | 29.06 |
| **ROCKCHIP total** | **171** | **35.039** | **193.389** | | **30.97** |

## 3. Fixed-cost model

`ms_per_submit = 0.034573 + 0.031224 * MB_per_submit`
(a = **34.57 us per ioctl**, asymptote **32.03 GB/s**,
R^2 = **0.99985**, 14 rows, 6.29-100.66 MB/submit). Weighted total predicted =
192.991 ms vs measured 193.389 ms.
An `a = 5.25 us` fit is rejected: small submits come out +5.7..+6.2% low systematically.
Per-submit and per-task fixed cost cannot be separated from these artifacts because
tasks/submit is always exactly 3; either way, the n-part merge changes neither number.

## 4. Additivity / budget

| component | ms/token | source |
|---|---:|---|
| ROCKCHIP submits (blocking ioctls) | **193.39** | profile label deltas, additive (each label is a blocking ioctl: `rockchip_replay.py:495-506`) |
| CPU kernels inside replay | 6.08 | same |
| ROCKCHIP<->CPU copies | 0.84 | same |
| outside replay (Python/ctypes/JIT path) | ~1.26 | soak-v13 wall 201.57 - 200.31 (cross-run estimate) |
| **wall** | **201.57** | soak-v13 (unprofiled) |

The labels are not inflated by parallel 3-core tasks: if they summed per task the
NPU total would be ~64.5 ms and stream 5.99 GB at 93 GB/s, above the 33.79 GB/s bus.
Per-token NPU sums: mean 193.39, sd 2.15, p10 192.51,
p90 194.09 ms. Slow tokens are LOCALIZED stalls (e.g. one grouped call
+35%), not uniform slowdowns, i.e. not global 800 MHz windows; mean excess over the
per-token median is ~0.57 ms/token.

## 5. Ranked remaining levers (after the n-part merge null)

1. **Adjacent-submit merge** (implemented behind `ONPU_MERGE_SUBMITS`): 28 gate+up
   pairs + 28 ffn_down pairs + 1 lm_head triple = **58 fewer ioctls = -1.33..-1.74 ms**
   at the measured 23-30 us per removed submit. Bit-exact; see
   `/home/orangepi/tg-exp-stream/tinygrad/llm/kernels/rockchip_replay.py`
   (`build_merged_submit`) and `test/stream/test_merge_submits.py`.
2. In-replay host kernels: 6.08 ms CPU + 0.84 copies (owned by host-attn/host-fuse).
3. ~1.26 ms/token outside the replay (unowned; one instrumented run can split it).
4. 0.57 ms/token submit stalls (needs devfreq sampling; probe_decode samples already).
5. NPU asymptote 32.03 vs 33.79 GB/s bus ceiling: no known mechanism (SDK A16/C4
   recipe is register-identical and measured null).
