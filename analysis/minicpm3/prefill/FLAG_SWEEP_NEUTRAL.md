# Prefill flag sweep — all neutral (2026-11-10, round 16)

Tested the remaining untried prefill configuration flags against the final stack
(probe protocol, warm-cache TTFT; baseline 1683.9/1685.1 ms, run-to-run noise
~±5 ms):

| variant | TTFT (ms) | verdict |
|---|---|---|
| baseline | 1683.9 / 1685.1 | — |
| `ONPU_SWIGLU_PREFILL_ROWS=16` | 1680.7 / 1682.5 | neutral |
| `ONPU_SWIGLU_K_SPLIT=1` | 1677.5 / 1679.2 | neutral |
| LFM-style CPU prefill flags (`ONPU_PREFILL_CPU_TUNING=1`, `ONPU_CPU_PREFILL_LAYOUT=1`, `ONPU_SWIGLU_BATCHED_PACK=1`, `ONPU_SWIGLU_CHANNEL_SCRATCH=1`, `ONPU_INT8_SMALL_DEPTH=0`) | 1683.6 / 1681.6 | neutral |

All with identical generated ids and unchanged per-label split (swiglu pack 76,
quantize 57, dequantize 38, NPU 462). No flag variant moves the phase; the recipe
stays at the recorded values.

Together with the earlier closed items (K-split 128-row slower, SDK A16/C4
extension NPU-timeout, residual-add/copy folds structural or <10 ms), this
exhausts the in-session levers for the last phase.
