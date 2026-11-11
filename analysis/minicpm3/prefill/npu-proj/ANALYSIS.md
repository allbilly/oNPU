# NPU MLA projections for MiniCPM3 prefill — repack removal (task: prefill host win)

Owner: stream-diag. Work tree: `/home/orangepi/tg-exp-mlaproj` (copy of the current
`tg-exp-stream`). No hardware was run by me; every hardware number below is from the
Lead's A2/D1 profiles in `../deepk-ab/A2/` and `../npumla-ab/D1/`.

## 1. What this patch does (default OFF)

`ONPU_MLA_NPU_PROJECTION_PREFILL=1` opts into a **phase split**: grouped NPU MLA absorbed
projections for PREFILL, the existing `CPUMLAProjections` kernel for DECODE (bit-exact
decode path untouched). Default unset = the shipped A2 graph.

Inside the NPU path the patch uses the **row-major grouped FP16 ABI** instead of the
blocked ABI that D1 used. This removes the two costs that ate D1's win:

* Input: the blocked ABI needs `x.half().pad(...).reshape(groups,-1,k//8,8).permute(0,2,1,3)
  .reshape(groups,-1).cat(...).contiguous()` (the `E_40_64_64_4_2` / `E_40_32_64_8_2` /
  `E_40_8_64_8_2` labels, 227.6 ms/prefill in D1). The row-major ABI consumes a plain
  contiguous `(groups,rows,depth)` fp16 buffer: the payload build is **one elementwise
  fp32→fp16 cast** (`.half().pad(...).contiguous()`), no interleave.
* Output: the blocked ABI returns tile-major data that needs a `cat/reshape/permute`
  unpack on the CPU (part of the same 227.6 ms); the row-major ABI already returns
  row-major `(groups,rows,n)`, so the unpack is a view.
* **No bespoke pack kernel source is needed**: the shipped elementwise fp32→fp16 cast is
  the pack step, and it is already vectorised. Measured cost below.

ABI 9 is a new descriptor variant = the hardware-validated row-major ABI 8 body with
`dynamic_weights` validation off (immutable packed weights; the weights were hardware
validated in the earlier row-major qualification, and the per-replay weight scan is
skipped after the first call). ABI 8 is still available for the Lead's A/B
(`ONPU_MLA_NPU_PROJECTION_ROW_MAJOR=0` keeps the blocked ABI and reproduces D1's pack).

New NPU geometry: static row-major grouped FP16, groups=40, rows=128, tile=min(128,
65536//k) = 128 for both projections, so **one task per group** (40 tasks/call; chain
14/13/13 across 3 cores, 1 submit/call) and each weight slice is streamed **once**.
k=64,n=256 (query side) and k=256,n=64 (value side) are both inside the qualified
row-major range (k≤512, n≤512).

## 2. Measured CPU cost of the new pack (dev box, `DEV=CPU`, TinyJit kernel-only)

Script: `measure_mla_pack_cpu.py` (bundled). Same shape/data as the real prefill
(`40` heads × `128` rows), fp32 activations.

| projection | bytes read+write | row-major pack (new) | blocked interleave pack (D1 path) |
|---|---:|---:|---:|
| query (k=64, n=256) | 1.97 MB | **0.2351 ms/call** (8.4 GB/s) | 0.3662 ms/call |
| value (k=256, n=64) | 7.86 MB | **0.6243 ms/call** (12.6 GB/s) | 2.4141 ms/call |
| **both, per prefill (62×2 calls)** | 609 MB | **53.3 ms/prefill** | 172.4 ms/prefill (interleave only; D1 measured 227.6 ms incl. unpack) |

=> the new pack is **4.3× cheaper than D1's repack+unpack** (53.3 vs 227.6 ms) and
removes the output unpack entirely (views).

The ABI-9 grouped program still performs the shipped `_finite_program` activation check
per call (203 MB scanned/prefill, same check D1 already paid; ≈10-20 ms). The old blocked
ABI also paid it. No new per-call weight scan in ABI 9.

## 3. Expected prefill accounting (explicit arithmetic, vs Lead's A2/D1)

Measured per-prefill deltas A2 -> D1 (Lead, same clocks/session):

| component | A2 | D1 | delta |
|---|---:|---:|---:|
| CPU:rockchip_cpu_mla_projection | 273.85 | 0 | **-273.85** |
| CPU repack+unpack `E_40_*` labels | 0 | 227.59 | **+227.59** |
| NPU grouped (2 labels) | 0 | 51.98 | **+51.98** |
| COPY CPU->ROCKCHIP | 7.07* | 33.42* | **+26.4** |
| COPY ROCKCHIP->CPU | 34.05* | 62.75* | **+33.8** |
| TTFT (median of 2 measured trials) | 1721.95 | 1784.55 | **+62.6** |

(\* A2/D1 label totals are for the whole profile run; the deltas are the per-prefill costs.)

Optimized arm B (same patch, `ONPU_MLA_NPU_PROJECTION_PREFILL=1`) vs A2:

```
-273.85  projection removed
 +53.3   row-major pack (measured; replaces +227.59)
 +26.0   NPU grouped, weight streamed once (D1's 51.98 halves: 162.5 MB @ the same
         measured ~6.25 GB/s effective rate)
 +60.2   copies unchanged (inherent: 203 MB uploads + 406 MB downloads)
= -134.4 ms  (label-sum basis)
```

Applying the same label-sum->TTFT offset measured between A2 and D1 (+25.6 ms non-label
overhead, constant):

**Predicted arm B TTFT = A2 median 1721.95 - 137.6 = 1584.4 ms**
(A2's two trials: 1611.3 / 1557.4; recorded reference 1683.9 -> 1546.3).

Expected gates: `prefill_submits=1056` (+124, 1 ioctl/call), prefill `tasks=7762`
(+4960 = 40 tasks/call, vs D1's +9920), grouped labels ≈ 13 + 13 ms (halved from
27.10 + 24.88), new half-cast E labels ≈ 53 ms total, **no** `E_40_64_64_4_2` /
`E_40_32_64_8_2` interleave/unpack labels, `CPU:rockchip_cpu_mla_projection` absent in
prefill and still present in decode, `npu_mla_prefill=true`,
`npu_mla_projection_phase_split=true`, `cpu_mla_projection_blocks=62`,
`npu_mla_packed_weight_bytes=162529280`, native prefill `runs>0, reason=null` (D1 was
`runs=2`).

## 4. Blunt correction to the expected window

**The copy cost cannot go to ~10 ms.** Arm B still has to move 609 MB/prefill
(203 MB fp16 activation payloads up, 406 MB fp32 projection outputs down) because the
CPU attention kernels consume the outputs and the NPU grouped op needs device payloads.
D1 measured exactly this traffic at **+60.2 ms**, and the row-major layout change does
not reduce the bytes (it removes CPU repack, not transfers). So the realistic optimized
result is **~1584 ms (A2 -138 ms), not 1455-1470 ms**.

Remaining gap to local RKLLM 1461.6 after this patch: **+85…+125 ms** (depending on
whether A2's 1695 or its 1749 trial is the baseline). The NPU-projection lever is worth
~-138 ms, not -220…-235 ms. To close the rest, the earlier host list must still land
(f16->f32 residual cast ~39 ms, E_* layout reshapes ~55 ms, swiglu/quantize fusions) and
even then it is roughly a tie, not a win.

## 5. Query-only / value-only A/B (answer: not a clean halving)

Row-major pack cost splits **27% query / 73% value** by bytes, and the copy bytes split
asymmetrically too (query: 0.65 MB up / 5.24 MB down per layer; value: 2.62 MB up /
1.31 MB down). Predicted TTFT deltas vs A2:

* `--npu-mla-projections query` only: ≈ -77 ms -> TTFT ≈ 1645 ms (+14.6 ms pack,
  +13 ms NPU, +32.4 ms copies, -136.9 projection)
* `--npu-mla-projections value` only: ≈ -57 ms -> TTFT ≈ 1665 ms (+38.7 ms pack,
  +13 ms NPU, +27.9 ms copies, -136.9 projection)

Not worth a hardware window on its own; if you want one cheap diagnostic arm, use
query-only and expect ≈1645 (it also exercises the same code path). Full both is better.

## 6. Exact A/B recipe for the Lead

Install: copy `files/` over the current `tg-exp-stream` (or apply the six `.diff` files).
`flag off` = A2 byte-identical graph/launches; the only extra report key is
`npu_mla_projection_phase_split:false`.

* **Arm B (candidate)** — keep A2's exact CLI/flags/env and add ONE env var:
  `ONPU_MLA_NPU_PROJECTION_PREFILL=1`
  (no `--npu-mla-*` CLI flags; the env forces prefill-NPU + decode-CPU internally. The
  benchmark CLI guard is relaxed for this env so the unchanged A2 CLI is legal.)
* **Arm C (pack-mode control, optional)** — Arm B plus
  `ONPU_MLA_NPU_PROJECTION_ROW_MAJOR=0`: same phase split, blocked ABI/pack as D1, but
  decode stays CPU. This isolates the row-major gain (-~174 ms CPU, -26 ms NPU) without
  D1's decode contamination.
* Raw CLI arm (`--npu-mla-prefill --npu-mla-precision fp16 --npu-mla-projections both`,
  dropping `--cpu-mla-projections/--cpu-mla-pack-once/--cpu-mla-decode-pool`) **can run**
  (D1 proved it), but it puts decode on the plain `x@w.T` fallback: prefill TTFT is valid,
  decode timing/token ids are not. Prefer Arm B.
* Decode must be checked in the same run: CPU MLA projection calls are unchanged in
  decode, and the 64-id gate is the gate for both phases (D1's first 2 ids matched; the
  fp16 prefill numerics are identical to D1's, only the CPU payload layout differs).

## 7. Files and tests

Changed: `tinygrad/llm/model.py`, `tinygrad/llm/kernels/rockchip.py`,
`tinygrad/llm/kernels/rockchip_mla_projections.py`, `tinygrad/llm/kernels/rockchip_mla_cpu.py`,
`tinygrad/runtime/ops_rockchip.py`, `extra/rockchip/benchmark_inference.py`;
new test `test/models/test_mla_npu_projection_prefill.py` (17 tests).

```
DEV=CPU ROCKCHIP_TEST=0 OPENBLAS_NUM_THREADS=1 PYTHONPATH=<tree> \
  python -m pytest test/models/test_mla_npu_projection_prefill.py \
    test/runtime/test_rockchip_grouped.py test/runtime/test_rockchip_dynamic.py \
    test/models/test_minicpm3.py -q -n2
=> 24 passed, 6 skipped, 23 subtests passed
```
(`test/runtime/test_rockchip_replay.py` has 10 environment-dependent failures that are
identical on the untouched tree: 10 failed there too.)

New tests cover: phase resolution flag-off identity; flag-on installs prefill-NPU +
decode-CPU hooks for all 62 blocks; phase wrapper sets/resets `projection.phase` and the
model routes NPU only in prefill; flag-on requires CPU-supported tables; fp16-input
numeric contract incl. real MiniCPM3 shapes (max relative-to-peak error <2e-3, measured
~1e-5…1e-4); row-major fast path selected by default and opt-out works; ABI 9/8/7/1
descriptor parsing.

## 8. Risks

1. ABI 9 is new; ABI 8 row-major was hardware-qualified earlier (register recipe matched
   the vendor capture, `test_row_major_attention_shapes_and_native_replay` added then).
   ABI 9 uses the identical command body and only skips the per-replay weight validation
   for immutable prepared weights.
2. fp16 prefill numerics are the same as D1 (only the payload layout changed); the 64-id
   gate is the acceptance criterion. D1's 2/2 id match is weak evidence, not proof.
3. Copy cost is unchanged from D1 (+60 ms) — see §4; do not expect D1's +66 to become
   -220 from pack work alone.
4. INT8 grouped projections were not implemented: the shipped INT8 grouped rail is
   bound to a `packed_groups==3*groups` residual layout and the historical MiniCPM3
   int8 arm crashed in that reshape; even if fixed, it saves at most ~20-30 ms (half the
   upload + half the weights) while risking the ids gate, so fp16 row-major should be
   banked first.
