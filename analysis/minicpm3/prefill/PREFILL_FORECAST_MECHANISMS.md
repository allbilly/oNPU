# MiniCPM3 prefill — mechanism-based win forecast (2026-11-11 17:15)

Supersedes every earlier forecast. **The difference: every row now names measured machinery with
exact byte/instruction accounting.** The earlier "attention → 80 % of roofline" row is **withdrawn**
— it was `289 ms / 0.8`, a derived number, not a discovered optimization, and 10 restructuring
attempts have all measured neutral-or-negative.

Baseline: **1498.4 ms** measured on the h5 tree (8 bit-exact levers, in-window 2-vs-2 ABBA).
Competitor RKLLM **1410.8** median / **1406.0** best. **Deficit +87.6 ms (median) / +92.4 (best).**

---

## The one real mechanism I found: the SwiGLU pack is doing 2× its necessary traffic

`CPU:rockchip_int8_swiglu_pack` **77.45 ms / 62 calls = 1.249 ms/call**. Exact byte accounting from
the emitted source (`rockchip_int8.py::_ffn_pack`, `part()`), for depth=6400, rows=128:

| stream | bytes/row | total (128 rows) | necessary? |
|---|---:|---:|---|
| read raw INT32 (2 reads per output element: `project(raw,..,c+0)` and `project(raw,..,c+depth)`) | 51,200 | **6.55 MB** | **yes** (that is the input) |
| **store `float values[6400]`** | 25,600 | **3.28 MB** | **NO** |
| **re-read `values[]` for the quantize pass** | 25,600 | **3.28 MB** | **NO** |
| write int8 payload | 6,400 | 0.82 MB | yes |
| **total** | 108,800 | **13.93 MB** | |

Measured rate: **13.93 MB / 1.249 ms = 11.2 GB/s** — on a 4-worker pool that is *not* bandwidth-bound
(one A76 thread reaches 23.9 GB/s on a memcpy), so this is compute + stack-traffic bound.

**The `float values[6400]` stack array is 47 % of the traffic and is pure waste.** It exists so that
pass 1 (activation + max) and pass 2 (quantize) can share the activations. But:

- it is a **per-row** array, so it is **stored and immediately re-read 3.28 MB × 2 = 6.55 MB per call
  for 62 calls = 406 MB of stack traffic per prefill**, all of which fits in L1/L2 anyway but is still
  instructions and store-forwarding pressure;
- the array forces the two-pass structure. A **single-pass** formulation is available: quantize needs
  only `scale = max/127`, and `max` could be computed by a **separate cheap pass over the 6.55 MB of
  raw INT32** (which is 2× smaller than values[] in float form), then one fused pass computes
  activation → quantize → write. That trades 6.55 MB of stack traffic for **6.55 MB of raw re-read** —
  exactly break-even on bytes but removes 3.28 MB of stores and 3.28 MB of loads from an array that
  aliases L1.

Honest bound: **if the values[] round-trip were removed at constant GB/s, saving ≈ 77.45 × 47.1 % =
36.5 ms.** That is an **upper bound, not a prediction** — the re-read of raw would cost some of it back.

**Predicted realistic range: −20 to −36 ms.** This is the largest single host mechanism left.

## Second mechanism: the runtime column-index ternary chain

`indices = '(column<X ? ... : (column<Y ? ... : ...))'` — a **runtime ternary chain per 4-element
block** inside `project()`, because the INT32 raw output uses a blocked `ceil(n/3)` column layout with
3 parts. There is already a shipped-but-default-OFF alternative:
`ONPU_SWIGLU_PACK_STATIC_LAYOUT=0` builds `bounds=[0,depth]` (one loop, runtime ternary);
`=1` builds **compile-time bounds** and direct `start*rows+base-start+row*count+c` indexing with no
ternary at all. **Nobody has ever measured that flag.** It is a one-word A/B and it is already in the
tree. Prediction: removes 3 branches per 4 outputs across 128×6400 outputs → **0–10 ms**, cheap to test.

## The remaining rows (all measured-negatives so far — count them at zero until re-measured)

| candidate | claimed | measured verdict | counted |
|---|---|---|---|
| `ONPU_MLA_ATTN_DIRECT_VALUE` | −26.6 ms | **0 ms** (label 28.31 off vs 29.11 on; query arrives as `COPY`) | **0** |
| fast-causal scan skip | −43 ms | **0 ms** (scan is 2.30 ms/prefill, below noise) | **0** |
| `E_40960_4` fold | −5.1 ms | **0** (does not reproduce as a standalone kernel) | **0** |
| attention → 80 % of floor | −106 ms | **withdrawn** — derived number, 10 negatives | **0** |
| Nats: projection kpair / f32w | −45 / −36.8 | **already in the baseline** | shipped |

---

## PATH TABLES

### A. Host mechanisms only (the defensible rows)

| # | mechanism | Δ ms | lands at | vs median | confidence |
|---|---|---:|---:|---:|---|
| 0 | current baseline | — | **1498.4** | **+87.6** | measured |
| 1 | SwiGLU pack: eliminate the `values[]` round-trip (upper bound) | **−36.5** | 1461.9 | +51.1 | **mechanism proven from emitted C; magnitude an upper bound** |
| 2 | `ONPU_SWIGLU_PACK_STATIC_LAYOUT=1` (compile-time column indexing) | −10.0 | 1451.9 | +41.1 | flag already exists, never measured; 1-word A/B |
| 3 | quantize: remaining duplicate payloads + bandwidth audit | −5.0 | 1446.9 | +36.1 | unknown until profiled |
| 4 | `E_128_640_4` (5/block) layout vs arithmetic split | −10.0 | 1436.9 | +26.1 | unknown until emitted C read |
| **sum 1–4** | | **−61.5** | **1436.9** | **+26.1** | **still a LOSS** |

### B. What a win would additionally require

| # | requirement | Δ ms needed | lands at | vs median | status |
|---|---|---:|---:|---:|---|
| 5 | projection → 85 % (weight-stationary rewrite) | −28.0 | 1408.9 | **−1.9** | **precedent: 2-for-2 delivered** (kpair, f32w) |
| **sum 1–5** | | **−89.5** | **1408.9** | **−1.9** | **parity, not a rule-clearing win** |
| 6 | attention restructuring | −20 more | 1388.9 | −21.9 | **0-for-10; needs a NEW mechanism I have not found** |

**Honest conclusion:** the host mechanisms plus the best-precedented kernel work land at **parity
(1408.9, −1.9 ms)**. To clear the pre-registered −20 ms rule, **attention must contribute ~20 ms**,
and I have **no mechanism** for that — the ten attempts (8-unit blocking, pointer hoist, pv8,
vector-max, A55 cluster, tail skips, safety-scan skip, direct-value, PV skip, softmax-max vector) all
measured neutral or negative. That is the state of the art; I am not going to invent an 80 %.

---

## What is being measured right now

Soak v5 (7 ABBA pairs, pre-registered `788719f`) is running to settle whether the baseline is
**1463.9** (soak v4 + f32w ABBA extrapolated) or **1498.4** (in-window). **The first pair read
oNPU 1604.0 vs RKLLM 1457.4 = +146.6 ms** — worse than either forecast, and that pair ran at
`mem=2169MB` with an elevated RKLLM (1457.4 vs its usual 1406–1417). If the later pairs confirm
~1600 ms, then the h5 tree is **slower in a soak than in the probe arms**, and the f32w lever's
−36.8 ms ABBA did not transfer — exactly the failure mode the FFN fold showed. **No baseline
assumption survives until the soak finishes.**

## Realistic expectation, stated plainly

| scenario | oNPU | vs RKLLM median | vs best |
|---|---:|---:|---:|
| all host mechanisms land (−61.5) | 1436.9 | +26.1 | +30.9 |
| + projection @85 % (−89.5) | 1408.9 | −1.9 | +2.9 |
| + a hypothetical attention win (−20) | 1388.9 | −21.9 | −17.1 |
| **if soak v5 shows ~1600 baseline** | 1600 − 89.5 = **1510.5** | **+99.7** | +104.5 |

**So: absent a genuine attention mechanism, the bit-exact path converges to parity, not a win — and
if soak v5's first pair is representative, it converges to a loss by ~100 ms.**
