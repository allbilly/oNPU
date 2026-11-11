# e2 candidate — fold the per-tile activation-quantize materialisation (E_* prefill copies)

Session 4 follow-up (2026-11-10). Patch bundle against **current**
`/home/orangepi/tg-exp-stream` (base verified: only the 4 files in `files/`
differ from the stream, plus two new tests and the offline label-dump tool).
Work tree: `/home/orangepi/tg-exp-e2` (hardlink copy).

Two independent, default-OFF flags; together they remove the per-tile
materialisation of the tensor that feeds the prefill activation quantizer:

```
ONPU_INT8_ROW_FOLD=1        # quantize a row window of the shared dense buffer in place
ONPU_MLA_VALUE_ROWMAJOR=1   # value projection writes the row-major layout directly
```

## What is removed (root cause of `E_64_40_16_4`, 35.1 ms / 124 calls = 2 per layer)

In `RockchipInt8Linear.raw_projection`, every k>2048 prefill projection with 128
rows runs two 64-row tiles:

```
dense = capacity_input(x).reshape(-1, depth)      # shared activation buffer
part  = dense[start:start+64]                    # SHRINK view
payload, scale = quantize(part, k)               # custom CPU program -> input must
                                                 # be a contiguous realised matrix
```

For the attention-output linear the input is a *layout view* of the MLA value
projection (head-major `(1,heads,T,v_dim)` transposed/reshaped), so tinygrad
materialises each 64-row slice into its own temporary before quantize. The
offline graph probe reproduces exactly that operation, 2 times per layer:
`COPY(CPU f32 163,840 <- CPU f32 327,680)` — the same shape/count as the measured
prefill label `E_64_40_16_4` (124 calls, 35.13 ms in A2). In production the
strided view makes the copy a strided gather kernel, i.e. the `E_` program label.

Fix 1 (`ONPU_INT8_ROW_FOLD`): `quantize()` gains `rows` / `row_offset` and
quantizes a row window *of the shared dense buffer* — the custom program reads
`input + (row0+row)*depth`. No slice temporary is needed. Bit-exact by
construction (same rows, same order, identical per-row max/scale/rounding);
asserted byte-for-byte on payload **and** scale output for both layouts and all
window offsets (plus through a real `raw_projection`).

Fix 2 (`ONPU_MLA_VALUE_ROWMAJOR`): with a strided source the row-window path
would still materialise the full dense matrix once per projection; the value
projection now writes its output already row-major `(capacity, heads*v)`, so the
model drops the `.transpose(1,2).reshape(...)` view and the fold works on a
contiguous buffer (no materialisation at all). Same values, write addresses only.

Probe result (2-block MiniCPM3 int8 graph, fake NPU device, `run_linear`
intercepted, source-level label census):
- shipped: 2 x `COPY(f32 163,840 <- f32 327,680)`
- fold only: 1 x `COPY(f32 327,680 <- f32 327,680)` (full dense, strided source)
- row-major + fold: **no CPU->CPU copy at all**

## Expected win

- `E_64_40_16_4` 35.13 ms (124 calls, 2/layer) — the probe-verified copy above:
  **removed**.
- `E_128_640_4` 14.71 ms (124 calls = 62 copies + 62 residual adds): the copy
  half may also disappear (it is the same chain's full-buffer materialisation);
  if it is elsewhere it stays. Do not count on more than the 35 ms.
- Total expected **35 ms, up to ~42 ms**, with submits/NPU phase/labels otherwise
  unchanged (the two extra kernel arguments are constants).

## Files

Shipped-tree changes (4 files, all diffs vs current `tg-exp-stream` in `diffs/`):
- `tinygrad/llm/kernels/rockchip_int8.py` — `ONPU_INT8_ROW_FOLD`; `quantize()`
  row-window (`rows`/`row_offset`, plumbed into the generated C for the ordinary
  and SDK layouts); `raw_projection` uses it for the shared dense buffer.
- `tinygrad/llm/kernels/rockchip_mla_cpu.c` — `MLAProjection.transposed`,
  `mla_out_offset()`, `MLA_ROW_STRIDE()` (both projection kernels).
- `tinygrad/llm/kernels/rockchip_mla_cpu.py` — `ONPU_MLA_VALUE_ROWMAJOR`, value
  output allocation/layout, `value_row_major` flag for the model.
- `tinygrad/llm/model.py` — consume the row-major value output for >1 rows;
  decode (rows=1) keeps the shipped layout, so decode is untouched.

New/test: `test/models/test_rockchip_int8_row_fold.py` (6 tests, incl. payload
bytes through the real `raw_projection`), `test/models/test_cpu_mla_value_rowmajor.py`
(5 tests), `scripts/dump_prefill_labels.py` (offline label tool, not shipped).

Apply: `patch -p1` with `diffs/tinygrad_*.diff` on a fresh copy of the stream, or
copy `files/` over (SHA256SUMS provided).

## Verification (CPU, no hardware)

```
cd /home/orangepi/tg-exp-e2
DEV=CPU ROCKCHIP_TEST=0 PYTHONPATH=$PWD python -m pytest \
  test/models/test_rockchip_int8_row_fold.py test/models/test_cpu_mla_value_rowmajor.py -q -n2   # 13 passed
DEV=CPU ROCKCHIP_TEST=0 PYTHONPATH=$PWD python -m pytest \
  test/models/test_cpu_mla_projections.py test/models/test_cpu_mla_pack_once.py \
  test/models/test_rockchip_int8_row_fold.py test/models/test_cpu_mla_value_rowmajor.py \
  test/runtime/test_rockchip_int8.py -x -q -n2                                                    # 20 passed, 3 skipped
ruff check -> clean
```

Default OFF: flag unset produces the shipped graph/labels and identical payload
bytes (the quantize program gains a `+0` row offset, no arithmetic change).

## A/B env

Winning stack (`scripts/probe_prefill_deepk_ab.sh` A2 env) plus:

```
ONPU_MLA_VALUE_ROWMAJOR=1 ONPU_INT8_ROW_FOLD=1
```

Expected profile: `E_64_40_16_4` gone; `E_128_640_4` 124 -> 62 calls (or
unchanged); everything else (submits, ROCKCHIP labels, fused-attn/projection
labels) unchanged. `generated_ids` must stay 64/64 identical — the fold is
proven byte-identical on payload+scales and the value layout change is
address-only (both asserted by the CPU tests above).

## Evidence provenance / limitation

The mapping used the existing replay dtype dump (`/tmp/replay-dtypes.jsonl`,
prefill segment: `E_64_40_16_4` = 124 calls with exactly the `(163,840 <- 327,680)`
f32 signature, 2/layer, sitting between the value projection and the
attn_output quantize/GEMM pair) and a new offline probe that reproduces the
identical byte-level operation and shows it disappears under the flags. The NPU
device is owned by another worker, so no fresh `ONPU_REPLAY_DUMP_DTYPES` capture
could be made from this side; one profiled prefill run of the A/B arm is the
final label confirmation.
