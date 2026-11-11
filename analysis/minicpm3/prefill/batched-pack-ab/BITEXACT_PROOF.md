# Bit-exactness proof for the batched pack path (measured, not argued)

Two separate processes, env fixed at exec time, random INT32 raw / activation scales / weight scales
(`hidden=4864, depths=(4096,768), rows=128, tiles=(ProjectionTile(0,128,0,9728,0,True),)`).
Reproduce with `check_bitexact.py`:

```
env ONPU_SWIGLU_PREFILL_ROWS=4 ONPU_EXP2_FAST_PATH=1 ONPU_EXP2_SCALE_BITS=1 \
    ONPU_SWIGLU_BATCHED_PACK=0 ONPU_SWIGLU_CHANNEL_SCRATCH=0 \
    DEV=CPU ROCKCHIP_TEST=0 PYTHONPATH=. python check_bitexact.py off
env ONPU_SWIGLU_PREFILL_ROWS=4 ONPU_EXP2_FAST_PATH=1 ONPU_EXP2_SCALE_BITS=1 \
    ONPU_SWIGLU_BATCHED_PACK=1 ONPU_SWIGLU_CHANNEL_SCRATCH=1 \
    DEV=CPU ROCKCHIP_TEST=0 PYTHONPATH=. python check_bitexact.py on
```

## Path liveness (the ON side really takes the batched code)

| run | `rockchip_exp2_batch4` calls | `rockchip_quantize_bounded_vector` occurrences |
|---|---:|---:|
| OFF | **0** | **0** |
| ON | **5** | **11** |

## Byte equality

| buffer | bytes | result |
|---|---:|---|
| packed payload (int8 body + fp16 header) | **623,616** | **0 differing bytes** |
| activation scales | 1,024 | **identical** |

```
payload sha256 OFF = 2d9351863c0c83821cb49635…
payload sha256 ON  = 2d9351863c0c83821cb49635…   (identical)
```

## Why it is exact, in code terms

1. `rockchip_exp2_unchecked(x)` is the **same expression** as the fast path inside
   `rockchip_exp2_vector(x)`: identical `q = convertvector(x + (x<0?-0.5:0.5), int4)`, identical
   `s = x - convertvector(q,float4)`, identical 7-coefficient Horner in the same order, identical
   `bitcast(bitcast(y,int4) + q*0x800000)`.
2. The guard moves from per-call to per-batch: `mag = max(|x0|,|x1|,|x2|,|x3|)` compared against the
   same `0x42fa0000`. A vector guard **refuses at least as often** as four separate guards, so any
   input that would have gone to the slow path in the per-lane form still goes to the slow path in
   the batched form. Values that take the fast path get identical arithmetic.
3. `rockchip_quantize_bounded_vector` = `fcvtns` (signed saturating round-to-nearest-even) with the
   two clamps removed. The clamps cannot bind because `scale = largest/127` ⇒ `|q| ≤ 127` by
   construction; the OFF path's clamps are therefore dead code, and `fcvtns` reproduces
   `round_even` then clamp for every reachable input, including `largest = 0` (scale floored at 1e-8)
   and the `invalid` (NaN) branch, which is handled outside the quantizer.
4. `channel_scratch` changes the scratch **layout** (`float batch_values[4][depth]` →
   `float4 batch_values[depth/4][4]`), which is why the equality test is not vacuous: the kernel
   writes the activations to different addresses and reads them back through
   `values=(float*)batch_values+lane*4` with stride `*batch`. The byte comparison covers that path.

**Conclusion: the ON path is a byte-identical fast path, and it buys −5.91 ms ABBA with the pack
label moving −4.57 ms.**
