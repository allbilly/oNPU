# MLA head-blocked decode kernels (ONPU_MLA_HEAD_BLOCK=4)

## Why
MiniCPM3-4B decode spends 27.2 ms/token in the CPU MLA path (recorded
decomposition): qk 9.49, pv 9.50, projection 7.32, softmax 0.89 ms. Both dot
kernels recompute the shared operand **once per head**: the qk kernel re-reads
the packed K block for every one of the 40 heads, and the pv kernel re-reads the
latent cache row for every head. That is 40x the necessary K/cache traffic and
it is also latency-bound (only 4 independent accumulator chains in the pv loop).

## Change
`ONPU_MLA_HEAD_BLOCK=4` (default OFF) selects head-blocked variants for the
single-row decode shape only (`capacity==1 && rows==1`):

- qk: 4 heads share one packed-K load set per c; 16 explicit accumulators keep
  each head's ascending-c dot order.
- pv: 4 heads share one cache load pair per key (2 c-blocks x 4 heads = 8
  accumulators); each output keeps ascending-key accumulation.
- Non-full head blocks fall back to a per-head copy of the original loop; any
  other shape (prefill rows>1, capacity>1) keeps the original kernels untouched.

Bit-exact by construction: identical per-output operation order and values; the
FP16 pv variant is excluded (`#if MLA_HEAD_BLOCK>1 && !MLA_FP16`).

## Measured (same model/recipe, profiled labels, ms/token)
| label | flag off | flag 4 | delta |
|---|---:|---:|---:|
| CPU:rockchip_cpu_mla_qk | 8.092 | 7.460 | -0.632 |
| CPU:rockchip_cpu_mla_pv | 8.069 | **4.106** | **-3.963** |
| CPU total | 29.666 | 25.115 | **-4.551** |
| generated_ids (16 tokens, warmup) | reference | identical | exact |

pv is load-bound so it nearly halves; qk is closer to the FMA roofline, so its
gain is smaller. The ~4.6 ms/token CPU reduction is expected to reach the wall
at the measured 76-90% pass-through (and it also lowers the SoC heat that was
pushing the oNPU soak arm into the 800 MHz bucket).

## Files
- `rockchip_mla_attention.c.diff` / `.py.diff` vs the pre-change sources.
- Flag: `ONPU_MLA_HEAD_BLOCK` (default 0 = off; effective value 4).
- Applied in `/home/orangepi/tg-exp-stream`; not yet in the official benchmark
  tree. Soak: `runs/soak-minicpm3-hb-v1-20261110`.
