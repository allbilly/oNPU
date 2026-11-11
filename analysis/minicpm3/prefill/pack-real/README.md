# The pack kernel: I was analysing the WRONG kernel for three rounds

**Correction, 2026-11-11 23:25.** My forecasts carried a "SwiGLU pack" analysis of
`rockchip_int8_ffn_pack` (`rockchip_int8.py:1021`), including a ternary-chain split worth "≤ −5.6 ms"
and an emitted-C capture. **Production never runs that kernel.** The profiled label is
`CPU:rockchip_int8_swiglu_pack`, and `rockchip_int8_ffn_pack` **does not appear in any prefill
profile at all** (checked `arms/F32W2-ON1/profile.jsonl`: zero occurrences).

The kernel that actually runs is **`rockchip_int8_swiglu_pack`** from
`tinygrad/llm/kernels/rockchip_swiglu_ksplit.py:99`, which is a completely different implementation:

| | `_ffn_pack` (what I analysed) | `rockchip_int8_swiglu_pack` (**what runs**) |
|---|---|---|
| file | `rockchip_int8.py:1021` | `rockchip_swiglu_ksplit.py:99` |
| shape | depth 6400, `float values[6400]` | **hidden 4864**, two groups (4096 + 768) |
| per-worker buffer | `float values[6400]` = 25 KB | **`float4 batch_values[1024][4]` = 64 KB** |
| loop order | `for(c) { gate,up; value; store }` | **`for(row+=4) { 4 lanes batched, `project` ×8** |
| addressing | `project()` with a 2-level ternary | `_batched_projection_loop(...,16,True)` |
| output | int8 + scales | **float header segments + int8 body** (`(0,0,2048)`,`(262656,2048,2048)`, `(525312,0,768)`) |
| present in profile | **never** | **77.45 ms / 62 calls** |

**Consequences for the forecast: row 2 (the "3-segment ternary split, ≤ −5.6 ms") is about a kernel
that is not in the hot path. It is WITHDRAWN — it was never a real opportunity.**

## What the real kernel's numbers say

| quantity | value |
|---|---:|
| measured | **77.45 ms / 62 calls = 1.249 ms/call** |
| elements per call | **622,592** = 128 rows × 4864 hidden |
| core-cycles (4 workers × 2.256 GHz) | **11.27 M** |
| ⇒ cost per element | **18.1 cycles** = **72.4 cycles per 4-lane vector** |
| per-worker stack | **`float4 batch_values[1024][4]` = 65,536 B = 64 KB** |
| input | joint raw `128 × 9728 int32` = **4.98 MB** |
| float header writes | 2048 floats × 128 rows = **1.05 MB** |

**The 64 KB per-worker stack buffer is exactly the size of an A76 L1D.** Four workers therefore
demand **256 KB of private hot buffer from a 64 KB-per-core L1** — every worker's own `batch_values`
(the activations for its 4-row batch) competes with `raw`, `sw`, and the output stream for the same
cache. That is a *concrete, testable mechanism*: the kernel batches 4 rows × 1024 float4 (= full 4096
group) in registers-memory before doing the packing pass, so the working set cannot stay resident.

**But this is a hypothesis, not a measurement.** I have been wrong twice today by quoting
mechanisms I had not verified. So this row carries **no number** until someone builds the variant that
loads `batch_values` per 128-column chunk instead of per full group and measures it.

## What is now retracted from the forecast

1. **Row 2 (ternary split, ≤ −5.6 ms)** — wrong kernel. Withdrawn.
2. **The "13.93 MB / 11.2 GB/s / 47 % DRAM" accounting** — wrong kernel *and* wrong cache assumption
   (already retracted last round; now doubly invalid).
3. **The `-36.5 ms` claim** — dead with the above.
4. **`static_layout` analysis** — that flag governs `_ffn_pack`'s rendering, i.e. it affects a kernel
   that is not executed in prefill. This *explains* why its pack label stayed flat (76.69 vs 77.08)
   while the wall moved +220 ms: it perturbed a path whose only effect there is layout/registration
   changes (and it silently disabled the residual fold). **The A1/A2 measurement stands; the
   explanation is now stronger.**

## The correct next step

Analyse `rockchip_swiglu_ksplit.py`'s emitted kernel: `_batched_projection_loop(..., 4, True, 16, True)`
with `batch_values[1024][4]`, and determine whether the per-group batching (write all 4096 columns
then re-read them to pack) can be **chunked** so the working set fits L1 (e.g. 128-column chunks,
`batch_values[128][4]` = 8 KB per worker). If the 72.4 cycles/vector is cache-stop-forwarding, this is
the largest single host item (77.45 ms = 5.2 % of TTFT). If it is the `exp2` polynomial, it is not.

Verification required before any number is quoted: emitted asm census + a chunked-variant byte-equality
proof + hardware A/B.

---

# BREAKTHROUGH: the batched exp2 path is fully implemented but UNREACHABLE by flag order

Investigated the *real* kernel's source and found that `_program` computes:

```python
sdk_batch4 = (static_layout and rows==128 and row_batch==4 and channel_scratch and (
    hidden==4864 and depths==(4096,768) and activation=='silu'
    and tiles==(ProjectionTile(0,128,0,9728,0,True),)))
batched_pack = bool(batched_pack and sdk_batch4 and ONPU_EXP2_FAST_PATH and ONPU_EXP2_SCALE_BITS)
```

**`batched_pack` requires FOUR flags simultaneously**: `ONPU_SWIGLU_BATCHED_PACK=1`,
**`ONPU_SWIGLU_CHANNEL_SCRATCH=1`**, `ONPU_EXP2_FAST_PATH=1`, `ONPU_EXP2_SCALE_BITS=1`.
The shipped soak env sets `ONPU_EXP2_FAST_PATH=1` and `ONPU_EXP2_SCALE_BITS=1` **but NOT
`ONPU_SWIGLU_CHANNEL_SCRATCH`**, so **`sdk_batch4` is False in every benchmark ever run and the entire
batched path has never executed.**

Verified by rendering: with `CHANNEL_SCRATCH=0` the source is **27,681 bytes with 0 `exp2_batch4`
calls**; with `CHANNEL_SCRATCH=1` it is **29,877 bytes with 5 `exp2_batch4` calls** and
`rockchip_quantize_bounded_vector` present.

## What the batched path buys (and why it is bit-exact)

1. **exp2 guard batching.** `rockchip_exp2_vector` guards each call:
   `if(__builtin_reduce_max(|x|bits) >= 0x42fa0000) return rockchip_exp2_slow(x);`
   The batched form does **one** guard for **four** lanes (`m0..m3` → `a,b, mag`) then calls
   `rockchip_exp2_unchecked` four times. `rockchip_exp2_unchecked` is the **identical** arithmetic
   (same `q`, same `s`, same 7-step Horner, same `bitcast + q*0x800000`) — **bit-exact** whenever the
   guard passes, and the guard is equivalent (max over the 4 magnitudes, same threshold).
2. **`rockchip_quantize_bounded_vector`** replaces the clamped quantizer with inline asm
   `fcvtns` (signed saturating nearest-even) and **drops two clamp compares per element**
   (`q>127?127`, `q<-127?-127`). The source comment states the bound holds because
   `scale = largest/127`, so the conversion cannot exceed `[-127,127]` ⇒ **bit-exact**.
3. **`ONPU_SWIGLU_C4_PREFETCH=16`** becomes active (prefetch on the raw stream 16 columns ahead).

## Predicted saving — COUNTED, not a fraction of a roof

- guard batching: ~7 vector ops saved per 4-lane iteration
- clamp removal: ~2 ops per element → ~8 ops per 4-lane iteration
- **~15 ops per 4-lane iteration × 155,648 iterations = 2.33 M ops**
- at 2 vector ops/cycle × 4 cores × 2.256 GHz ⇒ **0.129 ms/call ⇒ ≈ 8.0 ms/prefill** (upper bound)

That is a **small** win, but it is **free** (no code to write — a flag combination) and **bit-exact by
construction**. It also does not conflict with anything else.

**Status: HYPOTHESIS-BACKED, NOT MEASURED.** The 8.0 ms is an ops-removed upper bound; it must be A/B'd
on hardware with byte-equality on the int8 payload + fp16 header + scales before it counts.

## What this replaces

Row 1 of the forecast (two-pass scratch rewrite, "−46.7 ms") is **DISPROVEN by this same investigation**:
the kernel is **issue-bound** (~40 vector ops/element at 18.1 measured cycles/element ≈ the 2-op/cycle
issue limit), and it streams raw at only **4.0 GB/s** — 6× below the 23.9 GB/s ceiling — so it is
**never waiting on memory**. The 64 KB `batch_values[4][4096]` scratch is real but **secondary**;
removing it would ADD a 0.208 ms raw re-read with **no instruction saving** ⇒ **NEGATIVE**. Withdrawn.
