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
