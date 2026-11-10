# Fused MLA query split (ONPU_MLA_FUSED_QUERY=1) — WIN

One kernel reads the q_b projection output (rows x 3840 = 40 heads x 96) and
writes the padded head-major q_nope (40,capacity,64) plus the RoPE-rotated q_rope
(40,capacity,32). It replaces three graph ops: the reshape/transpose layout copy,
the q_nope pad copy (`capacity_input`) and the two rope elementwise kernels. The
rotation reproduces the reference expression order
(x1*cos - x2*sin, x2*cos + x1*sin); the pad zeros match the pad_to contract.

## Exactness
- CPU: uint32 equality of BOTH outputs vs the reference path (maxdiff 0.0) at
  rows=16, heads=40, width 288 geometry.
- Hardware: 64/64 generated ids identical to the recorded reference
  (`ids-64.json`).

## Measured (prefill probe, full lever stack, clocks 1 GHz)
| metric | before | after |
|---|---|---|
| TTFT | 1699.8 / 1712.4 ms | **1683.9 / 1685.1 ms** |
| decode tok/s | 6.02 / 6.06 | 6.02 / 6.06 (unchanged) |

Trajectory: 2407 recorded -> 2300 -> 1911 -> 1850 -> 1799 -> 1706 -> **1684 ms**.
