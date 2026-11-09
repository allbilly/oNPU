#!/usr/bin/env python3
"""Validate ONPU_CPU_ATTN_QK_PAIR: bit-exactness, server-time and register spills.

Measures the decode attention kernel exactly as the model runs it (per=8 head slice,
tile=2, fast softmax) in two ways:
  * one worker slice only (single-threaded stand-in for the pool dispatcher) - the
    sensitive comparison, one core, ctx 160/192/512;
  * the REAL 4-group dispatch: AttentionPool spawns its three worker threads on CPU5-7
    and runs group 0 on the pinned main thread (CPU4), so the measured runtime call is
    the production wall time per attention call.

Also compiles the emitted C of both variants with the CPU backend's clang flags and counts
stack spills inside pool_head_part.

  PYTHONPATH=<tree> taskset -c 4-7 /home/orangepi/tinygrad/.venv/bin/python \
      <tree>/scripts/bench_attn_qk_pair.py

Prints one JSON object. The real-pool section briefly uses all four big cores; do not run
it while a hardware benchmark owns the box.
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
from tinygrad.llm.kernels.rockchip_pool import AttentionPool

HEADS, KV, DIM, CONTEXT = 32, 2, 128, 512
CTXS = (160, 192, 512)
POOL_ONE = 'int pool1(void(*fn)(void**,int,int),void**a,int t){fn(a,t,0);return 0;}'
POOL_ALL = 'int pool4(void(*fn)(void**,int,int),void**a,int t){for(int w=0;w<4;w++)fn(a,t,w);return 0;}'
_KEEP: list = []


def load_pool(src: str, name: str) -> int:
  renderer = _renderer()
  program = Device['CPU'].runtime(TinyELF(renderer.compiler.compile_cached(src), name, renderer.target, ()))
  _KEEP.append(program)
  return ctypes.cast(program.fxn, ctypes.c_void_p).value


def build(q, cache, ctx: int, pair: int, pool: int):
  """Build the attention kernel for one (flag, ctx) and return (tensor, emitted source)."""
  rcpu._decode_head_slice.cache_clear(); rcpu._attention.cache_clear()
  with Context(ONPU_CPU_DECODE_POOL=1, ONPU_CPU_ATTN_QK_PAIR=pair):
    out = _cpu_attention(q, cache, ctx, True, pool=pool, fast_softmax=True)
    src = None
    for call in compile_linear(out.schedule_linear()).toposort():
      if call.op.name == 'CALL' and call.src[0].op.name == 'PROGRAM':
        candidate = next((u.arg for u in call.src[0].src if u.op is Ops.SOURCE), None)
        if candidate and 'pool_head_part' in candidate: src = candidate
  return out, src


def timed_call(q, cache, ctx: int, pair: int, pool: int, n: int = 200):
  """Server time of the kernel invocation itself (graph build / Python excluded)."""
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
      out = _cpu_attention(q, cache, ctx, True, pool=pool, fast_softmax=True); out.realize()
  finally:
    R.get_runtime = original
  rt, a, k = rec[-1]
  for _ in range(10): rt(*a, **k)
  samples = []
  for _ in range(n):
    t0 = time.perf_counter(); rt(*a, **k); samples.append((time.perf_counter() - t0) * 1e6)
  return statistics.median(samples), min(samples), out


def spill_report(src: str) -> dict:
  renderer = _renderer()
  flags = ['clang', '-S', '-x', 'c', '-O2', '-fPIC', '-ffreestanding', '-fno-math-errno', '-nostdlib', '-fno-ident',
           '--target=arm64-none-unknown-elf', *renderer.compiler.args, '-o', '-', '-']
  asm = subprocess.check_output(flags, input=src.encode(), stderr=subprocess.DEVNULL).decode()
  start = asm.index('pool_head_part:')
  rest = asm[start:]
  end = rest.find('.size\tpool_head_part')
  body = rest[:end] if end > 0 else rest
  fmla = len(re.findall(r'\bfmla\b', body))
  sp = len(re.findall(r'\[sp', body))
  qspill = len(re.findall(r'\b(?:ldp|stp|ldr|str)\s+q\d+[^\n]*\[sp', body))
  return {'lines': len(body.splitlines()), 'fmla': fmla, 'sp_refs': sp, 'q_spills': qspill}


def main():
  rng = np.random.default_rng(11)
  q = Tensor(rng.normal(0, .8, (1, HEADS, 1, DIM)).astype(np.float32), device='CPU').realize()
  cache = Tensor(rng.normal(0, .5, (2, 1, KV, CONTEXT, DIM)).astype(np.float16), device='CPU').realize()
  out = {'single_worker_us': {}, 'real_pool_us': {}, 'spills': {}, 'bit_exact': {}}

  # ---- one worker slice (sensitive, single core) --------------------------------
  pool_one = load_pool(POOL_ONE, 'pool1')
  for ctx in CTXS:
    row = {}
    for pair, name in ((0, 'off'), (1, 'on')):
      med, mn, _ = timed_call(q, cache, ctx, pair, pool_one)
      row[name] = {'median': round(med, 2), 'min': round(mn, 2)}
    row['delta_pct'] = round((row['on']['median']/row['off']['median'] - 1)*100, 1)
    out['single_worker_us'][str(ctx)] = row

  # ---- fidelity: full 32-head output via a sequential 4-group dispatcher ----------
  pool_all = load_pool(POOL_ALL, 'pool4')
  outputs = {}
  for pair, name in ((0, 'off'), (1, 'on')):
    tensor, src = build(q, cache, 192, pair, pool_all)
    tensor.realize(); outputs[name] = tensor.numpy(); out['spills'][name] = spill_report(src)
  out['bit_exact'] = {'equal': bool(np.array_equal(outputs['off'], outputs['on'])),
                      'max_abs_diff': float(np.max(np.abs(outputs['off'] - outputs['on'])))}

  # ---- production 4-group dispatch on CPU4-7 -------------------------------------
  with AttentionPool() as pool:
    address = pool.address
    for ctx in CTXS:
      row = {}
      for pair, name in ((0, 'off'), (1, 'on')):
        med, mn, tensor = timed_call(q, cache, ctx, pair, address, n=150)
        row[name] = {'median': round(med, 2), 'min': round(mn, 2)}
        if ctx == 192: outputs[f'pool_{name}'] = tensor.numpy()
      row['delta_pct'] = round((row['on']['median']/row['off']['median'] - 1)*100, 1)
      out['real_pool_us'][str(ctx)] = row
  out['bit_exact']['real_pool_equal'] = bool(np.array_equal(outputs['pool_off'], outputs['pool_on']))
  print(json.dumps(out, indent=1))


if __name__ == '__main__':
  main()
