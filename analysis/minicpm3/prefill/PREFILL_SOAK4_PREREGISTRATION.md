# Pre-registration — MiniCPM3 prefill paired soak v4 (written BEFORE any data is collected)

Written 2026-11-11 06:52 (+08). Committed in the same commit as this file, timestamped by git, with
no arm of this cohort yet run. This supersedes soak v3's cohort (which returned
PARITY/INCONCLUSIVE and had two contaminated pairs).

## Single fixed question

Does the candidate — tree `/home/orangepi/tg-exp-h4` = five bit-exact levers + FFN residual fold +
**`ONPU_MLA_PROJ_KPAIR=1`** — beat the local RKLLM W8A8 runner on **prefill TTFT** for a 128-token
prompt, same checkpoint/tokens/greedy 64-token generation?

Config: `ONPU_INT8_ROW_FOLD=1 ONPU_MLA_VALUE_ROWMAJOR=1 ONPU_MLA_ATTN_ROWS=2
ONPU_PREFILL_QUANT_SHARE=1 ONPU_PREFILL_RESIDUAL_FUSE=1 ONPU_MLA_PROJ_KPAIR=1` plus the shipped
prefill env (identical to soak v3's env + this one flag). The lever is bit-exact (uint32-identical
projection outputs; flag-off compiles to a byte-identical object) and measured −25.0 ms ABBA on
hardware, ids 64/64.

## Design

- **n = 9 ABBA pairs** (odd, balanced order: 5 ABBA / 4 BAAB), 2 discarded warm arms before pair 1.
- **Single-owner enforcement, logged per arm** (new, because soak v3's pairs 2–3 were contaminated
  by a CPU-side teammate compile):
  - before every arm: `pgrep -af 'pytest|clang|cc1|python -m pytest'` must be empty and
    `/proc/loadavg` 1-minute load `<= 2.0`; the result is appended to `pairs.log`
    (`owner=<nprocs> load=<l1>`); if the check fails the arm waits up to 10 min, then aborts the
    cohort (no partial cohort may be reported as a WIN).
  - no teammate CPU work, tree copy, or heavy compile is permitted during the cohort (Lead enforces;
    teammates are told to pause).
- Per-arm artifact preload, 55 °C target, start-temperature gate 54–56 °C with ≤ 2 °C pair gap,
  clock gate (CPU6 2256000, NPU min 1e9), oNPU ids gate (64/64 reference) on every oNPU arm.
- `--warmups 3 --runs 1 --tokens 64`, same CLI as soaks v2/v3.

## Statistics (fixed in advance)

Per accepted pair: `Δ_i = onpu_ttft − rkllm_ttft`, `r_i = onpu/rkllm`.

1. Primary: median `Δ` + paired bootstrap 95 % CI (B = 20000, seed **20261111**).
2. Sign test: pairs with `Δ_i < 0`, two-sided exact binomial p.
3. **Decision rule** (unchanged from v3 so the cohorts are comparable):
   **WIN** iff median `Δ < −20 ms` **and** sign ≥ 8/9 **and** CI upper bound < 0;
   **PARITY/INCONCLUSIVE** if the CI contains 0 or |median| ≤ 20;
   **LOSE** if median `Δ > +20 ms` and sign ≤ 1/9; else INCONCLUSIVE.
4. Clock bucketing reported, not gating.
5. Contamination rule (pre-registered this time): a pair is **excluded** only if its per-arm
   `owner=`/`load=` record shows a failed single-owner check, or if an oNPU trial took > 2× its
   warmup-median AND that arm's aoic check failed *before* it started. Exclusions must be listed
   with the recorded evidence; the pre-registered decision is computed on the remaining accepted
   pairs and the excluded set is reported alongside. No exclusion may be invented after seeing Δ.

## Reporting requirements either way

Raw per-pair TTFTs both engines, Δ/r, medians, sign+p, both CIs, temperature starts/ends, clocks,
ids gates, submit/task counts, `owner=`/`load=` per arm, tree pins (h4 file sha256s), and the exact
excluded-pair list with reasons. Nothing is dropped silently.

## Non-goals

No optional stopping (a larger n requires a new pre-registration before this cohort's data is
looked at), no statistic switching, no pooling with soak v1/v2/v3 (different candidate configs), no
claiming a win from a subset that the rule above does not accept.
