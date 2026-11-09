# L1 - CPU MLA projection re-tiling (ONPU_MLA_PROJ_BLOCKED)

Safe host-side reduction for **MiniCPM3 prefill** (and a small decode bonus).
Default **OFF**; bit-exact; no placement/submit/ids change.

This is NOT a "beat RKLLM prefill" lever - see `../PREFILL_BUDGET.md` §6 for the
floor arithmetic (NPU 1486.3 ms >= RKLLM whole prefill 1461.6 ms). It is bankable
margin: expected **TTFT -165..-180 ms** on the recorded 2407 ms recipe and
**-1.0..-1.4 ms/token** decode (that is ~+0.6..0.8% and is close to the
0.66% needed to flip decode vs RKLLM 5.785 - see "decode" below).

## What changes

`tinygrad/llm/kernels/rockchip_mla_cpu.c`
- `project_part_blocked`: 8 rows x 8 columns per inner block instead of 4x4.
  One FP16 weight vector feeds eight query rows and two adjacent column vectors,
  so the prepared table is re-read 2x less and the broadcast/FMA ratio improves
  ~1.5x. Every output keeps k-ascending `acc = acc + x*w` - bit-identical.
- `mla_project`: falls back to the shipped 4x4 kernel when `columns % 8 != 0`
  (only a safety guard; both production widths 256/64 are multiples of 8), and
  skips the `heads*capacity*columns` output zero-fill when
  `rows == capacity` (the kernel then writes every output element; the region
  above `rows` is sliced off by the caller). In prefill rows==capacity==128 and
  in decode rows==capacity==1, so the fill is fully redundant in both phases.

`tinygrad/llm/kernels/rockchip_mla_cpu.py`
- `ONPU_MLA_PROJ_BLOCKED` ContextVar (default 0) selects the blocked kernel from
  the per-program source (the flag is part of the `_program` cache key, so both
  variants can coexist in one process).

`test/models/test_cpu_mla_projections.py`
- `test_cpu_mla_projection_blocked_tiling_is_bitwise_identical`: flag off vs on,
  bit patterns over uint32, query and value, rows in {1,7,128} at
  (heads=40, key 256x64, value 64x256).

## Evidence

Bit-exact, CPU only (no NPU / no hardware benchmark used):
- standalone harness `../l1_proj/l1_proj.c` (old vs new in one TU, same flags):
  0 mismatches on (40,128,128,64,256), (40,128,128,256,64), 7-row tail, 1-row
  decode, 8-column geometry, capacity=1 decode, and a 68-column shape that
  exercises the shipped-kernel fallback.
- through the real tinygrad custom-kernel path at production shapes:
  `max|diff| = 0.0`, `np.array_equal` over bit patterns (prefill rows=128 and
  decode rows=1, query and value).
- `DEV=CPU ROCKCHIP_TEST=0 pytest test/models/test_cpu_mla_projections.py -x -q -n2`
  -> 9 passed, 3 skipped (includes the new test).
- `ruff check` clean on the touched Python files.

Decode per-call numbers (same harness, capacity=1, one query + one value call =
0.114 ms old / 0.098 ms new; each projection type runs 62x per decode token):
**old 7.07 ms/token -> new 6.08 ms/token kernel-only (-14.0%)**, which is ~97%
of the production `CPU:rockchip_cpu_mla_projection` label (7.316 ms/token over
124 calls), i.e. the pool dispatch is only ~0.25 ms/token. Plus the skipped
zero-fill (51 KB/call x 124 calls = ~0.2-0.4 ms/token) -> expected
**-1.0..-1.4 ms/token decode, ~+0.6..0.8%**.

Speed prefill (pinned CPU4-7 @ 2.256 GHz, DDR 2112 MHz, `performance` governor; 4-worker
pool model; min of 5; CPU only):

| production projection | calls/prefill | old ms/call | new ms/call | delta |
|---|---:|---:|---:|---:|
| query (heads 40, depth 64 -> columns 256) | 62 | 3.102 | 1.988 | -35.9% |
| value (heads 40, depth 256 -> columns 64) | 62 | 3.089 | 2.001 | -35.2% |
| **both (124 calls)** | 124 | **383.8** | **247.4** | **-35.5%** |

Caveat: an early pair of runs measured 2x slower on both variants at the same
pinned clocks; that coincides with a benchmark process on CPU4-7, so the ABSOLUTE
ms above is the uncontended pair and the RATIO is what is stable (-35.5% +-0.5%
across all runs). The zero-fill skip saving (~25-30 ms prefill, ~0.3 ms/token
decode) is computed from the removed write volume (406 MB/prefill), not measured
on hardware.

## How to A/B (Lead)

```
# control: recorded MiniCPM recipe exactly as-is (flag unset/0)
# candidate: same env + ONPU_MLA_PROJ_BLOCKED=1
```
Gates:
1. `generated_ids` identical to the reference and across arms.
2. `prefill_submits == 934`, `decode_submits` unchanged, placement unchanged.
3. optional: a profiled run should show `CPU:rockchip_cpu_mla_projection` lower
   by ~14%: decode 7.32 -> ~6.3 ms/token (minus another ~0.2-0.4 ms for the
   skipped fill), prefill label ~-35%.
4. clock bucket: prefill may finish at 800 MHz NPU; compare within a bucket.

Expected: TTFT 2407 -> ~2240-2250 ms (q-split 2300 -> ~2130-2145);
decode -1.0..-1.4 ms/token (potentially the decode flip; same arm tests both).
It does not change the MiniCPM3 prefill verdict.

## Files

- **INTEGRATED**: the Lead copied these three files into
  `/home/orangepi/tg-exp-stream` on 2026-11-10 06:08 (verified md5-identical to
  the tree below); the ContextVar default is still 0 and no script sets it, so
  the verified stack behaves identically unless an arm exports
  `ONPU_MLA_PROJ_BLOCKED=1`. `patch-vs-tg-exp-stream.diff` is the historical
  patch (valid against the pre-06:08 stack).
- working tree: `/home/orangepi/tg-exp-minicpm` (already has the patch + test)
- harness: `../l1_proj/l1_proj.c` (`clang -O2 -mcpu=native -ffixed-x18
  -fno-math-errno -o l1_proj l1_proj.c -lpthread`; `./l1_proj check` to prove
  bit-exactness without any devices, `taskset -c 4-7 ./l1_proj bench` for timing)
