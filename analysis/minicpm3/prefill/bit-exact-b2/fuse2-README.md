# fuse2 — MiniCPM3 prefill: structural quantize share + residual-fold round 2 (CPU-only round)

Work tree `/home/orangepi/tg-exp-fuse2` (`cp -al` of `tg-exp-be-clean`, then hardlinks broken
for every edited file). Baselines used for the diffs here: **`/home/orangepi/tg-exp-be-clean`**.
No hardware command was run; no tree other than `tg-exp-fuse2` was intentionally written.

Two independent, default-OFF flags:

| flag | state | CPU proof |
|---|---|---|
| `ONPU_PREFILL_QUANT_SHARE=1` | **DONE, bit-exact by construction** | 4 tests, byte/uint32 equality |
| `ONPU_PREFILL_RESIDUAL_FUSE=1` | **not hardware-qualified**, left default-OFF | 11 tests, uint32 equality on the real chain |

## 1. `ONPU_PREFILL_QUANT_SHARE` — the real fold for the duplicate q_a/kv_a quantize

`MLATransformerBlock._attention` calls `attn_q_a(x)` and `attn_kv_a_mqa(x)` on the same
normalized hidden state; both are INT8 linears with k=2560, so for every 64-row tile the two
projections quantize identical bytes and upload the payload twice (2 redundant launches per
block x 62 blocks = 124 of the 445 `CPU:rockchip_quantize` calls per prefill).

The per-forward quantize memo cannot hit because each projection materialises its own
`capacity_input(x)` padded copy, so the quantize inputs are different UOps with the same bytes.
This fold shares **structurally**: `raw_projection` keys a per-forward cache on the *identity of
the input Tensor's UOp* (`UOp.__hash__` is structural but `__eq__` is identity, and the cache
holds the UOp strongly, so a hit means literally the same producer node — a different buffer of
the same shape can never match). The second consumer receives the **same payload tensor**
(same buffer, no recompute) and the same uploaded device tensor, so bytes and scales cannot
differ. Only concrete multi-row CPU FP32 prefill activations with no input scales, one packed
weight tile, no K split and no SDK layout are shared; decode (1 row) never shares. Cleared once
per captured forward in `llm/kernels/rockchip.py` next to the existing hook.

## 2. `ONPU_PREFILL_RESIDUAL_FUSE` (round 2, ported from `/home/orangepi/tg-exp-be`)

Ported verbatim from the debug tree (guards that make it fire on the symbolic prefill graph:
`max_shape` row checks, registration with `rows = prod(max_shape[:-1])`, `capacity_input` +
concrete reshape for the custom-kernel input, symbolic `shrink` back). Default OFF.

**What this round found and fixed about the previous "bit-exact" proof**

* the shipped CPU test registered a **2-D** dequantizer and folded a **2-D** value, but
  `try_prefill_residual` requires a 3-D `(1, rows, columns)` value — i.e. the test never
  exercised the path the real graph takes (the projection returns `dequant.reshape(...).shrink()`).
  That test currently FAILS on `tg-exp-be` for exactly this reason. The fixture here registers on
  the 2-D dequantizer and consumes the 3-D projection output, like `RockchipInt8Linear.npu` does.
* with that fidelity fix the fused kernel is **uint32-identical** to
  `dequantize_tiles` + `Tensor` adds + `h + value*scale` on this box (same aarch64, same clang
  `-O2` as the real backend), so hypothesis (a) **FP contraction/FMA** is refuted as the cause:
  the single-expression `h + sum*scale` is contracted to the same FMA the reference elementwise
  kernel emits. Splitting the multiply from the add does change ~1 ULP, which is why the
  expression is emitted as one statement.
* hypothesis about cross-block operand mixing is refuted too: two blocks with identical geometry
  and different data fold with their own operands (identity-keyed registration).
* hypothesis (d): the fold is only generated at the padded (max-shape) row count and is guarded
  by `max_shape`; a *concrete* short row count falls back byte-identically. In the captured graph
  the row dim is symbolic (vmax 128) so the guard passes, which is what the hardware log shows
  (`[LEV] residual FUSE rows=128 columns=2560 hidden=(1, 128, 2560)`).

**So the hardware divergence is NOT reproduced on CPU** and must be non-arithmetic. Ranked
remaining causes (all outside what a CPU fixture can see):

1. `capacity_input(hidden)` → `pad_to((1,128,2560))` on a **symbolic** row dim: the second fold's
   residual is the first fold's output viewed through a symbolic `shrink`, so the pad amount is
   symbolic (`128 - toks`). If that pad does not materialise the rows the kernel reads, the
   second fold silently reads the wrong residual rows — the only operand unique to the second
   fold and the only one the fixture cannot build.
2. `hidden` being a lazy view with a different row stride than `columns` (the kernel assumes a
   contiguous `(rows, columns)` flat read at `rows*columns`).
3. The real raw int32 tiles come from NPU matmuls (`COPY ROCKCHIP->CPU`); the fixture uses
   host-built tiles with the same index algebra.

Next hardware probe (cheap, decisive): run the prefill once with
`ONPU_DEBUG_LEVERS=1 ONPU_PREFILL_RESIDUAL_FUSE=1` and, per block, dump
`capacity_input(h).reshape(128,2560)[:2]` vs `x.reshape(128,2560)[:2]` — if they differ for
blocks > 0 the pad path (cause 1) is the break; if they match, dump the fused kernel's raw/sa/sw
against the reference dequantizer's operands for the same block.

## Files (see `SHA256SUMS`)

```
tinygrad/llm/kernels/rockchip_int8.py   +257/-0 lines vs be-clean (share + residual fold + upload dedupe)
tinygrad/llm/kernels/rockchip.py        +4 lines   (per-forward share clear)
tinygrad/llm/model.py                   +16/-0     (_prefill_residual_add + 2 hooks)
test/runtime/test_rockchip_prefill_quant_share.py     (new, 4 tests)
test/runtime/test_rockchip_prefill_residual_fuse.py   (rewritten, 11 tests)
```

## Test command / result

```
cd /home/orangepi/tg-exp-fuse2 && DEV=CPU ROCKCHIP_TEST=0 PYTHONPATH=. \
  /home/orangepi/tinygrad/.venv/bin/python -m pytest \
  test/runtime/test_rockchip_int8.py test/runtime/test_rockchip_padding.py \
  test/runtime/test_rockchip_prefill_quant_share.py test/runtime/test_rockchip_prefill_residual_fuse.py \
  test/models/test_rockchip_minicpm3_ffn.py test/models/test_rockchip_swiglu_ffn.py \
  test/models/test_rockchip_int8_row_fold.py -q -n2
=> 84 passed, 7 skipped, 8 subtests passed
```

Flag-off is the exact previous expression everywhere: `_prefill_residual_add` falls back to
`h+value*scale`, the registration helpers return immediately, and `_shared_payload_upload`
degrades to `payload.to(device)`. The tests assert that the flag-off path produces the same
bytes/uint32s and performs the same number of quantize launches (4 vs 2 for the share, 0
registrations for the fold).

## Expected saving (label arithmetic from the qualified profile, no hardware claim)

* residual fold: it removes BOTH per-block residual adds (`CPU:E_28toks2A256029` 36 ms/123 calls
  + `CPU:E_128_640_4` 22 ms/124 calls = **58 ms**) and one `rockchip_dequantize` per folded
  projection (124 x 0.106 ms ≈ **13 ms**), and adds back its own kernel: traffic per block drops
  from ~6.6 MB (attn) + ~10.5 MB (ffn) to ~3.9 + ~5.2 MB, i.e. **-7.8 MB/block x 62 = -484 MB**
  of the prefill's host traffic, ~27 ms at the residual label's own 18 GB/s. Defensible:
  **-20…-30 ms**, plus ~190 fewer launches. (The brief's -80…-110 ms for the pair is optimistic
  against these labels: the total residual-add+folded-dequant label time is only ~71 ms.)
* share: 124 of 445 `rockchip_quantize` calls removed (0.130 ms each) = **-16 ms**, plus 124
  avoided 164 KB payload uploads (~-4…-7 ms). Defensible: **-20 ms**.
* pair: **~-40…-50 ms** TTFT.
