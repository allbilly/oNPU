# MiniCPM3 prefill — latest forecast and path to win (2026-11-11 16:45)

Supersedes `PREFILL_FORECAST_CORRECTED.md`. All prior forecasts are now corrected for two measured
retractions (see §5). Baseline is given **two ways** because the newest lever has not been
soak-validated:

| baseline anchor | ms | how obtained |
|---|---:|---|
| **soak-anchored** (optimistic) | **1463.9** | soak v4 measured 1500.7 for the 7-lever config + the fresh 2-vs-2 ABBA for `ONPU_MLA_PROJ_F32W` (−36.8). **Assumes the f32w delta transfers across windows — which the FFN fold taught us not to assume** (its −43.7 in-window became −6 at paired median). |
| **in-window** (conservative) | **1498.4** | measured TTFT on the h5 tree this session (OFF 1521.1/1549.3, ON 1488.0/1508.8). Pair-consistent, no cross-window assumption. |

Competitor: RKLLM **median 1410.8**, **best 1406.0** (soak v4, 9 pairs).
**Deficit: +53.1 to +87.6 ms** (median), +57.9 to +92.4 (best).

## 1. Where the time is (measured)

| component | ms | attainable floor | headroom | efficiency |
|---|---:|---:|---:|---:|
| **fused attention** (62 calls) | **467.6** | **289** = 154.3 causal-FMA roof + 135 irreducible softmax | **178.6** | **33 %** |
| **MLA projection** (124 calls) | **197.5** | **144.1** | **53.4** | **78–80 %** |
| other host (pack 77, quant 46, dequant 47, rmsnorm 30, layout 79, staging 23) | 304.2 | — | ~0 (measured: two fold candidates did not fire) | — |
| NPU device | 466.3 | — | — (already 1.67× faster than vendor's 777.5) | — |
| copies | 42.1 | — | ~0 | — |

Attention detail (`attn9` depth scan): `qk = 0.689 + 0.01044·nope` ⇒ **20 % fixed cost** (key-loop /
score-write structure) + **marginal at 44 % of the FMA roof**; **sm+pv flat at ≈4.16 ms** and
irreducible by any tiling.

## 2. PATH TO WIN — lever table

| # | lever | Δ ms | lands at (soak-anchored) | vs median | basis |
|---|---|---:|---:|---:|---|
| 0 | **current** (8 levers incl. f32w) | — | **1463.9** | **+53.1** | soak v4 + measured f32w ABBA |
| 1 | projection → 85 % of roofline (weight-stationary rewrite) | **−28.0** | 1435.9 | +25.1 | precedent: kpair −25, f32w −36.8 each moved one ~15 % roofline step |
| 2 | projection → 100 % (floor 144.1) | −53.4 | 1410.5 | **−0.3 (parity)** | no kernel on this box has hit 100 % |
| 3 | attention → 60 % of floor | −14.1 | 1449.8 | +39.0 | — |
| 4 | **attention → 70 % of floor** | **−54.7** | **1409.2** | **−1.6 (parity)** | kernel is at 33 %; needs the register-economic change attn6 blocked |
| 5 | attention → 80 % of floor | −106.4 | 1357.6 | **−53.2 (win)** | projected |
| 6 | attention → 100 % of floor (289 ms) | −178.6 | 1285.3 | −125.5 | hardware floor incl. irreducible softmax |
| — | host folds (`E_40_128_64_4`, `E_40960_4`) | **−0** | — | — | **MEASURED THIS ROUND: neither fires** (§5) |

## 3. PATH TO WIN — combined scenarios

| path | lands at | vs median | vs best | verdict |
|---|---:|---:|---:|---|
| projection @85 % only | 1435.9 | +25.1 | +29.9 | LOSS |
| attention @70 % only | 1409.2 | −1.6 | +3.2 | dead heat |
| **projection @85 % + attention @70 %** | **1381.2** | **−29.6** | **−24.8** | **WIN, clears the −20 ms rule** |
| projection @100 % + attention @70 % | 1355.8 | −55.0 | −50.2 | WIN |
| projection @85 % + attention @80 % | 1329.6 | −81.2 | −76.4 | strong WIN |

On the **conservative** (in-window) baseline the same paths land 34.5 ms higher:
proj85+attn70 ⇒ 1415.7 (**+4.9**, dead heat), proj85+attn80 ⇒ 1364.1 (**−46.7, WIN)**.
**So the win requires attention at ≥80 % of its floor on the conservative baseline, and ≥70 % on the
optimistic one.** Either way: **attention is the lever that decides it, and projection alone cannot.**

## 4. Verdict on the two questions from TABLE 1

**Move more prefill work to the NPU?** The NPU is **68.7 % idle** (1,022 ms of 1,488) and the phases
are **serialized** — measured, and async overlap is impossible on this kernel
(`CONFIG_ROCKCHIP_RKNPU_FENCE is not set`; `JOB_NONBLOCK` sets `RKNPU_JOB_ASYNC` but the driver
never fills `task_counter` and there is no completion-query ioctl). So the headroom is real.

But **nothing remaining can move and stay bit-exact**: our NPU matmuls are INT8×INT8→INT32 (exact,
order-independent — that is *why* they are bit-exact across any tiling); every remaining CPU item is
float accumulation (attention QK/PV, softmax, projection, norms, pack, quantize) and NPU FP16 CNA
accumulation differs in order/precision. The single measured migration of attention to the NPU gave
**−157.1 ms** (1305.4 vs 1462.5) — enough to win outright — and produced **4 distinct tokens/128
with a period-1 attractor**: **CUT for quality.**

**Use the dumped RKLLM registers?** **Not for the GEMMs — we are already 1.67× faster there**
(466.3 vs 777.5 ms). The vendor's own submit classes confirm it: `tn=6` 1,848 submits / 1,096.9 ms,
`tn=12` 366 / 876.1, `tn=3` 753 / 94.4, dom1 9,920 / 246.9 → Σ/3 = **777.5 ms** = their measured wall.
Porting A16/C4 M64 register recipes would tune a phase we already win, for a phase result that INT32
accumulation makes tiling-invariant anyway. **Their durable value is diagnostic**: the capture proves
the vendor buys its host time by moving attention to the NPU (their host 634.4 vs our 969.3), and
`vendor_body_sample.txt` is the implementation reference for the option we cannot take.

## 5. Corrections applied since the previous forecast (both measured this round)

1. **`ONPU_MLA_ATTN_DIRECT_VALUE` delivers 0 ms, not −26.6.** Hardware ABBA: the
   `E_40_128_64_4` label is **28.31 ms (flag off) vs 29.11 ms (flag on)** — unchanged. Root cause
   found by instrumenting: `query.uop.op.name` reaching the attention is **`COPY`**, i.e. the
   buffer was already materialised upstream, so the `.contiguous()` I folded is a no-op.
   The flag is kept (bit-exact, 0/1,310,720 mismatched, safely guarded) but **counted at 0**.
2. **The "43 ms cheap fixed overhead" in attention is withdrawn.** That attribution pointed at the
   redundant causal safety scan; measured in isolation it is **2.30 ms per whole prefill
   (0.15 µs/call)** — below the 1.04 ms/call harness noise floor (20 interleaved pairs: paired
   delta median −0.014). The real 0.689 ms/call fixed cost is key-loop/score-write structure, a
   harder target. Attention's headroom is the **marginal inefficiency (44 % of the FMA roof)**, which
   needs the register-economic change `attn6` proved is blocked at 16 live accumulators.

## 6. What to do next, in order

1. **Re-soak the current tree** (8 levers) with a fresh pre-registration to establish the baseline
   without the cross-window assumption. This is the missing number: 1463.9 vs 1498.4 decides whether
   the win needs attention at 70 % or 80 %.
2. **Projection weight-stationary rewrite** (row 1, −28.0): the only lever with *delivered* precedent
   (two successes), bit-exact by construction, and independently valuable even if attention never
   moves.
3. **Attention restructuring** (rows 4/5): the decisive lever, and the hardest. Target the marginal
   (44 %→≥70 %), not the fixed cost — the fixed cost is 0.69 ms/call and mostly key-loop structure.
4. Only if both land and a soak still shows a deficit: revisit the numerics option under the
   competitor-parity protocol, with the dumped vendor bodies as the reference.

## 7. Honest limits of this forecast

- Only row 0 is measured. Rows 1–6 are **projections**; row 3's log shows even a *regression*
  (−14.1) is possible if a restructure costs more than it saves.
- Projection rows have **delivered precedent** (2 for 2). **Attention rows have none**: ten measured
  attempts (8-unit blocking, pointer hoist, pv8, vector-max, A55 cluster, tail skips) all returned
  neutral or negative. The forecast's win therefore rests on the one family nobody has successfully
  executed, gated by armv8's 32 vector registers.
- The competitor median carries its own spread (soak v4 pairs ranged 1406–1449 ms); margins are
  quoted against both median and best.

Sources: `../soak4-prefill-paired-20261111-065048/soak.json` (baseline + competitor),
`../f32w2-hw/README.md` (f32w ABBA), `../arms/F32W2-ON1/profile.jsonl` (host/NPU budget),
`../roofline-correction/` + `../attn9/` (attention floor and attribution),
`../attn-direct-value/hw/` (the 0 ms verdict), `../NPU_MIGRATION_ASSESSMENT.md` (the NPU questions),
`../../../rkllm-regs/` (vendor classes, dispatch, bodies), `attn6/fmla_bench.c` (2.00-FMLA ceiling).
