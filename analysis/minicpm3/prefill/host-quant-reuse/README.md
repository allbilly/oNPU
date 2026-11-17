# MiniCPM3 prefill host fold: memoized INT8 activation quantize for MLA q_a/kv_a (task-23)

Written 2026-11-10 by teammate `host-fuse`. Work tree `/home/orangepi/tg-exp-fuse`
(synced to the current `tg-exp-stream` kernel files; this patch is ONLY the two files
below + one new test). **No hardware benchmark was run by this teammate.**

## The fold

`MLATransformerBlock._attention` (model.py:453/461) calls `attn_q_a(x)` and
`attn_kv_a_mqa(x)` on the SAME normalized hidden state. Both are INT8 linears with
`padded_depth(2560) = 2560`, so for every 64-row prefill tile both call
`quantize(part, k=2560)` on the identical view and produce byte-identical payloads and
activation scales, and both upload that payload to the NPU. That is **2 redundant quantize
launches + 2 redundant payload uploads per block** (the prefill label list shows
`quantize x4, COPY x4` before the q_a/kv_a matmuls: 2 row tiles x 2 projections).

New default-OFF flag **`ONPU_PREFILL_QUANT_REUSE=1`**:
* `rockchip_int8.quantize()` memoizes `(payload, scales)` for one forward pass, keyed on
  `(storage Buffer object, buffer arg, view uop key, padded, sdk_prefill)` for CPU fp32
  activation tiles of <=128 rows and `weight=False`. The same tensor is handed to both
  consumers, so the graph contains ONE quantize launch instead of two.
* `raw_int8_matmul()` shares the CPU->NPU payload upload per `(payload buffer, device)` in
  the same memo, so the duplicated projections upload once.
* `rockchip.py`'s `in_phase.run()` calls `clear_quantize_reuse()` before every captured
  invocation, so no payload can ever cross forwards/tokens/chunks.

## Why it is bit-exact

The two reference launches run the SAME quantize kernel on the SAME input values with the
same `padded`/`k` and `sdk_prefill` layout, so their payload bytes and activation scales are
identical by construction; the memo changes only WHICH of the two identical buffers the
second matmul reads. Payloads are inputs to the weight matmuls (never written by them), and
the upload memo returns one byte-identical device copy. No arithmetic is reordered, fused or
re-associated anywhere.

## Test evidence (CPU only)

`test/runtime/test_rockchip_prefill_quant_reuse.py` — 8 tests, all pass:

1. **key equivalence**: two independently constructed
   `capacity_input(x).reshape(-1,2560)[start:start+64]` views of one buffer (the exact
   pattern both projections use) share a key; different row tiles, different buffers,
   different `sdk_prefill` do NOT.
2. **memo + bit-exactness**: memo returns the same uops; payload AND activation scales equal
   the un-memoized reference with `np.array_equal` for both tiles.
3. **default off**: flag off keeps two independent quantize launches (different uops, empty
   memo); the memo is cleared per forward.
4. **edge inputs**: typical / all-zero / inf+nan rows — payload and scales identical
   (NaN-aware).
5. **no false sharing**: two distinct activations of the same geometry produce distinct
   payloads and two memo entries.
6. **integration on the real prefill path** (two `RockchipInt8Linear`s 2560->768 and
   2560->288, the MiniCPM3 q_a/kv_a shapes, `int8_weight_device` and `raw_int8_matmul`
   CPU-emulated, 128-row input): flag off = **4 quantize launches**, flag on = **2**, and
   both projections' outputs are bit-identical between the two flags.
7. CPU goldens: `test_rockchip_int8`, `test_rockchip_padding`, `test_models/test_rockchip_swiglu_ffn`,
   `test_rockchip_norm_quant_decode`, `test_models/test_rockchip_wide_swiglu_decode`,
   `test_models/test_rockchip_minicpm3_ffn` + the new file = **113 passed, 8 skipped,
   8 subtests**. The 3 `test/runtime/test_rockchip_norm_quant.py` failures are pre-existing
   (identical on untouched `tg-exp-stream`).

Test command:
```
cd /home/orangepi/tg-exp-fuse && DEV=CPU ROCKCHIP_TEST=0 \
  /home/orangepi/tinygrad/.venv/bin/python -m pytest \
  test/runtime/test_rockchip_int8.py test/runtime/test_rockchip_padding.py \
  test/models/test_rockchip_swiglu_ffn.py test/runtime/test_rockchip_norm_quant_decode.py \
  test/models/test_rockchip_wide_swiglu_decode.py test/models/test_rockchip_minicpm3_ffn.py \
  test/runtime/test_rockchip_prefill_quant_reuse.py -q -n2
```

## Expected TTFT mechanism and saving

Prefill profile (`analysis/minicpm3/prefill/profile-current/profile.jsonl`, record 0 =
prefill only, 932 submit events / 2,802 tasks, label sum 1899 ms ≈ TTFT 1912):

The same record has **934 `ROCKCHIP:` label calls**; `minicpm3-backend.json` also records 934
captured prefill program calls. The two-call difference from the submit counter is unresolved, so do
not use 932 as the NPU-label call count.

* `CPU:rockchip_quantize` = 58.17 ms / 562 calls = **103.5 us/call**.
* the q_a/kv_a tiles are 64 rows x k=2560: read 64x2560x4 = 655 KB twice, write 164 KB ->
  ~100-115 us/call.
* `COPY:CPU->ROCKCHIP` = 7.12 ms / 453 calls = 15.7 us/call; the payload is 164 KB -> ~8-12 us.

Removed: **124 quantize launches** (2/block x 62) and **124 payload uploads**:
`124 x ~105 us = ~13 ms` + `124 x ~10 us = ~1.2 ms` => **~12-15 ms off TTFT** (0.7-0.9% of
1683.9 ms). Exact number depends on the per-call time of those particular tiles, which the
profile only reports as a label average.

Bonus, same mechanism, decode: q_a/kv_a quantize the same 1x2560 row every token, so decode
saves one quantize + one upload per block (62 launches/token, ~5-7 us each => ~0.3-0.4
ms/token, roughly +0.2% decode on top of the current +3.89%).

## A/B

Add to the MiniCPM3 prefill run env: **`ONPU_PREFILL_QUANT_REUSE=1`**. No CLI change, no
interaction with the other levers (it is pure launch/traffic removal; the NPU work is
unchanged). Gates unchanged: 64-token `generated_ids` (reference `[59320, 0]` for the
2-token probe / the 64-token reference for the soak) bit-identical and the same placement.

## Files to copy (patch vs tg-exp-stream)

```
tinygrad/llm/kernels/rockchip_int8.py   (+84 diff lines: flag, memo, shared upload)
tinygrad/llm/kernels/rockchip.py        (+13 diff lines: per-forward clear in in_phase.run)
test/runtime/test_rockchip_prefill_quant_reuse.py   (new, CPU goldens only)
```
`SHA256SUMS` in this directory.

## Next candidate if more is wanted (not implemented)

Candidate 1 from the task: fold the final residual add into the down-part dequantize kernel
(`analysis/minicpm3/prefill/e-labels/E_LABEL_MAP.md` §1). The label `E_28toks2A256029`
(35.9 ms / 123 calls, ~22 GB/s so bandwidth-bound) is the block-output residual add; the two
down-part dequantizers cost 2 x ~104 us and their f32 outputs are re-read by that add. A
fused "dequant part0 + part1 + sum + `h + value*scale`" kernel would remove ~5.2 MB of
traffic per block (~320 MB/prefill at 22 GB/s ≈ **14 ms**) assuming the add is not already
partially fused. It needs a registry hook on the down projection output + a model.py
residual-add helper, and careful FMA-contraction control (`h + value*scale`), so it is a
larger change than the quantize memo shipped here.
