#!/usr/bin/env python3
"""Independent self-check of `mla_pack_reference` against npu-fuse's C prototype dumps.

CPU-only. Rebuild the prototype dumps (clang -O3 -ffp-contract=off) from
`attn-npu/attn_pack_bench_check.c --check`, then recompute every destination
buffer from the source dumps with the numpy reference and compare raw bytes.
This proves the reference is an independent ground truth before it is used to
verify stream-diag's module.

Usage: python3 reference_selfcheck.py [checkout_dir]
Default checkout: /tmp/attnpack/checkout (created by build_prototype.sh).
"""
from __future__ import annotations
import subprocess
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import mla_pack_reference as R

HEADS, CAP, PAD, QKD = R.HEADS, R.CAPACITY, R.PAD, R.QKD


def load(d: Path, name: str, dt) -> np.ndarray: return np.fromfile(d / name, dtype=dt)


def main() -> int:
  d = Path(sys.argv[1] if len(sys.argv) > 1 else '/tmp/attnpack/checkout')
  if not d.exists():
    print(f'missing checkout dir {d}; run build_prototype.sh first', file=sys.stderr)
    return 2
  fails: list[str] = []

  def check(name: str, got: np.ndarray, want: np.ndarray) -> None:
    got = np.asarray(got).reshape(-1); want = np.asarray(want).reshape(-1)
    if got.size != want.size:
      fails.append(f'{name}: size {got.size} != {want.size}'); print(f'{name:26s} SIZE MISMATCH'); return
    if want.dtype == np.float16: bad = int(np.count_nonzero(got.astype(np.float16).view(np.uint16) != want.view(np.uint16)))
    elif want.dtype == np.int8: bad = int(np.count_nonzero(got.astype(np.int8) != want))
    elif want.dtype == np.float32: bad = int(np.count_nonzero(got.astype(np.float32).view(np.uint32) != want.view(np.uint32)))
    else: bad = int(np.count_nonzero(got != want))
    print(f'{name:26s} {"OK" if bad == 0 else "MISMATCH":10s} elements={got.size} bad={bad}')
    if bad: fails.append(f'{name}: {bad} elements')

  def quantize_rows(rows: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Prototype's fused unpack+quant (exact shipped per-row dynamic INT8 contract)."""
    codes = np.zeros(rows.shape, dtype=np.int8); scales = np.zeros(rows.shape[0], dtype=np.float32)
    for r in range(rows.shape[0]):
      largest = np.float32(np.max(np.abs(rows[r])))
      scale = np.float32(largest / np.float32(127.0))
      if scale < np.float32(1e-8): scale = np.float32(1e-8)
      inv = np.float32(np.float32(1.0) / scale)
      q = np.trunc(rows[r] * inv + np.where(rows[r] * inv < 0, np.float32(-0.5), np.float32(0.5))).astype(np.int32)
      codes[r] = np.clip(q, -127, 127).astype(np.int8); scales[r] = scale
    return codes, scales

  q_nope = load(d, 'q_nope.f32', '<f4').reshape(HEADS, CAP, R.NOPE)
  q_rope = load(d, 'q_rope.f32', '<f4').reshape(HEADS, CAP, R.ROPE)
  check('query (row-major LHS)', load(d, 'qa.f16', '<f2'), R.pack_query(q_nope, q_rope))

  kn = load(d, 'knope.f32', '<f4').reshape(CAP, HEADS, R.NOPE).transpose(1, 0, 2)
  kr = load(d, 'krope.f32', '<f4').reshape(CAP, R.ROPE)
  check('k (QK RHS N16K32)', load(d, 'ka.f16', '<f2'), R.pack_k(kn, kr))

  v = load(d, 'v.f32', '<f4').reshape(CAP, HEADS, R.VDIM).transpose(1, 0, 2)
  check('v (PV RHS N16K32)', load(d, 'va.f16', '<f2'), R.pack_v(v))

  cache = load(d, 'cache.f32', '<f4').reshape(CAP, 288)
  check('expand_lhs (c_kv x40)', load(d, 'exp_payload.f16', '<f2'), R.pack_expand_lhs(cache[:, :R.LATENT]))

  scores = load(d, 'scores.f32', '<f4').reshape(HEADS, CAP, PAD)
  check('prob (exact-order softmax)', load(d, 'prob.f16', '<f2'), R.softmax_prob(scores, 0, CAP))

  pv = load(d, 'pv.f32', '<f4').reshape(HEADS, CAP, R.VDIM)
  token_major = R.unpack_context(pv)
  codes, scales = quantize_rows(token_major)
  check('unpack+quant codes', codes, load(d, 'quant.i8', np.int8).reshape(CAP, HEADS * R.VDIM))
  check('unpack+quant scales', scales, load(d, 'quant_scale.f32', '<f4'))
  print()
  if fails:
    print('FAILED:', fails); return 1
  print('REFERENCE SELF-CHECK PASS (byte-exact vs the C prototype dumps)')
  return 0


if __name__ == '__main__':
  raise SystemExit(main())
