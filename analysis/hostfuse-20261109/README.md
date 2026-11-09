# host-fuse deliverable: fused, pool-parallel SwiGLU decode FFN (task-2)

Written 2026-11-09 by teammate `host-fuse`. Work tree: `/home/orangepi/tg-exp-fuse`
(pristine reference `/home/orangepi/tg-exp`; benchmark tree `/home/orangepi/tg-decode-all`
was never touched). **No hardware benchmark was run by this teammate.**

## Final snapshot

`files/` holds the full-file snapshots; `SHA256SUMS` sums them; `*.diff` is the diff
against pristine. The Lead must copy exactly two tree files into
`/home/orangepi/tg-decode-all/`:

| tree file | snapshot |
|---|---|
| `tinygrad/llm/kernels/rockchip_gelu_ffn.py` | `files/rockchip_gelu_ffn.py` |
| `tinygrad/llm/kernels/rockchip.py` | `files/rockchip.py` |

Optional (CPU goldens only, not needed for the benchmark):
`test/models/test_rockchip_wide_swiglu_decode.py` (`files/test_rockchip_wide_swiglu_decode.py`).

## What changes

| file | change |
|---|---|
| `rockchip_gelu_ffn.py` | decode FFN/down host chain fused into the existing raw INT8 pack kernel; grouped down payload written in place; pack parallelised over the 4 parked host workers by K group (decode); pack body split into `part_g0..g3` (serial/prefill order unchanged); shared payload upload for the two packed weight tiles at decode |
| `rockchip.py` | allow the wide (24576+2816) geometry to take the raw pack route at decode behind the new env flag; `fused_swiglu_decode_blocks` reports 28 when it engages |

New opt-in flag (default OFF): **`ONPU_WIDE_RAW_SWIGLU_DECODE=1`**.
Sub-flag of the new route only: `ONPU_SWIGLU_GROUP_POOL` (default 1 = pooled, 0 = serial pack, for A/B).

**Does `ONPU_WIDE_RAW_SWIGLU_DECODE=1` alone enable everything (including the pool)? YES.**
The pooled dispatch is gated on an explicit `decode_pool=True` argument that only the
opted-in wide decode route passes. With all new flags off, `_pack_projection` builds
exactly the pristine program and dispatch: no pool address is baked into the kernel,
no `pool_group_part`/`GroupWork` is emitted, and the serial `part(...)` call is
unchanged. `test_pooled_group_dispatch_is_opt_in_only` asserts this, including the
case where an active pool object is passed but the route flag is off.

Required to be shipped already (they are, soak-v13 config):
`ONPU_WIDE_RAW_SWIGLU=1 ONPU_GROUPED_DECODE_DOWN=1 ONPU_CPU_DECODE_POOL=1 ONPU_HOST_POOL_WFE=1`,
plus `--fused-swiglu-ffn` on the benchmark command line.

## Why this is the FFN segment

Per layer the decode FFN/down host chain is 11 launches (profile order):

```
dequantize, dequantize, E_3424_4, E_3424_4, gated_activation_vector,
E_4096_3, E_352_4, E_4096_3, E_352_4, quantize, quantize
```

They are one dataflow chain: raw INT32 gate+up -> FP32 dequant -> two strided
copies -> `g*sigma(g)*u` -> strided permute/slice copies -> 4 independent
per-K-group quantizations for ffn_down. The new route keeps the raw INT32 dots
on the CPU and does dequant + activation + per-group range reduction + packing
in one kernel, writing the down payload (and its scales) directly, including the
group-major layout the grouped down projection consumes. The three tiny
reassembly kernels the old grouped payload would need at `rows=1` are not
created at all.

## Exactness evidence (CPU, `np.array_equal`, max|diff| = 0)

`test/models/test_rockchip_wide_swiglu_decode.py` (20 tests, all pass; the pool
test runs with `ONPU_TEST_HOST_POOL=1`):

1. **Fused pack == current decode chain**, comparing both int8 payload codes and
   FP32 activation scales bit-for-bit, over 5 input classes x 2 exp2 modes:
   typical, huge (`|g| > 200` => exp2 fallback branch), all-zero (`1e-8` scale
   floor), FP32-overflow row (invalid => NaN scale, zero codes), clamp boundary.
   10/10 exact. The reference is built from the **real shipped functions**
   (`dequantize_tiles`, `sigmoid_pair_vector`, `quantize`), not a numpy rewrite.
2. **Grouped payload mode == legacy assembled payload** byte-for-byte (both exp2
   modes); `grouped_down_payload(..., packed_grouped=True)` is a pure slice that
   equals it, including `activation_scales[:groups*rows]` as consumed by the
   grouped dequantizer and the tail group kept in its old per-tile layout.
3. **4-worker group split == serial pack** byte-for-byte (flat and grouped
   layouts), and the test asserts the pool actually dispatched (`pool_calls() > 0`).
4. **Full decode wiring**: `_RockchipInt8GatedFeedForward.__call__` with CPU
   matmul emulation shows the two gate/up matmuls receive the *same* quantized
   payload, the grouped matmul receives the pack prefix, the tail matmul the tail
   slice, and the forwarded scales are the pack's.
5. **Source contracts** (verifier request a/b/c): the pack's dequant multiply order
   `(raw*sa)*sw` is pinned against `rockchip_dequantize`'s `(value*a)*w`; the
   activation `sigmoid=1.0f/(1.0f+exp2(g*-1.4426950216293335f)); (g*sigmoid)*u` is
   pinned against `rockchip_gated_activation_vector`'s `1.0f/(exp2(x)+1.0f)` and
   `gv*sig*uv` (same IEEE expression; 1+e == e+1 is exact); and the per-element
   quantize fragments (`float largest=maximum[0];for(int j=1;j<4;...`,
   `int invalid=__builtin_reduce_or(bad)!=0;`, `largest/127.0f`, `1e-8` clamp,
   `float inverse=1.0f/scale;`, `rockchip_quantize_vector(value,inverse)`,
   `invalid?__builtin_nanf(""):scale`, `bad|=(bits&0x7f800000)==0x7f800000`) are
   asserted to be the *same source text* in both programs.
6. **Prefill shape** (`rows=16`) pack == per-group `quantize` chain byte-for-byte,
   so the shared pack body stays exact for the phase the soak runs first.
7. CPU goldens: `test_rockchip_int8.py`, `test_rockchip_padding.py`,
   `test_models/test_rockchip_swiglu_ffn.py`, new file => **61 passed, 7 skipped,
   8 subtests** (14.4 s, `-n2`). `test_rockchip_norm_quant.py` fails
   `assert 33 == 32`; this is **pre-existing** — the same failure occurs in
   pristine `/home/orangepi/tg-exp` and the diff does not touch that file.

## Arithmetic-order arguments

* dequant: `(float)raw * activation_scale * weight_scale`, same multiply order in
  `_static_projection_loop`/`project()` and `_dequantize_tiles`.
* activation: `sigmoid = 1.0f/(1.0f + rockchip_exp2_vector(g*-1.4426950216293335f))`,
  `value = (g*sigmoid)*u`; `sigmoid_pair_vector` spells the same IEEE expression
  with the addition operands swapped (exact-commutative) and both kernels call the
  same `_vector_exp2_source()` with the same flags. No FMA-contraction site exists
  in either form.
* quantize: identical `largest` float4 max accumulation and 4-lane fold,
  `scale=largest/127`, `1e-8` floor, `inverse=1/scale`, nearest-even, clamp ±127,
  per-K-group reduction boundaries preserved (4096/4096/4096/1408).
* pool split: each K group owns its own FP32 range reduction, so no reduction
  crosses a worker; the four down contributions keep their order
  (`(((g0+g1)+g2)+tail)`).
* payload upload sharing: the exact same bytes are copied once instead of twice.

## Expected saving (arithmetic only; no benchmarks run by this teammate)

Corrected per-call costs (profile / 1.3387): dequantize 3.80 us, E_3424_4 3.77 us,
E_4096_3 2.10 us, E_352_4 0.33 us, quantize 7.13 us, gated_activation 39.5 us.

Removed per layer: 2*3.80 + 2*3.77 + 39.5 + 2*2.10 + 2*0.33 + 2*7.13 = **73.8 us**
=> **2.07 ms/token** of launches + work.

Replacement: one pack kernel. Serial pack estimated at ~1.6x the removed activation
kernel (~64 us); the group split makes the critical path the largest group
(4096/13696 = 30%) + pool dispatch (~3 us) => ~22 us.
Net **~35-52 us/layer => ~1.0-1.45 ms/token host** depending on the true serial pack
cost; with the measured 76-90% host pass-through **~0.8-1.3 ms/token wall**.

## Hardware A/B recipe

1. Copy the two snapshots from `files/` to the matching paths under
   `/home/orangepi/tg-decode-all/tinygrad/llm/kernels/` (or apply the diffs).
2. Add `ONPU_WIDE_RAW_SWIGLU_DECODE: "1"` to `SHIPPED_EXTRA` in
   `scripts/run_decode_arms.py` (or export it) and run the normal soak.
3. Expect: `generated_ids` unchanged for 64 tokens, `fused_swiglu_ffn_blocks == 28`,
   placement `fused_swiglu_decode_blocks == 28` (proves the route engaged).
4. A/B the pool split with `ONPU_SWIGLU_GROUP_POOL=0` vs `1` (both inside the new route).
5. Optional CPU goldens: `DEV=CPU ROCKCHIP_TEST=0 pytest test/runtime/test_rockchip_int8.py
   test/models/test_rockchip_swiglu_ffn.py -q -n2`.

## Known caveats / follow-ups

* Not hardware-tested by this teammate: no wall number exists. The 64-token
  `generated_ids` + `fused_swiglu_ffn_blocks==28` gates remain mandatory.
* The pool dispatch assumes decode runs with the owner scope active (it does:
  `in_phase` enters `pool` for decode) and falls back to the serial pack if the
  pool is busy, so a missing/blocked pool costs speed, not correctness.
* Prefill is untouched behaviourally: the pack body refactor preserves the exact
  loop order; the group split is emitted only when the caller passes
  `decode_pool=True` (wide decode, `capacity==1`).
* Remaining quantizes (qkv/o_proj/ffn-input, 3/layer): one 1x4096 quantize is
  7.1 us for 16 KB, i.e. launch-bound; a pool dispatch is ~2-4 us and a full-row
  scale would need a cross-worker max reduction (a second dispatch), so
  parallelising alone cannot win. The only removable launch pair is norm+quantize,
  which exists as `rockchip_norm_quant.py` but needs `ONPU_SHARED_HOST_POOL` (OFF in
  the shipped config) and uses the pre-fix RMSNorm arithmetic that is known to
  diverge at decode. Enabling/fixing it also changes prefill kernel dispatch, so it
  was left out of this snapshot; it is the next ~0.2-0.3 ms lever here.
* Down-output side (`E_4096_3 + dequantize + grouped_dequantize + merge`) could be
  one kernel worth ~10-14 us/layer (~0.3-0.4 ms/token), but the `E_4096_3`/
  `E_1024_4` label boundaries need confirming against the current scheduler first.
