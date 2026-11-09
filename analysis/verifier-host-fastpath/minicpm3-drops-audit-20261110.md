# Audit: MiniCPM3 decode drops (merge lever + host-fuse flags)

2026-11-10 05:3x, verifier. Read-only w.r.t. the benchmark trees; the Lead's hardware
window was up (`.hw-lock` present) so no CPU tests/benchmarks were run by me.
Two callable artifacts accompany this note:
`hostfuse-minicpm3-rockchip-rebased.patch` (required integration fix, see §2).

## 1. stream-diag merge lever (`ONPU_MERGE_SUBMITS=2`, MiniCPM3) — GO

Claim under test: base 177.43 ms / 5.6360 tok/s -> merge 174.02 ms / 5.7466 tok/s,
ids exact, 438 -> 312.0 submits/token "exactly as predicted".

Static verification of bit-exactness by construction (tg-exp-stream replay, shipped code):
- `mergeable_plan()` admits only single-row INT8, static-weight `RockchipMatmul`/
  `RockchipGroupedMatmul` with `m==1`, `tasks==3`, `core_mask==7` and the fixed
  `subcores` tuple; batched/routed/bucketed/dynamic-weight/SDK-prefill plans are excluded.
- Groups are built only from *consecutive* mergeable plans in the same `dev.domain`
  (`previous_merge_plan.dev.domain==plan.dev.domain`), at most 3 per group.
- `build_merged_submit()` re-checks that all plans share one domain, copies the
  descriptors core-major without changing them, patches each earlier plan's command
  tail into a PC jump to the next plan's body, restores the original words on any
  exception, and on failure the builder emits one ioctl per plan (the default path).
  The merged ioctl carries the same 3xgroup tasks; only the number of ioctls changes,
  so the instruction stream is identical to executing the plans separately.
- Output equality of merged vs separate was already hardware-proven on ChatGLM
  (`merged_outputs_match_separate: true`, probes/merged-submit-clean), and the same
  primitive is used here (different geometries only).

Count check (independent, from the recorded decode capture):
- base 438 = 62 blocks x 7 + 4 head submits.
- census of adjacent NPU runs: sizes {1: 186, 2: 124, 4: 1} -> merged groups =
  186*1 (singletons) + 124*1 (each pair -> one ioctl) + 1*2 (the size-4 run -> two
  pair ioctls) = 312; removed = 438 - 312 = 126. Matches the claimed prediction exactly.
- measured `decode_submits`: base 27594/63 = **438.0**, merge 19656/63 = **312.0**
  (all measured trials; the first warmup trial of the merge arm read 318 because the
  replay is still warming; steady state is exactly 312). 64 generated ids are
  bit-identical to the recorded reference on EVERY trial of both arms, warmups included.

Artifact caveat (screening-grade only, not a blocker): the quoted 5.6360/5.7466 are
the **same single measured trial index** in each arm (idx2); each arm has 2 warmups + 2
measured trials, was run ~5 min apart at `TEMP=60`, and the idx2 trial shows TTFT
70.2 s / 69.3 s (file-backed GGUF page-in while the box was busy). The idx3 pair reads
5.2642 -> 5.2901. The -3.4 ms is therefore directional evidence consistent with
126 ioctls x ~27 us; it is not soak-grade. The structural claim is solid.

One latent note for the record (no action needed for this A/B): the merge run is
preserved across COPY calls (`copy()` deliberately re-reads `_last_merge_plan` instead
of resetting it), so safety relies on the graph property that two mergeable NPU plans
are never separated only by host copies. The measured count equals the census that
treats copies as separators and every id is exact, so the property holds for MiniCPM3
(and the ChatGLM soaks). A one-line hardening for future graphs would reset
`_last_merge_plan` in `copy()`; changing it now would need a fresh soak.

## 2. host-fuse MiniCPM3 flags — GO for A/B, with one REQUIRED integration change

Flags and defaults (drop `analysis/hostfuse-minicpm3-20261110/`, all `ContextVar(...,0)`):
`ONPU_CPU_RMS_ALL_WIDTHS`, `ONPU_FFN_GROUP_POOL_ALL`, `ONPU_FFN_DOWN_MERGE`,
`ONPU_NORM_QUANT_DECODE`, `ONPU_HOST_REALIZE_NORM_WEIGHTS`. `SHA256SUMS` verifies 8/8
(entries are bare filenames -> run `cd files && sha256sum -c ../SHA256SUMS`).

Default-path stability (static, flag-off):
- RMSNorm: `width==4096` branch unchanged; the flag only widens `decode_width_ok`.
- FFN pack: `decode_pool` gains `or ONPU_FFN_GROUP_POOL_ALL` (off => identical); the
  K-group worker split only activates when `group_address` is set (opt-in route), and
  for the existing 4-loop wide case the emitted workers are identical.
- ffn_down: the new merge branches are chosen only when the flag is on; flag-off runs
  the previous grouped-dequant + per-part dequant + ordered sum code path unchanged.
- norm+quantize: `ONPU_NORM_QUANT_DECODE` adds a decode-only (`rows==1`) dedicated
  exact kernel behind the shared gate; prefill norms are untouched (still require the
  old `ONPU_NORM_QUANT`). The pre-existing experimental path is not enabled by the new
  flag alone.
- norm weight hoist: only inside `if ONPU_HOST_REALIZE_NORM_WEIGHTS`.
- Bit-exactness evidence in the drop: `test_rockchip_minicpm3_ffn.py` (7 test functions,
  4 parametrized; README counts 20 items) covers the narrow pack at MiniCPM3 geometry,
  norm+quant at width 2560 (fp32/fp16), dedicated RMSNorm at 2560, `_down_merge_parts`
  vs dequant+add, 2-group pool split vs serial, and an end-to-end FFN off-vs-on check;
  `test_rockchip_norm_quant_decode.py` (6/2) covers the decode fusion. I did NOT re-run
  them (hardware lock). The expected 1.1-1.3 ms host / 0.8-1.2 ms wall is analytic and
  unmeasured - A/B required.

**REQUIRED integration change:** the drop's `files/rockchip.py` is based on the stale
`/home/orangepi/tg-exp-fuse` tree and **does not contain the shipped
`ONPU_BLOCK_DOMAIN_ORDER` block** - a whole-file copy would silently revert the
block-order lever (the decisive ChatGLM win; ~0.9-1.0 ms expected on MiniCPM3). The
other four files (`rockchip_cpu.py`, `rockchip_int8.py`, `rockchip_norm_quant.py`,
`rockchip_gelu_ffn.py`) are drop-in: their diffs vs the shipped tree contain only the
intended hunks. Use `verifier-host-fastpath/hostfuse-minicpm3-rockchip-rebased.patch`
instead of copying `files/rockchip.py`:
- base: shipped `tg-exp-stream/tinygrad/llm/kernels/rockchip.py` (sha `3797ed8e...`)
- result: sha `9a99f3f61ccb68c041c83d55ad1a0229418cfd15c1b289fc2b600fb6167d8733`
- contains the 3 intended additions (RMS_ALL_WIDTHS flag, RMSNorm weight realize,
  width gate) AND the block-order block; differs from the drop's stale snapshot only by
  that block; applies cleanly, syntax-checked.
`delta_vs_task10/` has the same stale-base caveat; only use it on top of a tree that
already has task-10 applied.

## 3. Lead's doc/commit follow-ups — verified already done

oNPU commit `d4add72` contains all three GIT-COMMITS.md corrections (v17 = median of
accepted pairs [2,3] with pair-1 rejection noted; "no differences for tracked files";
epoch-variant test "collects (15 tests), fails at runtime with
KeyError 'ONPU_REPLAY_FAST_VALID'") and the refreshed 10-patch export series (HEAD now
holds 10 patch files; the working copies match the branch). Patch selection for a
possible 11th branch commit: use `test_fast_valid_guard_storage_fix.patch` (applies to
the current branch file `279d1f72` -> `5f9dc136`, verified 13/13);
`test_fast_valid_fixture_fix.patch` is the pristine->final variant (`46e89d11` ->
`5f9dc136`) and will not apply on top of the branch's intermediate file.

## Verdict
- merge lever: **GO** (bit-exact by construction, 312/438 verified exactly, ids exact;
  the -3.4 ms needs the 55 C paired soak to be banked).
- host-fuse MiniCPM3 flags: **GO** for A/B with the rebased `rockchip.py`; do not copy
  the drop's `files/rockchip.py`.
- copy-trim: ignored per Lead (task-16 closed).
