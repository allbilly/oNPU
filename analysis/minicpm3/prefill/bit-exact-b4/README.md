# bit-exact-b4 — residual-fuse round 3: join the parked prefill pool (bit-exact, now a measured win)

Round-3 change over `bit-exact-b2`: **one line** — `@shared_program` on the fused
dequantize+residual-add kernel factory (`_dequant_residual` in
`tinygrad/llm/kernels/rockchip_int8.py`), plus the `site`-gated diagnostic hook
(`ONPU_PREFILL_RESIDUAL_FUSE_SITE`, default empty = inert) already used to bisect the earlier
divergence. `ONPU_PREFILL_RESIDUAL_FUSE` stays default OFF; flag-off behaviour is byte-identical.

## Why this line matters (offline measurement, real emitted C, 4 threads)

The fused kernel already splits rows 4-way and already emitted the same
`pthread_create`-per-call dispatch as the shipped `_dequantize_tiles`; it only lacked
`@shared_program`, so inside the prefill's shared host pool it paid 3 thread creations per call.
`shared_program` is a pure dispatch wrapper (passthrough when no pool scope is active, otherwise it
replaces the create/join tail with parked-worker dispatch; no arithmetic, loop bounds or indices).

Unit = one block covering both sites (2 ffn-part dequantizers + 1 attention dequantizer + the ffn
4-input residual add + the attention 3-input residual add) vs the two fused kernels:

| mode | shipped path | fused | delta | ×62 blocks |
|---|---:|---:|---:|---:|
| serial | 4.9518 ms | 2.7673 ms | −2.1845 | −135.4 ms |
| pthread create-per-call | 2.9131 ms | 0.9573 ms | −1.9557 | −121.3 ms |
| parked pool (production) | 2.5760 ms | 0.7411 ms | **−1.8349** | **−113.8 ms** |

BITDIFF 0 (uint32-identical emitted arithmetic) in every mode for both sites
(`offline-bench.txt` from the harness; per-kernel: dequant(1 part) 0.2930, add_ffn(4-in) 0.9847,
fused(1 part) 0.3045, fused(2 part) 0.4342 ms under the parked pool).

## Hardware evidence (one clock-pinned window, every arm ids 64/64 = recorded reference)

| arm | config | TTFT |
|---|---|---:|
| RFPOOL-A | b1+b2 levers + fold ON | **1567.9 ms** |
| RFPOOL-B | b1+b2 levers, fold OFF (same tree) | 1587.0 ms |
| RFPOOL-C | fold ON + `ONPU_SHARED_HOST_POOL=1` | 1608.8 ms |

Per-label prefill profile confirms the fold fires and does what it should:
`CPU:rockchip_dequantize` **376 → 314 calls** (39.5 → 34.1 ms),
`CPU:E_28toks2A256029` **34.0 → 24.0 ms**, `CPU:rockchip_dequantize_residual_add` 62 calls /
11.4 ms; label sum **1576.6 → 1557.4 ms**. The shared-pool variant is slower in this configuration
(pool spin-up/epilogue costs outweigh the parked dispatch at this granularity), so it stays OFF.

Earlier "fold is a regression" numbers (1640 / 1610 / 1926 ms) are **withdrawn as clock-mismatched**:
the RF-both arm started at NPU 800 MHz / CPU0 1.2 GHz while its baseline stayed at 1 GHz, and the
same profile data showed the fold-on arms with *lower* prefill totals (1687.0 → 1629.5 / 1599.9 ms).

## Contents

- `rockchip_int8.py` — the changed file (diff vs `../bit-exact-b2/files/rockchip_int8.py` is
  `+@shared_program`, the `site` keyword and its default-inert debug hook).
- `test_rockchip_prefill_residual_fuse.py` — the updated suite (253 original lines + 2 new tests:
  the fused source is pool-rewritable; a real `AttentionPool`+`SharedHostPool` run is uint32-equal
  to the unfused reference and the kernel really got pooled).
- `arm-fold-on.json|log`, `arm-fold-off.json|log`, `arm-fold-pool.json` — hardware arm evidence.
- `offline-bench.txt` — the offline timing/BITDIFF table.

CPU tests: 43 passed (`pytest test/runtime/test_rockchip_prefill_residual_fuse.py
test/runtime/test_rockchip_prefill_quant_share.py test/models/test_rockchip_int8_row_fold.py
test/models/test_cpu_mla_value_rowmajor.py test/models/test_cpu_mla_attn_rows.py -x -q -n2`).

Latent fragility (recorded, not changed): the ffn-site registration sits after an early `return`
in `RockchipInt8SplitLinear.npu`'s grouped branch (taken when capacity ≤ 128 with grouped weights);
at the 128-token benchmark capacity == 128 so it registers, but shorter chunks would not fold.
Flag-OFF-equivalent, so it does not affect correctness — noted for the record.
