# MiniCPM3 prefill paired soak v3 — pre-registered cohort, RESULT: PARITY/INCONCLUSIVE

Protocol: `../PREFILL_SOAK3_PREREGISTRATION.md` (committed `78f577a` at 04:58:04, **before** the first
arm at 04:58:56). n = 7 ABBA pairs, 2 discarded warm arms, per-arm artifact preload, 55 °C target,
54–56 °C start gate, clock gate, oNPU ids gate. Candidate = tree `/home/orangepi/tg-exp-h1`
(five bit-exact levers + FFN residual fold).

## Raw results

| pair | oNPU TTFT | RKLLM TTFT | Δ (oNPU−RKLLM) | ratio | accepted |
|---|---:|---:|---:|---:|---|
| 1 | 1554.9 | 1526.7 | +28.2 | 1.0185 | yes |
| 2 | 1739.4 | 1419.0 | +320.4 | 1.2258 | yes **(contaminated, see below)** |
| 3 | 2370.0 | 1782.5 | +587.5 | 1.3296 | **no** (start 58 °C > 56 °C gate) |
| 4 | 1553.8 | 1414.2 | +139.5 | 1.0986 | yes |
| 5 | 1546.8 | 1620.8 | −74.0 | 0.9543 | yes |
| 6 | 1528.3 | 1420.5 | +107.8 | 1.0759 | yes |
| 7 | 1532.5 | 1418.3 | +114.2 | 1.0805 | yes |

**Pre-registered decision (all 6 accepted pairs):** n=6, median Δ **+111.0 ms**, median ratio
**1.0782**, sign 1/6 (exact binomial p = 0.219), paired bootstrap 95 % CI (B=20000, seed 20261111)
**[−22.9, +229.9] ⇒ PARITY/INCONCLUSIVE**. Under the pre-registered three-part WIN rule (median
Δ < −20 **and** sign ≥ 6/7 **and** CI UB < 0) this is **not a win** — no claim is made.

**Post-hoc sensitivity** (pairs 2 and 3 dropped, clearly contaminated): n=5, median Δ **+107.8**,
sign 1/5, CI **[−74.0, +139.5] ⇒ still PARITY/INCONCLUSIVE**. So the contamination is not hiding a
win; the honest reading is that the candidate is ≈+108 ms behind RKLLM's fast sub-cohort
(1414–1428 ms in pairs 4/6/7).

## Why pairs 2 and 3 are contaminated — process lesson

Every oNPU arm's 4 trials are `[~19 s, ~14 s, ~62 s, measured]` (three JIT/warmup trials then the
timed one, expected). But in **p2 the measured trial was 1739.4 ms and in p3 2370.0 ms** while the
five clean pairs measured 1528–1555 ms — and RKLLM in the same pairs was also disturbed
(p3 rkllm 1782.5 vs its normal 1414–1527).

Cause: a CPU-side helper (a projection-kernel subagent) was compiling and running pytest inside
`/home/orangepi/tg-exp-h3` during 05:21–05:44, which evicts the file-backed 6.6 GB checkpoint and
stalls the generator — exactly the failure mode `AGENTS.md` warns about. The 13 GB
`~/.cache/tinygrad/cache.db` was written at 06:14 as evidence of that activity. **The box was not
single-owner during those two arms; that is a protocol violation of my own making.** The
pre-registered temp gate caught p3 but p2 passed the gates and had to be reported as-is; the
sensitivity analysis above is labelled post-hoc and does not replace the pre-registered result.

Process fix for the next cohort: no CPU-side teammate work (no pytest, no clang, no tree copies)
may run during an arm window; verify with `pgrep -af 'pytest|clang'` + `load average < 0.5` before
every arm and log it into `pairs.log`.

## What this says about the levers

- The FFN residual fold (−43.7 ms measured in-window A/B, ids 64/64) did **not** reproduce as −43.7
  in the soak: oNPU median moved 1552.6 (soak v2, 5 levers) → 1546.8 (soak v3, 6 levers), i.e
  **−6 ms at the median**. The in-window A/B was real, but part of it was clock/window state, not
  a reproducible end-to-end gain. This is the same lesson as the earlier "regression" episode in
  the opposite direction: single-window A/Bs of ~40 ms on this box overstate.
- RKLLM's fast sub-cohort is very tight: 1414.2 / 1418.3 / 1420.5 ms in three of the five clean
  pairs. oNPU is 1528–1555. **The gap to close is ≈+108…+120 ms, not ~+30 ms.**

Files: `soak.json` (per-pair parse incl. clocks/ids/acceptance), `analysis.json` (pre-registered +
sensitivity statistics), `pairs.log`, `pins.log`, `p1..p7-{onpu,rkllm}/` arm reports and logs.
