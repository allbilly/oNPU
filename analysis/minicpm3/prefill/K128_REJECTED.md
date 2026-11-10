# 128-row prefill tiles via K-split — REJECTED empirically (2026-11-10, round 7)

The K-split path was made to *run* and it is bit-exact, but it is **slower** than
the current 2x64-row full-K tiling. Reverted; tree back to the committed snapshot.

## Implementation that ran (behind ONPU_PREFILL_K128; now removed)
- `RockchipInt8Linear.prepare()` builds, per packed tile, K-part weight tensors
  from the same INT8 codes on the CPU (slicing along the K-block axis and
  uploading each part with `int8_weight_device(n*k_part)`); decode keeps the
  original full-K tiles.
- `raw_projection()` and the fused FFN pack route prefill through the dormant
  `k_parts` branch (`tile_rows=128`, `_sum_k_parts` int32 sums), with
  `_split_payload` replaced by a byte-copy CPU kernel
  (`rockchip_payload_split`, unit-tested byte-identical) to avoid compiling
  generic Tensor ops inside the captured replay.

## Measured result (prefill probe, full lever stack, flag=2 joint only)
- Runs complete, **ids bit-exact** (59320,0), no errors.
- NPU labels changed as designed: `64_12288_2560` (209.6 ms) became
  `128_12288_2048` (130.7 ms) + `128_12288_512` (**95.1 ms**) = **225.8 ms**.
- TTFT **2000.3 / 1999.1 ms** vs the 1850.5 / 1853.1 ms baseline.
- NPU allocations grew from 3.99 GB (dom0+dom1 3.22+0.77) to 6.21 GB
  (3.21+3.00), i.e. the part copies moved weight data into a second domain.

## Why it loses
- The k=512 second part is pathologically slow (95 ms for 6.3 MB of weights and
  a 128x12288 int32 output): the extra int32 output traffic (128-row tiles write
  6.3 MB per submit vs 3.1 MB for 64 rows) and the small-K task efficiency more
  than eat the halved weight streaming.
- Net: -105 ms of weight streaming, +150 ms of measured NPU time.

## Conclusion
Keep the current 2 x 64-row full-K prefill tiling. Further prefill NPU gains
need the SDK M128/A16/C4 tiling work (model-specific, multi-week), not a K-split
of the current raw path. The remaining prefill levers are host-side (E_* layout
folding ~140 ms, padded score stride ~40-60 ms, projection/softmax work).
