# task-6: trim the 0.68 ms/token decode-loop external overhead (jit-trim)

Status: **CPU implementation + tests complete in `/home/orangepi/tg-exp-jit`; awaiting
(a) the Lead's hardware run of `probe_external_breakdown.py`, (b) the hardware A/B of
`ONPU_DECODE_HOST_FAST=1`.**

Everything below is default-OFF. With the flag unset the shipped code path is byte-identical
(same functions, same call sequence; the only added cost is one `bool(ContextVar)` test per
JIT call / per generate call / per phase-wrapper call).

---

## 1. Named decomposition of `external_model_generate` (wall - jit_total)

Two sources:
* hardware, instrumented, unprofiled, shipped soak-v13/v16 stack (Lead's
  `probe_where_time_goes_stack.py`): `external_model_generate` **0.680-0.737 ms/token**,
  of which `valid` 0.018 (after fast-valid), `input_copies` 0.115-0.140,
  `jit_pre`+`native_pre` 0.121-0.128 are already split; the external bucket is
  `wall - RockchipCapturedJit.__call__` = Python + syscalls **outside the replay call**.
* CPU microbenchmarks of the exact operations that bucket contains, measured on this
  board with pinned clocks (CPU7 @ 2.256 GHz), on the same call shapes the decode loop
  uses (`scripts/bench_external_pieces.py` in this tree). Pieces are independent
  `perf_counter` medians, min-of-3 groups, 20 inner reps:

| piece (decode loop, per token) | us/token | calls/token | note |
|---|---:|---:|---|
| `_TinyJit._prepare_jit_inputs` (whole) | **85.7** | 1 | substitute(base->NOOP, mop_cleanup) 24.5 + get_input_uops/is_virtual walk + unbind_all + expected_input_info rebuild + var_vals |
| `int(out.item())` token readback | **32.7** | 1 | `_buffer()` 14.0 (contiguous 8.2 + realize 9.3 inside it) + `as_memoryview` ~14 + cast/index |
| `v_start_pos.bind(start_pos)` | **21.0** | 1 | UOp.const 10.5 + dataclasses.replace(ParamArg) ~5 + UOp constructor |
| `v_toks.bind(n_toks)` | **21.0** | 1 | decode always binds toks=1 |
| generate-loop bookkeeping (slices/binds/appends) | **~19.6** | 1 | two `_cached_tokens` list copies (~130-190 ints), shape/min checks |
| IdleHelper `__enter__`+`__exit__` (wake helper) | **9.8** | 1 | pthread cond signal + CPU0 wake + spin-wait for busy |
| no-op `Tensor.realize()` on out | **9.3** | 1 | `needs_storage` list comp |
| no-op `Tensor.contiguous()` in Transformer.__call__ | **8.2** | 1 | dtype/device/has_buffer_identity checks |
| in_phase 2x197 `layer.phase` writes | **7.4** | 1 | dominant cost of the phase wrapper |
| AttentionPool `__enter__`+`__exit__` | **2.8** | 1 | 2 sched_*affinity syscalls + pause_pool |
| in_phase 28-block `npu_mla_projections` scan | **1.7** | 1 | removed by this patch |
| ExitStack create/enter/exit | **2.3** | 1 | |
| `_TinyJit.__call__` checks (names/expected/disable_gc/cnt) | ~5-10 | 1 | not measured in isolation |
| benchmark loop body (stamps/ids/islice) | ~1-2 | 1 | |

Named CPU-measured sum ≈ **190-230 us/token**, of which this patch removes ≈**150-160 us**
on paper. The hardware probe above is the ground-truth split of the remaining
**~450-490 us** (the probe also counts kernel executions launched outside the replay and
gc time, which are the two remaining candidate explanations).

## 2. What the patch does (all behind one master flag)

Master flag **`ONPU_DECODE_HOST_FAST=1`** (default off) enables three sub-flags, each of
which can be overridden individually (`ONPU_JIT_INPUT_CACHE`, `ONPU_GENERATE_FAST`,
`ONPU_HOST_PHASE_FAST`; all default to the master value):

1. `tinygrad/engine/jit.py` — **`ONPU_JIT_INPUT_CACHE`**: per-`_TinyJit` template cache for
   `_prepare_jit_inputs`. The cache key holds the input UOps themselves (identity-hashed,
   hash-consed) so a hit implies the same prepared inputs; only `var_vals` are rebuilt from
   the bound-UOp arguments (without `UOp.unbind()`'s pretty-printing/`dataclasses.replace`
   copies). On any structural change, a new capture, or an unusual argument (unbound UOp,
   name collision) the original full function runs unchanged, so error behaviour is
   identical. The cache is cleared on capture/reset and when the captured executor changes.
2. `tinygrad/llm/model.py` — **`ONPU_GENERATE_FAST`**:
   * `_fast_bind_var(v, val)` — `UOp.bind(val)` without building a throwaway `UOp.const`:
     UOps are hash-consed so this provably returns the *same object* `bind()` returns
     (asserted in the test); non-trivial `multiple_of` and range assertions are preserved.
   * memoize `v_toks.bind(n_toks)` per generate call (decode reuses n_toks=1 every token).
   * `_fast_token_int(t, cache)` — cache `(uop, memoryview, shape)` for the decode token
     tensor (the JIT's captured return tensor is the same object every token) and index it;
     falls back to `int(t.item())` for anything that is not a plain realized CPU buffer, so
     the value is always identical.
   * skip the no-op `Tensor.realize()` on the JIT result when `out.uop.base.realized is not
     None` (exactly the case where `Tensor.realize`'s `needs_storage()` filter is empty).
   * skip the no-op `tokens.contiguous()` in `Transformer.__call__` when the UOp already has
     a buffer identity (exactly the case where `contiguous()` returns self).
3. `tinygrad/llm/kernels/rockchip.py` — **`ONPU_HOST_PHASE_FAST`**: once the selected decode
   JIT is captured and warm, the exec path cannot build UOp graphs, so `layer.phase`
   (only read while building graphs) is skipped together with the 28-block scan. Any call
   that can still capture (`captured is None` or `not warmed`) runs the original writes.

## 3. Files

```
tinygrad/engine/jit.py                       +ONPU_JIT_INPUT_CACHE template cache
tinygrad/llm/model.py                        +ONPU_GENERATE_FAST generate-loop fast path
tinygrad/llm/kernels/rockchip.py             +ONPU_HOST_PHASE_FAST phase-wrapper fast path
test/runtime/test_jit_input_cache.py         new: cache == full path, flag off no-op, hits
test/models/test_generate_host_fast.py       new: token-identical generate, helper identity
scripts/bench_host_fast.py                   new: CPU before/after us/token table
scripts/bench_generate_loop.py               new: closed-loop CPU A/B of the generate loop
scripts/bench_external_pieces.py             new: the decomposition in section 1
scripts/probe_external_breakdown.py          new: hardware probe for the Lead (below)
patches/jit-trim-host-fast-20261110.patch     patch vs /home/orangepi/tg-exp-stream
```

## 4. Expected effect

Flag on: **-150 to -180 us/token** of the ~680 us external bucket ⇒ 198.0 → ~197.83 ms/token
(+0.09% tok/s), from: prep 85.7→~5 (template + no compares), token readback 32.7→~0.5
(cached live host view), start_pos bind 21→~10 (`_fast_bind_var`), toks bind 21→~0.2
(memoized), no-op realize 9.3→~3, no-op contiguous 8.2→~3, phase writes+scan 9-26→~1.
None of these change arithmetic or buffer contents; every replacement is the same object or
the same bytes as the original call (tests assert object identity / value equality).

The hardware probe decides whether the remaining ~450 us of the bucket is reachable; if it
is a hidden lazy realize / host kernel launch, the same fast paths are built to skip exactly
those calls, and `external_pieces_ms.prep`/`item`/`generate_rest`/`mystery_ms` will show it.

## 5. Validation status (2026-11-10 ~05:05, after the block-order HW window closed)

Patch rebased onto the current `/home/orangepi/tg-exp-stream` (which now carries the Lead's
`ONPU_BLOCK_DOMAIN_ORDER` lever, soak-v17/v18 **+1.72%/+1.15% vs RKLLM**): `patch -p1
--dry-run` from the tg-exp-stream root applies all 9 files cleanly.

Base-file sha256 the patch was generated against (drift => regenerate/ask me):
```
7e91838fb3f3593661d771459775ef3e2811ba1038c58f06c9d5c359cac0bec8  tinygrad/engine/jit.py
5edd1f30ce74538bdd716478c0146bb893dbc2ae0f6dab54dbd78ae3801bc23b  tinygrad/llm/model.py
3797ed8eb3cffd60b56c0c4a740e913d1ff68f32138c26631e01a0af271d5be1  tinygrad/llm/kernels/rockchip.py
```
Patch sha256: `3f9b3bb7fc4aeb4199507ead3a61de101700d061d129ace8fd8b2389ae946e24`.

* `python -m py_compile` on all 8 files: PASS.
* `python -m ruff check` on all 8 files: **All checks passed**.
* New tests: `DEV=CPU ROCKCHIP_TEST=0 python -m pytest test/runtime/test_jit_input_cache.py
  test/models/test_generate_host_fast.py -x -q -n2` -> **20 passed**.
* Existing JIT/generate goldens: `test/models/test_cpu_token_inputs.py test/runtime/test_jit.py`
  -> **66 passed, 8 skipped**; `test/runtime/test_symbolic_jit.py test/runtime/test_jit_cases.py
  test/runtime/test_jit_footguns.py` -> **49 passed**; rockchip CPU goldens
  `test_rockchip_attention.py test_rockchip_async_idle.py` -> **4 passed, 1 skipped**.
* Closed-loop CPU end-to-end A/B on the real `Transformer.generate` loop
  (`scripts/bench_generate_loop.py`, 200 decode tokens/arm, ABBA x2, `ids_identical: true`):
  **0.8733 -> 0.7608 ms/decode-token = -112.6 us/token measured end-to-end**.
* `scripts/bench_host_fast.py` CPU before/after (us/token, same call shapes as decode):

| piece | off (shipped) | on (flag) | saving |
|---|---:|---:|---:|
| in_phase 2x197 phase writes + 28-block scan | 9.06 | 0.06 | **9.00** |
| `_prepare_jit_inputs` (incl. one `v.bind(100)` in both arms) | 80.16 | 25.73 | **54.43** |
| token readback `int(out.item())` | 32.11 | 0.37 | **31.75** |
| `v_start_pos.bind(start_pos)` | 22.55 | 9.63 | **12.92** |
| no-op `Tensor.realize()` | 9.06 | 3.15 | **5.91** |
| no-op `Tensor.contiguous()` | 7.92 | 0.64 | **7.28** |
| `v_toks.bind(n_toks)` memoized | 12.94 | 0.09 | **12.85** |
| **total** | **173.8** | **39.7** | **-134.1 us/token** |

Closed-loop end-to-end CPU A/B on the real `Transformer.generate` loop
(`scripts/bench_generate_loop.py`, 200 decode tokens/arm, ABBA x2, `ids_identical: true`):
**0.8733 -> 0.7608 ms/decode-token = -112.6 us/token measured end-to-end** (the piece sum
over-counts slightly because a few of the replaced calls only happen on some tokens).

So the honest expected effect of `ONPU_DECODE_HOST_FAST=1` is **-0.11 to -0.13 ms/token**
(198.0 -> ~197.87-197.89 ms, **+0.06-0.07% tok/s**). The hardware probe decides whether part
of the remaining ~450 us of the bucket is reachable by the same fast paths (it already skips
every call the probe can attribute to prep/item/realize/contiguous).

Still pending: the hardware probe run and the hardware A/B (`--env ONPU_DECODE_HOST_FAST=1`).

## 6. Lead commands

```
# (a) decomposition probe, one run, ~90-180 s, writes JSON; cProfile is a SEPARATE
#     post-run warm generate call so the measured trials themselves are not distorted
/home/orangepi/tinygrad/.venv/bin/python \
  /home/orangepi/tg-exp-jit/scripts/probe_external_breakdown.py \
  --tokens 32 --warmups 2 --runs 2 --report /tmp/extbr_backend.json \
  --json-out /tmp/extbr.json --cprofile /tmp/extbr.prof.txt

# (b) same probe with the candidate flag, for a direct bucket-to-bucket comparison
/home/orangepi/tinygrad/.venv/bin/python \
  /home/orangepi/tg-exp-jit/scripts/probe_external_breakdown.py \
  --tokens 32 --warmups 2 --runs 2 --report /tmp/extbr_fast_backend.json \
  --json-out /tmp/extbr_fast.json --cprofile /tmp/extbr_fast.prof.txt \
  --env ONPU_DECODE_HOST_FAST=1

# (c) exactness: full soak A/B, same protocol as soak-v15/16, with
#     --env ONPU_DECODE_HOST_FAST=1   (ids must equal the reference 64-token list)
```

Exactness gates for (b)/(c): `generated_ids` identical for all 64 tokens (compare to the
reference `[6181, 290, 267, 1603, ...]`), `fused_swiglu_ffn_blocks == 28`,
`decode_submits`/token unchanged (113.0).
