# INTEGRATED: pool dispatch inside `mla_npu_pack_prob` (validated on CPU by npu-fuse)

Status: **INTEGRATED** into the canonical bundle (`../files/tinygrad/runtime/support/
rockchip_mla_npu_pack.py`, sha256 `516d6f2f...`) and wired by npu-fuse's hook
(`MLANPUAttention._pool_address` passes `pool.prefill_address`; the hook deliberately does not
gate on `pool.active` because the hook runs inside a worker thread during capture).
First draft was written during the Lead's hardware window; the module has since been compiled
and exercised on CPU (npu-fuse: 20/20 tests, dispatch counted 24/24 calls, serial vs pool
output byte-identical) and is in the frozen hardware build. The stream-diag independent re-run
below remains pending the Lead's window close; `CANONICAL.md` is the mint list.

Requested by npu-fuse: recover the prob single-thread bottleneck (measured 338.3 ms/prefill =
5.46 ms/layer in the first native arm) by calling the parked attention pool from inside the
graph-form CPU pack kernel, exactly the `rockchip_mla_softmax` precedent (`pool.prefill_address`,
`parallel_dispatch`, 10/10/10/10 head split). No CPUProgram, no replay special-case, no API break.

## Change (as integrated)

`mla_npu_pack_prob(scores, start, rows, pool_address: int = 0)`:
- default `0` = byte-identical to the shipped single-threaded kernel (serial head range 0..40);
- non-zero = compiled kernel calls `pool_address(mla_prob_pool_callback, args, 0)`; on success
  (return 0) it returns, on error it falls back to the serial head range (same convention as
  `rockchip_mla_softmax`: `if(!parallel(...)) return; <serial fallback>`);
- callback runs `mla_prob_head_range(..., 10*group, 10*(group+1))`; heads are independent, so
  each row's sequential max/sum and the exact exp2 polynomial order are untouched => output is
  byte-identical to the serial path.
- also folded into this module: Lead's `mla_exp2_slow` + `|x|>=125` guard in `mla_exp2v`
  (without it real scores produced 84,684/655,360 NaN probabilities).
- npu-fuse side (theirs): `MLANPUAttention._pool_address()` returns
  `int(pool.prefill_address) if pool is not None and heads>=4 and capacity>=16 else 0`.

## Hardware effect (Lead, preliminary pooled arm)

`CPU:mla_npu_softmax_pack` 338.3 ms/prefill -> **87 ms**; provisional TTFT 1310.8 ms vs
baseline 1695-1749 and RKLLM in-session 1467-1524. Clean paired exclusive re-run pending.

## Validation evidence

1. npu-fuse (frozen tree): 20/20 CPU tests pass; pool dispatch 24/24 calls; serial vs pool
   byte-identical. (Recorded in `../CANONICAL.md` and the merged manifest.)
2. stream-diag independent re-run after window close — tests added to
   `test/runtime/test_rockchip_mla_npu_pack.py`:
   - `test_softmax_pack_pool_byte_exact`: real `attention_pool()` inside `pool.prefill()`,
     `pool_address=pool.prefill_address` vs serial -> identical fp16 bits;
   - `test_softmax_pack_pool_dispatch_error_falls_back`: fake dispatch address returning a
     nonzero code (compiled stub) -> serial fallback, identical fp16 bits;
   - `test_softmax_pack_large_magnitude_byte_exact` + exp2-guard grid: the NaN regime is covered;
   - `ONPU_MLA_NPU_PACK_CHECK=1` finite smoke on the pool path (eager calls only: the check
     calls `out.numpy()` and is rejected inside a TinyJit/native-replay capture).
3. Bench with the pool active: expect prob <= ~0.9 ms/call in-graph after the hardware
   measurement; the in-graph number of record is the Lead's.

## Follow-up (not started, per Lead)

Same `pool_address` pattern on `mla_npu_pack_v` / `mla_npu_unpack_context` as a second patch
once the Lead banks the clean win.
