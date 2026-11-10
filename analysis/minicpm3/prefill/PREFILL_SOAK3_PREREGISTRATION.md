# Pre-registration — MiniCPM3 prefill paired soak v3 (written BEFORE any data was collected)

Written 2026-11-11 04:58 (+08), before the first arm of the cohort. Committed to git in the same
commit as this file, timestamped by the commit — no analysis has been run on this cohort yet.

## Question (one, fixed)

Does the current best bit-exact oNPU prefill configuration beat the local RKLLM W8A8 runner on
**TTFT** for a 128-token prompt, same checkpoint / same tokens / same 64-token greedy generation?

Candidate: tree `/home/orangepi/tg-exp-h1` (five bit-exact levers + FFN residual fold) with
`ONPU_INT8_ROW_FOLD=1 ONPU_MLA_VALUE_ROWMAJOR=1 ONPU_MLA_ATTN_ROWS=2 ONPU_PREFILL_QUANT_SHARE=1
ONPU_PREFILL_RESIDUAL_FUSE=1` on top of the shipped prefill env (identical to soak v2's env, one
tree delta: the FFN-fold implementation, measured −43.7 ms in-window, ids 64/64).

## Design (fixed)

- **n = 7 ABBA pairs** (odd n so the order sequence is balanced 4 ABBA / 3 BAAB), 2 discarded warm
  arms (one per engine) before pair 1, `--warmups 3 --runs 1 --tokens 64` per arm.
- Per-arm artifact preload (`dd` of the checkpoint/RKLLM model into page cache) so a cold read
  cannot penalise one engine.
- 55 °C target: every arm waits for the zone-0 temperature to return to 55 °C before starting, and
  the start temperature must be `>= 54` (it is heated to 54 if colder). Pair rejected if
  `|start_A − start_B| > 2 °C`.
- Clocks: require CPU6 == 2256000 and NPU min == 1e9 before every arm; a lost clock state aborts.
- oNPU ids gate: every oNPU trial must reproduce `recorded_reference.json` exactly (64/64), else the
  arm is void.

## Statistics (fixed in advance, no post-hoc selection)

Per accepted pair: `Δ_i = onpu_ttft_i − rkllm_ttft_i`, `r_i = onpu_ttft_i / rkllm_ttft_i`.

1. **Primary**: median of `Δ` over accepted pairs, with a paired bootstrap 95 % CI (B = 20000,
   seed 20261111, resampling pairs).
2. **Sign test**: count of pairs with `Δ_i < 0`, two-sided exact binomial p.
3. **Decision rule (pre-registered)**:
   - **WIN** requires *all three*: median `Δ < −20 ms`, sign count `>= 6/7`, bootstrap CI upper
     bound `< 0`.
   - **PARITY** if the CI contains 0 or the median is within ±20 ms.
   - **LOSS** if median `Δ > +20 ms` and sign count `<= 1/7`.
   - Anything else: **INCONCLUSIVE** (report the table, claim nothing).
4. **Clock bucketing** is reported for transparency but does **not** gate the decision; the NPU
   800 MHz step is a known ~0.3–0.5 % effect on this box.

## What must be reported regardless of outcome

Raw per-pair TTFTs both engines, Δ/r table, medians, sign count + p, both CIs, temperature starts
and ends, clock states, ids-gate results, submit/task counts, and the tree/checkpoint/token/reference
sha256 pins. No arm may be dropped except by the pre-registered gates above; if any gate rejects a
pair the cohort is reported as short and the decision rule is applied to the accepted pairs only.

## Explicit non-goals

No optional-stopping rerun (a few extra pairs may be added *only* by a further pre-registration
before the data is looked at, never after the median is known), no per-trial cherry-picking, no
switching the statistic after seeing the numbers, no mixing with the soak-v1/v2 cohorts (different
candidate config).
