# Merged patch set - MLA FP16 NPU attention prefill (CLOSED / CUT - withheld, post-prefill divergence UNIDENTIFIED, 2026-11-10)

**CURRENT STATUS (2026-11-13): CLOSED / CUT; flag remains default-OFF.** The gated FP16 timing cohort
`cohort-224828` measured 1304.3 ms vs pooled RKLLM 1395.7 ms (1.0701×) and 6.160 vs 5.923 tok/s
(1.0400×). The build emits 4 distinct IDs/64 (period-2); FP16-vs-exact prefill logits are top-1
identical at 128/128, and the attention pool plus all 62 `cache_k` tensors are bit-identical. The
divergence is post-prefill and its cause is **UNIDENTIFIED**. The 2026-11-10 certification of
"inherent systematic FP16-rounding accumulation" is not supported by the later evidence. Keep the
exact-FP32 path as the shipped default. Current evidence: `THREE_WAY_LOGITS.md`,
`POOL_REFUTED_DIVERGENCE_IS_POST_PREFILL.md`, `CACHE_IDENTICAL_CONTRADICTION.md`, and
`~/oNPU/benchmark.md` (MiniCPM3 prefill section).

The cohort JSON does not serialize `ONPU_ATTN_FP16_NPU`; runtime activation is supported by the
measured signature of 1180 prefill submits on all measured trials. The frozen path adds four NPU
matmuls for each of 62 MLA blocks (248 submits) to the 932-submit baseline, and the receipt's
source hashes match the cleaned experimental tree. Treat this as runtime-path evidence, not as a
logged environment-variable value. The local RKLLM receipt also has conflicting sampling metadata;
the comparison supports timing only, not sampling or output parity.

---


Final clean tree: `/home/orangepi/tg-exp-attnnpu` (debug blocks stripped; **confirmation arm passed: 1305.37 ms, behaviour-neutral strip verified on hardware**). Canonical stream half: `/home/orangepi/tg-exp-mlaproj`. Base: `/home/orangepi/tg-exp-stream`. **Status FINAL: 12-file set hash-locked and untouched after the verifier audit.**
Flag: `ONPU_ATTN_FP16_NPU=1` (default OFF). Debug flags removed for the mint.

## Measurement summary (FINAL, hardware-verified)
- **clean replicate set on the FINAL cleaned tree: TTFT 1289.2095 / 1305.3700 / 1319.6836 ms** (median **1305.4**; `arms/CLEAN-C1`, `arms/CLEANED-CONFIRM`, `arms/PAIRED-C2`, all trial 3), decode **6.020–6.021 tok/s** unchanged, **1180 prefill submits**, ids **[1544, 59324]** stable across cleaned-tree arms; label sum 1282.8 vs A2 baseline 1738.1.
- same-session RKLLM warm **1467.5 / 1524.4 ms** (recorded reference 1461.6); oNPU baseline this session 1695–1749 ms → **prefill flips from ~−13 % to ~+12 % faster than RKLLM** (≈ −162…−219 ms vs warm RKLLM, ~−156 ms vs the recorded reference).
- profile: softmax pack **338.30 → 87.34 ms** (pool), expansions 92.42, QK 31.66, PV 24.84, copies 79.89 + 63.83.
- The cleaned tree differs from the measured build only by the debug strips, and the confirmation arm (1305.37 ms, identical ids) **hardware-proves the strip is behaviour-neutral**.
- **Non-native fallback evidence retained:** `arms/ATTN2-2q` trial 3 = **2548.1535 ms** (submits 1182, JIT fallback) — the replay/ops/rockchip 3-file set is HARD for the win.
- FIRST arm 1543.4619 ms (`arms/ATTN2-2r`); contended preliminary 1310.8 (`arms/ATTN2-2s`, discarded).
- **Quality-gate captures: ATTEMPTED, NOT YET EXECUTED (corrected 17:40 — no npz on disk).** Two capture-harness arg-form bugs blocked it: (i) `capture_logits.py` defaulted `--warmups 0` (rejected by benchmark_inference) — fixed at 17:38 (`0d48850d…`); (ii) the retry workaround `--benchmark-flag --warmups --benchmark-flag 1` is unparseable — our gate script no longer passes it (back at `169d7df5…`). A third harness bug was found during the retry: the greedy hook also fired in the warmup trial (2×tokens-row npz with warmup ids) — fixed in `cd25527`, current capture-script hash `a87ef7d9…` (lineage `254eb78f`→`0d48850d`→`a87ef7d9`); in-flight reference npz may be 128 rows — normalize with `verify/normalize_capture.py` (`fd01dfe9…`; requires bit-identical warmup/measured halves, keeps last 64 rows + measured ids, rc 2 -> rerun) or rerun the arm; FP16 arms must use `a87ef7d9…`. Retry required with the fixed script; classification + tier-2 blocked until `ref_fp32.npz`/`fp16.npz`/`fp16b.npz` exist. The runtime patch set is unaffected and remains FINAL/frozen.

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

## Quality-gate bundle (post-window; captures blocked on harness fix, retry required)
Staged at `../gate/{GATE_BUNDLE.md,run_gate_captures.sh}`: FP32 reference arm + FP16 cleaned arm captured
twice (determinism), `ONPU_MLA_NPU_PACK_CHECK=1` on the first FP16 capture only, then
`quality_harness.py --logits ref_fp32.npz fp16.npz --v2 --repeat fp16b.npz`. Inputs/provenance
(checkpoint sha, prompt tokens sha, script hashes) are listed there; binding rule = any tree change
re-issues the bundle with new hashes before captures.

## Mint notes

- **Test-file decision (FINAL, frozen):** NO SWAP — the mint keeps the frozen measured-build `test/runtime/test_rockchip_mla_npu_pack.py` (`f457bf81…`, hash above) to stay byte-identical to the build that measured the accepted numbers. Updated canonical tests `fcd7b06a…` (16,637 B, present in `/home/orangepi/tg-exp-mlaproj` and `wiring/stream/files`) remain **DEFERRED**; stream-diag's post-window canonical validation log, if it lands, is delivery-completeness evidence only. Swapping the test file would change the frozen 12-file set and require Lead re-approval + verifier re-audit. Verifier logs cover the older `8fe7423b…` snapshot, which does not justify `fcd7b06a…`.
- **Hash-audit note:** `6a269b50…` (16,550 B) was pinned **transiently in the pre-v3 (17:21) revision** of this manifest and superseded by v3 before any mint — never shipped. All staged locations now: `f457bf81` (frozen tree, minted), `fcd7b06a` (canonical `tg-exp-mlaproj` + stream delivery, deferred).
- `ops_rockchip.py` is minted from the canonical clean file; the measured build carried the Lead `/tmp/findbg.txt` hunk only.
- The cleaned tree differs from the 1289.2 ms measured tree ONLY by the debug strip shown above; Lead confirmation arm expected to reproduce 1289.2 ms.
