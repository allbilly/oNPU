#!/usr/bin/env python3
"""Independent byte-exact verification of stream-diag's MLA NPU-attention pack module.

CPU-only, no NPU: compares every destination tensor produced by
`tinygrad.runtime.support.rockchip_mla_npu_pack` against the independent numpy
reference in `mla_pack_reference.py` (itself byte-checked against npu-fuse's C
prototype dumps by `reference_selfcheck.py`), and checks the integration contract:
CPU device, realized tensor, dtype/shape, contiguous C-order, deterministic output.

Run against the delivering tree:
  DEV=CPU PYTHONPATH=/home/orangepi/tg-exp-mlaproj python3 verify_mla_npu_pack.py
or as a test:  python -m pytest test_mla_npu_pack_exact.py -q
"""
from __future__ import annotations
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import mla_pack_reference as R

HEADS, CAP, KEYS = R.HEADS, R.CAPACITY, R.PAD
VDIM, LATENT = R.VDIM, R.LATENT
F16, F32 = R.F16, np.float32


def _tensor(a: np.ndarray):
  from tinygrad import Tensor
  return Tensor(np.ascontiguousarray(a), device='CPU').realize()


def _as_np(t) -> np.ndarray:
  a = t.numpy()
  return np.asarray(a)


def _bytes(t) -> bytes: return _as_np(t).tobytes()


def _contract(name: str, t, shape: tuple[int, ...], dt) -> np.ndarray:
  """Check the integration contract and return a C-order numpy view of the data.

  The pack kernels are lazy tinygrad CPU programs (as in the graph capture);
  `realize()` runs the produced kernel exactly like the replay would.
  """
  from tinygrad import dtypes
  t = t.realize()
  errs = []
  if t.device != 'CPU': errs.append(f'device={t.device}')
  if not getattr(t.uop, 'is_realized', False): errs.append('not realized')
  if t.dtype is not dt: errs.append(f'dtype={t.dtype}')
  if tuple(t.shape) != shape: errs.append(f'shape={tuple(t.shape)} expected {shape}')
  a = _as_np(t) if not errs else None
  if a is not None and a.flags.c_contiguous is False: errs.append('numpy view not C-contiguous')
  if errs:
    print(f'{name:30s} CONTRACT FAIL: {"; ".join(errs)}'); return np.zeros(shape, dtype=np.float64)
  return np.ascontiguousarray(a)


def inputs():
  """Deterministic production-geometry inputs (realistic magnitudes)."""
  rng = np.random.default_rng(20261110)
  return {
    'q_nope': rng.normal(0, .2, (HEADS, CAP, R.NOPE)).astype(F32),
    'q_rope': rng.normal(0, .2, (HEADS, CAP, R.ROPE)).astype(F32),
    'c_kv': rng.normal(0, .2, (CAP, LATENT)).astype(F32),
    'k_nope': rng.normal(0, .2, (HEADS, CAP, R.NOPE)).astype(F32),
    'k_rope': rng.normal(0, .2, (CAP, R.ROPE)).astype(F32),
    'v': rng.normal(0, .2, (HEADS, CAP, VDIM)).astype(F32),
    'scores': rng.normal(0, 3.0, (HEADS, CAP, KEYS)).astype(F32),
    'ctx': rng.normal(0, .2, (HEADS, CAP, VDIM)).astype(F32),
  }


def checks(module) -> list[tuple[str, str, int, int]]:
  """Return (name, status, elements, bad) rows; status PASS/FAIL."""
  from tinygrad import dtypes
  x = inputs()
  rows: list[tuple[str, str, int, int]] = []

  def compare(name: str, got, want: np.ndarray) -> None:
    got = np.asarray(got).reshape(-1); want = want.reshape(-1)
    if want.dtype == F16 and got.dtype == F16: bad = int(np.count_nonzero(got.view(np.uint16) != want.view(np.uint16)))
    elif want.dtype == F32 and got.dtype == F32: bad = int(np.count_nonzero(got.view(np.uint32) != want.view(np.uint32)))
    elif want.dtype == np.int8: bad = int(np.count_nonzero(got.astype(np.int8) != want))
    else: bad = -1
    rows.append((name, 'PASS' if bad == 0 else 'FAIL', got.size, bad))

  t_qn, t_qr = _tensor(x['q_nope']), _tensor(x['q_rope'])
  qa = _contract('query', module.mla_npu_pack_query(t_qn, t_qr, CAP, CAP), (HEADS, CAP, R.QKD), dtypes.half)
  compare('query (row-major LHS)', qa, R.pack_query(x['q_nope'], x['q_rope']))

  exp = _contract('expand_lhs', module.mla_npu_pack_expand_lhs(_tensor(x['c_kv']), CAP, CAP),
                  (HEADS, CAP, LATENT), dtypes.half)
  compare('expand_lhs (40x replicate)', exp, R.pack_expand_lhs(x['c_kv']))

  ka = _contract('k', module.mla_npu_pack_k(_tensor(x['k_nope']), _tensor(x['k_rope']), KEYS),
                 (HEADS, KEYS // 16, R.QKD // 32, 16, 32), dtypes.half)
  compare('k (QK RHS N16K32)', ka, R.pack_k(x['k_nope'], x['k_rope']))

  va = _contract('v', module.mla_npu_pack_v(_tensor(x['v']), KEYS),
                 (HEADS, VDIM // 16, KEYS // 32, 16, 32), dtypes.half)
  compare('v (PV RHS N16K32)', va, R.pack_v(x['v']))

  prob = _contract('prob', module.mla_npu_pack_prob(_tensor(x['scores']), 0, CAP),
                   (HEADS, CAP, KEYS), dtypes.half)
  compare('prob (exact-order softmax)', prob, R.softmax_prob(x['scores'], 0, CAP))

  out = _contract('unpack', module.mla_npu_unpack_context(_tensor(x['ctx']), CAP),
                  (CAP, HEADS * VDIM), dtypes.float)
  compare('unpack (token-major f32)', out, R.unpack_context(x['ctx']))

  # determinism: 3 repeated calls must be bit-identical
  repeats = [
    ('query', module.mla_npu_pack_query(t_qn, t_qr, CAP, CAP)),
    ('k', module.mla_npu_pack_k(_tensor(x['k_nope']), _tensor(x['k_rope']), KEYS)),
    ('v', module.mla_npu_pack_v(_tensor(x['v']), KEYS)),
    ('prob', module.mla_npu_pack_prob(_tensor(x['scores']), 0, CAP)),
    ('unpack', module.mla_npu_unpack_context(_tensor(x['ctx']), CAP)),
    ('expand_lhs', module.mla_npu_pack_expand_lhs(_tensor(x['c_kv']), CAP, CAP)),
  ]
  for name, first in repeats:
    same = all(_bytes(first) == _bytes(module_fn()) for module_fn in _repeat_fns(module, name, x))
    rows.append((f'deterministic (3x) [{name}]', 'PASS' if same else 'FAIL', 1, 0 if same else 1))
  return rows


def _repeat_fns(module, name: str, x):
  if name == 'query':
    return [lambda: module.mla_npu_pack_query(_tensor(x['q_nope']), _tensor(x['q_rope']), CAP, CAP)]
  if name == 'k': return [lambda: module.mla_npu_pack_k(_tensor(x['k_nope']), _tensor(x['k_rope']), KEYS)]
  if name == 'v': return [lambda: module.mla_npu_pack_v(_tensor(x['v']), KEYS)]
  if name == 'prob': return [lambda: module.mla_npu_pack_prob(_tensor(x['scores']), 0, CAP)]
  if name == 'unpack': return [lambda: module.mla_npu_unpack_context(_tensor(x['ctx']), CAP)]
  if name == 'expand_lhs': return [lambda: module.mla_npu_pack_expand_lhs(_tensor(x['c_kv']), CAP, CAP)]
  raise KeyError(name)


def main() -> int:
  try:
    from tinygrad.runtime.support import rockchip_mla_npu_pack as module
  except ImportError as exc:
    print(f'FAIL: cannot import the pack module ({exc}); set PYTHONPATH to the delivering tree', file=sys.stderr)
    return 2
  rows = checks(module)
  width = max(len(r[0]) for r in rows) + 2
  for name, status, elements, bad in rows:
    print(f'{name:{width}s} {status:4s} elements={elements:7d} bad={bad}')
  failed = [r for r in rows if r[1] != 'PASS']
  print()
  if failed: print(f'FAILED: {len(failed)} check(s)'); return 1
  print('PASS: pack module is byte-exact vs the independent numpy reference')
  return 0


if __name__ == '__main__':
  raise SystemExit(main())
