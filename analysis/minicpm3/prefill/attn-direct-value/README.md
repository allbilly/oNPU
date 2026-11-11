# `ONPU_MLA_ATTN_DIRECT_VALUE` — removes the 26.6 ms query-handoff copy (bit-exact)

Implements the fold identified in `../host-fold-identified/`: `query_key_softmax_value` was doing
`dense=capacity_input(query).contiguous()`, materialising a 5.24 MB buffer (1,310,720 f32) per block
that the fused attention then re-reads. That materialisation is the `CPU:E_40_128_64_4` label,
**26.64 ms / 62 calls** in the `arms/F32W2-ON1` profile.

## Why the copy is pure overhead

- the query projection writes `(head*capacity + row)*columns + column` (`mla_out_offset`,
  `transposed=0`) — head-major, fp32;
- the fused attention reads `input[(head*capacity + row)*nope + c]` (`rockchip_mla_attention.c:541`)
  — the same head-major layout;
- the projection's output is `RESHAPE -> AFTER`, and `_validate` accepts it directly; the `AFTER`
  dependency already orders the read behind the producer.
So the bytes the kernel reads are identical; only the intermediate buffer disappears.

## Change (default-OFF, 13 lines)

`ONPU_MLA_ATTN_DIRECT_VALUE = ContextVar(...,0)` in `rockchip_mla_attention.py`; in
`query_key_softmax_value`:

```python
if ONPU_MLA_ATTN_DIRECT_VALUE and rows==capacity and query.max_shape==query.shape:
    dense=query
    dense_rope=None if rope is None else (rope if rope.max_shape==rope.shape else capacity_input(rope).contiguous())
else:
    dense=capacity_input(query).contiguous()
    dense_rope=None if rope is None else capacity_input(rope).contiguous()
```

The guard is deliberate: the direct path is only valid for the full-capacity prefill shape. Partial
tiles (`rows<capacity`) and any shape whose `max_shape` exceeds `shape` keep the old path, so the
pad/capacity semantics are never bypassed.

## Bit-exactness — proven, not assumed

`check_bitexact.py` (production geometry, random data, 2-vs-2 within one process):
**0 mismatched elements of 1,310,720** on the full attention output (uint32 comparison), flag off vs on.

`check_kernels.py` walks the realized graph and counts copies:
**`STAGE` nodes 2 → 0** with the same `AFTER` (kernel) count 3 — i.e. exactly the two
`capacity_input(...).contiguous()` materialisations disappear and no kernel is added or changed.

## CPU suites (h5 tree, flag ON in all runs)

`test_cpu_mla_attention.py test_cpu_mla_projections.py test_cpu_mla_attn_rows.py` → **41 passed**;
`...residual_fuse + ...quant_share + ...int8_row_fold + ...value_rowmajor` → **37 passed**;
combined 8-file suite → **80 passed, 1 skipped**.

## Expected saving

The label is `CPU:E_40_128_64_4` = **26.64 ms over 62 calls = 0.43 ms/call**. Measured in-process
delta on the attention call: **0.17–0.43 ms/call** (`time_call.py`, 3×9 iterations) — consistent with
the label but the synthetic call is 39 ms so it is noisy; the label is the better estimate.
An isolated `contiguous()` of the same buffer measures 2.447 ms single-threaded (4.3 GB/s), but in
production the copy overlaps the worker pool, which is why it costs only 0.43 ms/call there.

**Expected prefill: −26.6 ms** (label-level), i.e. 1498.4 → ≈1472 ms. NOT yet hardware-validated.

## Hardware A/B env

```
control:   ONPU_INT8_ROW_FOLD=1 ONPU_MLA_VALUE_ROWMAJOR=1 ONPU_MLA_ATTN_ROWS=2 \
           ONPU_PREFILL_QUANT_SHARE=1 ONPU_PREFILL_RESIDUAL_FUSE=1 \
           ONPU_MLA_PROJ_BLOCKED=1 ONPU_MLA_PROJ_KPAIR=1 ONPU_MLA_PROJ_F32W=1
candidate: + ONPU_MLA_ATTN_DIRECT_VALUE=1
```
id-gate: `generated_ids` must stay 64/64 vs `recorded_reference.json`. Profile gate: the
`CPU:E_40_128_64_4` label must vanish from the prefill label list (or drop to ~0).

---

# HARDWARE VERDICT (2026-11-11 16:12–16:32): the fold does NOT fire in production — 0 ms

Same-tree ABBA A/B, all four arms ids 64/64, files in `hw/`:

| arm | TTFT | E_40_128_64_4 label |
|---|---:|---:|
| DV-OFF1 | 1886.9 (outlier trial: 101.3 s warmup) | — |
| DV-ON1 | 1588.1 | — |
| DV-ON2 | 1567.7 | **29.11 ms** |
| DV-OFF2 | 1556.8 | **28.31 ms** |

**The label is unchanged with the flag on (29.11 vs 28.31 ms)** — so the guarded path never took
effect in the production graph, and the ABBA delta (−143.9 ms) is entirely the OFF1 outlier
(drift +328 ms on that arm, −10.96 on the clean adjacent pair).

**Root cause, found by instrumenting the real call:** `query.uop.op.name` reaching
`query_key_softmax_value` is **`COPY`**, not `RESHAPE`/`AFTER`. The materialisation already happened
*upstream* of the attention — so `capacity_input(...).contiguous()` at line 224 is operating on an
already-copied tensor and is a no-op, and my fold removes nothing. (In my synthetic test the input
was a raw `RESHAPE`, which is why the fold appeared to remove 2 `STAGE` nodes there — that test did
not reproduce the production graph.)

So the earlier `host-fold-identified/` diagnosis was wrong about *where* the copy is emitted: the
`E_40_128_64_4` label is fed by a `COPY` that originates above the attention call, and the fold site
I chose is downstream of it.

**Disposition:** the flag is kept in the tree — it is **bit-exact (0/1,310,720 mismatched, proven)**,
guarded to the exact prefill shape, and harmless — but it buys **0 ms** and must not be counted in
the forecast. It becomes a no-op cleanup, not a lever. **Row 1 of the corrected forecast (host folds
−40 ms) is therefore reduced: only the `E_40960_4` candidate remains, and the worker's own
measurement says that label also did not reproduce as a standalone kernel on this tree** (it folds
into the residual/quantize producers). Treat row 1 as **−0 ms until re-profiled**.
