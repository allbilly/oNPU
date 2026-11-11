# The two biggest foldable host labels — identified with the label-semantics key

Target: `CPU:E_40_128_64_4` **26.64 ms / 62 calls** and `CPU:E_40960_4` **5.10 ms / 124 calls**
(re-profile `../arms/F32W2-ON1/profile.jsonl`, prefill line `submits=932`). Together ≈**31.7 ms**
on a 1488 ms TTFT.

## The key that unlocks them: what an `E_*` label actually means

Previously these labels were unidentifiable because everyone (me included) read the numbers as
logical element counts. They are not. From `tinygrad/codegen/opt/postrange.py::get_optimized_ast`:

```python
k_type = "r" if self.reduceop is not None else "E"
name = k_type + "_".join(['']+special_ops+[x.src[0].render() for x in self.rngs])
```

i.e. `E_<r0>_<r1>_...` is the **product of the non-DEVICE loop ranges after vectorization is folded
into the last range** — the kernel's iteration shape, not the tensor's shape. Verified against the
profile:

| label | ranges × vec | elements | matches |
|---|---|---:|---|
| `E_128_640_4` | 128×640×4 | 327,680 | 128 rows × 2560 hidden (the residual add) ✓ |
| `E_40_128_64_4` | 40×128×64×4 | 1,310,720 | heads 40 × rows 128 × 256 (query out, 256=64×4) ✓ |
| `E_40960_4` | 40,960×4 | 163,840 | 128 rows × 1280 (one k-tile of the 12800 joint) ✓ |
| `E_128_960_4` | 128×960×4 | 491,520 | 128×3840 (q_a output) ✓ |

## Chain 1 — `E_40_128_64_4` (26.64 ms, 1/block): the query handoff copy

Execution order in the profile around it (positions 464–467), identical for all 62 blocks:

```
464  CPU:rockchip_cpu_mla_projection       (query q_b absorbed projection)
465  CPU:E_40_128_64_4                     (1,310,720 f32 -> 1,310,720 f32, one in one out)
466  CPU:rockchip_cpu_mla_fused_attn       (consumes it as `input`)
467  CPU:rockchip_cpu_mla_projection       (value projection)
```

⇒ It is the materialisation of `capacity_input(query).contiguous()` inside
`MLAAttention.query_key_softmax_value` (`rockchip_mla_attention.py:224`,
`dense=capacity_input(query).contiguous()`). The producer is the query projection, the consumer is
the fused-attention kernel's `input`. A 5 MB read + 5 MB write per call that the attention then
re-reads.

Why the copy exists even though the layouts match: `capacity_input()`
(`rockchip_padding.py:37`) calls `x.pad_to(x.max_shape)`; the projection returns a `RESHAPE` over an
`AFTER` buffer whose `max_shape` can exceed `shape` (bounded quantize tiles), so a pad/contiguous
step is emitted. In an isolated T=128 test the pad was a no-op, so the exact trigger is
geometry-dependent — **that must be confirmed in the real graph before wiring the fold.**

## Chain 2 — `E_40960_4` (5.10 ms, 2/block): the down-quantize k-slice

```
ROCKCHIP int8_64_768_2560 (gate+up) -> dequantize -> E_128_960_4
 -> rockchip_quantize -> ROCKCHIP int8_64_12288_2560 (joint 128×12800)
 -> dequantize_residual_add / E_128_640_4  ...  then per down tile:
 -> CPU:E_40960_4 (f32 163,840 <- f32 327,680) x2, immediately before rockchip_quantize
```

⇒ A per-tile layout/cast slice feeding `quantize(joint.scaled_input(part), k)` for the DOWN linear's
activation payload: 128 rows × 1280, emitted twice because `input_rows=64` splits 128 rows into two
64-row parts, each sliced across k.

## Proposed bit-exact folds (both default-OFF, both pure layout/write changes)

- **(b) `ONPU_MLA_ATTN_DIRECT_VALUE`**: let `rockchip_cpu_mla_fused_attn` read the projection's
  buffer directly, skipping the intermediate `.contiguous()`/`capacity_input()`. The kernel's LHS
  walk is already `input[head*capacity*depth + row*depth + c]`, which equals the projection's
  output layout. **Must prove uint32 equality on the full 5,242,880-byte attention output**,
  including a `rows<capacity` partial call and the decode-shaped `start≠0` call; fall back when the
  value tensor is a non-contiguous/padded view.
- **(a) `ONPU_FFN_PACK_READS_JOINT`**: extend `_ffn_pack` to read the joint tile at the k offset
  directly (it already reads the raw joint output and writes the down payload). **Caution:**
  `quantize(joint.scaled_input(part), k)` may divide by `input_scale`; if so the pack must
  reproduce that division in the same order — then it is not a pure read and the fold must be
  proven, not assumed.

## The copy trigger — CONFIRMED in-graph, and the layouts are provably identical

Isolated-graph confirmation (this tree, `DEV=CPU`):
- `q_nope` reaching the projection is a **`SHRINK` view** (`model.py:477` splits the 3840-wide
  `q_proj` into nope 256 + rope 32);
- the query projection returns `RESHAPE -> AFTER` (a reshape over a bounded quantize-tile buffer);
- `capacity_input()` on it returns the same `RESHAPE` (pad is a no-op at `max_shape`),
- **`.contiguous()` returns `STAGE`** — i.e. it materialises. That materialisation is
  `E_40_128_64_4` (5 MB read + 5 MB write per block, then re-read by the attention).

**The layouts match exactly**, which is why the copy is pure overhead:
- projection writes `(head*capacity + row)*columns + column` when `transposed=0`
  (`rockchip_mla_cpu.c::mla_out_offset`);
- fused attention reads `input[(head*capacity + row)*nope + c]`
  (`rockchip_mla_attention.c:541`).
Same stride structure, same head-major order, same dtype. So `ONPU_MLA_ATTN_DIRECT_VALUE` can drop
`capacity_input(...).contiguous()` on the **query** (and on `rope`, same argument) and pass the
`RESHAPE`/`AFTER` buffer straight to the kernel, with the `AFTER` dependency already guaranteeing
the producer ran.

**One caveat that must be handled in the patch, not assumed away:** `capacity_input` exists to
handle `rows < capacity` (partial tiles) and to recover a padded view. The direct path is therefore
valid only when `query.max_shape == (1, heads, capacity, nope)` **and** `rows == capacity`
(the 128-token prefill shape). For any other shape it must fall back to the existing
`capacity_input(...).contiguous()` path. The decode path never reaches here (`capacity<2` is
rejected), so the risk surface is only the prefill partial-tile case.

## Status

Diagnosis is complete and independently re-verified against the profile's own execution order (I
checked the position of `E_40_128_64_4` in every block: 62/62 at the same slot, between the query
projection and the fused attention). **Implementation is NOT done**: the worker that produced this
diagnosis went inactive before writing code, and my attempt to reproduce the copy in an isolated
graph showed `capacity_input` as a no-op at T=128, so the real trigger still needs to be confirmed
in-graph before any fold is wired. Next step is exactly that confirmation, then fold (b) alone
(lower risk, 26.6 ms) and re-measure.

Evidence: `../arms/F32W2-ON1/profile.jsonl` (execution-order positions), `tinygrad/codegen/opt/
postrange.py` (label semantics), `tinygrad/llm/kernels/rockchip_mla_attention.py:224` (the copy
site), `rockchip_padding.py:37` (`capacity_input`).
