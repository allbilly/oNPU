# MiniCPM3 prefill paired soak v4 — pre-registered, DECISIVE RESULT: **oNPU LOSES by +91 ms (6.5 %)**

Protocol: `../PREFILL_SOAK4_PREREGISTRATION.md`, committed `18f793e` at 06:50:11 **before** the
first arm (`SOAK4 START` 06:50:48). n = 9 ABBA pairs, 2 discarded warm arms, per-arm artifact
preload, 55 °C target with 54–56 °C start gate and ≤2 °C gap, clock gate, ids gate, and a NEW
per-arm single-owner gate that logged `owner=<nprocs> load=<l1>` for every arm.

Candidate: tree `/home/orangepi/tg-exp-h4` = five bit-exact levers + FFN residual fold +
`ONPU_MLA_PROJ_KPAIR=1` (bit-exact projection kernel; flag-off compiles to a byte-identical object).

## Raw results — all 9 pairs accepted, no owner-check failure, ids 64/64 on every oNPU arm

| pair | oNPU TTFT | RKLLM TTFT | Δ (oNPU−RKLLM) | ratio | owner/load |
|---|---:|---:|---:|---:|---|
| 1 | 1504.7 | 1406.0 | **+98.7** | 1.0702 | 0 / 0.06 |
| 2 | 1500.8 | 1434.1 | **+66.6** | 1.0465 | 0 / 1.32 |
| 3 | 1500.3 | 1409.1 | **+91.2** | 1.0647 | 0 / 1.49 |
| 4 | 1499.4 | 1407.1 | **+92.3** | 1.0656 | 0 / 1.89 |
| 5 | 1500.7 | 1449.4 | **+51.3** | 1.0354 | 0 / 1.65 |
| 6 | 1502.0 | 1410.8 | **+91.1** | 1.0646 | 0 / 1.45 |
| 7 | 1498.9 | 1417.8 | **+81.1** | 1.0572 | 0 / 1.46 |
| 8 | 1503.3 | 1419.8 | **+83.5** | 1.0588 | 0 / 1.28 |
| 9 | 1503.6 | 1410.8 | **+92.8** | 1.0658 | 0 / 1.46 |

**Pre-registered decision:** n=9, median Δ **+91.1 ms**, median ratio **1.0650**, sign **0/9**
(exact binomial p = **0.0039**), paired bootstrap 95 % CI (B=20000, seed 20261111)
**[+66.6, +92.8] ⇒ LOSE**. The CI is entirely above zero and *nine of nine* pairs favour RKLLM;
under the pre-registered rule (median > +20 ms and sign ≤ 1/9) this is a **decisive LOSE**, and it
is the first decisive cohort in this campaign (v1/v2/v3 were all INCONCLUSIVE).

## What the two new levers actually delivered (oNPU-side progression, paired medians)

| cohort | config | oNPU median | RKLLM median | Δ |
|---|---|---:|---:|---:|
| soak v2 | 5 levers | 1552.6 | 1529.2 | +23.4 (noisy, inconclusive) |
| soak v3 | 6 levers (+FFN fold) | 1546.8 | 1419.5 | +111 (inconclusive, 2 pairs contaminated) |
| **soak v4** | **7 levers (+kpair)** | **1500.7** | **1410.8** | **+91.1 (decisive LOSE)** |

So the **kpair projection kernel is a real, reproducible −45 ms** (1546.8 → 1500.7 median) on top of
the FFN fold, and oNPU is now extremely stable (1498.9–1504.7 ms, 0.4 % spread) while RKLLM varies
1406–1449 ms (3 %). But RKLLM's own median also fell to 1410.8, so the *gap* only moved
+111 → +91 ms. **The honest position: oNPU prefill is 6.5 % slower, not faster.**

Note the pre-registered "LOSE" is the correct scientific outcome here, not a failure of the levers:
the levers removed ~45 ms of real host work, and the remaining deficit is the ~91 ms that this
campaign has not yet found.

## Remaining measured headroom (for the next round)

| item | current | floor | headroom |
|---|---:|---:|---:|
| `CPU:rockchip_cpu_mla_projection` | ~236 ms / 124 (1903 µs/call) | 144 ms at the 2.00-FMLA/cycle roofline | **~92 ms** (61 % of roofline today) |
| `CPU:rockchip_cpu_mla_fused_attn` | 465–500 ms / 62 | 1.47 ms/call qk floor ⇒ ~185 ms | structurally hard (8-unit blocking, pointer hoist, pv8, vec-max all measured negative) |
| swiglu pack | 76 ms / 62 | — | unquantified |
| copies | ~52–80 ms | — | unquantified |

The projection kernel is therefore the single largest *measured* headroom (~92 ms ≈ the entire
remaining gap), and its current 61 %-of-roofline state is documented in `../l1-proj-kpair/`.

Files: `soak.json` (per-pair parse: clocks, ids, acceptance, owner records), `pairs.log`,
`pins.log`, `p1..p9-{onpu,rkllm}/` arm reports and logs.
