# 128-row prefill tiles via K-split — BLOCKED implementation notes (2026-11-10, round 6)

The lever remains valid on paper (raw INT8 dot products are exact in int32, so
splitting K into parts <=2048 and summing the parts is bit-identical; the code
already has a dormant `k_parts` branch that forces `tile_rows=128`). Attempted
implementation and the concrete blockers found:

## What was implemented (then reverted)
- `ONPU_PREFILL_K128` (0/1/2) in rockchip_int8.py: at prepare time slice the
  packed weight `(n//32, k//32, 32, 32)` along the K-blocks axis into parts from
  `_k_split_parts()` and keep them per tile (`prefill_k_parts`); route the
  prefill path (`raw_projection`) and the fused FFN pack
  (rockchip_gelu_ffn.py) through `_sum_k_parts` with `tile_rows=128`.
- The first bug (wrong axis, K-blocks are axis 1) was fixed; the prefill then
  failed inside `_split_payload` with `NotImplementedError: needs a renderer`
  from tinygrad's kernel compilation: `_split_payload` builds the per-part
  activation payload with Tensor ops (`slice/contiguous/cat`) inside the
  *captured replay* graph, which the custom renderer cannot compile there.
- Memory cost: the K-split weight copies add ~+2.0 GB (joint gate+up only) or
  ~+3.6 GB (all depth>2048 projections) to the 3.99 GB of resident NPU weights
  — the 3 x 3.22 GB IOMMU domains can hold it (~7.6 GB total), but the benchmark
  was already at ~9.4 GB RSS, so this is tight.

## What is needed to unblock
1. Replace `_split_payload`'s Tensor-op path with a **custom C kernel** that
   copies the per-row K slices (and the 64-byte-aligned header) into a
   contiguous per-part payload (like the existing quantize/pack kernels), so no
   arbitrary tinygrad ops are scheduled inside the replay.
2. Verify the CNA accepts rows=128 with k<=2048 (unverified: the hardware test
   never reached the NPU matmul).
3. Re-check the DRAM/IOMMU-domain budget with the weight copies; if too tight,
   restrict the flag to the joint gate+up (scope 2, ~-50 ms net after the host
   adds) — or use an NPU-side accumulate (chained PC tasks into one int32
   output, like the grouped down path) to avoid the host int32 sums entirely.

Expected gain if it works: NPU prefill ~462 -> ~280-300 ms (weights streamed
once instead of twice for 128-token prompts); ~-105 ms for the joint gate+up
alone, ~-180 ms for all depth>2048 projections.
