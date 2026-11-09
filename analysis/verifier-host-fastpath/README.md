# Verifier: last two reducible host items (fast `valid` + phase-wrapper fast path)

Owner: verifier. Prepared 2026-11-10 ~01:20 during soak-v15 (no benchmarks/tests run:
the box was locked). Everything here is a patch against the current
`/home/orangepi/tg-exp-stream` + a CPU-only test file. Nothing in the tree was edited.

Base shas this patch set applies to (verified 2026-11-10 01:1x):
- `tinygrad/llm/kernels/rockchip_replay.py` = `cb88564c913acce8a19417bc878943d139924b94ead6728266a97ada137d91fb`
- `tinygrad/llm/kernels/rockchip.py` = `be47e3e7255763f9862eacc358ccbbf9233a0057c1c363c3eb137c72d998e33a`
  (i.e. after the gate one-liner AND host-attn's bias-realize patch — the Lead's current integration)

Expected shas AFTER applying both patches:
- `rockchip_replay.py` -> `5c78216f7fa441e81bffb2d8b49004468985a9f4f8baf149f5576bf88df58958`
- `rockchip.py`        -> `fc87d6bc5320f212682f4c7be7b6707f88a5f257b7097f279a067fc26f64be90`

Both patches apply cleanly with `patch -p1` from the tree root (dry-run verified).

---

## 1. `valid-fastpath.patch` - the 0.425 ms/token guard walk

### What it does
`NativeReplay._valid_deduplicated` walks, every token:
- `self.guards` (Buffer -> BufferStorage identity),
- `self.weight_guards` (meta.version per matrix),
- `self.plans` (plan.owned + `plan.bufs is buffers` identity, 171 plans),
- `self._output_guards` (meta.cpu_clean_version != meta.version per output allocation).

New opt-in flag **`ONPU_REPLAY_FAST_VALID`** (default 0) adds a fast path that runs
only the cheap *complete* checks plus an epoch test, and skips the expensive walks
when the epoch is unchanged:

```
epoch = GlobalCounters.kernel_count
fast hit  <=>  self._valid_epoch == epoch  and  inputs valid  and  all plans owned
               and  all attention programs owned/not closed
miss/slow <=>  full _valid_deduplicated (unchanged), then the epoch is re-stamped on success
```

The epoch is stamped at the end of `NativeReplay.__call__` (after the replay bumps
`kernel_count` itself), so the next token hits.

### Why this is safe
Every event the expensive walks protect against is a **kernel execution**:
- tracked buffer writes, NPU cache syncs and the JIT fallback path all execute
  kernels through `exec_kernel`, which bumps `GlobalCounters.kernel_count`;
- another `NativeReplay.__call__` bumps `kernel_count` itself (line "GlobalCounters.kernel_count += len(self.calls)");
- the guarded buffers/plans are strongly referenced by `self.kept` and `self.plans`,
  so their storage cannot be freed or reallocated while the replay lives - a bare
  allocation/free therefore cannot invalidate a guard (this is why `mem_used` is
  deliberately NOT in the epoch: the per-token scalar input copies churn allocations);
- plan re-preparation (`plan.bufs` replaced) happens in the non-replay execution
  path, which runs kernels first;
- release/close of a plan/attention program is still checked on every fast hit
  (cheap attribute reads), so a release cannot be masked.

If anything at all ran since the last token, the epoch moves and the full walk runs:
worst case is exactly today's cost. A fast hit never accepts a state that the full
walk would reject on the epoch-covered items.

### Expected effect
`valid` 0.425 -> ~0.02-0.04 ms/token (fast path = 1 epoch read + `len(inputs)`/2 input
checks + 171 `plan.owned` attribute reads + `attention_programs` (empty for
ChatGLM3)). Net ~0.38-0.40 ms/token off the 198.6 ms wall (~+0.19% tok/s).

### Test (CPU only, no NPU)
`test_rockchip_replay_fast_valid.py` (drop into `test/runtime/`). It uses counting
stand-ins for every walk component, so "the walk was skipped" is observable, and
asserts:
- a fast hit performs zero guard/version/plan-buf reads;
- a kernel execution forces revalidation (and the next call is fast again);
- pure allocation churn does NOT force revalidation (documented invariant);
- nothing is fast before the first successful full validation;
- each cheap-check mutation (input count/size, plan released, attention closed/owned)
  is rejected on the fast path;
- each epoch-gated mutation (storage replaced, weight version, plan bufs replaced,
  output dirty) reaches the full walk, is rejected, and clears the epoch;
- flag off = unchanged full-walk behaviour.

Run (CPU goldens): `DEV=CPU ROCKCHIP_TEST=0 python -m pytest test/runtime/test_rockchip_replay_fast_valid.py -x -q`.

---

## 2. `phase-wrapper-fastpath.patch` - part of the 0.68 ms `external_model_generate`

`in_phase.run` runs once per launch and currently, per token:
- rescans all decoder blocks for `block.npu_mla_projections` (comment says this is
  for configuration changes; a re-`configure()` installs a *new* wrapper);
- builds a `contextlib.ExitStack` for at most one pool/shared scope plus the
  optional wake helper.

New opt-in flag **`ONPU_HOST_PHASE_WRAPPER_FAST`** (default 0):
- resolves the projection hook list lazily on the first call and caches it
  (immutable for the wrapper's lifetime; a re-configure installs a new wrapper);
- hoists `layers` into a tuple;
- replaces the ExitStack with direct `with` statements in the common case and keeps
  the ExitStack only for the (prefill-only) wake-helper nesting.

Output-identical: only list/allocation bookkeeping changes, no ordering or arithmetic.
Expected effect: tens of microseconds per token (to be measured; see below).

This is NOT the whole 0.68 ms. The remaining external time is inside
`_TinyJit.__call__`'s `_prepare_jit_inputs` (per-call UOp substitution/unbind for
inputs, `expected_input_info` rebuild), `out.item()` and the generate-loop
bookkeeping. A further flag-gated fast path is possible there (cache the
`inputs`/`expected_input_info` template keyed by argument signature and only rebuild
`var_vals` per call), but that touches `tinygrad/engine/jit.py` on the hot path and
should be measured first - not included here.

---

## 3. How to measure (Lead, after the box is free)

Both flags are ContextVars read from the environment, and the probe runs
in-process, so export the flag in the caller's environment:

```
cd /home/orangepi/tg-exp-stream
for f in 0 1; do
  ONPU_REPLAY_FAST_VALID=$f ONPU_HOST_PHASE_WRAPPER_FAST=$f \
  /home/orangepi/tinygrad/.venv/bin/python scripts/probe_where_time_goes_stack.py \
    --tokens 32 --warmups 2 --runs 2 --report /tmp/wtg_$f.json --json-out /tmp/wtg_$f.json.out
done
```
Compare the `valid` bucket (expect 0.425 -> <0.05) and `external_model_generate`
(expect a small drop from the wrapper alone). The probe's accounting sums to wall,
so no other bucket should move except `jit_pre` (it absorbs part of the wrapper's own
timing; the probe measures `valid` and `native_total` separately).

End-to-end exactness gate (the important one): run the 8-16 token emulator or a
profiled decode with the flags ON and confirm `generated_ids` are identical and
`CPU:E_36_2_32_2`-class kernels are absent.

---

## 4. Compatibility notes
- Both patches are additive and default-off; with the flags unset the shipped
  behaviour is byte-identical (same code path as today).
- `rockchip.py` patch base is the post-bias-fix file (`be47e3e7...`); if the Lead's
  tree differs, `patch -p1 --dry-run` will refuse - apply after the host-attn patch.
- The replay patch does not interact with the merge-replay code (stream-diag's
  `_merge_*` state): it only reads `self.plans/guards/weight_guards/_output_guards`
  after the merge planning is complete, exactly like the current `valid`.

---

## 5. Addendum 2026-11-10 01:5x (after the Lead's hardware measurement)

The Lead measured the phase-wrapper patch on the integrated tree with the instrumented
probe: `external_model_generate` **0.737 ms with the flag vs 0.680 without** (single run
each). That is +57 us, i.e. no improvement.

Assessment: the patch **cannot** save more than ~5-10 us/token by construction, and the
measured +57 us cannot be a real cost of the patch (it touches the same operations with
less overhead) - it is the bucket's noise (`external = wall - jit_total`, both timed by
Python `perf_counter`, single run, ~±50 us). `bench_wrapper_overhead.py` quantifies the
theoretical ceiling on CPU in ~1 s: the patch removes one 28-getattr scan and one
ExitStack, while the 2x197 `layer.phase` writes (the dominant wrapper cost) are
unchanged, so the ceiling is a few us/token.

**Recommendation: revert `phase-wrapper-fastpath.patch`.** It cannot be demonstrated
above noise and must not linger as unproven dead weight on the hot path. Use
`phase-wrapper-fastpath-revert.patch` on the current tree (base sha `fc87d6bc...`,
returns `rockchip.py` to `be47e3e7...`, i.e. only the gate + bias fixes remain).

Residual `external_model_generate` decomposition (the real 0.68 ms): `_TinyJit.__call__`
`_prepare_jit_inputs` (per-call UOp substitution/unbind + `expected_input_info` rebuild),
`out.item()`, and the generate-loop bookkeeping. A flag-gated input-prep template cache
is possible (rebuild only `var_vals` per call) but touches `tinygrad/engine/jit.py` on
the hot path; do not attempt without an A/B probe.

## 6. Test-fixture bug in `test/stream/test_fast_valid.py` (stream-diag's suite)

`test_watched_guard_storage_replacement_forces_recheck` fails with
"buffer must be allocated to deallocate" because the shared `make_replay()` fixture
records `buf._storage` for two `Buffer("CPU", 64)` objects that were never allocated
(`_storage` is None), then the test calls `guarded.deallocate()`.

Proper fix is in the FIXTURE, not the test body: allocate the guarded buffers once in
`make_replay()` so `inst.guards` records real `BufferStorage` identities. Patching only
the single test (as was done for the sibling test) leaves every other guard test
validating against `None`, which silently weakens them. See
`test_fast_valid_fixture_fix.patch` (+2 lines): with it, `deallocate()` triggers the
watched-buffer epoch bump, `allocate()` produces a new storage, and `valid()` correctly
returns False with `_fast_valid_full_runs == 2`.

---

## 7. Emulator status at handover (2026-11-10 02:50)

The pristine CPU emulator (`scripts/cpu_decode_emulate.py`) reaches `ready` twice
correctly (load 2.0 s, CPU prepare 111 s, placement: 197 layers, fused_swiglu 28,
grouped_split 28, cpu_norms 57, prepared_qkv 0, native_replay false) but then SIGILLs
inside its own exact-int8 emulated kernel during the first prefill pass
(`rockchip_emul_int8_64_4608_4096_0_0`; faulthandler stack:
`ops_cpu.CPUProgram.__call__ <- exec_kernel <- JIT <- rockchip.py:791`).

Established:
- the same shapes (rows=1/64, n=4608/4096, k=4096) execute correctly and match numpy
  in an isolated process, so arithmetic and packed-weight layout are validated;
- program/mapping churn is ruled out (500 consecutive calls: map_files and peak RSS
  perfectly flat);
- `CPU_EMUL_SERIAL=1` (new, default off) runs the emulated matmuls single-threaded and
  is `--selftest`-validated; a full serial run could not be completed because the box
  was I/O-saturated (process in D-state on folio_wait_bit_common).

Conclusion: the fault is in the emulator harness's interaction with the long prefill
graph, not in the benchmark tree; it is not a commit blocker because the hardware soak
proves end-to-end exactness. Remaining experiment if anyone wants to close it: one
serial traced run on an otherwise idle box (~10 min), no tree changes needed.

## 8. Post-handover audit queue (new workstreams)
Read-only audit for: jit-trim (external 0.68 ms), copy-trim (0.88 ms device copies),
npu-fuse (NPU-side SwiGLU merging FFN+down submits ~0.97 ms). Bar: default-off flag,
bit-exactness argument + tests, no accidental behaviour change, SHA/no-clobber
integration check.
