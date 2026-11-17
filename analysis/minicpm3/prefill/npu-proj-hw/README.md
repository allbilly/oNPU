# NPU MLA-projection prefill lever — first hardware arm (2026-11-11 04:16–04:25)

Tree: `/home/orangepi/tg-exp-rfproj` = five qualified bit-exact levers + the merged
`ONPU_MLA_NPU_PROJECTION_PREFILL=1` patch (ABI-9 row-major grouped FP16, decode stays on CPU).
Same-tree control arm differs only by that one flag.

| arm | TTFT (measured trial) | prefill submit-event counter / task count | ids vs reference |
|---|---:|---|---|
| RFCOMBINED-CTRL (five levers, no NPU projection) | **1565.1 ms** | 932 / 2802 | **64/64 identical** |
| RFCOMBINED (+ NPU projection) | **1568.5 ms** | 1056 / 7762 | **differ**: `[59320,0,1345,13361,2406,1377,1358,59320,…]` vs ref `[59320,0,1345,28191,1377,1358,2017,…]` |

## Label-level accounting (prefill profile of the same arms)

| label | control | +NPU projection | delta |
|---|---:|---:|---:|
| `CPU:rockchip_cpu_mla_projection` | 258.0 ms / 124 | **0** | **−258.0** |
| `CPU:E_40_128_64_4` | 27.1 | 54.2 | **+27.1** |
| `CPU:E_128_40_16_4` (new) | 0 | 41.0 | **+41.0** |
| `ROCKCHIP:rockchip_grouped_40_128_256_64_3_row` (new) | 0 | 62.1 | **+62.1** |
| `ROCKCHIP:rockchip_grouped_40_128_64_256_3_row` (new) | 0 | 49.5 | **+49.5** |
| `COPY:ROCKCHIP->CPU` | 30.3 / 780 | 54.4 / 869 | +24.1 |
| `COPY:CPU->ROCKCHIP` | 6.5 / 416 | 33.1 / 521 | +26.6 |
| `CPU:rockchip_cpu_mla_fused_attn` | 465.3 | 472.8 | +7.5 (noise) |
| label sum | 1555 | 1558 | **+3** |

**The predicted −163.5 ms did not materialise; the arm is net-neutral (+3.4 ms TTFT).** Two of the
three cost terms were badly under-estimated by the offline analysis:

1. **Grouped NPU matmuls cost 111.6 ms for 124 calls (0.9 ms/call) — predicted 26 ms.** Implied
   effective weight-streaming rate is only ~2.9 GB/s for the 2.6 MB of weights per call, i.e. the
   grouped op is **task/latency-bound, not bandwidth-bound**: 40 groups × 1 task each = 40 tasks per
   call, +4960 tasks/prefill, and the fp16 tile is k=64 (query) and k=256 (value) — tiny k means
   each task's A16/C4 chain is short and the per-task fixed cost dominates.
2. **The fp32→fp16 pack is not the 53.3 ms measured offline**: `E_40_128_64_4` doubled to 54.2 ms
   and a new `E_128_40_16_4` cost 41.0 ms appeared, i.e. ~95 ms of pack/layout work instead of 53.

## Verdict

- **Not a bit-exact lever**: the ids differ (token 3 first divergence, same failure shape as the
  earlier block-0-FP16 arm). Under the project's numerics-basis rule this lever can only be claimed
  after the competitor-parity protocol, and it is not interchangeable with the bit-exact set.
- **Not currently worth a soak**: as-built it is net-neutral. To make it competitive it needs the
  grouped matmul to stop being task-bound (fewer, larger tasks — e.g. 2 tasks/call instead of 40, or
  a k-merged layout) and the pack to stay at its offline 53 ms. That is a further implementation
  round, not a measurement round.
- The patch itself is sound (CPU tests, offline probes, placement/phase routing all verified); the
  loss is in the grouped-matmul task granularity and the pack materialisation.

Files: `ctrl.json`, `proj.json` (full arm reports with `source_sha256`, clocks, ids), `ctrl.log`,
`proj.log` (exact env + command). Profile JSONL for both arms lives in `../arms/RFCOMBINED*/`.
