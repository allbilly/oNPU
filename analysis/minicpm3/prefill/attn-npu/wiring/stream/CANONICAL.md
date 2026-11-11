# Canonical stream-diag delivery (MLA FP16 NPU-attention prefill) — FINAL for mint

Base: `/home/orangepi/tg-exp-stream`. Canonical tree: `/home/orangepi/tg-exp-mlaproj`.
Frozen hardware build: `/home/orangepi/tg-exp-attnnpu` (Lead exclusive window).

Runtime files below are byte-identical to the frozen hardware build, except
`ops_rockchip.py`, which is delivered **clean** (the frozen tree carries the Lead's
`/tmp/findbg.txt` instrumentation on top; drop it before minting). The logits-capture taps are
NOT part of this set — they ship separately under `../logits-capture/`.

## Files (sha256) — apply order: pack module, then ABI/ops/replay set, or per merged manifest

| file | owner | bytes | sha256 | role |
|---|---|---:|---|---|
| `tinygrad/runtime/support/rockchip_mla_npu_pack.py` | stream-diag + Lead (exp2 fix) + npu-fuse (lint) | 15268 | `516d6f2f9bb50948a4cda83e4ff98f9d8f5889d8d2734fd1e261ee2d86184ab0` | NEW pack/softmax/unpack kernels; exp2 guard; pool-prob dispatch; PACK_CHECK |
| `tinygrad/runtime/support/rockchip_mla_npu_pack.c` | stream-diag | 1370 | `e1a79c62dc706a37d325498f07b2bea5a8082add0bd4bb821d1104d1d3647e16` | layout-contract doc prepended to generated programs |
| `tinygrad/llm/kernels/rockchip.py` | stream-diag | 78147 | `ab47f92b1377ac91231bc2fdba8726940a8c0fc139ffe1e26d3d7fa8743d473d` | `grouped_matmul(validate_finite=...)`; ABI 8/9/10 selection |
| `tinygrad/runtime/ops_rockchip.py` | stream-diag | 36485 | `104c01619b8c74f37d889fdddaeb910833541e16c0e847b9b402b1a3157acbd7` | parses ABI 9/10; CLEAN (no findbg instrumentation) |
| `tinygrad/llm/kernels/rockchip_replay.py` | stream-diag + Lead | 58861 | `bca7547ff6974048bb1ced0b1d586d2d015742160b5243ad754a983c712f1b1a` | ABI-10 scan skip + row-major weight-gate exemption |
| `test/runtime/test_rockchip_mla_npu_pack.py` | stream-diag | 16637 | `fcd7b06a8f43934c2643c2601cab6b89d7a6e92af12b775d3078a7df84105620` | CPU byte-exact + pool + exp2-guard + PACK_CHECK tests — **DEFERRED at mint** (see below) |
| `test/runtime/bench_rockchip_mla_npu_pack.py` | stream-diag | 2414 | `ad286b64bca47f4ce19d70d2bad2cbf13720c2fa2bbd5db7365374c8627f7d9a` | host-cost microbench |

Unified diffs vs base: `tinygrad_*.diff`, `test_runtime_*.diff` (new files diff from /dev/null).

## Provenance of the two fixes

- `rockchip_mla_npu_pack.py` = stream-diag pending pool-prob patch (already wired by npu-fuse)
  + Lead's `mla_exp2_slow` / `|x|>=125` guard in `mla_exp2v` + npu-fuse's two lint fixes
  (unused `functools` import; `k_nope/k_rope` semicolon split). Pool patch otherwise untouched.
- exp2 slow path verified by source comparison (2026-11-10, text review): `mla_exp2_slow` has
  the same polynomial constants, `safe`/NaN handling, `q/q1` split, multiply order
  `(poly*a)*b`, and clamp order (`x>=128 -> inf`, `x<-150 -> 0`, NaN -> NaN) as
  `rockchip_exp2_slow` in `tinygrad/llm/kernels/rockchip_cpu.py` under the shipped config
  (`ONPU_EXP2_SCALE_BITS=1` => guard `0x42fa0000` = 125.0f).
- `rockchip_replay.py` = Lead's row-major exemption:
  `trusted_dynamic = plan.row_major`; skip the `weight_version` identity gate for row-major
  plans; `if skip_finite_checks or row_major: pass` before the rhs scan / weight-guard arms.
  Reviewed by stream-diag: this skips both the rhs finiteness scan and the
  `mutated ∩ weight_guards` net for all row-major plans (ABI 8/9/10). Safe for this arm:
  ABI-9 expansion weights are configure-time packed and finite-checked once in
  `RockchipMatmul.__call__`, and neither weight buffer is written by the captured graph;
  ABI-10 rhs comes from the trusted pack kernels (offline finite tests + post-hoc
  `np.isfinite(logits)` + quality gate compensate; `ONPU_MLA_NPU_PACK_CHECK` is eager-only and
  must not be enabled in captured runs because it calls `out.numpy()`, rejected in-graph).

## Mint decision (npu-fuse manifest v4: FINAL, NO-SWAP)

The 12-file minted set pins the frozen measured-build test file `f457bf81…` (8461 B) so the
mint stays byte-identical to the tree that measured 1289.2/1305.4/1319.7 ms. The canonical
updated tests `fcd7b06a…` above are DEFERRED and will NOT be swapped in: the Lead froze the
12 hashes, so a swap would need re-approval + re-audit. The post-window binding log
(`logs/tests.log`, see Validation status) exists for delivery completeness only.
Measured clean candidate: TTFT 1289.2 ms (CLEAN-C1 trial 3, 1180 prefill submits), baseline
1695-1749, RKLLM in-session 1467.5/1524.4.

## Validation status

- npu-fuse (frozen-tree integration): **20/20 CPU tests pass**, pool dispatch 24/24 calls,
  serial-vs-pool prob byte-identical.
- **Binding validation log**: `logs/tests.log` (script run by the verifier at 18:08 after the
  window closed, `WINDOW_CLOSED=1`): **41 passed, 5 skipped, 23 subtests passed in 9.88 s,
  pytest_rc 0**, tree_digest `1849f8c9d3a28f711800244a5c3c3694272daba1f8f8c7a9e5e5c323b25cfb26`,
  test_sha256 `fcd7b06a...` (16637 B), host pack bench 3.859 ms/layer. The log self-binds the
  exact command, per-file hashes and rc. Mint is NO-SWAP (Lead decision): frozen
  `f457bf81...` stays; this log is delivery-completeness evidence only.
- Hardware (Lead): arm ATTN2-2r TTFT 1543.5 ms, 1180 prefill submits, label sum 1531.098;
  pooled softmax pack 338.3 -> 87.34 ms; clean candidate TTFT 1289.2 ms (CLEAN-C1 trial 3,
  1180 submits; contended preliminary 1310.8 discarded). No numbers above are stream-diag's
  own measurements.

## Frozen-tree hash deltas (expected, do not "fix")

| file | frozen `/home/orangepi/tg-exp-attnnpu` | canonical |
|---|---|---|
| `tinygrad/runtime/ops_rockchip.py` | `b04e20e4470e784ec07803e094910a56b663a00395a4a68fa5d0be148280607c` (Lead findbg debug) | `104c01619b8c...` clean |
| `test/runtime/test_rockchip_mla_npu_pack.py` | `f457bf81d0c95b49...` (pre-pool test file) | `fcd7b06a8f43...` updated tests |
| all other runtime files | identical | identical |
