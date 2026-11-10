# MiniCPM3 verification soak (2026-11-10, round 5)

Paired cold-start soak re-run of the CURRENT stack (levers + MLA head-block) to
verify the decode win and measure the prefill state.

## Decode — re-confirmed, stronger than the original win

| pair | oNPU tok/s | RKLLM tok/s | ratio |
|---|---:|---:|---:|
| 1 | 6.0743 | 5.8375 | 1.0406 |
| 2 | 6.0470 | 5.6900 | 1.0627 |
| **median** | **6.0606** (165.0 ms) | **5.7637** (173.5 ms) | **1.0517 (+5.17%)** |

All 64 ids bit-exact, gate checker PASS, 312 submits/token (from 438), clocks
3 trials at 1 GHz + 1 at 800 MHz. (RKLLM read low this time; against its usual
5.79-5.83 the win is ~+4%.)

## Prefill — metric caveat, not a regression

The soak's `median_first_token_ms` for the oNPU arm read ~34 s in this run: the
RKLLM arm loads a 4.5 GB model between oNPU arms and evicts the GGUF page cache,
so the oNPU arm's first measured trial pays a full page-in (the same effect seen
earlier as 19.5 s / 13.8 s / 67 s first-token values). The dedicated prefill
probe (warm cache, no RKLLM arm between) measures the real prefill reliably:
**TTFT 1850.5 / 1853.1 ms** (and 1849.4 / 1850.7 with the neutral SDK flag),
versus local RKLLM **~1450-1500 ms** => prefill remains ~-19..-21% and is the
only open phase. The soak gate's "prefill TTFT ratio 0.0429" is therefore an
artifact of the page-in, not a measurement.

## Queued prefill work (scoped, root-caused; trees ready)

- task-18: 128-row NPU prefill tiles via K-split (k=2560/4096/2304 -> parts
  <=2048). The raw path already forces `tile_rows=128` when K parts exist; nothing
  sets them. Halves prefill weight streaming (~-180 ms expected). Tree
  /home/orangepi/tg-exp-k128. Risk: the k-split packed weights need a copy
  (memory) and the NPU body must accept rows=128 at k<=2048.
- task-19: fold the MLA reshape/transpose E_* materialisations (~140 ms:
  E_28toks2A256029 36, E_64_40_16_4 29, E_40_128_16_2 29, E_40_128_64_4 27,
  E_40_128_16_4 18, E_128_640_4 14) and shrink the padded score stride
  (~40-60 ms; 13 MB padded vs 2.6 MB used per call). Tree
  /home/orangepi/tg-exp-layout.
Note: the team is at its 8-member limit, so the Lead executes these next.
