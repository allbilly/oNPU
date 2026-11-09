"""Isolated single-worker microbench of the decode attention head-slice kernel.

Measures ONE pool worker's slice (`pool_head_part`) by substituting a single-threaded
fake pool dispatcher: the generated kernel then runs exactly the 8-head slice that one
real worker would run, on the calling core. Config matches the shipped decode config
(ONPU_CPU_DECODE_POOL=1, fast_softmax, head slice).

Run: taskset -c 4 python analysis/bench_attn_head_slice.py
"""
import ctypes, os, statistics, sys, time
import numpy as np
from tinygrad import Tensor, TinyJit, dtypes
from tinygrad.device import Device, TinyELF
from tinygrad.helpers import Context
from tinygrad.llm.kernels.rockchip_cpu import ONPU_CPU_DECODE_POOL, _cpu_attention, _renderer

HEADS, KV, DIM, CONTEXT = 32, 2, 128, 512
FAKE_POOL_SRC = 'int fake_pool(void (*fn)(void**,int,int), void** args, int total){ fn(args,total,0); return 1; }'


_KEEP:list = []   # the fake dispatcher's loaded library must outlive its address


def fake_pool_address() -> int:
  renderer = _renderer()
  program = Device['CPU'].runtime(TinyELF(renderer.compiler.compile_cached(FAKE_POOL_SRC), 'fake_pool', renderer.target, ()))
  _KEEP.append(program)
  return ctypes.cast(program.fxn, ctypes.c_void_p).value


def build(ctx_len: int):
  rng = np.random.default_rng(11)
  q = Tensor(rng.normal(0, .8, (1, HEADS, 1, DIM)).astype(np.float32), device='CPU').realize()
  cache = Tensor(rng.normal(0, .5, (2, 1, KV, CONTEXT, DIM)).astype(np.float16), device='CPU').realize()
  return q, cache, ctx_len


def kernel_times(fn, args, warmup:int=5, trials:int=25) -> list[float]:
  """Server-side duration of the ONE custom-kernel invocation, timed around the runtime call.

  `get_runtime` is wrapped so every execution of the kernel is timed by perf_counter in the
  calling thread; the Python graph-build/dispatch cost is excluded. This avoids JIT replay
  dedup, which makes naive per-repeat slopes meaningless for this kernel.
  """
  import tinygrad.engine.realize as R
  original = R.get_runtime
  samples:list[float] = []
  collected:list[float] = []
  def timed_get_runtime(device, ast, cache=True):
    runtime = original(device, ast, cache)
    def wrapped(*a, **k):
      t0 = time.perf_counter()
      result = runtime(*a, **k)
      samples.append((time.perf_counter() - t0) * 1e6)
      return result
    return wrapped
  R.get_runtime = timed_get_runtime
  try:
    for index in range(warmup + trials):
      out = fn(*args)
      samples.clear()
      out.realize()
      if index < warmup: continue
      collected.append(min(samples))
  finally:
    R.get_runtime = original
  return collected


def main():
  pool = fake_pool_address()
  heads = int(os.environ.get('BENCH_HEADS', HEADS//4))
  print(f'fake single-threaded pool dispatcher @ 0x{pool:x}; one worker = {HEADS//4} heads (per={os.environ.get("BENCH_PER", 8)})')
  from statistics import median
  with Context(ONPU_CPU_DECODE_POOL=1):
    for ctx_len in (192, 512):
      q, cache, n = build(ctx_len)
      probe = lambda q_, c_, n_: _cpu_attention(q_, c_, n_, True, pool=pool, fast_softmax=True)
      times = kernel_times(probe, (q, cache, n))
      us = median(times)
      fma = heads * n * (2 * DIM//4 + 2 * DIM//4)      # qk + pv float4-FMA per position
      print(f'ctx={n:3d}  worker slice ({heads} heads): median {us:7.2f} us  '
            f'[min {min(times):.2f} max {max(times):.2f} n={len(times)}]  '
            f'~{fma/(us*1e-6*2.25e9):.2f} float4-FMA/cycle  ({us/heads:.2f} us/head)')
      if ctx_len == 192:
        from tinygrad.engine.realize import compile_linear
        from tinygrad.uop.ops import Ops
        out = probe(q, cache, n)
        for call in compile_linear(out.schedule_linear()).toposort():
          if call.op.name != 'CALL' or call.src[0].op.name != 'PROGRAM': continue
          src = next((u.arg for u in call.src[0].src if u.op is Ops.SOURCE), None)
          if src and 'pool_head_part' in src:
            open('/tmp/attn_pool_head_part.c', 'w').write(src)
            body = src[src.index('static void pool_head_part'):]
            lines=[l.strip() for l in body[:2000].split('\n')
                   if 'lo=worker' in l or 'base+=' in l or 'float p[' in l]
            print('  C:', lines[:3])


if __name__ == '__main__':
  main()
