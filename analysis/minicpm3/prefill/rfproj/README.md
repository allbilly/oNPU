# RFCOMBINED — five qualified bit-exact levers + NPU MLA-projection prefill lever

Tree: `/home/orangepi/tg-exp-rfproj` (copy of `/home/orangepi/tg-exp-rfpool`, `cp -a`).
New lever flag: `ONPU_MLA_NPU_PROJECTION_PREFILL=1` (default OFF). CPU-only work; no hardware
was run by this build. Timebox: built + verified in ~30 min.

## 1. Merge construction (base = `tg-exp-stream`, the true common ancestor)

`rfpool` descends from `tg-exp-stream` (5 files differ, all five levers; `extra/` and `test/`
unchanged). `mlaproj` also descends from `tg-exp-stream`, but carries **two later drifts** that
are NOT part of the qualified patch:

* **ABI 10** (`validate_finite`/`skip_finite_checks` + `rockchip_replay.py` hooks) — a
  *dynamic* row-major variant for in-graph pack kernels, plus `rockchip_mla_npu_pack.{c,py}`
  (a bespoke pack kernel). The row-major lever **does not need it**: the shipped elementwise
  fp32→fp16 cast is the pack step.
* `ONPU_CAPTURE_LOGITS` / `--logits-out` (quality-harness taps).

I therefore merged from the **qualified patch snapshot**
`~/oNPU/analysis/minicpm3/prefill/npu-proj/files/`, not from the live `mlaproj` tree. Took
only ABI 9.

Three-way merges (`git merge-file`, base = `tg-exp-stream`, ours = `rfpool`, theirs =
patch snapshot) — **all three clean, zero conflicts**:

| file | 3-way result |
|---|---|
| `tinygrad/llm/kernels/rockchip.py` | clean, 0 conflicts |
| `tinygrad/llm/model.py` | clean, 0 conflicts |
| `tinygrad/llm/kernels/rockchip_mla_cpu.py` | clean, 0 conflicts |

`rockchip_mla_projections.py` (new file), `ops_rockchip.py`, `benchmark_inference.py`,
`test_mla_npu_projection_prefill.py` copied verbatim from the snapshot (`ops_rockchip.py` is
byte-identical in rfpool and stream, so its ABI-9 change is a pure addition).

### ABI 9 only — and why no conflict was possible in `rockchip_replay.py`

`stream` already contains **ABI 8** (dynamic row-major) in `ops_rockchip.py`, `rockchip.py`
and fully in `rockchip_replay.py`. The lever adds **ABI 9** = the ABI-8 command body with the
per-replay weight scan skipped, for *static* (immutable packed) weights. Because ABI 9 is
**static**, it reuses the existing `weight_version` guard path — the replay C emits the
historical `if plan.weight_version != (rhs.obj_addr, rhs.version) raise UnverifiedMatrixWeights`,
which is *stricter* than the dynamic scan. `rockchip_replay.py` is therefore **byte-identical
to rfpool** (sha256 `29a5a701c29b…`), and the ABI-10 replay hooks (which would have been a
real conflict) are absent by design.

Descriptor version selection (`rockchip.py`) and parsing (`ops_rockchip.py`):

```
version = 9 if row_major and not dynamic_weights else   # static row-major  <- the lever
          8 if row_major else                           # dynamic row-major (pre-existing)
          7 if dynamic_weights else 1                   # dynamic / static blocked
```
parse: `version in (1,2,7,8,9)`, `row_major = version in (8,9)`, `dynamic_weights = version in (7,8)`.

### The one semantic point I resolved

`rfpool`'s `ONPU_MLA_VALUE_ROWMAJOR` fast path keys off
`getattr(projections,'value_row_major',False)` in `model.py`. With the NPU hook owning prefill,
`projections` is the `MLAProjections` object, which does **not** define `value_row_major` — so
the fast path correctly falls back to `.transpose(1,2).reshape(...)`. I verified this is right
rather than accidental: the NPU row-major output is `(groups, rows, columns)` =
`(heads, rows, v_head)`, i.e. **head-major**, not `(rows, heads*v)`; claiming it was
`value_row_major` would have silently mis-shaped attention. The two flags are therefore
**mutually exclusive at the prefill site by construction** — `ONPU_MLA_VALUE_ROWMAJOR` keeps its
full rfpool effect in **decode** (where the CPU hook runs) and is inert in prefill when the NPU
lever is on. No code change was needed; behaviour is correct as merged.

## 2. File-by-file diff vs rfpool

```
MOD  extra/rockchip/benchmark_inference.py             117b465f9057…  78310d34f1d1…   4 lines
MOD  tinygrad/llm/kernels/rockchip_mla_cpu.py          0d523aa40cbb…  afdd204b9492…  10 lines
MOD  tinygrad/llm/kernels/rockchip_mla_projections.py  5341b3e0ccb3…  476c12bd9382…  15 lines
MOD  tinygrad/llm/kernels/rockchip.py                  8a215686c4d0…  b83849eadbce…  36 lines
MOD  tinygrad/llm/model.py                             72568e520574…  1097480c16ed…  17 lines
MOD  tinygrad/runtime/ops_rockchip.py                  18c04c1f0439…  7a0471e265c6…   4 lines
NEW  test/models/test_mla_npu_projection_prefill.py                   546273b0e775…  222 lines
```

Verbatim sha256 (rfpool → rfproj):

| file | rfpool | rfproj |
|---|---|---|
| `extra/rockchip/benchmark_inference.py` | `117b465f9057dc3362520f915b2eafd9…` | `78310d34f1d122afc832f231f6951dd9…` |
| `tinygrad/llm/kernels/rockchip_mla_cpu.py` | `0d523aa40cbb5f66bdf03fe91f0a8002…` | `afdd204b949262e3e3ddbed4ee153b70…` |
| `tinygrad/llm/kernels/rockchip_mla_projections.py` | `5341b3e0ccb3b6b668654fcffc1225f6…` | `476c12bd9382f48f77c04c7f684e4c18…` |
| `tinygrad/llm/kernels/rockchip.py` | `8a215686c4d0c55a3d16706d94967964…` | `b83849eadbce8e9cc6a74a1840d85694…` |
| `tinygrad/llm/model.py` | `72568e5205743d6d9d5d6d43b6a723f4…` | `1097480c16edad33abb34b77989e3fa1…` |
| `tinygrad/runtime/ops_rockchip.py` | `18c04c1f0439bea8277d79c55e83834e…` | `7a0471e265c68b5fd2e068593eebff4e…` |
| `test/models/test_mla_npu_projection_prefill.py` | (absent) | `546273b0e77515d49c7cbe4cbfb65688…` |

Tree-wide `diff -rq` finds **exactly these 7 paths and nothing else** — the five lever files
(`rockchip_int8.py`, `rockchip_mla_attention.py`, `rockchip_mla_attention.c`,
`rockchip_mla_cpu.c`, `rockchip_cpu.py`, `rockchip_shared_pool.py`, `rockchip_replay.py`,
`rockchip_qkv.py`, `rockchip_grouped_int8.py`) are **byte-identical to rfpool**.

### Flag-off byte identity

The `configure()` placement report has **72 keys on rfpool and 73 on rfproj**: the only
difference is one added key
`"npu_mla_projection_phase_split": false`, which the original patch documented as the sole
flag-off delta. Every other key — including all five lever decisions — is identical. No
isolated overlap conflict; the report diff is exactly `58a59 > "…phase_split": false`.

## 3. CPU tests (all allowed; no hardware)

```
cd /home/orangepi/tg-exp-rfproj
DEV=CPU ROCKCHIP_TEST=0 PYTHONPATH=. taskset -c 0-3 \
  python -m pytest test/models/test_mla_npu_projection_prefill.py \
    test/runtime/test_rockchip_prefill_residual_fuse.py \
    test/runtime/test_rockchip_prefill_quant_share.py \
    test/models/test_rockchip_int8_row_fold.py \
    test/models/test_cpu_mla_value_rowmajor.py \
    test/models/test_cpu_mla_attn_rows.py -x -q -n2
=> 59 passed, 1 skipped in 24.09s
```

Wider suites: `test/models/test_minicpm3.py test/runtime/test_rockchip_grouped.py
test/runtime/test_rockchip_dynamic.py -x -q -n2` => **7 passed, 6 skipped, 23 subtests passed**.
`test/runtime/test_rockchip_replay.py` => 10 failed / 22 passed / 2 skipped / 35 subtests, and
**rfpool gives the identical 10 failed / 22 passed / 2 skipped / 35 subtests** — pre-existing,
documented in the patch notes ("10 environment-dependent failures, identical on the untouched
tree").

## 4. Offline probes (JIT=0, DEV=CPU)

**(a) `configure()` accepts `ONPU_MLA_NPU_PROJECTION_PREFILL=1`.** Synthetic 2-block model:
`phase_split=true`, `npu_mla_projection_blocks=2`, `npu_mla_prefill=true`, `npu_mla_decode=false`,
`cpu_mla_projection_blocks=2` (decode keeps CPU). All eligibility gates pass.

**(b) Real scale, 62 blocks / 40 heads / kv_lora 256 / v_head 64** (the exact MiniCPM3-4B shapes):

```
FLAG 0: blocks=0 split=false cpu_hooks=62 packed_bytes=0
FLAG 1: blocks=62 split=true prefill=true decode=false cpu_hooks=62
        npu_mla_packed_weight_bytes=162529280   <- matches analysis §3 exactly
        raw fp16 table bytes=162529280  -> MATCH
```

**(c) Phase routing end-to-end** (`mla_projection_hook` under a driven phase wrapper):

```
FLAG 0: split=False prefill_is_npu=[False,False] decode_is_cpu=[True,True] idle_is_cpu=[True,True]
FLAG 1: split=True  prefill_is_npu=[True,True]  decode_is_cpu=[True,True] idle_is_cpu=[True,True]
        grouped call: shape (4,128,64) kwargs {'row_major': True}   <- ABI 9 selected
        query num vs CPU kernel: max_abs=9.150e-05 rel_to_peak=2.620e-04
```

**(d) ABI descriptor end-to-end**: emission selects 9/8/7/1 as designed; the parser accepts all
four (`row_major` and `dynamic_weights` flags correct, `tile=64`).

**(e) Stray-symbol audit**: no reference anywhere in the tree to the ABI-10-only machinery
(`validate_finite`, `skip_finite_checks`, `rockchip_mla_npu_pack`). `compileall` clean.

## 5. Accounting (explicit arithmetic)

### Labels that disappear (prefill)

| label | ms | calls |
|---|---:|---:|
| `CPU:rockchip_cpu_mla_projection` | **−258** | −124 |
| `CPU:E_40_128_*` elementwise companions | **−45** | — |
| **gross removed** | **−303** | |

### Labels that appear (prefill)

| item | ms | note |
|---|---:|---|
| row-major half-cast pack (`E_*` fp32→fp16, one elementwise) | **+53.3** | 0.2351 (query) + 0.6243 (value) ms/call × 124 calls |
| grouped NPU, 2 labels | **+26.0** | 162.5 MB weights @ ~6.25 GB/s, streamed once |
| copies | **+60.2** | inherent: 203 MB fp16 up + 406 MB fp32 down |
| **gross added** | **+139.5** | |

### Net

```
-303.0  (projection + E_40 companions)
+ 53.3  (row-major half-cast pack)
+ 26.0  (grouped NPU)
+ 60.2  (copies)
= -163.5 ms label-level gross
```

Applying the measured label-sum→TTFT offset from the earlier A2/D1 pair (+25.6 ms constant
non-label overhead that does **not** shrink with the labels):

**≈ −138 ms TTFT**, i.e. the revival README's −119 ms is conservative because it did not
credit the `E_40_128_*` companions, while the earlier ANALYSIS.md's −138 ms is reproduced
exactly. Predicted TTFT ≈ **1552.6 − 138 ≈ 1415 ms**, right at the RKLLM best-case 1417.

Falsifiable predictions for the arm's report/profile:

* `prefill_submits` **+124** (1 ioctl/call), prefill `tasks` **+4960** (40 tasks/call).
* `CPU:rockchip_cpu_mla_projection` **absent** in prefill, **still present** in decode.
* `npu_mla_projection_phase_split=true`, `cpu_mla_projection_blocks=62`,
  `npu_mla_packed_weight_bytes=162529280`, `npu_mla_prefill=true`, `npu_mla_decode=false`.
* new half-cast `E_*` labels totalling ≈53 ms; **no** `E_40_64_64_4_2` / `E_40_32_64_8_2` /
  `E_40_8_64_8_2` interleave/unpack labels (row-major ABI has no interleave and no unpack).
* grouped NPU labels ≈13 + 13 ms (not 27 + 25).

## 6. Hardware arm strings (Lead-owned window)

```
# candidate — five levers + NPU projection prefill
probe_prefill_arm.sh RFCOMBINED /home/orangepi/tg-exp-rfproj 64 \
  "ONPU_MLA_NPU_PROJECTION_PREFILL=1 ONPU_INT8_ROW_FOLD=1 ONPU_MLA_VALUE_ROWMAJOR=1 ONPU_MLA_ATTN_ROWS=2 ONPU_PREFILL_QUANT_SHARE=1 ONPU_PREFILL_RESIDUAL_FUSE=1"

# flag-off control — SAME tree, identical levers, projection lever OFF
probe_prefill_arm.sh RFCOMBINED-CTRL /home/orangepi/tg-exp-rfproj 64 \
  "ONPU_INT8_ROW_FOLD=1 ONPU_MLA_VALUE_ROWMAJOR=1 ONPU_MLA_ATTN_ROWS=2 ONPU_PREFILL_QUANT_SHARE=1 ONPU_PREFILL_RESIDUAL_FUSE=1"
```

The control is the identical tree and env minus one variable, so any delta is attributable to
the projection lever alone — a clean A/B with no cross-tree drift. `ONPU_MLA_VALUE_ROWMAJOR=1`
is kept in both arms deliberately: it must stay set to preserve decode parity vs the
qualified profile, and it is provably inert at the prefill projection site (see §1).

## 7. Risks (honest)

1. **Accumulation order changes ⇒ ids may differ.** The CPU kernel accumulates ascending-k in
   FP32; the NPU CTA matmul accumulates FP16 operands in its own order. Measured CPU-emulated
   relative-to-peak error at real shapes is **2.6e-4** (query). This is **not** guaranteed
   bit-exact. The 64-id gate decides it.
2. **If ids differ, this is a numerics lever, not a bit-exact one.** Run the
   competitor-parity protocol (128-token greedy wikitext continuation vs local RKLLM W8A8,
   check distinct-token count and max run). Expectation: it should **pass where the
   fp16-attention lever failed** — the absorbed projection has a much smaller dynamic range
   than attention logits (weights are already fp16 in the CPU kernel, activations are
   O(0.2)–O(1), outputs are O(1)), so per-block rounding is ~1e-4 relative rather than
   accumulating into a period-1 attractor. This is a prediction, not evidence.
3. **ABI 9 is new-on-hardware.** ABI 8 row-major was hardware-qualified earlier (register
   recipe matched the vendor capture). ABI 9 uses the identical command body and only skips
   the dynamic-weight scan — and because it is stable, the replay's `weight_version`
   identity guard still protects it.
4. **Copy cost is inherent (+60 ms).** 609 MB/prefill must move; the layout change removes
   CPU repack, not traffic. Do not expect a larger win than ≈−138 ms.
5. **Decode must be checked in the same run.** Decode keeps the CPU projection hooks; the
   64-id gate covers both phases. Expect decode timing unchanged.
6. **`ONPU_MLA_VALUE_ROWMAJOR` is inert in prefill when the NPU lever is on** (by design, §1).
   If the arm shows a smaller-than-predicted win, check this first rather than assuming a
   regression.

## 8. Smallest viable subset (only if the full merge is rejected)

The merge **did not** need a subset — it is complete and conflict-free. If the Lead wants a
cheaper diagnostic arm, the patch already supports `--npu-mla-projections query` /
`value`: query-only ≈−77 ms, value-only ≈−57 ms (value is 73 % of the pack cost but only
0.65/5.24 MB up/down per layer vs value's 2.62/1.31 MB). Full `both` is strictly better.
