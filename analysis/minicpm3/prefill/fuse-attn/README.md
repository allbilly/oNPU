# Full MLA attention fusion for prefill (ONPU_MLA_FUSED_ATTN=1) — WIN

qk + exact softmax + weighted value now run in ONE kernel: neither the padded
13 MB score buffer nor the padded probability matrix is materialised. The pv row
math is shared with the reference kernel via the noinline `mla_pv_row4` helper,
so the FP order is identical by construction.

## Bit-exactness gate (hardware)
64/64 `generated_ids` identical to the recorded reference
(`analysis/minicpm3/recorded_reference.json`) - see `ids-64.json`. Decode is
untouched (the fusion requires capacity>1). The CPU-side comparison against
`softmax()` in the test harness uses the generic softmax fallback, so the
hardware 64-id gate is the authoritative check for this path.

## Measured (prefill probe, full lever stack, clocks 1 GHz)
| metric | before | after |
|---|---|---|
| attention labels | qk+softmax 346.5 + pv 292.3 = 638.8 ms | **553.0 ms** (-85.8) |
| TTFT | 1799.5 / 1799.3 ms | **1699.8 / 1712.4 ms** (-5.2%) |
| decode tok/s | 5.98 / 6.03 | 5.98 / 6.03 (unchanged) |

Trajectory: 2407 recorded -> 2300 -> 1911 -> 1850 -> 1799 -> **1706 ms**.
