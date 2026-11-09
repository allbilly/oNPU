#!/usr/bin/env python3
"""CPU-only microbench: MLA projection per-call cost with the 4-worker pool vs
serial inline, at the production decode (capacity=1) and prefill (capacity=128)
shapes.

HISTORY: this was written to test "the decode profile's 59.0 us/call
(7.316 ms/token over 124 calls) is mostly pool dispatch". That hypothesis was
retracted: a harness units bug had mislabelled a per-call sum as per-token. The
profile's 59.0 us/call is genuine kernel work (~57 us/call kernel-only); the
pool is a ~4x win, and the dispatch share is only a couple of us/call. This
script is kept as the direct confirmation, and it now BOUNDS the dispatch cost:

  parallel kernel time = pool call time - dispatch
  serial  kernel time = inline call time
  if the 4-way head split scales perfectly, inline/4 is the ideal parallel
  kernel time, so  dispatch <= pool - inline/4.
  also  head-split speedup = inline / (pool - dispatch).

For decode (cap=1) the pool/head split is essential (inline is ~4x the kernel
work), so an inline/no-pool route is not a fix; this measurement should show
that instead of the opposite.

Run (only in a CPU window; pool workers are pinned to CPU5-7, no NPU use):
  PYTHONPATH=/home/orangepi/tg-exp-minicpm DEV=CPU ROCKCHIP_TEST=0 \
    taskset -c 4-7 /home/orangepi/tinygrad/.venv/bin/python \
    /home/orangepi/oNPU/analysis/minicpm3/prefill/microbench_pool_dispatch.py
"""
import os
import platform
import statistics
import time

os.environ.setdefault('DEV', 'CPU')
os.environ.setdefault('ROCKCHIP_TEST', '0')
import numpy as np
from tinygrad import Tensor
from tinygrad.llm.kernels.rockchip_mla_cpu import CPUMLAProjections


def time_calls(fn, iters):
  fn()                                      # compile + warm
  samples = []
  for _ in range(7):
    t = time.perf_counter()
    for _ in range(iters):
      fn()
    samples.append((time.perf_counter() - t) / iters * 1e6)   # us/call
  return statistics.median(samples), min(samples)


def main():
  rng = np.random.default_rng(7)
  key = Tensor(rng.standard_normal((40, 256, 64)).astype(np.float16), device='CPU').realize()
  val = Tensor(rng.standard_normal((40, 64, 256)).astype(np.float16), device='CPU').realize()
  dec_q = Tensor(rng.standard_normal((1, 40, 1, 64)).astype(np.float32), device='CPU').realize()
  pre_q = Tensor(rng.standard_normal((1, 40, 128, 64)).astype(np.float32), device='CPU').realize()
  print('cpu', platform.machine(), 'affinity', sorted(os.sched_getaffinity(0)))

  # inline (no pool) baselines
  inline = CPUMLAProjections(key, val, pool=None, decode_pool=False)
  inline.prepare()
  dec_inline = time_calls(lambda: inline.query(dec_q).realize(), 2000)
  pre_inline = time_calls(lambda: inline.query(pre_q).realize(), 200)
  print(f"inline       decode cap=1  : {dec_inline[0]:8.2f} us/call (min {dec_inline[1]:.2f})   -> {dec_inline[0]*124/1000:.3f} ms/token @124 calls")
  print(f"inline       prefill cap=128: {pre_inline[0]:8.1f} us/call (min {pre_inline[1]:.1f})   -> {pre_inline[0]*124/1000:.1f} ms/prefill @124 calls")

  try:
    from tinygrad.llm.kernels.rockchip_pool import AttentionPool
  except Exception as exc:                    # noqa: BLE001
    print('pool unavailable:', exc)
    return
  pool = AttentionPool()
  try:
    hooked = CPUMLAProjections(key, val, pool=pool, decode_pool=True)
    hooked.prepare()
    with pool:                                # active decode scope: capacity==1 uses pool.address
      for wait in (None, True):
        if wait is not None:
          try:
            ctx = pool.wait_policy(wait)
            ctx.__enter__()
          except Exception as exc:            # noqa: BLE001
            print('wait_policy unavailable:', exc)
            continue
        dec_pool = time_calls(lambda: hooked.query(dec_q).realize(), 2000)
        print(f"pool(wfe={wait}) decode cap=1  : {dec_pool[0]:8.2f} us/call (min {dec_pool[1]:.2f})   -> {dec_pool[0]*124/1000:.3f} ms/token @124 calls")
        if wait is not None:
          ctx.__exit__(None, None, None)
    with pool.prefill():                      # active prefill scope: capacity>=16 uses prefill_address
      pre_pool = time_calls(lambda: hooked.query(pre_q).realize(), 200)
      print(f"pool          prefill cap=128: {pre_pool[0]:8.1f} us/call (min {pre_pool[1]:.1f})   -> {pre_pool[0]*124/1000:.1f} ms/prefill @124 calls")
    # bound the pool dispatch cost; do not treat "pool - inline" as dispatch
    dec_bound = dec_pool[0] - dec_inline[0] / 4
    pre_bound = pre_pool[0] - pre_inline[0] / 4
    print(f"decode : head-split speedup {dec_inline[0]/dec_pool[0]:.2f}x before dispatch accounting;"
          f" dispatch <= {dec_bound:.2f} us/call -> <= {124 * dec_bound / 1000:.3f} ms/token")
    print(f"prefill: head-split speedup {pre_inline[0]/pre_pool[0]:.2f}x before dispatch accounting;"
          f" dispatch <= {pre_bound:.2f} us/call -> <= {124 * pre_bound / 1000:.1f} ms/prefill")
    print("expected after the units fix: pool saves ~4x vs inline on decode, dispatch bound ~0.2 ms/token")
    print("=> no inline/batching fix for the pool path, and no decode dispatch lever to pursue")
  finally:
    pool.close()


if __name__ == '__main__':
  main()
