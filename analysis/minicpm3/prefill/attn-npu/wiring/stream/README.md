# stream-diag half: MLA NPU-attention pack kernels + ABI-9/10 + replay plumbing

Owner: stream-diag. Base: `/home/orangepi/tg-exp-stream`. Canonical tree:
`/home/orangepi/tg-exp-mlaproj`. Integration partner: npu-fuse (graph/model hook, frozen
hardware tree `/home/orangepi/tg-exp-attnnpu`). **Canonical file list + sha256: `CANONICAL.md`.**

Status: FINAL for mint (files frozen; independent CPU validation re-run pending the Lead's
window close). The pool-prob dispatch is folded into `mla_npu_pack_prob` and is already wired
by npu-fuse; the exp2 `|x|>=125` guard and the replay row-major exemption are folded in below.

## What to copy / patch

`files/` contains the 7 tree files; `*.diff` are unified diffs vs `/home/orangepi/tg-exp-stream`
(new files are diffs from /dev/null). Runtime files are byte-identical to the frozen hardware
build, except `ops_rockchip.py`, which is delivered clean (the frozen tree carries the Lead's
`/tmp/findbg.txt` instrumentation on top; remove before minting).

- `tinygrad/runtime/support/rockchip_mla_npu_pack.py` + `.c` — NEW: CPU pack/softmax/unpack
  kernels (`#pragma STDC FP_CONTRACT OFF`; `.c` is the layout-contract doc prepended to every
  generated program), public API:
  - `mla_npu_pack_query(q_nope, q_rope, rows, capacity)` -> CPU fp16 `(heads, capacity, 96)` row-major QK LHS
  - `mla_npu_pack_expand_lhs(c_kv, rows, capacity)` -> CPU fp16 `(heads, capacity, 256)` row-major
  - `mla_npu_pack_k(k_nope, k_rope, context)` -> CPU fp16 `(heads, keys/16, 96/32, 16, 32)` QK RHS N16K32
  - `mla_npu_pack_v(v, context)` -> CPU fp16 `(heads, 64/16, keys/32, 16, 32)` PV RHS N16K32
  - `mla_npu_pack_prob(scores, start, rows, pool_address=0)` -> CPU fp16 `(heads, capacity, keys)` row-major P
  - `mla_npu_unpack_context(result, rows)` -> CPU fp32 `(capacity, heads*64)` token-major
  Inputs are CPU fp32 (query/k/v/expand/scores/result; expansion weights are CPU fp16);
  the caller does `.to('ROCKCHIP')`.
  - `mla_exp2v` has the checked slow path: `if ((bits(x)&0x7fffffff)>=0x42fa0000) return mla_exp2_slow(x);`
    (`mla_exp2_slow` mirrors the shipped `rockchip_exp2_vector` checked path). The fast
    exponent-add path is only valid for `|x|<125`; without the guard real-scale scores
    produced 84,684/655,360 NaN probability elements and the PV lhs finiteness check rejected
    the run (Lead's hardware finding; fix folded in here).
  - `pool_address != 0`: the compiled softmax kernel calls the parked attention-pool prefill
    dispatch exactly like `rockchip_mla_softmax` (`pool.prefill_address`, heads split
    10/10/10/10 across the four parked workers); if the dispatch reports an error the kernel
    falls back to the serial 0..40 head range (`if(!dispatch(...)) return; <serial fallback>`).
    Heads are independent and every row's sequential max / sum order / exp2 polynomial is
    untouched, so serial and pool outputs are byte-identical. `pool_address=0` (default) is
    byte-identical to the previously shipped single-threaded kernel.
  - `ONPU_MLA_NPU_PACK_CHECK=1` (debug, default OFF): every pack kernel asserts
    `np.isfinite(output).all()` and raises with bad indices and input ranges. This is the
    compensating control for ABI 10, which trusts pack outputs (see below).
    **Limitation (verifier finding, 2026-11-10 18:00):** the check calls `out.numpy()`, so it
    only works in eager/non-captured calls; on a TinyJit/native-replay capture it raises
    `AssertionError: usage of device CPU disallowed`. Do NOT enable it for captured runs; the
    gate protocol runs captures with PACK_CHECK off and covers boundedness by the offline
    finite tests plus a post-hoc `np.isfinite(logits).all()` scan.
- `tinygrad/llm/kernels/rockchip.py` — `grouped_matmul(..., validate_finite:bool=True)`:
  - `dynamic_weights=True,row_major=True` (default) -> ABI 8 (dynamic row-major)
  - `...,validate_finite=False` -> ABI 10 (dynamic row-major, no replay scans)
  - `dynamic_weights=False,row_major=True` -> ABI 9 (static row-major, immutable packed weights)
- `tinygrad/runtime/ops_rockchip.py` — parses ABI 9/10 (`row_major`, `dynamic_weights`,
  `skip_finite_checks`); all existing ABIs unchanged. Canonical copy has no debug instrumentation.
- `tinygrad/llm/kernels/rockchip_replay.py` — ABI 10 plans emit no `all_finite_half` scans;
  **and** (Lead's edit, reviewed) every `row_major` plan is exempt from the `weight_version`
  identity gate and from weight-guard registration:
  `trusted_dynamic = plan.row_major; if not trusted_dynamic and plan.weight_version != ...: raise;
  if plan.skip_finite_checks or plan.row_major: pass; elif dynamic_weights: <rhs scan>; else: <weight guard>`.
- `test/runtime/test_rockchip_mla_npu_pack.py` — CPU tests: byte-exact fp16 bit patterns vs an
  independent numpy reference (incl. the large-|x| exp2 slow path), plan descriptors vs
  `plan_dump.json`, serial-vs-pool prob byte equality, dispatch-error serial fallback,
  `ONPU_MLA_NPU_PACK_CHECK` finite smoke; `bench_rockchip_mla_npu_pack.py` (serial-only; the
  pool-path speedup is measured in-graph by the hardware arm, not by a separate bench file).

## Replay qualification

The four plans go through the generic `len(raw)==3` NPU-program replay branch; no new replay
special-case is needed, only the row-major exemption above:

- QK/PV rhs are per-forward intermediates -> `dynamic_weights=True` (ABI 10 with
  `validate_finite=False`). Their buffer identity changes every prefill (the CPU pack kernel
  writes them in place), so the ABI-8/9 `weight_version` identity gate cannot hold; the
  row-major exemption is what makes native capture possible at all.
- Expansion rhs is a once-prepared per-layer packed weight -> `dynamic_weights=False,
  row_major=True` (ABI 9), same tensor object across warmup/capture (prepared in configure).
  `RockchipMatmul.__call__` finite-checks the rhs once on first call; the replay registers no
  weight guard for it (row-major exemption), so the `mutated ∩ weight_guards` net is not armed
  for these plans either. That is safe here because neither expansion weight buffer is written
  by the captured graph.
- Capture preconditions satisfied by the existing pattern: NPU outputs are CPU-clean before
  first use, `plan.weight_version` is set by the warm `__call__`, outputs are not guarded.

## ABI 10 boundedness (integration note)

ABI 10 deliberately skips the replay finiteness scans, so it **trusts the pack-kernel outputs**
(and the ABI-9 expansion weights, which are finite-checked once at first call). Compensating
controls: offline finite/extreme-score pack tests, the quality gate Q1-Q4, and a post-hoc
`np.isfinite(logits)` scan of the captures; `ONPU_MLA_NPU_PACK_CHECK=1` is eager-only (see its
limitation above) and must stay OFF in captured runs. ABI 8 (`validate_finite` absent) is the
descriptor fallback only.

Dependency structure of the FP16 attention arm (corrected 2026-11-10 after the 2q/2r arms;
canonical statement: `wiring/merged/MANIFEST.md` — this section must agree with it, and with
verifier `QUALIFICATION.md` commit 52b9686):
- **HARD (arm cannot run):** `rockchip_mla_npu_pack.{py,c}`. npu-fuse's hook imports it, so
  absence is an `ImportError` on the first prefill-attention call.
- **HARD for the win — one 3-file set, apply together:** `rockchip.py` + `ops_rockchip.py` +
  `rockchip_replay.py`. (a) Without the replay exemption, native prefill capture fails with
  `unverified matrix weights` and the arm falls back to the non-native path (measured 2q:
  TTFT 2548 ms vs 1695 baseline) — the replay file is therefore not optional cost-shaping.
  (b) `rockchip.py` emits descriptor versions 9/10 that an unpatched `ops_rockchip.py` cannot
  parse, so a partial ABI merge raises at plan construction. (c) With all three applied, the
  QK/PV plans are ABI 10 (no rhs/lhs scans) and the expansions ABI 9 (no rhs scan; lhs scan
  remains); the write barrier and command bodies are unchanged.
- **Superseded claim:** the old "stock tree still runs ABI 8 with scans at -373 ms" wording is
  wrong for the shipping hook (stock replay rejects row-major plans). Do not reuse it.
  Without `validate_finite` in `grouped_matmul` the plans fall back to ABI 8 descriptors, but
  the replay exemption is still required for native capture; that partial configuration is not
  a support target.

## Evidence

- npu-fuse, frozen-tree integration: 20/20 CPU tests pass; pool dispatch counted 24/24 calls
  (62 prefill layers -> 4 groups x 62), serial-vs-pool output byte-identical.
- stream-diag independent re-run (this bundle, logged to `logs/tests.log` after window close):
  pack suite + `test_rockchip_dynamic.py`, `test_rockchip_grouped.py`,
  `test/models/test_mla_npu_projection_prefill.py`.
- Plan descriptors match `plan_dump.json` for all 4 plans: m=128, groups=40, tile=128, cores=3,
  group-strided chains 14/13/13 = 40 tasks, 108-word bodies, 35,840 command bytes per plan.
- Measured host cost (Lead arm ATTN2-2r, `native_execution.prefill.profile`, 62 layers):
  candidate label sum **1531.098 ms** vs A2 1738.1, of which
  `CPU:mla_npu_softmax_pack 338.305 x62`; grouped expansion 92.42 x124, QK 31.66, PV 24.84;
  the other five pack kernels total 79.07 ms. Pooled arm (preliminary, exclusive-window
  re-run pending): softmax pack 338 -> 87 ms/prefill, provisional TTFT 1310.8 ms.
- Host-cost microbench (`logs/bench.log`, single-threaded pre-pool): query 0.655,
  expand_lhs 0.533, k 0.686, v 0.550, prob 0.515, pv_unpack 0.525 -> 3.476 ms/layer; the
  in-graph measured numbers above are the ones that count.
