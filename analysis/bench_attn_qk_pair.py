"""GO-time validation for ONPU_CPU_ATTN_QK_PAIR: timing, strace-free spill count, bit-exactness.

Measures the decode attention worker slice (one 8-head group, exactly what one pool worker
runs) on the real generated kernel, shipped vs paired-QK, at ctx 192 and 512, single core:

  PYTHONPATH=<tree> taskset -c 4 python analysis/bench_attn_qk_pair.py

Prints one JSON object: shipped/paired medians in us, % change, output bit-exactness
(computed with a 4-worker single-threaded dispatcher so all 32 heads are covered), and the
compiled spill counts for each variant's pool_head_part body.
"""
import ctypes, json, re, statistics, subprocess, time
import numpy as np
from tinygrad import Tensor
from tinygrad.device import Device, TinyELF
from tinygrad.helpers import Context
from tinygrad.engine.realize import compile_linear
from tinygrad.uop.ops import Ops
import tinygrad.engine.realize as R
from tinygrad.llm.kernels import rockchip_cpu as rcpu
from tinygrad.llm.kernels.rockchip_cpu import _cpu_attention, _renderer

HEADS, KV, DIM, CONTEXT = 32, 2, 128, 512
POOL_ONE = 'int pool1(void(*fn)(void**,int,int),void**a,int t){fn(a,t,0);return 0;}'
POOL_ALL = 'int pool4(void(*fn)(void**,int,int),void**a,int t){for(int w=0;w<4;w++)fn(a,t,w);return 0;}'


def load_pool(src:str, name:str) -> int:
  renderer = _renderer()
  program = Device['CPU'].runtime(TinyELF(renderer.compiler.compile_cached(src), name, renderer.target, ()))
  _KEEP.append(program)
  return ctypes.cast(program.fxn, ctypes.c_void_p).value


_KEEP: list = []


def build(q, cache, ctx, pair, pool):
  rcpu._decode_head_slice.cache_clear(); rcpu._attention.cache_clear()
  with Context(ONPU_CPU_DECODE_POOL=1, ONPU_CPU_ATTN_QK_PAIR=pair):
    out = _cpu_attention(q, cache, ctx, True, pool=pool, fast_softmax=True)
    src = None
    for call in compile_linear(out.schedule_linear()).toposort():
      if call.op.name == 'CALL' and call.src[0].op.name == 'PROGRAM':
        candidate = next((u.arg for u in call.src[0].src if u.op is Ops.SOURCE), None)
        if candidate and 'pool_head_part' in candidate: src = candidate
  return out, src


def time_kernel(q, cache, ctx, pair, pool_one, n=200):
  """Server time of the kernel invocation itself (Python graph build excluded)."""
  rec = []
  original = R.get_runtime
  def wrapper(device, ast, cache=True):
    rt = original(device, ast, cache)
    def w(*a, **k):
      rec.append((rt, a, k)); return rt(*a, **k)
    return w
  rcpu._decode_head_slice.cache_clear(); rcpu._attention.cache_clear()
  R.get_runtime = wrapper
  try:
    with Context(ONPU_CPU_DECODE_POOL=1, ONPU_CPU_ATTN_QK_PAIR=pair):
      out = _cpu_attention(q, cache, ctx, True, pool=pool_one, fast_softmax=True); out.realize()
  finally:
    R.get_runtime = original
  rt, a, k = rec[-1]
  for _ in range(10): rt(*a, **k)
  samples = []
  for _ in range(n):
    t0 = time.perf_counter(); rt(*a, **k); samples.append((time.perf_counter() - t0) * 1e6)
  return statistics.median(samples), min(samples)


def spills(src:str) -> dict:
  renderer = _renderer()
  clang = 'clang'
  flags = [clang, '-S', '-x', 'c', '-O2', '-fPIC', '-ffreestanding', '-fno-math-errno', '-nostdlib', '-fno-ident',
           '--target=arm64-none-unknown-elf', *renderer.compiler.args, '-o', '-', '-']
  asm = subprocess.check_output(flags, input=src.encode(), stderr=subprocess.DEVNULL).decode()
  start = asm.index('pool_head_part:')
  rest = asm[start:]
  end = rest.find('.size\tpool_head_part')
  body = rest[:end] if end > 0 else rest
  return {'body_lines': len(body.splitlines()), 'fmla': len(re.findall(r'\bfmla\b', body)),
          'fmul': len(re.findall(r'\bfmul\b', body)), 'sp_refs': len(re.findall(r'\[sp', body)),
          'q_spills': len(re.findall(r'\b(?:ldp|stp|ldr|str)\s+q\d+[^\n]*\[sp', body))}


def main():
  pool_one = load_pool(POOL_ONE, 'pool1')
  pool_all = load_pool(POOL_ALL, 'pool4')
  rng = np.random.default_rng(11)
  q = Tensor(rng.normal(0, .8, (1, HEADS, 1, DIM)).astype(np.float32), device='CPU').realize()
  cache = Tensor(rng.normal(0, .5, (2, 1, KV, CONTEXT, DIM)).astype(np.float16), device='CPU').realize()
  result = {'timings_us': {}, 'bit_exact': {}, 'spills': {}}
  for ctx in (192, 512):
    row = {}
    for pair, name in ((0, 'shipped'), (1, 'paired')):
      med, mn = time_kernel(q, cache, ctx, pair, pool_one)
      row[name] = {'median': round(med, 2), 'min': round(mn, 2)}
    row['delta_pct'] = round((row['paired']['median']/row['shipped']['median'] - 1)*100, 1)
    result['timings_us'][str(ctx)] = row
  for pair, name in ((0, 'shipped'), (1, 'paired')):
    out, src = build(q, cache, 192, pair, pool_all)
    out.realize()
    result['bit_exact'][name] = out.numpy()
    result['spills'][name] = spills(src)
  result['bit_exact'] = {'equal': bool(np.array_equal(result['bit_exact']['shipped'], result['bit_exact']['paired'])),
                         'max_abs_diff': float(np.max(np.abs(result['bit_exact']['shipped'] - result['bit_exact']['paired'])))}
  print(json.dumps(result, indent=1))


if __name__ == '__main__':
  main()
