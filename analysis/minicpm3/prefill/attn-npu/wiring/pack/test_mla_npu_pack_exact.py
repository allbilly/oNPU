"""pytest wrapper: independent byte-exact verification of the MLA NPU-attention packs.

Run against the delivering tree:
  DEV=CPU PYTHONPATH=/home/orangepi/tg-exp-mlaproj python -m pytest test_mla_npu_pack_exact.py -q
Skipped (not failed) when the module is not importable, so it can live outside the tree.
"""
from __future__ import annotations
import sys
from pathlib import Path

import numpy as np
import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import mla_pack_reference as R

try:
  from tinygrad.runtime.support import rockchip_mla_npu_pack as P
  from tinygrad import Tensor, dtypes
  HAVE_MODULE = True
except ImportError:  # pragma: no cover - depends on PYTHONPATH
  HAVE_MODULE = False

pytestmark = pytest.mark.skipif(not HAVE_MODULE, reason='rockchip_mla_npu_pack not importable (set PYTHONPATH)')

CAP = R.CAPACITY
HEADS, KEYS, VDIM, LATENT = R.HEADS, R.PAD, R.VDIM, R.LATENT


def _t(a: np.ndarray) -> Tensor: return Tensor(np.ascontiguousarray(a), device='CPU').realize()


def _bits(t: Tensor) -> np.ndarray:
  t = t.realize()
  a = t.numpy()
  if t.dtype is dtypes.half: return np.asarray(a).view(np.uint16)
  if t.dtype is dtypes.float: return np.asarray(a).view(np.uint32)
  return np.asarray(a)


def _rng(seed: int = 20261110) -> np.random.Generator: return np.random.default_rng(seed)


def test_query_pack_byte_exact():
  rng = _rng()
  q_n = rng.normal(0, .2, (HEADS, CAP, R.NOPE)).astype(np.float32)
  q_r = rng.normal(0, .2, (HEADS, CAP, R.ROPE)).astype(np.float32)
  out = P.mla_npu_pack_query(_t(q_n), _t(q_r), CAP, CAP)
  assert out.shape == (HEADS, CAP, R.QKD) and out.dtype is dtypes.half and out.device == 'CPU'
  np.testing.assert_array_equal(_bits(out), R.pack_query(q_n, q_r).view(np.uint16))


def test_expand_lhs_byte_exact():
  c_kv = _rng(1).normal(0, .2, (CAP, LATENT)).astype(np.float32)
  out = P.mla_npu_pack_expand_lhs(_t(c_kv), CAP, CAP)
  assert out.shape == (HEADS, CAP, LATENT) and out.dtype is dtypes.half
  np.testing.assert_array_equal(_bits(out), R.pack_expand_lhs(c_kv).view(np.uint16))


def test_k_pack_byte_exact():
  rng = _rng(2)
  k_n = rng.normal(0, .2, (HEADS, CAP, R.NOPE)).astype(np.float32)
  k_r = rng.normal(0, .2, (CAP, R.ROPE)).astype(np.float32)
  out = P.mla_npu_pack_k(_t(k_n), _t(k_r), KEYS)
  assert out.shape == (HEADS, KEYS // 16, R.QKD // 32, 16, 32) and out.dtype is dtypes.half
  np.testing.assert_array_equal(_bits(out), R.pack_k(k_n, k_r).view(np.uint16))


def test_v_pack_byte_exact():
  v = _rng(3).normal(0, .2, (HEADS, CAP, VDIM)).astype(np.float32)
  out = P.mla_npu_pack_v(_t(v), KEYS)
  assert out.shape == (HEADS, VDIM // 16, KEYS // 32, 16, 32) and out.dtype is dtypes.half
  np.testing.assert_array_equal(_bits(out), R.pack_v(v).view(np.uint16))


def test_prob_pack_byte_exact_and_masking():
  scores = _rng(4).normal(0, 3.0, (HEADS, CAP, KEYS)).astype(np.float32)
  out = P.mla_npu_pack_prob(_t(scores), 0, CAP)
  assert out.shape == (HEADS, CAP, KEYS) and out.dtype is dtypes.half
  np.testing.assert_array_equal(_bits(out), R.softmax_prob(scores, 0, CAP).view(np.uint16))
  a = np.asarray(out.numpy()).astype(np.float32)
  # causal mask: row r has exactly r+1 non-zero columns and a zero tail
  for r in (0, 1, 17, CAP - 1):
    assert np.count_nonzero(a[:, r, :r + 1]) == HEADS * (r + 1), r
    assert np.all(a[:, r, r + 1:] == 0.0), r
  # rows beyond `rows` are zero
  part = P.mla_npu_pack_prob(_t(scores), 0, 96)
  ap = np.asarray(part.numpy()).astype(np.float32)
  assert np.all(ap[:, 96:] == 0.0)


def test_prob_matches_shipped_arith_for_wide_score_range():
  """The reference mirrors the shipped `mla_qk_softmax_part`; check a wider logit spread too."""
  for scale in (1.0, 6.0, 20.0):
    scores = (_rng(5).normal(0, scale, (HEADS, CAP, KEYS))).astype(np.float32)
    np.testing.assert_array_equal(_bits(P.mla_npu_pack_prob(_t(scores), 0, CAP)),
                                  R.softmax_prob(scores, 0, CAP).view(np.uint16))


def test_unpack_context_byte_exact():
  ctx = _rng(6).normal(0, .2, (HEADS, CAP, VDIM)).astype(np.float32)
  out = P.mla_npu_unpack_context(_t(ctx), CAP)
  assert out.shape == (CAP, HEADS * VDIM) and out.dtype is dtypes.float and out.device == 'CPU'
  np.testing.assert_array_equal(_bits(out), R.unpack_context(ctx).view(np.uint32))
  part = P.mla_npu_unpack_context(_t(ctx), 96)
  assert np.all(np.asarray(part.numpy())[96:] == 0.0)


@pytest.mark.parametrize('call', [
  lambda: P.mla_npu_pack_query(_t(_rng(7).normal(0, .2, (HEADS, CAP, R.NOPE)).astype(np.float32)),
                               _t(_rng(8).normal(0, .2, (HEADS, CAP, R.ROPE)).astype(np.float32)), CAP, CAP),
  lambda: P.mla_npu_pack_expand_lhs(_t(_rng(9).normal(0, .2, (CAP, LATENT)).astype(np.float32)), CAP, CAP),
  lambda: P.mla_npu_pack_k(_t(_rng(10).normal(0, .2, (HEADS, CAP, R.NOPE)).astype(np.float32)),
                           _t(_rng(11).normal(0, .2, (CAP, R.ROPE)).astype(np.float32)), KEYS),
  lambda: P.mla_npu_pack_v(_t(_rng(12).normal(0, .2, (HEADS, CAP, VDIM)).astype(np.float32)), KEYS),
  lambda: P.mla_npu_pack_prob(_t(_rng(13).normal(0, 3.0, (HEADS, CAP, KEYS)).astype(np.float32)), 0, CAP),
  lambda: P.mla_npu_unpack_context(_t(_rng(14).normal(0, .2, (HEADS, CAP, VDIM)).astype(np.float32)), CAP),
])
def test_repeated_calls_are_bit_identical(call):
  first = _bits(call())
  for _ in range(2):
    np.testing.assert_array_equal(_bits(call()), first)


def test_accepts_leading_singleton_dims_like_the_model_views():
  """npu-fuse passes capacity_input() views with leading 1s: (1,H,cap,d) / (1,1,cap,32) / (1,cap,256)."""
  rng = _rng(15)
  q_n = rng.normal(0, .2, (1, HEADS, CAP, R.NOPE)).astype(np.float32)
  q_r = rng.normal(0, .2, (1, HEADS, CAP, R.ROPE)).astype(np.float32)
  out = P.mla_npu_pack_query(_t(q_n), _t(q_r), CAP, CAP)
  np.testing.assert_array_equal(_bits(out), R.pack_query(q_n, q_r).view(np.uint16))
  c_kv = rng.normal(0, .2, (1, CAP, LATENT)).astype(np.float32)
  np.testing.assert_array_equal(_bits(P.mla_npu_pack_expand_lhs(_t(c_kv), CAP, CAP)),
                                R.pack_expand_lhs(c_kv).view(np.uint16))
  k_n = rng.normal(0, .2, (1, HEADS, CAP, R.NOPE)).astype(np.float32)
  k_r = rng.normal(0, .2, (1, 1, CAP, R.ROPE)).astype(np.float32)
  np.testing.assert_array_equal(_bits(P.mla_npu_pack_k(_t(k_n), _t(k_r), KEYS)),
                                R.pack_k(k_n, k_r).view(np.uint16))
  scores = rng.normal(0, 3.0, (1, HEADS, CAP, KEYS)).astype(np.float32)
  np.testing.assert_array_equal(_bits(P.mla_npu_pack_prob(_t(scores), 0, CAP)),
                                R.softmax_prob(np.asarray(scores[0]), 0, CAP).view(np.uint16))
  ctx = rng.normal(0, .2, (1, HEADS, CAP, VDIM)).astype(np.float32)
  np.testing.assert_array_equal(_bits(P.mla_npu_unpack_context(_t(ctx), CAP)),
                                R.unpack_context(ctx, CAP).view(np.uint32))
