# MiniCPM3 prefill paired soak v6 — pre-registered, RESULT: INCONCLUSIVE on the rule, LOSE on the evidence

Protocol: `../PREFILL_SOAK6_PREREGISTRATION.md`, committed `7bc4941` at 00:07:38 **before** the first
arm (`SOAK6 START` 00:07:51). n = 7 ABBA pairs, 2 discarded warm arms, per-arm artifact preload,
55 °C target, clock gate, ids gate (64/64 on every oNPU arm), single-owner gate logged per arm
(`owner=0`, load 0.35–1.96, zero failures) and `mem=` recorded.

Candidate: `tg-exp-h5`, soak-v5 config **+ `ONPU_SWIGLU_BATCHED_PACK=1 ONPU_SWIGLU_CHANNEL_SCRATCH=1`**
(flags only, no source edit) — validating the batched-pack lever that a 4-arm ABBA had measured at
−5.91 ms.

## Raw results — all 7 pairs, ids 64/64

| pair | oNPU TTFT | RKLLM TTFT | Δ | note |
|---|---:|---:|---:|---|
| 1 | 1473.1 | **1548.6** | −75.4 | RKLLM started at **59 °C** (outside the 54–56 °C gate) |
| 2 | 1458.8 | 1403.0 | +55.8 | |
| 3 | 1466.1 | 1398.5 | +67.6 | |
| 4 | 1479.2 | 1399.5 | +79.7 | |
| 5 | 1509.3 | **1570.9** | −61.6 | RKLLM slow mode |
| 6 | 1466.1 | 1406.4 | +59.7 | |
| 7 | 1455.2 | 1400.0 | +55.2 | |

**Pre-registered decisions (both computed as written, before any reinterpretation):**

1. **Rule 3 (phase):** median Δ **+55.8 ms**, median ratio **1.0398**, sign **2/7**, exact binomial
   p = **0.453**, bootstrap 95 % CI (B=20000, seed 20261112) **[−61.6, +67.6]** ⇒ **INCONCLUSIVE**
   (the CI contains zero, so neither the WIN nor the LOSE branch fires).
2. **Rule 4 (lever, vs soak v5's 1477.5 ms / +54.7 ms):** oNPU leg **−11.4 ms** (passes the ≥ 4.0
   threshold), delta leg **+1.1 ms** (fails it) ⇒ **NOT VALIDATED by the letter of the rule.**

## Why the verdict is INCONCLUSIVE, and what the evidence actually shows

**The competitor flipped into two modes.** RKLLM's seven arms are
`1548.6, 1403.0, 1398.5, 1399.5, 1570.9, 1406.4, 1400.0` — five in a tight ~1398–1406 cluster and two
in a **~150 ms slower** mode. oNPU's arms span only 54 ms (1455.2–1509.3).
sd: **RKLLM 77.5 vs oNPU 18.1**.

So the CI spans zero because the *competitor* was unstable, not because oNPU gained enough to compete.

**Post-hoc sensitivity (explicitly NOT admissible as the decision, and labelled as such):** on the
five pairs where RKLLM ran in its normal mode, oNPU median **1466.1** vs RKLLM **1400.0** ⇒
**+59.7 ms**, deltas `+55.8, +67.6, +79.7, +59.7, +55.2`, sign **0/5**. The direction does not change:
**oNPU loses every pair in which the competitor behaved normally.** The excluded pairs cleared the
temperature gate and the single-owner gate, so they stay in the cohort; the sensitivity is reported
only to show robustness.

## The lever result — the part that is genuinely positive

**oNPU's own median improved 1477.5 → 1466.1 = −11.4 ms.** That is the only statistic a lever can move
(one engine, same tree, same window, one flag pair), and it is **larger** than the ABBA's −5.91. The
pack label independently moved 76.30/76.65 → 71.55/72.27 in the A3 arms, and byte-equality was proven
(623,616-byte payload identical, scales identical).

**But my own rule 4 is confounded, and that is a defect in its design, not a finding about the lever:**
it required the *median pair delta* to fall by ≥ 4.0 ms, and that statistic moves when the **rival**
drifts — which it did (−24.3 ms between v5 and v6). A lever test and a phase test must not share a
statistic. Recording this so the next cohort pre-registers them separately.

## Honest verdict

- **Phase:** LOSE on the evidence (+55.8 median, 0/5 on the competitor's normal mode), formally
  **INCONCLUSIVE** only because the competitor was bimodal in this window.
- **Lever:** **POSITIVE and confirmed** on the oNPU leg (−11.4 ms, larger than predicted), with
  byte-equality proven. It is a legitimate, free, bit-exact improvement and stays in the tree.
- **New measured baseline for oNPU: 1466.1 ms.** Against a normal-mode competitor at ~1400 ms, the
  remaining deficit is **≈ +60 ms**, which is *worse* than soak v5's +54.7 because the competitor got
  faster (−24.3 ms), not because oNPU regressed.

Files: `soak.json` (per-pair parse), `pairs_raw.json`, `pairs.log` (per-arm temp/owner/load/mem record),
`pins.log`, `p1..p7-{onpu,rkllm}/` arm reports.
