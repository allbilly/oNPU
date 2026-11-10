# MLA prefill E_* label map (from the native replay first-seen order, 2026-11-10)

Source: `profile-fattn-1/profile.jsonl` row 0 key order (= execution order of the
captured prefill graph, one full layer). The E_* labels are tinygrad elementwise
kernels for layout/arith ops that are NOT fused into a custom kernel. Total E_*
time in the prefill profile ≈ 153 ms (36 + 29 + 29 + 27 + 18 + 14 + small).

## Per-layer order (fused-attention stack, one layer)

```
  0 CPU:E                                  (tiny)
  1 CPU:E_toks_80_8_4                      residual 2560-wide layout reshape
  2 CPU:E_128_640_4                        (128,640,4)=128x2560 layout copy
  3 CPU:rockchip_cpu_rmsnorm               attn norm (custom kernel)
  4 CPU:E_40960_4                          64x2560? (163840 elems) layout
  5 CPU:rockchip_quantize                  int8 activation quantize
  6 COPY:CPU->ROCKCHIP
  7 ROCKCHIP:rockchip_int8_64_768_2560     q_a  (2560->768)
  8 ROCKCHIP:rockchip_int8_64_288_2560     kv_a (2560->288)
  9 COPY:ROCKCHIP->CPU
 10 CPU:rockchip_dequantize
 11 CPU:r_toks_192_4 / 12 r_toks_64_4      int8 payload reshapes
 13 CPU:E_32_256_4_3
 14 CPU:E_toks_9_16_2                      kv_a output (288 = 9x16x2) layout
 15 ROCKCHIP:rockchip_int8_128_3840_768    q_b  (768->3840 = 40 heads x 96)
 16 CPU:E_40_128_16_4                      q rope part (freqs)
 17 CPU:E_40_128_16_2                      q rope rotation
 18 CPU:rockchip_cpu_mla_projection        query projection (custom, near peak)
 19 CPU:E_40_128_64_4                      q_nope pad copy (capacity_input)
 20 CPU:rockchip_cpu_mla_fused_attn        qk+softmax+pv (fused)
 21 CPU:E_64_40_16_4                       k_rope / cache-store layout
 22 ROCKCHIP:rockchip_int8_64_2560_2560    attn_output projection
 23 ROCKCHIP:rockchip_int8_64_12288_2560   gate+up (12800 = 12288+512)
 24 ROCKCHIP:rockchip_int8_64_512_2560
 25 CPU:rockchip_int8_swiglu_pack          swiglu activation payload
 26 CPU:E_16_4
 27 ROCKCHIP:rockchip_int8_64_2560_4096    down part 1
 28 ROCKCHIP:rockchip_int8_64_2560_2304    down part 2
 29 CPU:E_28toks2A256029                   fp16 -> fp32 cast of the layer output (toks x 2560)
```

## Fold candidates (ranked, with the concrete hook)

1. **fp16->fp32 cast (E_28…, 36 ms, 2/layer)**: the layer output arrives in fp16
   and is cast to fp32 before the next int8 quantize/norm. The cast can be folded
   into the consumer: `rockchip_cpu.rms_norm` could take a `__fp16 *src` and
   `__builtin_convertvector` inline (bit-exact), and the int8 `quantize` kernel
   could take half input the same way. Also worth finding why the layer output is
   half at all (the int8 linear path ends with `.cast(x.dtype)`; if the block
   input is half the whole chain stays half).
2. **rope ops (E_40_128_16_2 + E_40_128_16_4, 58 ms)**: replace model.py's
   `apply_rope(q_rope, freqs)` + the `q[..., :64]/q[..., 64:]` slicing with one
   fused CPU kernel that reads the q_b output (1,T,3840) and writes q_nope
   (1,40,capacity,64) and q_rope (1,40,capacity,32) in the kernel layout — this
   also removes the q_nope pad copy (#3). The rope math must reproduce
   `x1*cos - x2*sin` / `x2*cos + x1*sin` exactly; the freqs table is already
   materialized.
3. **q_nope pad copy (E_40_128_64_4, 27 ms)**: `rockchip_mla_cpu._run` does
   `capacity_input(x).reshape(heads,capacity,depth).contiguous()`. With fold #2
   the q_nope arrives already padded/contiguous → copy disappears. Standalone
   alternative: add input strides to the MLA projection kernel.
4. **layout reshapes (E_toks_80_8_4, E_128_640_4, E_40960_4, E_toks_9_16_2,
   E_32_256_4_3 ≈ 55 ms)**: these are the residual/kv_a 2560/288-wide layout
   copies feeding the int8 `quantize` (which needs a contiguous (rows,depth)
   matrix). Investigate whether the int8 quantize can accept the model's native
   (1,T,D) layout directly (it already reshapes internally) or whether the
   `pad_to`/`contiguous` can be skipped for the static prefill shapes.
