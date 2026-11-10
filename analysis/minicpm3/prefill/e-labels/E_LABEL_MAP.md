# MLA prefill E_* label map — CORRECTED with the dtype dump (2026-11-10, round 12)

Earlier map (round 11) guessed that the E_* labels were redundant layout copies
and one of them a fp16->fp32 cast. **That was wrong.** The dtype dump
(`ONPU_REPLAY_DUMP_DTYPES=<path>`, one JSONL row per captured call with the input
dtypes/shapes/numels) shows:

- The `E_28toks2A256029` flag in the JIT cache (`(float)__fp16` cast) belongs to a
  DIFFERENT model's capture that shares the same shape-derived label name. In the
  MiniCPM3 prefill graph the same-label calls are f32 elementwise ops over
  327,680 elements (128 x 2560), with 5 inputs (one variant) and 2 inputs (the
  other) — i.e. the **residual add / scaled residual add**, not a cast.
- The E_* ops are therefore mostly *essential* bandwidth-bound elementwise work
  (residual adds, `h + attention*residual_scale`, `h + ff*residual_scale`,
  small layout reshapes), not redundant copies that can simply be deleted.

Evidence sample (capture rows around the down projections):
```
511 COPY:ROCKCHIP->CPU      ins i32 (163840,)            down-part int32 download
512 COPY:ROCKCHIP->CPU      ins i32 (163840,)
513 rockchip_dequantize     ins f32 (327680,), i32, i32, f32 (256,)
514 rockchip_dequantize     ins f32 (327680,), i32, i32, f32 (64,)
515 E_28toks2A256029        ins f32 (327680,) x5          residual add (5 inputs)
516 E_28toks2A256029        ins f32 (327680,) x2          residual add (2 inputs)
517 E_128_640_4             ins f32 (327680,) x2
```

## Revised fold plan (bandwidth-bound host work, ~120 ms visible E_* total)

1. **Fold the residual add into the producer's dequantize kernel** (~20 ms per
   add, 62 calls each): `rockchip_dequantize` already writes the f32 output; give
   it an optional `residual` pointer + `residual_scale` and emit
   `out = residual[i] + d*scale` in the same pass. The first add's producer is the
   attention-output int8 linear, the second's is the FFN down linear. Must
   reproduce the reference expression `h + value*residual_scale` exactly.
2. **Fold the residual add into the consumer norm kernel** as the alternative
   (the next layer's `attn_norm` could take the two operands), same math.
3. The remaining un-fused host items are the int8 activation **quantize**
   (57 ms, 562 calls) and the FFN **swiglu pack** (76 ms) — both already
   vectorised; further gains need fewer calls (fold the quantize of a reused
   activation, e.g. the norm output) rather than faster math.
4. The two `COPY:ROCKCHIP->CPU` int32 downloads per down pair are direct
   consequences of the raw INT8 output format; only an NPU-side dequant would
   remove them (not bit-exact-neutral, skip).
