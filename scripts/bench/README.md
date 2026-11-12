# Benchmark runners — durably tracked (do NOT keep these in /tmp)

`/tmp` is wiped on reboot. On 2026-11-12 a reboot destroyed every soak/arm script this campaign was
using, including the exact env blocks. Recovering them cost a round of work and forced me to
reconstruct the oNPU invocation from a saved `onpu.json`. **All runners live here now.**

## Files

| file | purpose |
|---|---|
| `probe_prefill_arm.sh ARM TREE TOKENS [EXTRA_ENV]` | one prefill arm (profiled). The canonical oNPU invocation: the 40-flag `WIN_ENV` block, `--chunk-size 128 --tile-columns 24384`, `taskset -c 4-7`, `PARALLEL=8 CC=clang`. Used by every soak. |
| `pinned_paired_baseline.sh` | a 55 °C paired baseline cohort: **gates** on temperature ≤60 °C, DDR 2112 MHz, NPU 1 GHz and CPU6 2.256 GHz; measures the RKLLM comparator **three times**; then one profiled oNPU arm. |

## Clock/precondition contract

Both scripts require the clocks to be pinned first — **needs root**:

```bash
sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh        # apply
~/oNPU/scripts/prepare_clocks_rk3588.sh --status    # read-only report
```

Verified-good state:

| domain | required |
|---|---|
| NPU | `min_freq = max_freq = cur_freq = 1000000000` |
| DDR | `min_freq = max_freq = cur_freq = 2112000000` |
| policy0/4/6 | governor `performance`; CPU6 `cur_freq = 2256000` |
| cpuidle `state1` | disabled on cpu0–7 |

**A baseline run without this is void.** Before pinning on 2026-11-12, DDR sat at **528 MHz** and CPU6
oscillated 408 MHz–1.2 GHz, which would distort every memory-bound number (the `E_*`/`r_toks` rows and
the quantize analysis are all bandwidth-derived).

## Why the comparator is measured three times

RKLLM produced a high regime (~1688–1699 ms) twice and a normal one (~1395–1401) four times. Root
cause: contaminated cohorts (the slow ones actually ran **cooler**, so it is not thermal). Three
independent passes in the same window, agreeing to sd ≤3.1 ms, is the control that makes the comparator
trustworthy.

## Harness C files

The micro-benchmarks (`fmla_bench.c`, `bench_quant_passes.c`, `pvbench.c`, `zero2.c`, `bw.c`, …) are
kept next to the analysis that cites them under `~/oNPU/analysis/minicpm3/prefill/<topic>/`, **not** in
`/tmp`, for the same reason.
