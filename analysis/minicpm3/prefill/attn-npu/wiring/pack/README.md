# Independent verification + 4-worker-gap benchmark of the MLA NPU-attention host packs

Owner: minicpm-prefill (task split with npu-fuse / stream-diag, 2026-11-10).
Scope: **no edits to anyone else's files.** This directory adds only an independent
verifier, a byte-exact reference, a pytest suite and the CPU benchmark.

The 6 host operand packs for the vendor-style FP16 NPU prefill attention are
stream-diag's deliverable (`tinygrad/runtime/support/rockchip_mla_npu_pack.{py,c}`,
tree `/home/orangepi/tg-exp-mlaproj`, promoted to `../stream/`). My piece is to prove
them byte-exact against an **independent** reference and measure the 4-worker gap.

## Verdict

* **Byte-exactness: PASS.** All six packs match the independent numpy reference
  byte-for-byte at production geometry (655 k-1.3 M elements each, 0 mismatches),
  plus masking/tail, wide-logit-spread, leading-singleton-dim views and 3x
  determinism: **14/14 checks** (`test_mla_npu_pack_exact.py`).
* **Speed: single-threaded, 3.93-4.06 ms/layer (244-252 ms/prefill, two runs)** — beats the C
  prototype's 1-worker bound (4.095 ms/5.23 ms per layer), misses the 4-worker
  per-call targets (2.105 ms/layer) by 1.87x. Because the GO cost model's
  *pessimistic* host assumption was the 1-worker bound (324 ms/prefill), the
  GO verdict still holds: recomputed Δ ≈ **−374…−378 ms** vs current (TTFT ~1306-1310 ms,
  still a win vs RKLLM 1461.6). Parallelising `prob` alone would recover ~118 ms
  and land on the GO central estimate (Δ−496, TTFT ~1188).
* No blocker for npu-fuse wiring; the packs are correct and the host budget is
  inside the pessimistic GO case.

## Measured kernel execution (production geometry: rows=128, heads=40, latent=256, rope=32, v=64, ctx=128)

tinygrad profiler time of the generated CPU kernel (what the compiled replay pays),
median of 25 calls, `taskset -c 4-7`, same session as the re-run C prototype:

| kernel (call) | kernel us (2 runs) | capture us* | Lead 4-worker target us | C prototype 4w us | C prototype 1w us | vs target | vs C 1w |
|---|---:|---:|---:|---:|---:|---:|---:|
| `mla_npu_pack_query(q_nope,q_rope,rows,capacity)` | **146-158** | 674 | 110 | 109 | 169 | +36…48 | 0.87-0.94x |
| `mla_npu_pack_k(k_nope,k_rope,context)` | **188-204** | 688 | 110 | 107 | 203 | +78…94 | 0.92-1.00x |
| `mla_npu_pack_v(v,context)` | **393-423** | 565 | 150 | 153 | 309 | +243…273 | 1.27-1.37x |
| `mla_npu_pack_expand_lhs(c_kv,rows,capacity)` | **312-314** | 517 | 245 | 245 | 478 | +67…69 | 0.65-0.66x |
| `mla_npu_pack_prob(scores,start,rows)` | **2521-2523** | 523 | 1270 | 1266 | 2516 | +1251 | 1.00x |
| `mla_npu_unpack_context(result,rows)` | **368-437** | 541 | 220 | 220 | 420 | +148…217 | 0.88-1.04x |
| **total / layer** | **3928-4060** | — | 2105 | 2100 | 4095 | +1823…1955 | 0.96-0.99x |

\* capture us = lazy-graph construction (Python + cached clang lookup) once at JIT
capture, not paid per replay — informational only. The replay embeds the compiled
kernels; the "kernel us" column is the per-layer host cost.

Full host cost per layer (GO report §4b accounting): packs 3.93-4.06 + CPU↔NPU
transfers 1.01 + RKNPU_MEM_SYNC ioctls 0.12 = **5.06-5.19 ms/layer → 314-322 ms/prefill**
(GO model: 200 ms central, 324 ms pessimistic).

Recomputed GO delta: −835.7 (removed CPU attention+projections) + 314-322 (host) + 128
(NPU attention plans) + 16 (dynamic-weight scan) = **−370…−378 ms** → TTFT ≈ 1306-1314 ms
(win by ~148-156 ms vs RKLLM 1461.6; the GO pessimistic case was −330). The C prototype was re-run in this session
(q 0.105, k 0.105, v 0.153, expand 0.244, prob 1.250, unpack 0.519 ms 4-worker),
so the gap is a real single-core-vs-pthread effect, not a box-clock artifact.

**Where the 4-worker gap is:** `prob` is 64% of the pack cost and is exactly the
4x single-core penalty (2521 vs 1266 us with 4 workers). Parallelising
`mla_npu_pack_prob` over the attention program's pthread pool (already used by the
fused CPU attention kernels) recovers ~1.9 ms/layer ≈ **118 ms/prefill**; `v`
(single-thread 27% slower than the C 1-worker column) is the only kernel that
would also benefit from vectorising its transpose (~0.1 ms/layer, ~6 ms/prefill).
`query/k/expand/unpack` already beat the C 1-worker bound and are within 1.3-1.9x
of the 4-worker column.

## Byte-exactness evidence

1. `mla_pack_reference.py` — independent numpy reference. Its softmax mirrors the
   **shipped** `mla_qk_softmax_part` arithmetic (score×1/√96, causal
   `end=start+row+1`, `-inf` tail inside `[0,total)`, sequential max, `(s-max)*log2e`,
   the `rockchip_exp2_vector` polynomial with the shipped fast-path branch and the
   checked slow path for |x|≥125 / ±inf / NaN, sequential lane sum, per-element
   divide, fp16 round-to-nearest-even).
2. `reference_selfcheck.py` — reference vs npu-fuse's C prototype dumps
   (`attn_pack_bench_check.c --check`, rebuilt here with `clang -O3 -ffp-contract=off`):
   **all 6 layouts + unpack quant codes/scales byte-identical**. That makes the
   reference an independent ground truth rather than a copy of stream-diag's code.
3. `verify_mla_npu_pack.py` / `test_mla_npu_pack_exact.py` — module vs reference at
   production geometry: query 491,520, expand 1,310,720, k 491,520, v 327,680,
   prob 655,360, unpack 327,680 elements; **0 mismatches**; contract checked (CPU,
   realized, dtype, shape, deterministic 3x); plus prob causal masking (row r has
   exactly r+1 non-zero keys), zero rows above `rows`, wide-score-range case
   (σ=1/6/20) and npu-fuse's leading-singleton views `(1,40,cap,64)` /
   `(1,1,cap,32)` / `(1,cap,256)`.
4. FP contraction: the module prepends `#pragma STDC FP_CONTRACT OFF` to every
   generated source (verified in `_PREFIX`), which is required — npu-fuse measured
   8/655,360 fp16 probability elements flipping with default FMA contraction. The
   byte-exact PASS confirms the pragma is effective on this toolchain.
5. Domain note for the wiring: the NPU QK scores are finite fp32 and the shipped
   fast exp2 path is used for |x|<125 with slow-path coverage to x≥−150; a guard
   asserting finite scores in the attention program would make the softmax
   contract explicit (masked keys are handled by the pack, not via ±inf).

## API for npu-fuse (verified, = stream-diag's spec)

```python
from tinygrad.runtime.support import rockchip_mla_npu_pack as pack
qa   = pack.mla_npu_pack_query(q_nope, q_rope, rows, capacity)      # f16 (40,cap,96)  row-major LHS
hexp = pack.mla_npu_pack_expand_lhs(c_kv, rows, capacity)           # f16 (40,cap,256) row-major LHS
ka   = pack.mla_npu_pack_k(k_nope, k_rope, context)                 # f16 (40,keys/16,3,16,32) QK RHS
va   = pack.mla_npu_pack_v(v_exp, context)                          # f16 (40,4,keys/32,16,32) PV RHS
prob = pack.mla_npu_pack_prob(scores, start, rows)                  # f16 (40,cap,keys) row-major P
out  = pack.mla_npu_unpack_context(result, rows)                    # f32 (cap,2560) token-major
```
Inputs CPU fp32 contiguous; leading singleton dims allowed (verified); outputs are
lazy CPU tensors whose kernel runs on `realize()` / when the replay embeds it
(`.to('ROCKCHIP')` staging is then a plain copy). Production call order per layer:
`query`+`expand_lhs` before the two expansion plans, `k` after k-nope, `v` after
v-expansion, `prob` after QK, `unpack` after PV.

## Run

```bash
cd /home/orangepi/oNPU/analysis/minicpm3/prefill/attn-npu/wiring/pack
./build_prototype.sh                                        # C dumps for the reference self-check
PYTHONPATH=. python3 reference_selfcheck.py /tmp/attnpack/checkout   # PASS
DEV=CPU PYTHONPATH=/home/orangepi/tg-exp-mlaproj:. python3 verify_mla_npu_pack.py  # PASS
DEV=CPU PYTHONPATH=/home/orangepi/tg-exp-mlaproj:. python3 -m pytest test_mla_npu_pack_exact.py -q -n2  # 14 passed
DEV=CPU PYTHONPATH=/home/orangepi/tg-exp-mlaproj:. taskset -c 4-7 python3 bench_mla_npu_pack.py
```
Files: `mla_pack_reference.py`, `reference_selfcheck.py`, `build_prototype.sh`,
`verify_mla_npu_pack.py`, `test_mla_npu_pack_exact.py`, `bench_mla_npu_pack.py`.
The module's own suite also passes independently: 11/11
(`test/runtime/test_rockchip_mla_npu_pack.py` in the delivering tree).

## Files / limits

* No hardware used and no device memory touched (CPU-only; NPU device not opened).
* No edits to `rockchip_mla_npu_pack.{py,c}` or npu-fuse's files; mismatches would
  have been reported to stream-diag rather than patched (none found).
* Per-call targets are the Lead's 4-worker numbers; the measured column is
  single-thread, so per-call misses are expected and are what the pool-dispatch
  recommendation above addresses.
