# host-fuse task-10: remaining host-kernel fusions (norm+quant, norm-weight hoist, ffn_down merge)

Written 2026-11-10 by teammate `host-fuse`. Work tree `/home/orangepi/tg-exp-fuse`
(base = shipped `tg-exp-stream`; benchmark tree `/home/orangepi/tg-decode-all` never touched).
**No hardware benchmark was run by this teammate.**

## Final snapshot

`files/` = full-file snapshots, `SHA256SUMS` = their sums, `*.diff` = unified diff vs
`/home/orangepi/tg-exp-stream` (`test_*` files are new/extended, not shipped baseline).
Copy these five tree files into `/home/orangepi/tg-decode-all/` for an A/B:

```
tinygrad/llm/kernels/rockchip_cpu.py
tinygrad/llm/kernels/rockchip.py
tinygrad/llm/kernels/rockchip_int8.py
tinygrad/llm/kernels/rockchip_norm_quant.py
tinygrad/llm/kernels/rockchip_gelu_ffn.py
```

Optional test files (goldens only): `test/runtime/test_rockchip_norm_quant_decode.py` (new),
`test/models/test_rockchip_wide_swiglu_decode.py` (extended).

## Three wins, each behind its own default-OFF env flag

| # | flag | what it removes | est. ms/token |
|---|---|---|---|
| A | `ONPU_HOST_REALIZE_NORM_WEIGHTS=1` | 57 weight-only kernels at the head of the decode graph (the 57 `E_1024_4` at indices 1..57) | **0.15** |
| B | `ONPU_NORM_QUANT_DECODE=1` | one launch + one 16 KB fp32 round trip per norm→quantize pair (57 pairs/token) | **0.15-0.21** |
| C | `ONPU_FFN_DOWN_MERGE=1` | 3 kernels/layer in the shipped raw-FFN route (2 dequantizers + the K-group adds) | **0.15-0.18** |

C requires the already-shipped raw SwiGLU decode route (`ONPU_WIDE_RAW_SWIGLU_DECODE=1`).
A and B are independent of each other and of the FFN route. With all three off the code
path is byte-identical to `tg-exp-stream` (new code is only reached through the flags).

### A. Norm-weight hoist (the 57 head `E_1024_4`)

The decode graph starts with 57 `E_1024_4` (4096-element) kernels before the embedding;
57 == `cpu_norms` exactly, they are weight-only (graph head), and the shipped benchmark runs
`--defer-weight-realization --file-backed-cpu-weights` with `HALF=1`, so every GGUF tensor is
a lazy `cast(float16)` chain. The RMSNorm weights are the only weights consumed directly in
the graph (all projection weights are packed once during prepare), so their lazy cast re-runs
inside every replayed token. `RockchipRMSNorm.__init__` now materializes the weight once when
the flag is on (0.5 MB total, a pure copy — no arithmetic change).

### B. Decode RMSNorm + quantize fusion

`rms_norm` (`rockchip_cpu.py`) and the `quantize` that immediately consumes it
(`rockchip_int8.py`) become one single-row kernel, built from the exact source text of both:
the exact decode RMSNorm body (one scalar FMA accumulator, `__builtin_sqrtf`
division-form normalization) and the exact `rockchip_quantize` body (lane-wise float4 max,
same `maximum[0..3]` fold, `largest/127.0f`, `1e-8` floor, `1.0f/scale`,
`rockchip_quantize_vector`, NaN→0 / NaN-scale handling). The previous
`rockchip_norm_quant.py` attempt used the pre-fix lane-accumulator + reciprocal-rsqrt
arithmetic, which is why it diverged; this new path copies the exact variant instead.
It does not need the shared host pool (off in the shipped config): a single decode row has
no row parallelism to exploit, so the kernel is serial.

Hook: `rms_norm` registers the normalization result when either flag is on; `quantize`
recovers it through reshape / full-range-slice views and emits the fused program.

### C. `ffn_down` dequantize + K-group merge

In the shipped raw decode route the two down dequantizers
(`rockchip_grouped_dequantize` for the three grouped K parts, `rockchip_dequantize` for the
tail) plus the three K-group adds cost 4.98 + 2.54 + 2.31 + 2.71 = 12.5 us/layer in the
current profile. One kernel now does both dequantizations and the ordered sum
`(((g0+g1)+g2)+tail)` per element, with each dequantized value in its own FP32 statement so
no multiply is contracted into a following add (verified bit-exact).

## Bit-exactness evidence (CPU, `np.array_equal`, max|diff| = 0)

`test/runtime/test_rockchip_norm_quant_decode.py` (17 tests) and the extended
`test/models/test_rockchip_wide_swiglu_decode.py` (22 tests) — **38 tests, all pass**
(pool test skipped unless `ONPU_TEST_HOST_POOL=1`):

* **B**: fused output vs the REAL `rms_norm` + `quantize` chain, comparing payload bytes and
  the activation scale bits, over 6 input classes (typical, all-zero/1e-8 floor, large,
  inf/nan row, clamp boundary, 1e-30 tiny) x {fp32, fp16 norm weight} = 12/12 exact, with the
  fusion proven engaged (`_decode_traces == 1`). Multi-row (prefill) inputs never fuse;
  quantize without a registered norm stays ordinary; full-range-slice / reshape / flatten
  views all recover and stay exact.
* **B source contract**: the fused program contains the exact fragments of both standing
  kernels (`float acc=0.0f`, `acc=__builtin_fmaf(v[0],v[0],acc)`,
  `float denominator=__builtin_sqrtf(acc*`, `((value/(float4)denominator))*gamma`,
  `float largest=maximum[0];for(int j=1;j<4;...`, `largest/127.0f`, `1e-8` clamp,
  `float inverse=1.0f/scale;`, `rockchip_quantize_vector(value,inverse)`,
  `invalid?__builtin_nanf(""):scale`, `bad|=(bits&(uint4)0x7f800000)==(uint4)0x7f800000`).
* **A**: a lazy `cast(float16)` weight is `Ops.BUFFER` (materialized) after
  `RockchipRMSNorm(...)` with the flag on and still lazy with it off; values unchanged.
* **C**: fused merge vs `grouped_dequantize` + `dequantize_tiles` + the three adds,
  bit-exact for typical / all-zero / non-finite scales; plus an **end-to-end** test of the
  whole decode `_RockchipInt8GatedFeedForward.__call__` path with CPU matmul emulation:
  flag off vs on produce identical (1,1,4096) output arrays.
* CPU goldens: `test_rockchip_int8.py`, `test_rockchip_padding.py`,
  `test_models/test_rockchip_swiglu_ffn.py` + the two files above = **80 passed, 6 skipped,
  8 subtests** (`-n2`, 23 s). `test/runtime/test_rockchip_norm_quant.py` has 3 failures that
  are **pre-existing**: the identical 3 fail on the untouched `tg-exp-stream` tree
  (`assert 33 == 32` etc., the known non-bit-exact legacy shared-pool path).

## Expected saving (arithmetic; no benchmarks run)

Current profile per token (corrected units): quantize 85 calls 5.87 us, rmsnorm 57 calls
6.80 us, `E_1024_4` 143 calls 2.71 us, `rockchip_dequantize` 59 calls 2.54 us,
`rockchip_grouped_dequantize` 28 calls 4.98 us, `E_4096_3` 28 calls 2.31 us.

* A: 57 x 2.71 = **0.154 ms**
* B: (6.80 + 5.87) → ~9-10 us fused; 2.7-3.7 us saved per pair x 57 = **0.15-0.21 ms**
* C: 12.5 us → ~6-7 us fused; ~5.5-6.5 us x 28 = **0.15-0.18 ms**
* **Total ~0.45-0.55 ms/token host; ~0.34-0.49 ms wall at the measured 76-90% pass-through.**

## How to A/B

Add to the shipped soak env: `ONPU_NORM_QUANT_DECODE=1 ONPU_HOST_REALIZE_NORM_WEIGHTS=1
ONPU_FFN_DOWN_MERGE=1` (each can be measured alone; all are bit-exact and composable with the
submit-merge). Expected profile shape after the flags: `E_1024_4` drops from 143 to ~86 calls,
`rockchip_quantize` from 85 to 28, `rockchip_cpu_rmsnorm` from 57 to ~0, `grouped_dequantize`
+ one `rockchip_dequantize` disappear per layer. Required gates unchanged:
`generated_ids` 64-token reference and `fused_swiglu_ffn_blocks == 28` (plus
`fused_swiglu_decode_blocks == 28` since the shipped stack opts into the raw FFN route).

## Caveats

* A's label attribution is inferred from count/position/mechanism (57 == cpu_norms, weight-only
  graph head, lazy cast under the shipped flags); the profile A/B confirms it (57 `E_1024_4`
  and 57 launches should vanish).
* B and C fused-kernel costs are analytic (no benchmarks allowed on this teammate); the
  launch+traffic removed makes the sign safe, the magnitude needs the hardware A/B.
* The fused decode norm+quant kernel is serial by design; it does not use the parked pool
  (a single row offers no row parallelism and the scale is a full-row reduction).
