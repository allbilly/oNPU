# `rockchip_quantize`: pass A (the max scan) is 62.8 % of the kernel — ~29 ms candidate

Row 11 of the forecast ("quantize, 0…−20 ms, HYPOTHESIS"). Now measured at the instruction level,
from the **emitted C** plus a faithful micro-benchmark. This is the first mechanism-backed candidate
larger than 10 ms since the roofline rows were withdrawn.

## The mechanism, read out of the emitted C (`rockchip_int8.py:181-207`, `part()`)

```c
for(int row=begin;row<end;row++) {
  const float *x=input+(row+row0)*depth;
  /* PASS A: max + inf detection */
  for(;i+3<depth;i+=4){ float4 v=*(const float4*)(x+i); uint4 bits=*(const uint4*)(x+i);
    bad|=(bits&0x7f800000)==0x7f800000;
    float4 a=v>=0?v:-v; maximum=a>maximum?a:maximum; }
  ... largest=max(maximum); scale=largest/127; inverse=1/scale;
  /* PASS B: quantize + write */
  for(i=0;i+3<depth;i+=4){ float4 value=invalid?0:*(const float4*)(x+i);
    *(char4*)(output+row*padded+i)=rockchip_quantize_vector(value,inverse); }
}
```

**The kernel reads the fp32 input twice.** Two passes are inherent *given this structure* — the scale
`largest/127` needs the max before any element can be quantized. So the removable half is **pass A**,
and only if the max can be obtained from whoever produced the input.

Also visible in the wrapper (`quantize()`): `x.float().contiguous()` materialises a full FP32 copy
before the kernel runs. That copy is a separate label, so it is *not* part of the 46.58 ms — but it is
extra traffic worth noting.

## The measurement

`bench_quant_passes.c` — faithful to the shipped code (same `float4`/`uint4`/`char4` types, same
`bad`/`maximum` reduction, same `convertvector` quantizer), 128 rows × 2560 depth, single A76 thread,
stores made observable so nothing is optimised away. 20 repetitions × 3 runs:

| mode | ms/call | runs |
|---|---:|---|
| **pass A only** (max scan) | **0.2178** | 0.2178 / 0.2178 / 0.2181 |
| **pass B only** (quantize+write) | **0.1231** | 0.1258 / 0.1230 / 0.1231 |
| **full kernel** (A then B) | **0.3468** | 0.3485 / 0.3468 / 0.3468 |

`A + B = 0.3409` vs measured full `0.3468` ⇒ the halves compose as expected (no overlap win to be had).

**Pass A is 62.8 % of the kernel.** Applied to the measured `rockchip_quantize` total of **46.58 ms /
438 calls**:

> **candidate saving ≈ 46.58 × 62.8 % ≈ −29.3 ms** (upper bound; assumes the 438-call shape mix
> resembles this bench, which is dominated by the same 2560-wide activations the profile shows).

## The change that would realise it

Have the **producer** of each fp32 input emit the per-row max, and drop pass A from `rockchip_quantize`:

- For most calls the producer is `rockchip_dequantize` / `rockchip_dequantize_residual_add` or the
  projection output. Those kernels already hold each output row in registers while writing it, so a
  running `maximum = max(maximum, |value|)` and the `bad` inf-detect are **~2 extra vector ops per
  element on data already loaded** — nearly free.
- The wrapper then passes `(largest, invalid)` alongside the tensor, and `part()` runs only pass B.

**Bit-exactness argument (must be proven, not assumed):** pass A reduces with
`maximum = a>maximum?a:maximum` over ascending `i` in steps of 4, then a scalar tail. If the producer
applies the *identical* reduction over the *identical* values in the *identical* order while writing
them, `largest` and `invalid` are bit-identical, and pass B is unchanged ⇒ payload and scales are
byte-identical. The verification is a `uint32`/byte comparison of the full payload + scales, the
same method used for the batched-pack proof.

## What this does and does not change

| | |
|---|---|
| deficit (soak-v6 clean-5) | **+59.7 ms** (median pair Δ) |
| this candidate | **≈ −29 ms** |
| remaining | **≈ +31 ms** |
| plus rows 12-13 optimistic (−14, −6) | **≈ +11 ms** |

**Still short of a rule-clearing win**, but this is the largest honest candidate found in five forecast
revisions, and it is backed by an instruction count rather than a fraction of a roof.

## Status

**Candidate, NOT implemented and NOT measured end-to-end.** It is an upper bound from a single-shape
bench. The next steps are: (1) confirm the shape mix of the 438 calls from a profile diff; (2) build it
as a default-OFF flag; (3) prove payload+scale byte equality; (4) A/B on hardware, then a soak.

---

# Bit-exactness of the producer-side max — PROVEN

`prove_producer_max_bitexact.c`: 50 random trials × 128 rows × 2560 depth = **6,400 row reductions**,
comparing (a) pass A exactly as shipped against (b) the same reduction performed inline by a producer
that writes the rows out as `float4`.

| check | result |
|---|---|
| `largest` mismatches | **0 of 6,400** (`max|diff| = 0`) |
| `invalid`-flag mismatches | **0** |
| producer output buffer bitwise == source | **yes** |

The reduction (`maximum = a>maximum ? a : maximum` over ascending `i` in steps of 4, then the
4-lane scalar fold `for(j=1..3) if(maximum[j]>largest)`, then the scalar tail) is **order-identical**
whether performed by pass A or by the producer while writing, because both visit exactly the same
values in exactly the same sequence. **So dropping pass A is bit-exact by construction**, provided the
producer visits its rows in that order — which the `float4` write loop already does.

# The constraint that limits the win: not every input has a foldable producer

The quantize inputs come from several routes:

| route | foldable? |
|---|---|
| `dequantize` / `dequantize_residual_add` output (writes `float4` rows) | **yes** — add the max inline |
| projection output (MLA q_b, etc.) | depends on whether it writes fp32 rows |
| `scaled_input(x) = x.float()/input_scale` (an elementwise op over a materialised tensor) | **no** — needs its own pass |

So the honest expectation is **some fraction of −29.3 ms**, not the full bound. The measurement that
decides it is a profile diff showing how many of the 438 quantize calls receive a dequantize-produced
tensor versus a `scaled_input` tensor. **That has not been done yet**, so row 11 stays an
**upper bound** and the forecast should not be built on the full 29.3.

---

# Per-shape sweep: pass A is a **shape-invariant 57–63 %** of the kernel

Same harness compiled at each padded depth the profile shows (128 rows, single A76 thread, 20 reps × 3):

| depth | pass A ms | pass B ms | full ms | **pass A share** |
|---:|---:|---:|---:|---:|
| 288 | 0.0238 | 0.0138 | 0.0413 | **57.6 %** |
| 512 | 0.0433 | 0.0260 | 0.0726 | **59.6 %** |
| 768 | 0.0649 | 0.0369 | 0.1057 | **61.4 %** |
| 2304 | 0.1959 | 0.1097 | 0.3123 | **62.7 %** |
| 2560 | 0.2181 | 0.1230 | 0.3486 | **62.6 %** |
| 4096 | 0.3495 | 0.2068 | 0.5673 | **61.6 %** |
| 12288 | 1.0514 | 0.5911 | 1.6858 | **62.4 %** |

**The share is essentially constant**, so the fraction of `rockchip_quantize` attributable to pass A can
be stated with confidence even without knowing the exact call histogram: **≈ 60 %**.

Sanity check on the pooling: the arithmetic mean of the seven single-thread costs is 0.4477 ms, against
the production average of 0.1063 ms ⇒ **4.2× pool speedup**, consistent with the kernel's
`rows*depth>=32768` 4-worker path.

## What this does and does not pin down

- **Pinned:** the *fraction* (≈60 %). If the fold applies to every call, the saving is
  ≈ 0.60 × 46.58 = **−28 ms**; my earlier −29.3 used the 2560-shape's 62.8 % and is 1.3 ms optimistic.
- **Not pinned:** the *applicability*. Only calls whose input comes from a vectorised `float4` producer
  (dequantize / residual-add / elementwise) can fold the max in. For MiniCPM3 `input_scale` is
  **None** (`input_scales_sha256: None`), so `scaled_input(x)` is a **passthrough** and the producer is
  whatever materialised `part` — that is the dequantize/elementwise route, which *is* foldable.
- **Still not measured:** the actual per-route histogram of the 438 calls. That needs a profile diff
  tagging each quantize call with its producer, which is the next concrete step.

**Revised honest bound: −28 ms if all calls fold, and the fraction attributable to pass A is 57–63 %
at every shape tested.**
