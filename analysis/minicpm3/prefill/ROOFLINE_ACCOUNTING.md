> **SUPERSEDED IN PART (2026-11-11 late).** The attention roofline in this file used the
> **non-causal** MAC count (356.5 MMAC/call). The kernel is causal-bounded: true work is
> 179.65 MMAC/call, so attention runs at **33 %** (not 62–66 %) of its attainable floor with
> **178.6 ms** of headroom, not ~160–195 ms. Tables below are updated in place; the reasoning that
> depended on "attention is near its roof" is retracted — see `roofline-correction/README.md` and
> `PREFILL_FORECAST_CORRECTED.md`.

# Is a bit-exact prefill win possible at all? — roofline accounting (2026-11-11)

Measured facts used below:
- A76 vector pipe: **2.00 vector-FMLA/cycle** at 2.256 GHz (canonical bench `attn6/fmla_bench.c`,
  re-verified today) ⇒ 8 MAC/cycle/core ⇒ **18.05 GMAC/s/core ⇒ 72.2 GMAC/s on 4 cores**.
- Soak v4 (pre-registered, 9 pairs, all gates): oNPU **1500.7 ms** vs RKLLM **1410.8 ms** ⇒
  deficit **+91.1 ms**. All 7 bit-exact levers are already in this number.

## Roofline of the two dominant host kernels

| kernel | MACs per prefill | measured | 100 %-roofline | efficiency | headroom |
|---|---:|---:|---:|---:|---:|
| MLA projection (124 calls, 83.886 MMAC each) | 10.40 GMAC | **236.0 ms** (kpair) | **144.1 ms** | **61 %** | **91.9 ms** |
| fused MLA attention (62 calls, **causal**: 179.65 MMAC/call = 11.14 GMAC) | 11.14 GMAC | **465–500 ms** | **154.3 ms FMA roof + 135 ms softmax = 289 floor** | **33 %** | **178.6 ms** |
| swiglu pack + quantize + dequantize + residuals + copies | — (bandwidth work) | ~250 ms | — | — | unquantified |
| NPU phase | — | ~465 ms | — | — | vendor at ~780 ms |

**Both dominant kernels sit at 61–66 % of the A76 roofline, and their combined headroom
(92 + ~160 = ~250 ms) is larger than the 91.1 ms deficit.** So a bit-exact win is *arithmetically
possible* — it needs only ~37 % of that headroom to be realised (91.1 of ~250 ms).

## But every measured attempt to capture it has failed

| attempt | what it tried | result |
|---|---|---|
| kpair (shipped in soak v4) | halve weight loads by pairing two k steps | **−25 ms single-window, −45 ms reproducible** ✔ (this is the only success) |
| attn6, 8 shapes | 8-unit qk blocking (more accumulators ⇒ fewer loads per FMA) | +1.4 … +66 % slower, all bit-exact (armv8: 32 v-regs) |
| attn7 | pointer-increment addressing | −1 % (inside noise; LLVM already strength-reduces) |
| attn-round4 | 8-column PV, vectorised softmax max | ≤1 %, bit-exact |
| cluster9 | 4 A76 + 4 A55 hybrid workers | 1.7–2.3× **slower** (A55 6× slower/core; DDR saturates at 2–4 threads) |
| NPU-projection move | MLA projections onto the NPU | net-neutral (+3.4 ms) and changes ids |
| projection offline variants | column-block-outer, 8×8 tiling without k-pairing | 2.02–2.10 ms/call, **worse** than blocked |

So the roofline gap is real but *not reachable by the tiling/addressing family of changes*, which is
what has been tried. The remaining route to parity is a **different algorithm for the projection
kernel** — the only ≥90 ms single item — with the special structure of the absorbed MLA projection:

## UPDATE (2026-11-11 ~14:00): two more measured results change the picture

**(a) FP32-prepacked projection weights: bit-exact and −16.9 %/call** (`../proj-f32w/`).
The kernel's only non-FMA overhead is 4 `fcvtl` + 4 `ldr d` per 2-k step (fp16→fp32 conversion of
the weight vectors) against 32 `fmla`. Pre-converting the weight table once at prepare time removes
both: the harness measures **1.833–1.839 → 1.511–1.541 ms/call (63 % → 76 % of roofline)** and the
output is **uint32-identical** (0 mismatched elements of 1,310,720 / 327,680 across both shapes),
because fp16→fp32 conversion is exact. Projected **−36…−40 ms** prefill, at a cost of +163 MB
resident weights (162.5 MB fp16 → 325.1 MB fp32) and a 32.5 ms one-time conversion. This is the
first *measured* lever since kpair that is both bit-exact and worth >20 ms.

**(b) The causal-mask machinery is already tuned; the A55 cluster is unusable** (`../cluster9/`,
`../pv-rowskip/`, `../attn-causal-smskip/`). The PV tail skip already exists in `mla_pv_row2x2`; the
zero-tail scan costs 0.0003 ms/call (0.02 ms/prefill); the softmax tail skip is bit-exact but only
~0.4 ms/call (inside noise); and a 4-A76+4-A55 hybrid worker pool is **1.7–2.3× slower** (A55 is
5.3–6× slower per core, and DDR saturates at 2–4 threads: memcpy 23.9 → 13.2 → 7.6 → 3.5 GB/s for
1/2/4/8 threads). There is no cheap 60–90 ms hiding in attention bookkeeping.

**Revised arithmetic with (a):** oNPU 1500.7 − 38 ≈ **1463 ms**, still **+52 ms behind** RKLLM's
1410.8. To close it, both dominant kernels still need ~85 %+ of roofline; the projection lever alone
gets us from 6.5 % behind to ~3.5 % behind.

## The one concrete idea left (projection-only, bit-exact)

Current kpair kernel: for each (head h, 8-row tile, 8-column tile) it re-reads the fp16 weight
vectors for that column tile and converts them to fp32 (`fcvtl`) inside the row loop; the
`fcvtl` count is 4 per k-step regardless of how many rows are being computed. **The weight vectors
do not depend on the row.** A weight-stationary loop order — outer over column-tile, inner over
k, converting each weight vector ONCE and then sweeping all 128 rows against it — removes the
`fcvtl` and load cost per row entirely, at the cost of holding the x-row tile.

Feasibility check (measured today on this box):
- `fcvtl` is 2 of 16 FP-pipe ops today, so removing it alone is not the win — **the win would come
  from turning 12 loads per 16 FMLA into ~4 loads per 16 FMLA** for the durable x rows.
- A synthetic weight-stationary microbench (`/tmp/fmla_shapes2.c`, 8 rows × 4 columns, 16
  accumulators) measured **0.89 FMLA/cycle** — *not* better than the current 1.86 measured for the
  kpair pattern... but that microbench re-loads the weight vector inside the row loop too, so it
  measures the same thing. **A true weight-stationary variant cannot be evaluated without writing
  it**; the synthetic tests so far do not settle it.

Honest status: this is a **research-sized kernel rewrite** (needs the x tile in registers across a
k-sweep while the weight vector stays live, i.e. 2 k-steps × 16 accumulators × 4-lane broadcast,
which is close to the register budget that killed attn6). Expected value: reaching 75 % of roofline
would save ~29 ms (still +62 behind); 85 % saves ~40 ms (+34 behind); **100 % saves exactly 92 ms
and lands at −2 ms (parity)**. Therefore even a perfect projection kernel yields parity, not a win;
adding attention (needs ~178.6 ms of its own 33 %→floor jump) is required
for an actual win.

## Conclusion (the answer to "can oNPU prefill beat RKLLM?")

**Yes in principle (roofline headroom ≈250 ms > 91 ms deficit), no with any technique measured so
far.** For a real win, *both* dominant kernels must move to ≥85 % of the A76 roofline — projection
alone caps at parity. The vendor achieves its 1410 ms by running attention on the NPU in FP16 (the
CUT quality lever), which is exactly why our host-only path is behind.
