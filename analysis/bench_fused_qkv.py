"""Cost of the fused one-token QKV dequantize+partial-rotary+cache kernel vs the graph it replaces.

Mock tensors only (no NPU): the raw INT8 matmul output, its input scale and the
weight scales are synthesized, which is exactly what the generic path consumes.

Method: each candidate graph runs N times inside one TinyJit capture; replaying
the capture executes N sequential host kernel calls. Dividing the per-jit-call
time by N removes the ~70 us Python/JIT call overhead and leaves
`kernel_exec + replay_launch_overhead` per kernel, i.e. the same quantity the
ONPU_REPLAY_PROFILE label timings measure.

Run:  taskset -c 4 /home/orangepi/tinygrad/.venv/bin/python analysis/bench_fused_qkv.py
"""
import statistics, time
import numpy as np
from tinygrad import Tensor, TinyJit
from tinygrad.llm.kernels.rockchip_int8 import dequantize_tiles
from tinygrad.llm.kernels.rockchip_qkv import prepare_qkv_int8
from tinygrad.llm.model import apply_rope, precompute_freqs_cis
from tinygrad.helpers import ceildiv, round_up

HEADS, KV, DIM, ROPE, CONTEXT = 32, 2, 128, 64, 512
COLUMNS = (HEADS + 2*KV)*DIM
START = 200
REPEAT = 40


def raw_3chunk(values:np.ndarray, columns:int) -> np.ndarray:
  rows = values.shape[0]
  padded = round_up(columns, 32)
  width = round_up(ceildiv(padded, 3), 32)
  parts = [(first, min(width, padded-first)) for first in range(0, padded, width)]
  if len(parts) != 3: parts = [(0, padded)]
  out = np.zeros((rows*sum(size for _, size in parts),), dtype=np.int32)
  offset = 0
  for first, size in parts:
    chunk = values[:, first:first+size]
    out[offset:offset+rows*size] = chunk.reshape(-1)
    offset += rows*size
  return out


def build():
  rng = np.random.default_rng(7)
  values = rng.integers(-120000, 120000, (1, COLUMNS), dtype=np.int32)
  sa = np.array([0.0015], dtype=np.float32)
  sw = rng.uniform(.0005, .002, COLUMNS).astype(np.float32)
  initial = rng.normal(0, .2, (2, 1, KV, CONTEXT, DIM)).astype(np.float16)
  freqs = precompute_freqs_cis(ROPE, CONTEXT, device='CPU').realize()
  return (Tensor(raw_3chunk(values, COLUMNS), device='CPU').realize(), Tensor(sa, device='CPU').realize(),
          Tensor(sw, device='CPU').realize(), Tensor(initial, device='CPU').realize(), freqs,
          Tensor(initial, device='CPU').realize())


def generic_decode_qkv(raw:Tensor, scale:Tensor, sw:Tensor, cache:Tensor, freqs:Tensor, fresh:Tensor) -> tuple[Tensor, Tensor]:
  """The current shipped decode graph for the attention QKV region (3 host kernels)."""
  dense = dequantize_tiles([raw], [scale], sw, [1], COLUMNS).reshape(1, 1, COLUMNS)
  qv = dense[:, :, :HEADS*DIM].reshape(1, 1, HEADS, DIM).transpose(1, 2)
  kvw = dense[:, :, HEADS*DIM:(HEADS+KV)*DIM].reshape(1, 1, KV, DIM).transpose(1, 2)
  vv = dense[:, :, (HEADS+KV)*DIM:].reshape(1, 1, KV, DIM).transpose(1, 2)
  q = apply_rope(qv[..., :ROPE], freqs[START:START+1]).cat(qv[..., ROPE:], dim=-1)
  k = apply_rope(kvw[..., :ROPE], freqs[START:START+1]).cat(kvw[..., ROPE:], dim=-1)
  store = cache[:, :, :, START:START+1, :].uop.store(Tensor.stack(k, vv).cast(cache.dtype).uop)
  return q, Tensor(cache.uop.after(store))


def fused_decode_qkv(raw:Tensor, scale:Tensor, sw:Tensor, cache:Tensor, freqs:Tensor, fresh:Tensor) -> tuple[Tensor, Tensor]:
  return prepare_qkv_int8([raw], [scale], sw, [1], cache, None, None, freqs, START, HEADS, 1e-6, 1, rope_dim=ROPE)


def dequant_only(raw:Tensor, scale:Tensor, sw:Tensor, cache:Tensor, freqs:Tensor, fresh:Tensor) -> tuple[Tensor, Tensor]:
  return dequantize_tiles([raw], [scale], sw, [1], COLUMNS), fresh


def qrope_only(raw:Tensor, scale:Tensor, sw:Tensor, cache:Tensor, freqs:Tensor, fresh:Tensor) -> tuple[Tensor, Tensor]:
  dense = dequantize_tiles([raw], [scale], sw, [1], COLUMNS).reshape(1, 1, COLUMNS)
  qv = dense[:, :, :HEADS*DIM].reshape(1, 1, HEADS, DIM).transpose(1, 2)
  return apply_rope(qv[..., :ROPE], freqs[START:START+1]).cat(qv[..., ROPE:], dim=-1), fresh


def trivial(x:Tensor) -> Tensor:
  return x+1


def kernel_names(fn, args) -> list[str]:
  from tinygrad.engine.realize import compile_linear
  from tinygrad.uop.ops import Ops
  out = fn(*args)
  seen = {}
  for tensor in (out if isinstance(out, tuple) else (out,)):
    lin = compile_linear(tensor.schedule_linear())
    for call in lin.toposort():
      if call.op.name != 'CALL' or call.src[0].op.name != 'PROGRAM': continue
      body = call.src[0]
      src = next((u.arg for u in body.src if u.op is Ops.SOURCE), body.src[0].arg.function_name)
      seen[hash(src)] = body.src[0].arg.function_name
  return list(seen.values())


def slope(fn, args, repeat:int=REPEAT, trials:int=7) -> float:
  """us per inner graph invocation, with JIT/Python call overhead divided out."""
  def repeated(*a):
    out = None
    for _ in range(repeat): out = fn(*a)
    return out
  jit = TinyJit(repeated)
  for _ in range(3):
    out = jit(*args)
    if isinstance(out, tuple): Tensor.realize(*out)
    else: Tensor.realize(out)
  samples = []
  for _ in range(trials):
    t0 = time.perf_counter()
    for _ in range(3):
      out = jit(*args)
      if isinstance(out, tuple): Tensor.realize(*out)
      else: Tensor.realize(out)
    samples.append((time.perf_counter()-t0)/3/repeat*1e6)
  return statistics.median(samples)


def main():
  args = build()
  probes = [('trivial (1 elem add)', trivial, (Tensor([1.0], device='CPU').realize(),)),
            ('dequantize only', dequant_only, args),
            ('dequantize + q rotary only', qrope_only, args),
            ('generic dequantize+rotary+store (3 kernels)', generic_decode_qkv, args),
            ('fused prepared QKV (1 kernel)', fused_decode_qkv, args)]
  results = {}
  for label, fn, fnargs in probes:
    names = kernel_names(fn, fnargs) if fn is not trivial else ['E_1']
    results[label] = (slope(fn, fnargs), names)
    print(f'{label:46s} {results[label][0]:7.2f} us  kernels={names}')
  base = results['trivial (1 elem add)'][0]
  gen = results['generic dequantize+rotary+store (3 kernels)'][0]
  fus = results['fused prepared QKV (1 kernel)'][0]
  print()
  print(f'replay+launch overhead floor (trivial)          = {base:6.2f} us')
  print(f'generic chain, 3 calls, per layer               = {gen:6.2f} us')
  print(f'fused kernel, 1 call, per layer                 = {fus:6.2f} us')
  saving = gen-fus
  print(f'per-layer saving                                = {saving:6.2f} us')
  print(f'x28 layers                                      = {saving*28/1000:6.3f} ms/token')
  print()
  print('cross-check: profile label costs for the kernels the fused kernel replaces')
  print('  CPU:rockchip_dequantize 3.83 us + CPU:E_32_32_2_2 17.98 us + CPU:E_2_32_2_2_2 1.19 us = 23.00 us')
  print(f'  measured single-call fused time               = {fus:6.2f} us -> saving {23.0-fus:6.2f} us/layer')
  print(f'  that arithmetic x28                           = {(23.0-fus)*28/1000:6.3f} ms/token')


if __name__ == '__main__':
  main()
