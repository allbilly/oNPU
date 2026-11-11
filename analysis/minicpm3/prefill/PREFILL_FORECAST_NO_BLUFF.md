# MiniCPM3 prefill — win forecast with NO bluffing (2026-11-11 18:10)

Written after soak v5 returned a pre-registered **LOSE**. Every row below is tagged with its
evidence class. **Nothing in this table is a derived fraction of a roof.** Where I have no mechanism,
the row says so and contributes **0**.

## Baseline — MEASURED, and the only number that counts

| | value | source |
|---|---:|---|
| oNPU, h5 = 7 levers + `ONPU_MLA_PROJ_F32W` | **1477.5 ms** (median of 7) | soak v5, pre-registered, sign 0/7, CI [+36.1,+61.0] |
| RKLLM same cohort | **1427.3 ms** (median of 7) | same cohort |
| **deficit** | **+54.7 ms (ratio 1.0352)** | pre-registered LOSE (median ratio in soak.json is 1.0390) |

My previous two baselines were **both wrong**: the probe-arm average (1498.4) was pessimistic and the
soak-anchored extrapolation (1463.9) was optimistic. **Only paired soaks produce a usable number here.**

## The table — evidence class on every row

| # | change | Δ ms | evidence class | lands at | verdict |
|---|---|---:|---|---:|---|
| 0 | current (measured) | — | **MEASURED (soak v5)** | **1477.5** | **+54.7 LOSS** |
| 1 | SwiGLU pack: is it compute- or memory-bound? | **unknown, 0–?** | **MECHANISM NOT YET ESTABLISHED** | — | see §1 |
| 2 | `ONPU_SWIGLU_PACK_STATIC_LAYOUT=1` | 0 to −10 | **FLAG EXISTS, NEVER MEASURED** | ≤1477.5 | one-word A/B |
| 3 | quantize duplicate payloads | 0 to −5 | **UNPROFILED** | ≤1477.5 | needs a profile diff |
| 4 | `E_128_640_4` (5/block) layouts | 0 to −10 | **EMITTED C NOT READ** | ≤1477.5 | needs the C |
| — | projection → 85 % of roofline | **0** | **WITHDRAWN — no instruction to delete** | — | §2 |
| — | attention → 70/80 % of roofline | **0** | **WITHDRAWN — 10 measured negatives** | — | §2 |
| — | `ONPU_MLA_ATTN_DIRECT_VALUE` | **0** | **MEASURED 0** (label 28.31→29.11) | — | closed |
| — | fast-causal scan skip | **0** | **MEASURED 0** (scan 2.30 ms/prefill, below noise) | — | closed |
| — | `E_40960_4` fold | **0** | **MEASURED 0** (does not reproduce) | — | closed |
| — | move work to the NPU | **0** | **NO bit-exact migration exists** | — | §4 |
| — | port vendor A16/C4 registers | **0** | **we are already 1.67× faster there** | — | §4 |

**Host rows 2–4 sum to at most −25 ms.** Against **+54.7 ms**, that closes **at most 46 %** of the gap
and leaves **≈ +30 ms**. There is no row that closes it.

## §1 What I got wrong about the SwiGLU pack (and fixed today)

I first claimed the pack moves 13.93 MB/call at 11.2 GB/s and that its `float values[6400]` array is
47 % wasted DRAM traffic worth −36.5 ms. **That was wrong**: `values[6400]` is 25 KB per row and fits
in the 64 KB L1, and the raw double-read (51.2 KB/row) also fits L1 — **real DRAM traffic is 7.37 MB
per call**, not 13.93.

Corrected accounting (exact, from the emitted source):

| quantity | value |
|---|---:|
| DRAM traffic per call | **7.37 MB** (6.55 raw + 0.82 out) |
| measured time | 1.249 ms/call ⇒ **5.9 GB/s** |
| memory floor | 7.37 MB at 23.9 GB/s (one A76 thread, measured) = **0.308 ms** |
| measured / floor | **4×** |
| core-cycles spent | 1.249 ms × 2.256 GHz × 4 cores = **11.27 M cycles** for 819,200 elements = **13.8 cycles/element (55 cycles per 4-lane group)** |

⇒ **the pack is compute-bound, not memory-bound**, and the compute is `gate/(1+exp2(-gate*log2e))*up`
plus a max scan plus int8 quantize. Whether 55 cycles per 4-lane group is reducible is an
**open measurement** — it needs the emitted asm of that loop, which I have not read yet. **So row 1
carries no number.** My −36.5 ms is retracted.

## §2 Why the roofline rows are gone permanently

- **projection**: measured **1.593 ms/call vs a 1.162 ms FMA roof = 73 %**. Instruction census from
  the emitted asm: **12 loads per 32 FMA = 0.38 loads/FMA**, so loads consume **37 % of the issue
  budget** — they are *not* the wall. The two wins that ever landed here each **deleted real
  instructions** (pointer addressing, then `fcvtl`), and **`fcvtl` was the last one visible**.
  "85 %" was `144.1/0.85` — a fraction, with no instruction identified to remove.
- **attention**: measured **467.6 ms = 33 % of a 289 ms attainable floor** (causal MAC count). Its
  loss is **80 % marginal inefficiency + 20 % fixed loop cost**, and its serial cross-lane passes
  cannot be reordered without changing bits. Ten restructurings all measured neutral-or-negative.
- Both were fractions of a numerator divided by a denominator. That is what you called bluffing, and
  it is withdrawn.

## §3 What would actually have to be true for a win

Only three families can produce −55 ms:

| family | requirement | status |
|---|---|---|
| A. delete host instructions | find ≥55 ms of removable instruction work | **best known: ≤25 ms from rows 2–4** |
| B. delete FLOPs | an algebraic reduction of attention or projection | **none exists**: MLA absorption is already the cheap form, attention is dense causal |
| C. change numerics | FP16 NPU attention (measured **−157 ms**) or grouped FP16 projections (**net-neutral**) | **fails competitor parity** (4 distinct tokens/128, period-1 attractor) |

**So the bit-exact path is bounded at ≈ +30 ms behind**, and the only known route to a win is C, which
is a quality violation.

## §4 The two questions from TABLE 1, answered with no bluffing

**Move more prefill work to the NPU?** The NPU is 68.7 % idle and phases are serialised (async
impossible: `CONFIG_ROCKCHIP_RKNPU_FENCE` not set; `JOB_NONBLOCK` never fills `task_counter`; no
completion query). But **no remaining CPU work can move and stay bit-exact**: our NPU matmuls are
INT8→INT32 (order-independent, which is *why* they are exact) and every remaining item is float
accumulation. The one measured migration gave −157 ms and broke quality.

**Use the dumped vendor registers?** **No GEMM upside — we are 1.67× faster there** (466.3 vs
777.5 ms), and INT32 accumulation makes their tiling recipe irrelevant to our results anyway. Their
value was diagnostic: they proved the vendor buys host time with NPU time, and they are the
implementation reference for the option we cannot take.

## §5 The honest remaining plan

1. **Measure `ONPU_SWIGLU_PACK_STATIC_LAYOUT=1`** — a flag already in the tree, never tested. Cheapest
   possible experiment; 0 to −10 ms.
2. **Read the pack's emitted asm** and decide whether 13.8 cycles/element is reducible. If it is,
   that is the largest host item (77.45 ms). If it is not, close it.
3. **Profile quantize for remaining duplicates** (0–5) and read `E_128_640_4`'s C (0–10).
4. Then **re-soak**. Expected landing: **≈1450–1465 ms, i.e. +25…+40 behind** — still a loss.

I will not publish another path that sums to a win unless one of rows 2–4 turns out materially bigger
than the range above. If that happens, the number will come from a measured mechanism, not a ratio.
