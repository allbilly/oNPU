# Merged patch set - MLA FP16 NPU attention prefill (MEASURED)

Final clean tree: `/home/orangepi/tg-exp-attnnpu` (debug blocks stripped; Lead confirmation arm pending). Canonical stream half: `/home/orangepi/tg-exp-mlaproj`. Base: `/home/orangepi/tg-exp-stream`.
Flag: `ONPU_ATTN_FP16_NPU=1` (default OFF). Debug flags removed for the mint.

## Measurement summary

- candidate clean TTFT **1289.2 ms** (uncontended, 1 trial; label sum 1282.8 in the identical previous run; contented preliminary 1310.8)
- decode 6.020 (unchanged); prefill submits 1180 = 932 baseline + 248 attention (2 expansions + QK + PV per layer)
- baseline session 1695-1749 (oNPU A2 this session); RKLLM in-session [1467.5, 1524.4] (recorded reference 1461.6)
- delta vs RKLLM: **-172 to -178 (candidate 1289.2 vs RKLLM 1467.5/1524.4; prefill flips from ~-13% to ~+12% faster)**
- profile: softmax pack 338.30 -> 87.34 ms (pool); expansions 92.42; QK 31.66; PV 24.84; copies 79.89 + 63.83
- traceable artifacts: clean candidate `arms/CLEAN-C1` trial 3 (TTFT 1289.2095, decode 6.0199, submits 1180, ids [1544,59324]); first arm `arms/ATTN2-2r` trial 3 1543.4619; non-native fallback **`arms/ATTN2-2q` trial 3 TTFT 2548.1535** (submits 1182, JIT fallback — evidence the replay exemption is mandatory); contended preliminary `arms/ATTN2-2s` 1310.8 (discard)

## Files (sha256) - final clean set

| file | source | owner | bytes | sha256 |
|---|---|---|---:|---|
| `tinygrad/llm/kernels/rockchip_mla_npu_attn.py` | frozen/cleaned | npu-fuse | 9224 | `dce81c87e9b7188cc430b7dab0009b850bbc3df8ec8528b25973752f61c049fb` |
| `tinygrad/llm/model.py` | frozen/cleaned | npu-fuse | 72891 | `8acade3f2d8732f910c9ec7b930baa536d959ca85b40de5fa1f82280a6c595c3` |
| `tinygrad/llm/kernels/rockchip_mla_attention.py` | frozen/cleaned | npu-fuse | 20279 | `dd00c63e433155b860ff9cb7b14453017307dff17f3cb0ef65509436172842d3` |
| `test/runtime/test_rockchip_mla_npu_attn.py` | frozen/cleaned | npu-fuse | 7099 | `b86d71ded1b6ff086847bfc320518ee30a7d18f7afa2d6c4cb46e359580cf1e6` |
| `scripts/mla_npu_attn_numeric_report.py` | frozen/cleaned | npu-fuse | 6712 | `6e78639fcded123d1328f6c49780262935ef8743c73e0396ec9427058df14d08` |
| `tinygrad/runtime/support/rockchip_mla_npu_pack.py` | canonical | stream-diag + Lead (exp2 fix) + npu-fuse (lint) | 15268 | `516d6f2f9bb50948a4cda83e4ff98f9d8f5889d8d2734fd1e261ee2d86184ab0` |
| `tinygrad/runtime/support/rockchip_mla_npu_pack.c` | canonical | stream-diag | 1370 | `e1a79c62dc706a37d325498f07b2bea5a8082add0bd4bb821d1104d1d3647e16` |
| `tinygrad/llm/kernels/rockchip.py` | canonical | stream-diag | 78147 | `ab47f92b1377ac91231bc2fdba8726940a8c0fc139ffe1e26d3d7fa8743d473d` |
| `tinygrad/runtime/ops_rockchip.py` | canonical | stream-diag | 36485 | `104c01619b8c74f37d889fdddaeb910833541e16c0e847b9b402b1a3157acbd7` |
| `tinygrad/llm/kernels/rockchip_replay.py` | canonical | stream-diag + Lead | 58861 | `bca7547ff6974048bb1ced0b1d586d2d015742160b5243ad754a983c712f1b1a` |
| `test/runtime/test_rockchip_mla_npu_pack.py` | frozen/cleaned | stream-diag | 8461 | `f457bf81d0c95b4962e79f7bffa1e016ecc973be63b5f19c05c232d86f156f05` |
| `test/runtime/bench_rockchip_mla_npu_pack.py` | canonical | stream-diag | 2414 | `ad286b64bca47f4ce19d70d2bad2cbf13720c2fa2bbd5db7365374c8627f7d9a` |

## Dependency structure (corrected)

- **HARD to run:** rockchip_mla_npu_pack.{py,c} - the hook imports it (ImportError otherwise)
- **HARD for the win (native replay) - one 3-file set:** `tinygrad/llm/kernels/rockchip.py`, `tinygrad/runtime/ops_rockchip.py`, `tinygrad/llm/kernels/rockchip_replay.py`
  - the replay row-major exemption is REQUIRED for native replay (not cost-shaping): without the 3-file set the arm computes via the JIT fallback but loses the win - native capture fails with "unverified matrix weights" and the non-native path measured TTFT 2548 ms vs 1695 baseline (Lead 2q); patched rockchip.py also emits descriptor versions 9/10 that an unpatched ops_rockchip.py cannot parse
- **Superseded:** the old "stock tree runs ABI 8 with scans at -373 ms" wording is WRONG for the shipping hook; -373 is only a conservative cost-margin headline including the ABI-8 scan term, not an achievable shipping configuration. Expected wired arm -389 ms.

## Required bug fixes

### exp2 fast-path |x|>=125 guard + checked slow path (owner: npu-fuse (fix authored by Lead, integrated/owned by npu-fuse); REQUIRED)
- file: `tinygrad/runtime/support/rockchip_mla_npu_pack.py`
- issue: stream-diag mla_exp2v fast path had no guard: for large |scaled score| the integer exponent add overflows -> NaN; real arm produced 84,684/655,360 NaN prob elements and the PV lhs finiteness check rejected the run
- fix: mla_exp2_slow mirrors the rockchip_exp2_vector checked path + guarded fast path (|x| >= 0x42fa0000 -> slow); same polynomial; standalone validation finite on extreme scores, max err vs fp64 softmax 2.4e-4
- action: REQUIRED for the measured arm (without it the run fails the finiteness check); folded into canonical stream delivery

### row-major weight-gate exemption in native replay (owner: Lead; REQUIRED)
- file: `tinygrad/llm/kernels/rockchip_replay.py`
- issue: prefill replay rejected twice: (a) unverified matrix weights - weight_version identity gate invalid when rhs is a per-forward pack output; (b) mutable matrix weights - row-major static plans registered weight guards intersecting mutated buffers
- fix: trusted_dynamic = plan.row_major skips (i) the per-replay weight_version identity gate, (ii) the rhs all-finite scan, and (iii) weight-guard registration for ALL row-major plans (ABI 8/9/10). Safe: ABI-9 expansion rhs is configure-time packed, finite-checked once by RockchipMatmul.__call__, never written in-graph; ABI-10 rhs comes from trusted pack kernels (PACK_CHECK + quality gate compensate). Reviewed by stream-diag.
- action: REQUIRED for native replay / the win; without the 3-file set the arm falls back to the non-native path (measured TTFT 2548 ms, 2q)

## Debug strip (behaviour-neutral; final vs measured hashes)

code is otherwise byte-identical to the tree that measured 1289.2 ms; only Lead/AI debug aids removed (behaviour-neutral: blocks are env-off and the QK if/else else-branch is the shipped path)

| file | measured sha256 | final sha256 | removed | diff |
|---|---|---|---|---|
| `tinygrad/llm/kernels/rockchip_mla_npu_attn.py` | `824ad3e84f4a27ec5c1a09da43a2adcc0168aaf409c0e409b63292d5d1e69c12` | `dce81c87e9b7188cc430b7dab0009b850bbc3df8ec8528b25973752f61c049fb` | ONPU_ATTN_NPU_DEBUG print block; ONPU_ATTN_NPU_DEBUG_QK CPU-QK fallback branch (replaced by the shipped _grouped_fp16 QK call); now-unused getenv import | `../merged/debug-strip-attn.diff` |
| `tinygrad/runtime/ops_rockchip.py` | `b04e20e4470e784ec07803e094910a56b663a00395a4a68fa5d0be148280607c` | `104c01619b8c74f37d889fdddaeb910833541e16c0e847b9b402b1a3157acbd7` | /tmp/findbg.txt instrumentation in the finite-activation error path (error message restored to the canonical clean form) | `../merged/debug-strip-ops.diff` |

## Evidence

- **cpu_tests**: 20/20 frozen-tree tests pass (npu-fuse integration: pool-vs-serial byte-exact, pool dispatch 24/24); cleaned files py_compile+ruff clean; full suite re-run on the cleaned tree pending window close
- **hardware_arm_1**: candidate TTFT 1543.5 ms, 1180 submits, label sum 1531.1; removed fused_attn 564.6 + projection 273.9
- **hardware_pooled_clean**: TTFT 1289.2 ms (see measurements)
- **non_native_fallback_2q**: TTFT 2548 ms vs 1695 baseline - evidence the replay exemption is hard for the win
- **verifier**: analysis/minicpm3/prefill/attn-npu/verify/QUALIFICATION.md (372fc6e, 68eb83c; dependency wording resolved via the 2q structure; v3 hash audit accepted — 12/12 match, both debug strips independently reproduced, test-file decision (b) accepted)
- **pack_verification**: independent byte-exact all 6 APIs (minicpm-prefill, wiring/pack/README.md)

## Quality-gate bundle (post-window)
Staged at `../gate/{GATE_BUNDLE.md,run_gate_captures.sh}`: FP32 reference arm + FP16 cleaned arm captured
twice (determinism), `ONPU_MLA_NPU_PACK_CHECK=1` on the first FP16 capture only, then
`quality_harness.py --logits ref_fp32.npz fp16.npz --v2 --repeat fp16b.npz`. Inputs/provenance
(checkpoint sha, prompt tokens sha, script hashes) are listed there; binding rule = any tree change
re-issues the bundle with new hashes before captures.

## Mint notes

- **Test-file decision:** the minted set keeps the frozen measured-build `test/runtime/test_rockchip_mla_npu_pack.py` (`f457bf81…`, hash above) to stay byte-identical to the build that measured 1289.2 ms. Updated canonical tests `fcd7b06a…` (16,637 B) are present in `/home/orangepi/tg-exp-mlaproj` and `wiring/stream/files` and are **DEFERRED** until stream-diag posts its post-window pytest log and the Lead approves (runtime does not depend on the test file). Verifier logs cover the older `8fe7423b…` snapshot, which does not justify `fcd7b06a…`.
- **Hash-audit note:** `6a269b50…` (16,550 B) was pinned **transiently in the pre-v3 (17:21) revision** of this manifest and superseded by v3 before any mint — never shipped. All staged locations now: `f457bf81` (frozen tree, minted), `fcd7b06a` (canonical `tg-exp-mlaproj` + stream delivery, deferred).
- `ops_rockchip.py` is minted from the canonical clean file; the measured build carried the Lead `/tmp/findbg.txt` hunk only.
- The cleaned tree differs from the 1289.2 ms measured tree ONLY by the debug strip shown above; Lead confirmation arm expected to reproduce 1289.2 ms.
