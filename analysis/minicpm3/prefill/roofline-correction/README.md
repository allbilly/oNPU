# CORRECTION — the attention roofline used the WRONG MAC count (causal work is half)

Every MiniCPM3 prefill document up to now reported fused attention at **62 % of roofline** (471 ms
measured vs 306 ms "roofline"). That 306 ms figure is wrong: it counts **all 128 keys for every
row**, but the kernel is **causal** (`total = start + rows = 128`, and row r only loops keys
`0..r`). The correct MAC count is half.

Measured proof that the causal saving is real (same harness, same geometry, only
`MLA_CAUSAL_WORK` flipped):

| variant | ms/call | ms / 62 calls |
|---|---:|---:|
| causal ON (production) | **7.72** | 478.6 |
| causal OFF (full work) | **12.00** | 744.1 |

Ratio **0.643**, i.e. the causal bound removes 36 % of the kernel's time — consistent with it
removing ~50 % of the MAC *work* plus fixed softmax cost that does not shrink.

## Corrected roofline

Causal MACs per prefill call (heads 40, rows 128, width 288, values 256), where row r attends to
`r+1` keys and `Σ_{r=0..127}(r+1) = 8256`:
`QK = 40 × 8256 × 288 = 95.11 MMAC`, `PV = 40 × 8256 × 256 = 84.54 MMAC`,
**total 179.65 MMAC**.
The old figure was `40 × 128 rows × 128 keys × (288+256) = 356.52 MMAC` — every row charged the
full 128 keys. Causal/non-causal = **0.5039**.

At the measured A76 ceiling (2.00 vector-FMLA/cycle × 2.256 GHz × 4 cores = 72.192 GMAC/s):

| | per call | per prefill (62 calls) |
|---|---:|---:|
| causal roofline | **2.489 ms** | **154.3 ms** |
| measured attention label | 7.542 ms | 467.6 ms |
| **efficiency** | **33.0 %** | — |
| **headroom to 100 %** | 5.053 ms | **313.3 ms** |

Component split (harness, causal): qk **3.65–3.71** (roofline 1.317 ⇒ **35.8 %**), softmax
**2.13–2.21** (no MAC roofline — transcendental work), pv **≈2.46** (implied; roofline 1.171 ⇒ ~34 %).

**Attainable floor** = qk+pv rooflines (2.49) + the irreducible softmax cost (~2.17) = **4.66 ms/call
⇒ 289 ms/prefill**. So the realistic attention headroom is **467.6 − 289 = 178 ms**, not the
"165 ms" previously quoted — and the *efficiency* claim changes from "62 %, nearly optimal" to
"**33 %, i.e. 3× off the machine's capability**".

## Why this matters

It inverts the conclusion of `../ROOFLINE_ACCOUNTING.md` and `../PREFILL_FORECAST.md`:

- **before**: attention at 62 % looked near-optimal and was declared structurally closed; the
  remaining deficit (+88 ms) seemed to require a projection miracle.
- **after**: attention is at **33 %** with **178 ms of real headroom**, while the projection is at
  78–80 % with only 54.7 ms left. **Attention is the lever with the most measured headroom in the
  whole stack**, and the earlier "attention is structurally closed" verdict rests on ten attempts
  that all failed to improve a kernel now known to be running at a third of the machine's FMA
  capability.

That does not retract those negatives — 8-unit blocking, pointer hoist, pv8, vector-max and the
A55 cluster all measured slower. It means the *explanation* was wrong: the kernel is not
load-slot-bound because it is near its roof; it is load-slot-bound **at 33 % of its roof**, which
is exactly the regime where restructuring should pay — the constraint is armv8's 32 vector
registers, which caps live accumulators at 16 and forces the 12-loads-per-16-FMLA pattern that
attn6 documented.

## Honest status

This is a **correction to my own analysis**, found while trying to validate the forecast. The
measured facts are unchanged (7.72 ms/call, component split, the causal-off contrast); only the
denominator was wrong. No new speed claim follows from it — but the forecast's decision logic does
change, and that is recorded in `../PREFILL_FORECAST_CORRECTED.md`.

Files: `causal_off_bench.c` (+ `rockchip_mla_attention.c`) reproduce the causal-OFF run;
`/tmp/nc/` had the build. Numbers above are from `attn3-b/attn_r2`, `attn_i_qkonly`,
`attn_i_smonly` and the `-DMLA_CAUSAL_WORK=0` build.
