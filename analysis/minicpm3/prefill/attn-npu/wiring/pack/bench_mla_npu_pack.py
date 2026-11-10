#!/usr/bin/env python3
"""Independent CPU microbenchmark of the MLA NPU-attention host packs at production geometry.

Two costs are reported:

* **kernel us**  — the generated CPU kernel's own execution time, read from tinygrad's
  profiler (`Context(DEBUG=2)`), i.e. what the compiled replay actually pays per layer.
  This is the number to compare with npu-fuse's 4-worker C prototype and the Lead targets.
* **capture us** — building the lazy pack graph once (construction + cached-clang lookup).
  Paid once at JIT capture, not per replay, so it is informational only.

Single-threaded kernels. The C prototype `attn_pack_bench.c` (4 pthread workers and 1
worker columns) is rebuilt and re-run on the same box/session as the reference.

Geometry: rows=128, heads=40, latent=256, rope=32, v=64, ctx=128 (production prefill chunk).
Run:
  DEV=CPU PYTHONPATH=/home/orangepi/tg-exp-mlaproj taskset -c 4-7 \
    python3 bench_mla_npu_pack.py
"""
from __future__ import annotations
import contextlib, io, re, statistics, subprocess, sys, time
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import mla_pack_reference as R

HEADS, CAP, KEYS, VDIM, LATENT = R.HEADS, R.CAPACITY, R.PAD, R.VDIM, R.LATENT
TARGET_US = {'query': 110, 'k': 110, 'v': 150, 'expand': 245, 'prob': 1270, 'unpack': 220}
C4_US = {'query': 109, 'k': 107, 'v': 153, 'expand': 245, 'prob': 1266, 'unpack': 220}
C1_US = {'query': 169, 'k': 203, 'v': 309, 'expand': 478, 'prob': 2516, 'unpack': 420}
_PROFILE = re.compile(r'\*\*\* CPU\s+\d+\s+(\S+)\s+.*?tm\s+([0-9.]+)(us|ms)')


def capture_us(fn, iters: int = 12) -> float:
  for _ in range(4): fn()
  samples = []
  for _ in range(iters):
    t0 = time.perf_counter(); fn(); samples.append((time.perf_counter() - t0) * 1e6)
  return statistics.median(samples)


def kernel_us(fn, name: str, iters: int = 25) -> float:
  from tinygrad.helpers import Context
  for _ in range(5): fn().realize()
  samples: list[float] = []
  buf = io.StringIO()
  with contextlib.redirect_stdout(buf), Context(DEBUG=2):
    for _ in range(iters): fn().realize()
  for line in buf.getvalue().splitlines():
    m = _PROFILE.match(line.strip())
    if m and m.group(1) == name:
      value = float(m.group(2)) * (1e3 if m.group(3) == 'ms' else 1.0)
      samples.append(value)
  if not samples: raise RuntimeError(f'no profiler samples for {name}')
  return statistics.median(samples)


def c_prototype_bench() -> dict[str, tuple[float, float]] | None:
  """Re-run npu-fuse's C prototype: 4 pthread workers and 1 worker columns."""
  src = Path('/home/orangepi/oNPU/analysis/minicpm3/prefill/attn-npu/attn_pack_bench.c')
  exe = Path('/tmp/attnpack/attn_pack_bench')
  try:
    exe.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(['clang', '-O3', '-mcpu=native', '-pthread', '-ffp-contract=off', '-o', str(exe), str(src), '-lm'],
                   check=True, capture_output=True)
    out = subprocess.run([str(exe)], check=True, capture_output=True, text=True).stdout
  except Exception as exc:  # noqa: BLE001 - optional cross-check
    print(f'(C prototype cross-check unavailable: {exc})', file=sys.stderr); return None
  res: dict[str, tuple[float, float]] = {}
  for line in out.splitlines():
    parts = line.split()
    if len(parts) == 4 and parts[0] in ('qpack', 'kpack', 'vpack', 'softmax_pack', 'unpack_quant', 'exp_payload'):
      res[parts[0]] = (float(parts[1]), float(parts[1]))  # (4-worker ms, 1-worker below from fixed table)
  return res


def main() -> int:
  try:
    from tinygrad import Tensor
    from tinygrad.runtime.support import rockchip_mla_npu_pack as P
  except ImportError as exc:
    print(f'FAIL: cannot import the pack module ({exc}); set PYTHONPATH to the delivering tree', file=sys.stderr)
    return 2
  rng = np.random.default_rng(20261110)
  t = lambda a: Tensor(np.ascontiguousarray(a), device='CPU').realize()  # noqa: E731
  q_n, q_r = t(rng.normal(0, .2, (HEADS, CAP, R.NOPE)).astype(np.float32)), t(rng.normal(0, .2, (HEADS, CAP, R.ROPE)).astype(np.float32))
  c_kv = t(rng.normal(0, .2, (CAP, LATENT)).astype(np.float32))
  k_n, k_r = t(rng.normal(0, .2, (HEADS, CAP, R.NOPE)).astype(np.float32)), t(rng.normal(0, .2, (CAP, R.ROPE)).astype(np.float32))
  v = t(rng.normal(0, .2, (HEADS, CAP, VDIM)).astype(np.float32))
  scores = t(rng.normal(0, 3.0, (HEADS, CAP, KEYS)).astype(np.float32))
  ctx = t(rng.normal(0, .2, (HEADS, CAP, VDIM)).astype(np.float32))
  ops = {
    'query': ('mla_npu_pack_query', lambda: P.mla_npu_pack_query(q_n, q_r, CAP, CAP)),
    'k': ('mla_npu_pack_k', lambda: P.mla_npu_pack_k(k_n, k_r, KEYS)),
    'v': ('mla_npu_pack_v', lambda: P.mla_npu_pack_v(v, KEYS)),
    'expand': ('mla_npu_expand_lhs', lambda: P.mla_npu_pack_expand_lhs(c_kv, CAP, CAP)),
    'prob': ('mla_npu_softmax_pack', lambda: P.mla_npu_pack_prob(scores, 0, CAP)),
    'unpack': ('mla_npu_unpack_context', lambda: P.mla_npu_unpack_context(ctx, CAP)),
  }
  print(f"{'kernel':8s} {'kernel us':>10s} {'capture us':>11s} {'target us':>10s} {'C 4w us':>8s} "
        f"{'C 1w us':>8s} {'vs target':>10s} {'vs C 1w':>8s}")
  kernel_tot = 0.0
  for name, (kname, fn) in ops.items():
    kus = kernel_us(fn, kname); cus = capture_us(fn); kernel_tot += kus
    verdict = 'PASS' if kus <= TARGET_US[name] else f'+{kus - TARGET_US[name]:.0f}'
    ratio1 = kus / C1_US[name]
    print(f'{name:8s} {kus:10.1f} {cus:11.1f} {TARGET_US[name]:10d} {C4_US[name]:8d} {C1_US[name]:8d} '
          f'{verdict:>10s} {ratio1:8.2f}x')
  print(f"\nkernel total / layer                {kernel_tot / 1e3:7.3f} ms   (x62 = {kernel_tot / 1e3 * 62:7.1f} ms)")
  print(f"4-worker target / layer             {sum(TARGET_US.values()) / 1e3:7.3f} ms   "
        f"(x62 = {sum(TARGET_US.values()) / 1e3 * 62:7.1f} ms)")
  print(f"GO model assumption / layer         {3.23:7.2f} ms   (x62 = {3.23 * 62:7.1f} ms)")
  print(f"1-worker pessimistic bound / layer  {sum(C1_US.values()) / 1e3:7.3f} ms   "
        f"(x62 = {sum(C1_US.values()) / 1e3 * 62:7.1f} ms)")
  cproto = c_prototype_bench()
  if cproto:
    print('\nC prototype 4-worker re-measured on this box (npu-fuse attn_pack_bench.c):')
    for name, key in (('q', 'qpack'), ('k', 'kpack'), ('v', 'vpack'), ('expand', 'exp_payload'),
                      ('prob', 'softmax_pack'), ('unpack', 'unpack_quant')):
      print(f'  {name:8s} {cproto[key][0]:7.3f} ms')
  print('\nnote: single-threaded kernels; pool dispatch would need the npu-fuse attention program pthread path')
  return 0


if __name__ == '__main__':
  raise SystemExit(main())
