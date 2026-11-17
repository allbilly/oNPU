# `ONPU_SWIGLU_CHANNEL_SCRATCH` + `ONPU_SWIGLU_BATCHED_PACK`: a real, free, bit-exact win (−5.9 ms)

The batched-exp2 pack path was fully implemented but **never executed in any benchmark**, because
`sdk_batch4` requires four flags at once and the shipped env sets only two of them. Enabling the
missing pair activates it. ABBA on hardware, four arms, all ids 64/64.

## Why the path was dead

From `rockchip_gelu_ffn.py:309-313`:

```python
sdk_batch4 = (static_layout and rows==128 and row_batch==4 and channel_scratch and (
    hidden==4864 and depths==(4096,768) and activation=='silu'
    and tiles==(ProjectionTile(0,128,0,9728,0,True),)))
batched_pack = bool(batched_pack and sdk_batch4 and ONPU_EXP2_FAST_PATH and ONPU_EXP2_SCALE_BITS)
```

- shipped env has `ONPU_EXP2_FAST_PATH=1`, `ONPU_EXP2_SCALE_BITS=1`, `ONPU_SWIGLU_PREFILL_ROWS=4`
- shipped env **never** sets `ONPU_SWIGLU_CHANNEL_SCRATCH` ⇒ `channel_scratch=False` ⇒ `sdk_batch4=False`
- ⇒ `batched_pack=False` **in every benchmark this project has ever run**.

Verified with no compile, by rendering the source: OFF = **27,681 bytes / 0 `exp2_batch4` calls**;
ON = **29,877 bytes / 5 `exp2_batch4` calls** + `rockchip_quantize_bounded_vector`.

## Hardware ABBA (four arms, 55 °C gate, single-owner clean, ids gate)

Env BASE = soak-v5 candidate (8 levers). BATCHED = BASE **+** `ONPU_SWIGLU_BATCHED_PACK=1
ONPU_SWIGLU_CHANNEL_SCRATCH=1 ONPU_EXP2_FAST_PATH=1 ONPU_EXP2_SCALE_BITS=1`.

| order | arm | TTFT | label sum | **pack label** | ids |
|---|---|---:|---:|---:|---|
| 1st | A3-BASE | 1466.16 | 1456 | **76.30** | 64/64 |
| 1st | A3-BATCHED | **1460.82** | 1451 | **71.55** | 64/64 |
| 2nd | A3-BATCHED2 | **1465.38** | 1455 | **72.27** | 64/64 |
| 2nd | A3-BASE2 | 1471.85 | 1462 | **76.65** | 64/64 |

- **wall**: BASE mean (1466.16, 1471.85) = **1469.01**; BATCHED mean (1460.82, 1465.38) = **1463.10**
  ⇒ **ABBA −5.91 ms**
- **both pairs negative**: pair 1 −5.34, pair 2 −6.47 ⇒ **sign 2/2**
- **the pack label itself**: 76.30 / 76.65 → 71.55 / 72.27 ⇒ **−4.57 ms**, which matches the wall delta
  (the mechanism is where it was predicted, not a coincidence of drift)
- label sums move −5 / −7 ms consistently
- **ids 64/64 on all four arms**

The counted upper bound was **≤ 8.0 ms**; measured **5.9 ms**. Consistent.

## What the three sub-changes do (all bit-exact by construction)

1. **exp2 guard batching.** `rockchip_exp2_vector` guards each call individually
   (`if(reduce_max(|x|bits)>=0x42fa0000) return slow(x)`). The batched form takes **one** guard over
   four lanes then calls `rockchip_exp2_unchecked` 4×, which computes the *identical* expression
   (same `q`, same `s`, same 7-coefficient Horner order, same `bitcast + q*0x800000`).
2. **`rockchip_quantize_bounded_vector`**: inline `fcvtns` (signed saturating nearest-even) replaces
   `round_even` + two clamp compares. The clamps are provably redundant because `scale = largest/127`.
3. **`ONPU_SWIGLU_C4_PREFETCH=16`** becomes active (prefetch the raw stream 16 columns ahead).

## Status

**Default-OFF is still correct** (it changes layout), but this is the first **new** lever added in
several rounds and it is free: no code change, only flags, and ids are unchanged on hardware.

**Caveat:** this was a 2-pair ABBA in one window, not a pre-registered 7-pair soak. −5.9 ms is
plausible and label-confirmed, but per this project's rules it counts as **measured-but-not-soak-
validated** until a soak covers it. It is recorded here as **−5.9 ms, provisional**.

This is an isolated local lever result, not a MiniCPM3-versus-RKLLM prefill win. The shipped
exact-FP32 build still loses across the five strict-clock cohorts; do not add this delta to other
isolated candidates or call the combined path qualified without a matched cohort.

Files: `A3-*.json` arm reports (ids, clocks, temps, source hashes). Logs `/tmp/a3_*.log`.
