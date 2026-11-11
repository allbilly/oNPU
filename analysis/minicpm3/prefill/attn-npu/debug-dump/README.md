# Task-27: per-block FP16-vs-CPU MLA attention dump/diff harness

Status: **ready** (2026-11-10). Owner: minicpm-prefill. No hardware used by me; delivered as
pure monkeypatch + standalone files, so **nothing in the frozen tree `/home/orangepi/tg-exp-attnnpu`
is edited** (MANIFEST hash-lock stays valid; base hashes recorded below). No tree diff by design.

Purpose: localise the degenerate 64-id output of the FP16 NPU-attention prefill build. For the
configured blocks it dumps, as float32 `.npy`, the hook inputs, every FP16 stage output, the exact
FP32 CPU reference computed on the same operands, and the reference stage counterparts; then
`compare_attn_dump.py` prints per-stage max|diff|/relative/RMS, per-head and per-row tables and a
HEALTHY/OUTLIER verdict against the fp16-class signature.

## ONE hardware command (single-owner; run when the window is open)

```bash
PYTHONPATH=/home/orangepi/tg-exp-attnnpu JIT=0 ONPU_ATTN_FP16_NPU=1 \
ONPU_ATTN_DUMP_DIR=/tmp/minicpm3-attn-dump ONPU_ATTN_DUMP_BLOCKS=0,1 \
taskset -c 4-7 /home/orangepi/tinygrad/.venv/bin/python \
  /home/orangepi/oNPU/analysis/minicpm3/prefill/attn-npu/debug-dump/run_attn_dump_arm.py \
  --tree /home/orangepi/tg-exp-attnnpu \
  --checkpoint /home/orangepi/vlm-bench/baseline-20261021/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf \
  --input /home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens \
  --out /tmp/minicpm3-attn-dump
```
Then:
```bash
/home/orangepi/tinygrad/.venv/bin/python \
  /home/orangepi/oNPU/analysis/minicpm3/prefill/attn-npu/debug-dump/compare_attn_dump.py \
  --dir /tmp/minicpm3-attn-dump --json-out /tmp/minicpm3-attn-dump/compare.json
```

* The runner supplies the winning-stack env (`RECIPE` in the file = the gate-capture `WIN_ENV`: all
  `ONPU_MLA_*`, `ONPU_REPLAY_*`, `ONPU_FFN_*`, `ONPU_MERGE_SUBMITS`, `ONPU_BLOCK_DOMAIN_ORDER`, ...)
  and the benchmark CLI flags (incl. `ONPU_ATTN_FP16_NPU=1`, `--cpu-mla-attention`,
  `--cpu-mla-projections`, `--tokens 2 --warmups 1 --runs 1`). Only the three env vars above are
  needed beyond `PYTHONPATH`.
* `--decode on` is REQUIRED: `benchmark_inference` rejects `--share-projection-weights` (and
  `--fused-swiglu-decode`) with decode off. No decode token is ever executed — the monkeypatched
  `Transformer.generate` performs one concrete prefill forward and yields dummy ids, so the decode
  phase is only prepared, never run. (Troubleshooting note: an early version passed `--decode off`
  and aborted with `Fused SwiGLU decode requires ... an active NPU decode phase`.)
* The runner does **not** custom-build the forward and does **not** patch `Transformer.generate`.
  It runs the real benchmark trial flow with `JIT=0` (eager TinyJit "ignore" branch, as in
  `verify/capture_logits.py`), stashes the dump tensors during the first prefill, and flushes the
  `.npy` files only after the run (staged tensors are realised by then and still referenced).
  The generated ids in `report.json` are the real FP16 ids for the record (2 tokens); the arm does
  not need to reproduce the attractor — the per-block diff is the evidence.
* Runtime ≈ **60-90 s** wall (load ~6 s + prepare ~50 s + 2 real eager prefill trials ~10-20 s + dumps <1 s),
  RSS ≈ **14 GB** peak (same shape as the benchmark; file-backed GGUF + CPU pool). Two prefill passes
  are required by `benchmark_inference` (`--warmups >= 1`); the dump keeps the first trial.
* Output: `/tmp/minicpm3-attn-dump/block{0,1}_*.npy` + `block{K}_meta.json` (block/start/rows/shapes,
  tree sha256s, flag snapshot) + `report.json`. **≈28 MB per block** (≈56 MB for blocks 0,1; add
  `61` via `ONPU_ATTN_DUMP_BLOCKS=0,1,61` → ≈85 MB). Block 61 is cheap: same code path, one more dump.
* The reference is recomputed inside the hook's call site from the same operands: first-chunk cache
  reconstructed as `cat(c_kv, k_rope)` padded to the whole 512-token context, then
  `block.cpu_mla_projections.query` -> `block.cpu_mla_attention.query_key_softmax_value` ->
  `block.cpu_mla_projections.value` -> token-major. `block.cache_k` is never read (store assign may
  not be realised yet).

## Dump contents (per block, float32 .npy unless noted)

| group | files |
|---|---|
| hook inputs | `q_nope`, `q_rope`, `c_kv`, `k_rope`, reconstructed `cache` (1,1,512,288) |
| FP16 NPU stages | `qa` (fp16→f32), `exp_lhs`, `k_nope`, `v_exp`, `ka`, `va`, `scores` (raw dots), `prob`, `ctx` (head-major), `ctx_npu` (token-major), `out` (pack output) |
| CPU reference | `ref_k_nope` = c_kv@W_kb, `ref_v_exp` = c_kv@W_vb^T, `ref_scores` (absorbed FP32 q@cache, unscaled), `ref_prob` (shipped `query_key_softmax`), `ref_ctx_heads` (head-major), `ref_ctx` (token-major) |

`dense_kr` is `k_rope` after `capacity_input` (identical values, so it is not duplicated).

## compare_attn_dump.py JSON contract (A1, for the verifier gate parser)

`--json-out` writes `{dir, blocks[], verdict, cross_block{blocks[], rationale[]}}`; per block
`{block, verdict, decisive, flags[], stages{STAGE: {max_abs, max_rel, rms, rms_ratio, rms_rel,
ref_rms}}, ctx_rms, ctx_per_head{head: {rms_ratio, max_abs}}, ctx_per_row{row: {rms_ratio,
max_abs}}, k_nope_per_head{...}, v_exp_per_head{...}, prob_vs_softmax_max_abs_by_row[{row,
max_abs}](top-5)}`. STAGE keys are exactly `k_nope_vs_ref_k_nope, v_exp_vs_ref_v_exp,
scores_vs_ref_scores, prob_vs_ref_prob, ctx_vs_ref_ctx_heads, ctx_npu_vs_ref_ctx,
prob_vs_exact_softmax_of_npu_scores`. `cross_block.blocks[]` fields: `block, verdict,
ctx_rms_ratio, ctx_max_abs, ctx_ref_rms, ctx_rms, k_nope_max_abs, v_exp_max_abs, scores_max_abs,
prob_vs_softmax_max_abs, flags`.

## Reading the compare output (H1/H2 mapping)

* `k_nope`/`v_exp` vs `ref_*` (H1-a): a wrong expansion **orientation/layout** shows `rms_ratio` ≫ 1
  in the per-head table → bug is in the expansions/ABI, not attention.
* `prob` vs `exact_softmax(NPU scores)` (softmax/mask isolation): max_abs O(1) → softmax/mask/mask-tail
  bug; ~1e-4 → exact-order softmax fine.
* `scores` vs `ref_scores` (QK isolation): O(1) rows/heads → QK operand layout/sequence bug (H1-b/H2).
* `ctx_npu`/`ref_ctx` vs `ref` (H2): fp16-class ≈1e-3 rms/ref_rms healthy; O(1) or a single O(1)
  head/row → PV/unpack or mixed-plan corruption.
* Per-head/per-row tables: `ctx per-head worst` / `ctx per-row worst` (top 5 in the default output;
  `--per-table` prints all 40/128). A single bad head/row at block 0..1 points at plan ordering,
  a bad row block points at unpack/token-major layout.

**Healthy signature**: `ctx_npu_vs_ref_ctx` rms/ref_rms ~1e-3 (fp16 operands), max_abs ~1e-2 on
O(1) context values, no per-head/per-row O(1) outlier, `prob`-vs-exact-softmax max_abs ≤ ~2e-2,
expansions/scores rms_ratio ~1e-3. Verdict prints `HEALTHY` or `OUTLIER` (exit code 1 → triage).

## Flags / env

| env | default | meaning |
|---|---|---|
| `ONPU_ATTN_DUMP_DIR` | unset (OFF) | enable the dump; output directory (created) |
| `ONPU_ATTN_DUMP_BLOCKS` | `0,1` | comma list of block indices (`61` allowed) |
| `ONPU_ATTN_DUMP_STAGES` | `1` | `0` = inputs/NPU output/reference only, no stage dumps |
| `ONPU_ATTN_DUMP_CALLS` | `first` | `all` = dump every prefill call instead of the first |
| `ONPU_ATTN_FP16_NPU` | `0` | must be `1` (runner sets it) |
| `JIT` | `0` | must stay 0: dumps need concrete values, capture mode aborts with a clear error |

Runner extras: `--blocks`, `--tokens`, `--warmups`, `--runs`, `--all-calls`, `--no-stages`.

Implementation note: the harness **defers all dump materialisation until after the prefill graph has
been realised**. Realising/`numpy()`-ing inside the hook call site pulls the pending `cache_k` store
assign into the schedule and tinygrad raises `RuntimeError: cycle detected in assign graph`; a
hand-rolled `self(tokens, 0, None)` forward has the same problem (plain-int cache position). The
runner therefore runs the real `model.generate` trial flow with `JIT=0`, stashes Tensor references
(no realise, no numpy) during the first prefill, and after the run flushes on the main thread under
`Context(ALLOW_DEVICE_USAGE=1)` (realise stages -> build/realise the CPU reference -> write `.npy`).
If the CPU reference cannot be built, the inputs/stages are still dumped and a warning is printed
(the compare script can still use the stage dumps).
Troubleshooting history: v1 dumped inline -> `usage of device CPU disallowed`; v2 hand-rolled a
plain-int concrete forward -> `cycle detected in assign graph`; v3 uses the shipped generate path
and post-run flush, but the flush hit the symbolic `toks` extent; v4 (current) adds the
start-0/prefix realised-buffer read + concrete-numpy reference rebuild, loud flush failures,
`dump_incomplete.json` sentinel and a non-zero exit code on incomplete dumps.
Capture/concrete constraints: first chunk only (`start==0`; the runner aborts otherwise), CPU MLA
hooks required (`--cpu-mla-attention --cpu-mla-projections`, already in the runner's flags).

## v5 fixes (stream-verifier requested; implemented and offline-tested)

1. **Padded operands are stashed instead of the raw hook inputs.** The hook wraps its inputs with
   `capacity_input()` before packing; the runner records those padded tensors (concrete `max_shape`,
   realised with `ONPU_ZERO_PAD_VIEWS=1`) so `q_nope/q_rope/c_kv/k_rope` materialise normally and the
   CPU reference gets complete inputs (`ref_*` stages).
2. **`ctx_npu` derived from the dumped head-major `ctx`** (`ctx.transpose(1,0,2).reshape(rows,-1)`)
   instead of raw-reading the symbolic reshape of the hook output.
3. **Comparator exp2 is now the shipped two-path kernel** (fast path for |x|<125, checked slow path
   otherwise): the old unguarded fast path overflowed on block 0's large logits and produced a
   spurious NaN. Both prob checks are reported: `prob_vs_exact_softmax_of_npu_scores` (f32 exact,
   fp16-rounding class ~2.5e-4) and `prob_vs_exact_softmax_fp16_round` (0 means the pack arithmetic
   is bit-identical to the shipped softmax order).
4. **Per-row/head compounding view (npu-fuse request):** the per-head/per-row dicts carry
   `{rms_ratio, max_abs, max_rel_to_slice_rms}` (`max_rel_to_slice_rms = max_abs / rms(reference
   slice)` — the same metric definition used for npu-fuse's block-0 figures; note their earlier
   2.7 %/2.9 % / 5.8e-3 block-0 endpoint numbers were reference-contaminated and were corrected to
   ~3e-4 exact-rounding-point emulation, see FINAL_STAGE_ANSWER.md), and the CROSS-BLOCK SUMMARY
   adds `ctx_per_row_max_ratio`/`ctx_per_row_median_ratio`/`ctx_per_head_max_ratio`/
   `ctx_per_head_median_ratio` plus a growth-vs-constant RATIONALE line, so block-0 vs block-61
   per-row/head error answers "compounding vs constant injection" directly.
5. **Pack/plan layout certification from the dumps alone** (no inputs/reference needed):
   `scores_vs_qa_ka_recompute` = scores vs `qa @ deblock(ka)^T`, `ctx_vs_prob_va_recompute` =
   ctx vs `prob @ deblock(va)^T`. These certify the device QK/PV plans and pack layouts.
6. Sentinel now reports `reference_complete` and per-block `missing_stages`, plus both
   `pool_address` and `pool_address_used` in `meta.json`.

## Flush mechanism / symbolic-token fallback (v4)

The traced prefill carries a symbolic `toks` extent even though the graph is realised, so a plain
`.numpy()` at flush fails with `eval failed to be a single number, range is 1 to 128 in toks`. The
runner handles this with a direct realised-buffer read (`_raw_read_np`): it validates that the stage
is a start-0/prefix view of a realised CPU BUFFER (reshape/bitcast/after/start-0-shrink chain), then
reads the buffer through `as_memoryview()` and reshapes with the integer `max_shape` — no shape
evaluator involved. The concrete prompt length is read from the `--input` tokens file and used for
`rows`; the CPU reference is rebuilt from those **concrete numpy operands**, so no symbolic tensor
reaches the reference path either. NPU-device stages (e.g. `ka`/`va`) cannot be raw-read; they are
skipped with a warning and listed in `meta['skipped_stages']`, and the block still dumps.

Flush is loud: per-block failures print `[attn-dump] FLUSH FAILED block N` with the traceback,
`main()` writes `dump_incomplete.json` (requested/dumped/missing blocks, failures, .npy count) and
the runner exits non-zero, so a partially-written arm cannot be mistaken for success. Success prints
`[attn-dump] FLUSH OK: N block(s) dumped, 0 failed`.

`meta.json` per block carries `block,start,rows,pool_address_used,runner_sha256,capture_sha256,
capture_file,flags,stages{tag:{shape,dtype,call}},tree_sha256[,skipped_stages]`.

## Why eager (not the normal JIT=1 fast path)

With JIT=1 the hook runs during TinyJit capture, where the token extent is symbolic and tensor data
does not exist yet (npu-fuse hit `no data if shape is symbolic ... toks`; forcing realise gives
`usage of device CPU disallowed` / `cycle detected in assign graph`). `ONPU_STATIC_PREFILL` does not
engage for MiniCPM3 (`_static_prefill_supported` requires non-MLA blocks). The harness therefore runs
one concrete eager prefill (int shapes throughout, `JIT=0`); numerics are unchanged by JIT mode
(same kernels, same order) and npu-fuse confirmed the defect reproduces eagerly (first FP16 ids
`[1544, 59324]`).

## Base provenance (no tree edits)

Snapshot at task start (matches `wiring/merged/MANIFEST.md` exactly):
`tinygrad/llm/model.py` 8acade3f…, `tinygrad/llm/kernels/rockchip_mla_npu_attn.py` dce81c87…,
`tinygrad/llm/kernels/rockchip_mla_attention.py` dd00c63e…,
`tinygrad/runtime/support/rockchip_mla_npu_pack.py` 516d6f2f….
Every dump run records the actual tree hashes in `block*_meta.json`.

## Offline validation done here (no hardware)

* `test_attn_dump_harness.py`: **7 passed** (`pytest -n2`); merged stage answer with npu-fuse's
  offline operand analysis in `artifacts/FINAL_STAGE_ANSWER.md`. — compare metrics/verdicts distinguish a
  synthetic healthy dump (fp16-class noise → HEALTHY) from a corrupted one (one O(1) head → OUTLIER +
  PER-HEAD flag); exact-softmax reference is causal, normalised, finite; runner block parsing; and an
  **end-to-end flush test on the real frozen-tree CPU MLA kernels** (small geometry): stashed tensors →
  flush → shipped-branch reference → `.npy` write → metrics, with no assign-cycle (validates the v3
  mechanism that previously failed on hardware); plus the raw-buffer fallback (`_raw_read_np`)
  matched `.numpy()` on a realised tensor and correctly rejects a non-contiguous view.
* `run_attn_dump_arm.py --help` imports cleanly; runner/reference path checked on CPU: cache
  reconstruction is padded to the full 512-token context (the shipped attention validates
  `cache.shape==(1,1,context,288)`), reference chain is the shipped
  `projections.query -> query_key_softmax_value -> projections.value` order.
* Extended dry-run fixtures: `/tmp/attn-dump-healthy`, `/tmp/attn-dump-corrupt` (regenerable from the
  test module).

## Files

`run_attn_dump_arm.py` (hardware runner, monkeypatch only), `compare_attn_dump.py` (diff/triage,
A1 JSON contract), `test_attn_dump_harness.py`, `README.md`, `SHA256SUMS`.
