# MiniCPM3 prefill paired soak v5 — pre-registered, RESULT: **LOSE** (+54.7 ms, ratio 1.039, sign 0/7)

Protocol: `../PREFILL_SOAK5_PREREGISTRATION.md`, committed `788719f` at 16:46:31 **before** the first
arm (`SOAK5 START` 16:47:02). n = 7 ABBA pairs, 2 discarded warm arms, per-arm artifact preload,
55 °C target, start gate 54–56 °C, clock gate, ids gate, and the per-arm **single-owner gate** logged
(`owner=0 load=0.35…1.96` on every arm, zero failures), plus `mem=` recorded per arm (2006–2284 MB).

Candidate: `tg-exp-h5` = soak-v4 config (5 b1/b2 levers + `ONPU_MLA_PROJ_BLOCKED` +
`ONPU_MLA_PROJ_KPAIR`) **plus `ONPU_MLA_PROJ_F32W=1`** — the one lever that had not been
soak-validated. `ONPU_MLA_ATTN_DIRECT_VALUE` deliberately not enabled (measured 0 ms).

## Raw results — all 7 pairs accepted, ids 64/64 on every oNPU arm

| pair | oNPU TTFT | RKLLM TTFT | Δ | ratio |
|---|---:|---:|---:|---:|
| 1 | **1604.0** | 1457.4 | +146.6 | 1.1006 |
| 2 | 1494.2 | 1433.2 | +61.0 | 1.0426 |
| 3 | 1490.7 | 1454.6 | +36.1 | 1.0248 |
| 4 | 1471.6 | 1427.3 | +44.3 | 1.0310 |
| 5 | 1471.9 | 1417.2 | +54.7 | 1.0386 |
| 6 | 1462.8 | 1427.0 | +35.7 | 1.0250 |
| 7 | 1477.5 | 1419.5 | +58.0 | 1.0409 |

**Pre-registered decision:** n=7, median Δ **+54.7 ms**, median ratio **1.0390**, sign **0/7**
(exact binomial p = **0.0156**), paired bootstrap 95 % CI (B=20000, seed 20261111)
**[+36.1, +61.0] ⇒ LOSE**. The CI is entirely above zero and *every* pair favours RKLLM.

## What this settles, and the two corrections it forces

**1. The f32w lever did transfer, but only partly — and the tree is still behind.**
Comparing the two pre-registered cohorts (same protocol, same reference, same competitor harness):

| cohort | oNPU median | RKLLM median | Δ |
|---|---:|---:|---:|
| soak v4 (7 levers, `h4`) | 1500.8 | 1410.8 | **+91.1** |
| **soak v5 (7 levers + f32w, `h5`)** | **1477.5** | 1427.3 | **+54.7** |

oNPU improved **23.3 ms** (not the 36.8 ms the 2-vs-2 ABBA predicted), and the gap narrowed
**36.4 ms**. So f32w is real but ~⅔ the size the probe arms suggested — the same pattern the FFN
fold showed (ABBA −43.7 → paired-median −6).

**2. Consequently the forecast baseline is 1477.5, not 1463.9 and not 1498.4.** My probe-arm baselines
were both wrong: the in-window probe average (1498.4) was *pessimistic* and the soak-anchored
extrapolation (1463.9) was *optimistic*. **Only paired soaks produce a usable number on this box.**

**3. RKLLM's own median moved +16.5 ms between cohorts** (1410.8 → 1427.3), which is the drift the
protocol warns about. The gap comparison above is still valid because both cohorts are pre-registered
with the same statistics; the absolute RKLLM level is not comparable across windows.

## Pair 1 is an outlier, and it is not excluded

Pair 1 measured oNPU **1604.0 ms** — 130 ms above the other six (1462.8–1494.2) — while RKLLM in
that pair was also high (1457.4). Its arm record shows `owner=0 load=0.35`, ids 64/64, and the
173–176 °C-free temperature gate passed, so **the pre-registered exclusion rule does not apply and it
stays in the cohort.** Sensitivity (post-hoc, not admissible as the decision): excluding pair 1 gives
median Δ **+54.7 → +48.5** and sign 0/6 — still a decisive LOSE.

## Where this leaves the prefill target

Two pre-registered cohorts now agree: **16 of 16 pairs favour RKLLM** (soak v4 0/9, soak v5 0/7).
The bit-exact path is **+54.7 ms (+3.9 %) behind**, and the mechanism analysis
(`../PREFILL_FORECAST_MECHANISMS.md`, `../proj-mechanism/`) says the remaining host mechanisms are
worth **46–61 ms** at best, with **no identified attention or projection mechanism** and **no NPU
migration that preserves numerics**.

Files: `soak.json` (per-pair parse incl. acceptance/ids/clocks), `pairs.log` (per-arm
temp/mem/owner/load record), `pins.log`, `p1..p7-{onpu,rkllm}/` arm reports and logs.
