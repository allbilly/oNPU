# MiniCPM3 prefill host fold round 2: residual adds folded into the dequantizers (task-23/EW round)

Written 2026-11-10 by teammate `host-fuse`. Work tree `/home/orangepi/tg-exp-fuse` (kernel files
and `model.py` re-synced to the CURRENT `tg-exp-stream`; the diffs here are exactly my changes).
**No hardware benchmark was run by this teammate.**

Bundle contains the accepted round-1 fold (`ONPU_PREFILL_QUANT_REUSE`, quantize/upload dedupe)
plus the new round-2 fold (`ONPU_PREFILL_RESIDUAL_FUSE`).

## Round-2 fold: `ONPU_PREFILL_RESIDUAL_FUSE=1`

### What it removes

Per prefill block the graph has, after the two INT8 ffn_down part matmuls:

```
COPY ROCKCHIP->CPU x2      (raw int32 in)
CPU:rockchip_dequantize x2 (one per down part)      -> two 128x2560 f32 tensors
CPU:E_28toks2A256029       (residual add: h + (d0+d1)*scale; 5-input variant)
CPU:E_128_640_4            (the other residual add: x + attn*scale)
```

and, for the attention output, one more `rockchip_dequantize` plus its residual add. Measured
labels: `rockchip_dequantize` 38.9 ms / 376 calls; residual adds `E_28toks2A256029` 35.9 ms /
123 calls and `E_128_640_4` 14.0 ms / 124 calls.

The new kernel dequantizes **all** parts of a projection in registers (same expressions as the
standing dequantizer, including the NPU's column-blocked raw layout), sums them in the
reference order, scales, and adds the residual — so neither f32 projection output is ever
written or re-read. It fires from `model.py`'s two residual adds
(`h = x+attention*residual_scale`, `return h+feed_forward*residual_scale`) through a
`_prefill_residual_add` helper that falls back to the previous expression whenever the value is
not a registered prefill projection output.

### Why it is bit-exact

* the per-part dequantization is the *same expression* as `_dequantize_tiles`
  (`(convert(int4)*activation_scale)*weight_scale`), with the same per-row activation scale,
  the same per-column weight scale, and the same source indexing — the raw INT32 tile stores the
  output columns in `ceil(n/3)` blocks of `part_width`, source index
  `start*m + local*part_width + (c-start)`, which the kernel reproduces literally;
* the parts are summed in the reference order (`d0 + d1 + ...`);
* the final residual expression is emitted as ONE expression
  (`h + sum*scale`) so clang contracts it into the same FMA the reference elementwise kernel
  uses — verified: splitting the multiply from the add changes ~1 ULP on many elements, while
  the single-expression form is uint32-identical. This was measured, not assumed;
* the fallback path (`h + value*scale`) is the exact previous expression, so with the flag off
  the graph is unchanged;
* the kernel is register-only; nothing is re-associated or re-ordered.

### Test evidence (CPU only)

`test/runtime/test_rockchip_prefill_residual_fuse.py` — **9 tests, all pass**
(`DEV=CPU ROCKCHIP_TEST=0 pytest -n2`), comparing against the REAL chain
(`dequantize_tiles` + Tensor adds + `h + value*scale`) with a **uint32 view** (bit-exact, not
allclose):

1. two-part ffn_down at MiniCPM3 shapes (`columns=2560`, `parts=4096+2304`, `residual_scale=1.4/sqrt(62)`),
   row tiles `[64,64]` and `[64,32]`, input classes typical / all-zero / inf+nan;
2. the single-part attention-output residual (same geometry, one part);
3. geometry guards: unregistered values, wrong residual shape, decode rows=1 and a plain
   materialized tensor must all fall back (return None);
4. end-to-end through the REAL classes: `RockchipInt8SplitLinear.npu` on a 128x6400 prefill input
   with CPU-emulated INT8 matmuls, flag off vs flag on, uint32-identical fused output;
5. flag off: no registrations are kept and nothing ever folds.

CPU goldens (with the round-1 file): `test_rockchip_int8`, `test_rockchip_padding`,
`test_models/test_rockchip_swiglu_ffn`, `test_rockchip_norm_quant_decode`,
`test_models/test_rockchip_wide_swiglu_decode`, `test_models/test_rockchip_minicpm3_ffn`,
`test_rockchip_prefill_quant_reuse`, `test_rockchip_prefill_residual_fuse` =>
113+ passed, 8 skipped (the 3 `test_rockchip_norm_quant.py` failures are pre-existing on
untouched `tg-exp-stream`).

Test command:
```
cd /home/orangepi/tg-exp-fuse && DEV=CPU ROCKCHIP_TEST=0 \
  /home/orangepi/tinygrad/.venv/bin/python -m pytest \
  test/runtime/test_rockchip_int8.py test/runtime/test_rockchip_padding.py \
  test/models/test_rockchip_swiglu_ffn.py test/runtime/test_rockchip_norm_quant_decode.py \
  test/models/test_rockchip_wide_swiglu_decode.py test/models/test_rockchip_minicpm3_ffn.py \
  test/runtime/test_rockchip_prefill_quant_reuse.py \
  test/runtime/test_rockchip_prefill_residual_fuse.py -q -n2
```

### Expected saving (arithmetic, profile rates)

Per block, traffic currently spent on the two down dequantizers + the ffn residual add:
dequant reads the two raw tiles (2x1.31 MB) and writes two f32 tensors (2x1.31 MB);
the residual add reads `h` + both f32 tensors (3x1.31 MB) and writes the block output
(1.31 MB) => **11.8 MB/block**. The fused kernel reads `h` + the same two raw tiles (3x1.31 MB)
and writes the block output (1.31 MB) => **5.2 MB/block**. Removed: **6.6 MB/block**.
Same reasoning for the attention-output residual: 2.6 MB/block removed.
Total removed **9.2 MB/block x 62 = 570 MB/prefill**. At the residual-add label's measured
effective rate (`E_28toks2A256029` 5.2 MB in 292 us = 18 GB/s) that is **~30 ms**; being
conservative (the fused kernel is 4-thread parallel, the elementwise reference is not, so part
of the win is already counted in the dequant rate) quote **~20-28 ms**, plus 3 fewer launches
per block (~190 launches/prefill).

### Env for the hardware A/B

```
ONPU_PREFILL_RESIDUAL_FUSE=1     # this round: ~20-28 ms
ONPU_PREFILL_QUANT_REUSE=1       # round 1 (accepted): ~12-15 ms
```
Both default OFF, independent, bit-exact, no CLI change, compose with every other lever.

## Candidate 2 from the brief is ALREADY SHIPPED (measured no-op to re-fold)

The prefill FFN chain `dequantize(gate,up int32) -> swiglu -> quantize(down payload)` is already
ONE CPU kernel: `pack_swiglu_projection` (`_pack_projection`/`_program`, with `project()`
dequantizing both raw tiles, the exact SiLU, `rockchip_quantize_vector`, and `payload_layout`
writing the two down payloads). The prefill label list has exactly ONE
`CPU:rockchip_int8_swiglu_pack` call per block (62/prefill) and NO gate/up dequantize launches -
the four `COPY:ROCKCHIP->CPU` raw downloads feed the pack directly. The 76.4 ms is the pack's
own compute: 128 rows x 6400 activations = 819,200 elements in 1.23 ms across 4 pool workers =
6 ns/element (~13.5 cycles/worker) vs ~340 us of traffic, i.e. **compute-bound, no round trip
left to remove**. Faster math or fewer passes are the only options there, not a launch fold.

## Files to copy (patch vs current tg-exp-stream)

```
tinygrad/llm/kernels/rockchip_int8.py   (round-2 fold + round-1 quantize memo)
tinygrad/llm/kernels/rockchip.py        (per-forward memo clear)
tinygrad/llm/model.py                   (_prefill_residual_add helper + the two hooks)
test/runtime/test_rockchip_prefill_residual_fuse.py  (new, CPU goldens only)
test/runtime/test_rockchip_prefill_quant_reuse.py    (round 1, CPU goldens only)
```
`SHA256SUMS` in this directory.
