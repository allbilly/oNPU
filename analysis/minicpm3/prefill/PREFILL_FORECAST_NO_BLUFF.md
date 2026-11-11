# MiniCPM3 prefill — win forecast, no bluff (rev 3, 2026-11-11 23:20)

Baseline is the **measured** soak-v5 result. Every candidate below is either **measured** or carries
an **explicit instruction count from the captured emitted C**. Rows with neither are marked
**NO MECHANISM** and contribute 0.

## Baseline — soak v5, pre-registered

| | value |
|---|---:|
| oNPU (h5: 7 levers + `ONPU_MLA_PROJ_F32W`) | **1477.5 ms** (median of 7) |
| RKLLM, same cohort | **1427.3 ms** |
| **deficit** | **+54.7 ms** (median of the 7 per-pair deltas; the difference of the two medians is +50.2), ratio 1.039, sign **0/7** (p=0.0156), CI [+36.1, +61.0] ⇒ **LOSE** |

Two pre-registered cohorts agree: **16/16 pairs favour RKLLM** (soak v4 0/9, soak v5 0/7).

## Rows — every one measured or instruction-counted

| # | candidate | Δ ms | evidence | verdict |
|---|---|---:|---|---|
| 0 | current | — | **MEASURED** soak v5 | **+54.7 LOSS** |
| 1 | `ONPU_SWIGLU_PACK_STATIC_LAYOUT=1` | **+218.5 / +229.9** | **MEASURED, both orders** | **NEGATIVE — closes** |
| 2 | pack: split the 3 ternary addressing segments | **≤ −5.6** | **instruction count from captured C** | see §2 |
| 3 | pack: the sigmoid's `fdiv` | **≤ −?** | **fdiv present in captured C; bit-exact replacement unknown** | see §3 |
| 4 | quantize duplicate payloads | 0…−5 | **UNPROFILED** | open |
| 5 | `E_128_640_4` (5/block) | 0…−10 | **C NOT READ** | open |
| — | projection → 85 % | **0** | **WITHDRAWN**: 12 loads/32 FMA = 38 % of issue budget ⇒ loads not the wall; `fcvtl` was the last deletable instruction | closed |
| — | attention → 70/80 % | **0** | **WITHDRAWN**: 10 measured negatives | closed |
| — | `ONPU_MLA_ATTN_DIRECT_VALUE` | **0 ms** | **MEASURED** (28.31→29.11) | closed |
| — | fast-causal scan skip | **0 ms** | **MEASURED** (scan 2.30 ms/prefill) | closed |
| — | `E_40960_4` fold | **0 ms** | **MEASURED** (does not reproduce) | closed |
| — | NPU migration / vendor registers | **0** | **no bit-exact migration; already 1.67× faster** | closed |

## §2 Row 2 — the ternary chain, quantified exactly (this is a real, small win)

From the captured emitted C, `project()` evaluates:

```c
int position=(column<4288 ? 0+row*4288+column-0
              : (column<8576 ? 548864+row*4288+column-4288
              : row*4224+column-8576+1097728));
```

`project` is called **twice per iteration** (`c+0` and `c+6400`) ⇒ **4 compares + 4 selects per
4-lane iteration** purely for addressing. The breakpoints **4288** and **8576** are **compile-time
constants** (`width = round_up(ceil(12800/3),32)`), and the index is **piecewise-affine in `c`** ⇒ the
loop can be **split at c=4288 and c=8576 into three straight-line loops with no ternary at all**.

Arithmetic: 8 instructions × 204,800 iterations/call = **1.6 M instructions**; at 8 instructions/cycle
(4 cores × 2 issue) and 2.256 GHz = **0.091 ms/call ⇒ 5.6 ms/prefill**.

**This is an UPPER BOUND** (assumes pure issue-limitation). **≤ −5.6 ms** is the honest number.

## §3 Row 3 — the sigmoid's division, and why I will not claim it

The captured C shows `rockchip_sigmoid_vector(value) = 1.0f/(rockchip_exp2_vector(x)+1.0f)`, i.e. a
**true `fdiv`** per 4-lane group, 204,800/call. `fdiv s` on A76 is ~10–15 cycles and not fully pipelined.

- **A reciprocal-multiply is NOT bit-exact** (`x/sum` ≠ `x*(1/sum)` in IEEE), so the obvious
  replacement is forbidden.
- **If the existing `-ffast-math` is off** (it is: build flags are `-O2 -mcpu=native -ffixed-x18
  -fno-math-errno`, no fast-math), then clang emits a real `fdiv` — **confirmed by the source**.
- **Whether a bit-exact replacement exists** (e.g. a correctly-rounded Newton-Raphson with the exact
  same final rounding, which is not generally possible) is **an open question I have not proven**.
  **So this row carries no number.** I am not repeating the "−36.5 ms" mistake of quoting an
  unmeasured mechanism.

## §4 What the captured C also disproves from my earlier claims

| my earlier claim | status from the captured C |
|---|---|
| "`float values[6400]` is 47 % wasted **DRAM** traffic, −36.5 ms" | **WRONG.** `values` is 25 KB/row, fits in 64 KB L1; the raw double-read (51.2 KB/row) also fits L1 ⇒ **real DRAM is 7.37 MB/call**, and the memory floor at 23.9 GB/s is **0.308 ms** vs measured **1.249 ms** ⇒ **4.1× above floor ⇒ compute-bound.** |
| "the pack is bandwidth-starved at 5.9 GB/s" | **MISLEADING.** 5.9 GB/s is the *achieved* DRAM rate, not the bottleneck: the kernel is spending cycles on `exp2`+`fdiv`, not waiting on memory. |
| "removing `values[]` saves ~36 ms" | **RETRACTED.** It is L1 traffic; the store/reload is cheap. The remaining cost is the arithmetic. |

## §5 The honest arithmetic of the gap

| | ms |
|---|---:|
| deficit | **+54.7** (median of pair deltas) |
| best case from rows 2+4+5 (5.6 + 5 + 10) | **−20.6** |
| **remaining after every open row lands ideally** | **+34.1** (+29.6 if measured against the difference-of-medians 50.2) |
| row 3 (fdiv), *if* a bit-exact replacement were found | unknown, 0 to −? |

**So even if all three open rows land at their optimistic bound, the bit-exact path remains ≈ +34 ms
behind.** A win requires either a bit-exact fdiv replacement of unknown feasibility, or a mechanism in
attention/projection that ten and two attempts respectively have failed to find.

## §6 The two questions, restated after all evidence

**Move more prefill work to the NPU?** NPU is 68.7 % idle and phases serialise (async impossible:
`CONFIG_ROCKCHIP_RKNPU_FENCE` unset; `JOB_NONBLOCK` never fills `task_counter`). But our NPU matmuls
are INT8→INT32 (order-independent — that *is* why they are exact) and everything left is float
accumulation ⇒ **no bit-exact migration exists**. The one migration measured gave −157 ms and broke
quality (4 distinct tokens/128).

**Use the dumped vendor registers?** **No GEMM upside — oNPU is 1.67× faster there** (466.3 vs
777.5 ms), and INT32 accumulation makes their tiling recipe irrelevant to our result. Their value is
diagnostic and as the reference for the option we cannot take.

## §7 Next actions (all measurable, cheapest first)

1. **Row 2**: implement the 3-segment loop split in `_ffn_pack`, prove byte equality of the payload,
   measure. Predicted **≤ −5.6 ms**. This is the only row with a firm instruction count.
2. **Row 4**: profile the 438 quantize calls for remaining same-input duplicates (a profile diff
   costs nothing on hardware).
3. **Row 5**: read `E_128_640_4`'s emitted C (same capture trick used here) and classify its 5
   calls/block.
4. Re-soak. Expected landing **≈1455–1465**, i.e. **+30…+40 behind**.

I will not add a row that sums to a win unless one of rows 2/3/4/5 measures materially beyond its
bound. If row 3 turns out to have a bit-exact replacement, that is the only remaining large unknown.
