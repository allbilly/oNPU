#!/usr/bin/env python3
"""Measure the fused attention->INT8-activation quantise against the shipped 3-launch chain.

Reproduces the decode attention call exactly (per=8 head slice, tile=2, fast softmax) on
the real 4-group AttentionPool (main thread on CPU4 + 3 worker threads on CPU5-7) and
compares, per call at ctx 160/192/512:

  shipped: rockchip_cpu_attention  +  contiguous FP32 copy (E_1024_4)  +  rockchip_quantize
  fused:   rockchip_cpu_attention_q8 (attention + quantise epilogue in one kernel)

Server time of each kernel invocation is measured (Python/graph build excluded).

  PYTHONPATH=<tree> taskset -c 4-7 /home/orangepi/tinygrad/.venv/bin/python \
      <tree>/scripts/bench_attn_q8_fuse.py
"""
import ctypes, json, statistics, time
import numpy as np
from tinygrad import Tensor
from tinygrad.device import Device, TinyELF
from tinygrad.helpers import Context, round_up
import tinygrad.engine.realize as R
from tinygrad.llm.kernels import rockchip_cpu as rcpu
from tinygrad.llm.kernels.rockchip_cpu import _cpu_attention, _renderer
from tinygrad.llm.kernels.rockchip_int8 import quantize
from tinygrad.llm.kernels.rockchip_pool import AttentionPool

HEADS, KV, DIM, CONTEXT = 32, 2, 128, 512
CTXS = (160, 192, 512)


def capture_run(build, n=150):
  """Build `build()` (returns a tensor), realise it, then time its kernel call(s).

  Returns {'total': median_us, 'kernels': [median_us per kernel, in call order]}.
  """
  recorded = []
  original = R.get_runtime
  def wrapper(device, ast, cache=True):
    rt = original(device, ast, cache)
    def w(*a, **k):
      recorded.append((rt, a, k)); return rt(*a, **k)
    return w
  R.get_runtime = wrapper
  try:
    out = build(); out.realize()
  finally:
    R.get_runtime = original
  medians = []
  for rt, a, k in recorded:
    for _ in range(10): rt(*a, **k)
    samples = []
    for _ in range(n):
      t0 = time.perf_counter(); rt(*a, **k); samples.append((time.perf_counter() - t0) * 1e6)
    medians.append(statistics.median(samples))
  return {'kernels': [round(m, 2) for m in medians], 'total': round(sum(medians), 2)}


def main():
  rng = np.random.default_rng(11)
  q = Tensor(rng.normal(0, .8, (1, HEADS, 1, DIM)).astype(np.float32), device='CPU').realize()
  cache = Tensor(rng.normal(0, .5, (2, 1, KV, CONTEXT, DIM)).astype(np.float16), device='CPU').realize()
  out = {'shipped_us': {}, 'fused_us': {}, 'saving_us': {}}
  with AttentionPool() as pool:
    address = pool.address
    for ctx in CTXS:
      def attention():
        with Context(ONPU_CPU_DECODE_POOL=1):
          return _cpu_attention(q, cache, ctx, True, pool=address, fast_softmax=True)
      attn = attention().realize()          # build the dependency once, outside the timed captures
      # Reproduce the model chain exactly: the attention output is transposed/reshaped and
      # then quantized, so the quantise call itself schedules the FP32 contiguous copy that
      # the profile shows as CPU:E_1024_4 followed by CPU:rockchip_quantize.
      flat = attn.transpose(1, 2).reshape(1, 1, -1).reshape(-1, HEADS*DIM)
      def quant():
        return quantize(flat, HEADS*DIM)[0]
      def fused():
        with Context(ONPU_CPU_DECODE_POOL=1):
          return _cpu_attention(q, cache, ctx, True, pool=address, fast_softmax=True, quantize=True)[0]
      shipped = {'attention': capture_run(attention), 'attention_out_quantize': capture_run(quant)}
      fused_us = capture_run(fused)
      shipped_total = round(sum(v['total'] for v in shipped.values()), 2)
      out['shipped_us'][str(ctx)] = {'parts': shipped, 'total': shipped_total}
      out['fused_us'][str(ctx)] = fused_us
      out['saving_us'][str(ctx)] = round(shipped_total - fused_us['total'], 2)
  print(json.dumps(out, indent=1))


if __name__ == '__main__':
  main()
