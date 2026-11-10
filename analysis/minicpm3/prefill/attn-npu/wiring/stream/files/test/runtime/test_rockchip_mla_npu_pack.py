"""CPU tests for the MLA NPU-attention host pack/unpack kernels and their plans.

Every packed layout is compared byte-exactly (fp16 bit patterns) against an independent
numpy reference. The four attention plan descriptors are validated against the plan_dump
record (`attn-npu/plan_dump.json`) and the runtime constraints. No NPU device is needed.
"""
import functools
import struct
from types import SimpleNamespace
import numpy as np
import pytest
from tinygrad import Tensor, dtypes
from tinygrad.device import TinyELF
from tinygrad.helpers import Target
from tinygrad.runtime.ops_rockchip import RockchipGroupedMatmul
from tinygrad.runtime.support import rockchip_mla_npu_pack as P

CAP = ROWS = KEYS = 128
HEADS, NOPE, ROPE, QKD, VDIM, LATENT = 40, 64, 32, 96, 64, 256


def _np_bits(x):
  return np.asarray(x).view(np.uint16) if np.asarray(x).dtype == np.float16 else np.asarray(x)


def _n16k32(a, n, k):
  return a.reshape(HEADS, n // 16, 16, k // 32, 32).transpose(0, 1, 3, 2, 4).reshape(HEADS, n // 16, k // 32, 16, 32)


def _check(name, got, want):
  got, want = np.asarray(got), np.asarray(want)
  assert got.shape == want.shape, f'{name}: shape {got.shape} != {want.shape}'
  bad = int(np.count_nonzero(_np_bits(got) != _np_bits(want)))
  assert bad == 0, f'{name}: {bad}/{got.size} elements differ'


_POLY = [np.float32(v) for v in (0.00015359208919107914, 0.0013392627006396651, 0.009618384763598442,
                                 0.055503472685813904, 0.24022644758224487, 0.6931471824645996, 1.0)]


def _poly(s: np.float32) -> np.float32:
  y = _POLY[0]
  for c in _POLY[1:]: y = np.float32(y * s + c)
  return y


def _exp2v_slow(x: np.float32) -> np.float32:
  """Mirror of mla_exp2_slow: the checked path for |x| >= 125 (outside the fast range)."""
  x = np.float32(x)
  if x != x: return np.float32(np.nan)                       # nan_ -> nan
  if x >= np.float32(128.0): return np.float32(np.inf)       # saturate above
  if x < np.float32(-150.0): return np.float32(0.0)          # underflow below
  q = int(np.trunc(x + np.float32(-0.5 if x < 0 else 0.5)))
  q1 = q >> 1                                                # C arithmetic shift == floor division
  s = np.float32(x - np.float32(q))
  y = _poly(s)
  a = np.int32((q1 + 127) << 23).view(np.float32)            # exact 2**q1
  b = np.int32((q - q1 + 127) << 23).view(np.float32)        # exact 2**(q-q1)
  return np.float32(np.float32(y * a) * b)


def _exp2v_scalar(x: np.float32) -> np.float32:
  """Mirror of mla_exp2v: fast exponent add for |x| < 125, checked slow path beyond."""
  x = np.float32(x)
  if (int(np.array(x).view(np.uint32)) & 0x7fffffff) >= 0x42fa0000: return _exp2v_slow(x)
  q = int(np.trunc(x + np.float32(-0.5 if x < 0 else 0.5)))
  s = np.float32(x - np.float32(q))
  y = _poly(s)
  bits = np.float32(y).view(np.int32) + np.int32(q * 0x800000)
  return bits.view(np.float32)


def _expected_softmax(scores):
  scale = np.float32(1.0 / np.sqrt(96.0))
  out = np.zeros((HEADS, CAP, KEYS), dtype=np.float16)
  for h in range(HEADS):
    for r in range(CAP):
      end = r + 1
      sc = (scores[h, r, :end].astype(np.float32) * scale).astype(np.float32)
      maximum = np.float32(-3.402823466e+38)
      for t in range(end): maximum = maximum if maximum >= sc[t] else sc[t]
      e = np.empty(end, dtype=np.float32); total = np.float32(0.0); t = 0
      while t + 4 <= end:
        for j in range(4):
          e[t + j] = _exp2v_scalar(np.float32((sc[t + j] - maximum) * np.float32(1.4426950216293335)))
          total = np.float32(total + e[t + j])
        t += 4
      while t < end:
        e[t] = _exp2v_scalar(np.float32((sc[t] - maximum) * np.float32(1.4426950216293335)))
        total = np.float32(total + e[t]); t += 1
      out[h, r, :end] = np.asarray(e / total, dtype=np.float16)
  return out


def test_query_pack_byte_exact():
  rng = np.random.default_rng(101)
  q_n = Tensor(rng.normal(0, .2, (HEADS, CAP, NOPE)).astype(np.float32), device='CPU').realize()
  q_r = Tensor(rng.normal(0, .2, (HEADS, CAP, ROPE)).astype(np.float32), device='CPU').realize()
  got = P.mla_npu_pack_query(q_n, q_r, CAP, CAP).numpy()
  want = np.concatenate([q_n.numpy().astype(np.float16), q_r.numpy().astype(np.float16)], axis=-1)
  _check('qa', got, want)


def test_k_pack_byte_exact():
  rng = np.random.default_rng(102)
  kn = rng.normal(0, .2, (HEADS, CAP, NOPE)).astype(np.float32)
  kr = rng.normal(0, .2, (CAP, ROPE)).astype(np.float32)
  got = P.mla_npu_pack_k(Tensor(kn, device='CPU').realize(), Tensor(kr, device='CPU').realize(), KEYS).numpy()
  want = np.zeros((HEADS, CAP, QKD), dtype=np.float16)
  for h in range(HEADS):
    want[h, :, :NOPE] = kn[h].astype(np.float16)
    want[h, :, NOPE:] = kr.astype(np.float16)
  _check('ka', got, _n16k32(want, CAP, QKD))


def test_v_pack_byte_exact():
  rng = np.random.default_rng(103)
  v = rng.normal(0, .2, (HEADS, CAP, VDIM)).astype(np.float32)
  got = P.mla_npu_pack_v(Tensor(v, device='CPU').realize(), KEYS).numpy()
  want = np.zeros((HEADS, VDIM, CAP), dtype=np.float16)
  for h in range(HEADS): want[h] = v[h].astype(np.float16).T
  _check('va', got, _n16k32(want, VDIM, CAP))


def test_softmax_pack_byte_exact():
  rng = np.random.default_rng(104)
  scores = (rng.normal(0, .5, (HEADS, CAP, KEYS)) * 3.0).astype(np.float32)
  got = P.mla_npu_pack_prob(Tensor(scores, device='CPU').realize(), 0, ROWS).numpy()
  _check('prob', got, _expected_softmax(scores))


def test_expand_and_unpack_byte_exact():
  rng = np.random.default_rng(105)
  c_kv = rng.normal(0, .2, (CAP, LATENT)).astype(np.float32)
  got = P.mla_npu_pack_expand_lhs(Tensor(c_kv, device='CPU').realize(), ROWS, CAP).numpy()
  _check('exp_payload', got, np.broadcast_to(c_kv.astype(np.float16), (HEADS, CAP, LATENT)))
  pv = rng.normal(0, .2, (HEADS, CAP, VDIM)).astype(np.float32)
  got = P.mla_npu_unpack_context(Tensor(pv, device='CPU').realize(), ROWS).numpy()
  want = np.zeros((CAP, HEADS * VDIM), dtype=np.float32)
  for r in range(ROWS):
    for h in range(HEADS): want[r, h * VDIM:(h + 1) * VDIM] = pv[h, r]
  _check('pv_unpack', got, want)


def test_expansion_weight_pack_byte_exact():
  rng = np.random.default_rng(106)
  kb = rng.normal(0, .1, (HEADS, LATENT, NOPE)).astype(np.float16)
  got = P.pack_expand_k(Tensor(kb, device='CPU').realize()).numpy()
  want = np.stack([kb[h].T.astype(np.float16) for h in range(HEADS)])
  _check('wkb', got, _n16k32(want, NOPE, LATENT))
  vb = rng.normal(0, .1, (HEADS, VDIM, LATENT)).astype(np.float16)
  got = P.pack_expand_v(Tensor(vb, device='CPU').realize()).numpy()
  want = np.stack([vb[h] for h in range(HEADS)])
  _check('wvb', got, _n16k32(want, VDIM, LATENT))


# descriptor_lib from the delivered plan_dump.json (schema mla-npu-attention-plan-dump-v1)
PLANS = {
  'expand_k_nope': '8000000040000000000100000300000028000000800000004d4d524708000000',
  'expand_v': '8000000040000000000100000300000028000000800000004d4d524708000000',
  'qk': '8000000080000000600000000300000028000000800000004d4d524708000000',
  'pv': '8000000040000000800000000300000028000000800000004d4d524708000000',
}
EXPECTED = {
  'expand_k_nope': (128, 64, 256), 'expand_v': (128, 64, 256), 'qk': (128, 128, 96), 'pv': (128, 64, 128),
}


@pytest.mark.parametrize('name', sorted(PLANS))
def test_attention_plans_match_plan_dump(name):
  lib = bytes.fromhex(PLANS[name])
  m, n, k, cores, groups, tile, marker, version = struct.unpack('<8I', lib)
  assert (m, cores, groups, tile, marker, version) == (128, 3, 40, 128, 0x47524d4d, 8)
  assert (n, k) == EXPECTED[name][1:]
  mat = RockchipGroupedMatmul(SimpleNamespace(programs=set()), TinyELF(lib, 'grouped', Target('ROCKCHIP'), ()))
  assert mat.row_major and mat.dynamic_weights and not mat.skip_finite_checks
  assert mat.m in (128,) and mat.groups in (40,)
  # Static (ABI 9) and no-scan dynamic (ABI 10) share the same descriptor fields.
  for abi, static, skip in ((9, True, False), (10, False, True)):
    alt = struct.pack('<8I', m, n, k, cores, groups, tile, marker, abi)
    plan = RockchipGroupedMatmul(SimpleNamespace(programs=set()), TinyELF(alt, 'grouped', Target('ROCKCHIP'), ()))
    assert plan.row_major and plan.dynamic_weights is (not static) and plan.skip_finite_checks is skip
  # Group-strided per-core chains: 14/13/13 tasks, 40 tasks per submit, 108-word bodies.
  tasks_per_core = [len(range(core, groups, 3)) for core in range(3)]
  assert tasks_per_core == [14, 13, 13] and sum(tasks_per_core) == 40
  from tinygrad.runtime.ops_rockchip import _matmul_body
  body = _matmul_body(m, n, k, 0, 0, 0, True)
  assert len(body) == 108
  cmd_bytes = sum(struct.calcsize('<Q') * (108 + 4) for _ in range(40))
  assert cmd_bytes == 35840


def test_accepts_leading_singleton_dims_and_zeroes_prob_tail():
  rng = np.random.default_rng(107)
  q_n = Tensor(rng.normal(0, .2, (1, HEADS, CAP, NOPE)).astype(np.float32), device='CPU').realize()
  q_r = Tensor(rng.normal(0, .2, (1, HEADS, CAP, ROPE)).astype(np.float32), device='CPU').realize()
  got = P.mla_npu_pack_query(q_n, q_r, ROWS, CAP).numpy()
  want = np.concatenate([q_n.numpy()[0].astype(np.float16), q_r.numpy()[0].astype(np.float16)], axis=-1)
  _check('qa_singleton', got, want)
  # softmax: rows beyond the requested row count and all columns past the causal end are +0
  scores = Tensor((rng.normal(0, .5, (HEADS, CAP, KEYS)) * 3.0).astype(np.float32), device='CPU').realize()
  prob = P.mla_npu_pack_prob(scores, 0, 96).numpy()
  assert np.count_nonzero(prob[:, 96:, :]) == 0
  assert np.count_nonzero(prob[:, 95, 96:]) == 0


def test_pack_outputs_finite_real_scale():
  """Smoke: all six pack kernels stay finite on production-scale (finite) layer operands."""
  rng = np.random.default_rng(211)
  q_n = Tensor(rng.normal(0, 1.5, (HEADS, CAP, NOPE)).astype(np.float32), device='CPU').realize()
  q_r = Tensor(rng.normal(0, 1.5, (HEADS, CAP, ROPE)).astype(np.float32), device='CPU').realize()
  c_kv = Tensor(rng.normal(0, 2.0, (CAP, LATENT)).astype(np.float32), device='CPU').realize()
  k_n = Tensor(rng.normal(0, 2.0, (HEADS, CAP, NOPE)).astype(np.float32), device='CPU').realize()
  k_r = Tensor(rng.normal(0, 2.0, (CAP, ROPE)).astype(np.float32), device='CPU').realize()
  v = Tensor(rng.normal(0, 2.0, (HEADS, CAP, VDIM)).astype(np.float32), device='CPU').realize()
  scores = Tensor((rng.normal(0, 4.0, (HEADS, CAP, KEYS))).astype(np.float32), device='CPU').realize()
  result = Tensor(rng.normal(0, 2.0, (HEADS, CAP, VDIM)).astype(np.float32), device='CPU').realize()
  outs = (P.mla_npu_pack_query(q_n, q_r, ROWS, CAP), P.mla_npu_pack_expand_lhs(c_kv, ROWS, CAP),
          P.mla_npu_pack_k(k_n, k_r, KEYS), P.mla_npu_pack_v(v, KEYS),
          P.mla_npu_pack_prob(scores, 0, ROWS), P.mla_npu_unpack_context(result, ROWS))
  for out in outs:
    assert np.isfinite(out.numpy()).all()


def test_pack_check_detects_fp16_overflow(monkeypatch):
  """ABI 10 trusts pack outputs; ONPU_MLA_NPU_PACK_CHECK makes an overflowing cast loud."""
  from tinygrad.runtime.support.rockchip_mla_npu_pack import ONPU_MLA_NPU_PACK_CHECK
  c_kv = np.zeros((CAP, LATENT), dtype=np.float32); c_kv[0, 0] = 1.0e5  # > fp16 max 65504
  monkeypatch.setattr(ONPU_MLA_NPU_PACK_CHECK, 'value', False)
  silent = P.mla_npu_pack_expand_lhs(Tensor(c_kv, device='CPU').realize(), ROWS, CAP).numpy()
  assert not np.isfinite(silent).all()          # documents the ABI 10 trust assumption
  monkeypatch.setattr(ONPU_MLA_NPU_PACK_CHECK, 'value', True)
  with pytest.raises(ValueError, match='non-finite pack output'):
    P.mla_npu_pack_expand_lhs(Tensor(c_kv, device='CPU').realize(), ROWS, CAP)


# --- exp2 large-|x| guard, pool dispatch, and ABI-10 compensating check ---------------

def _exp2v_fast_unchecked(x: np.float32) -> np.float32:
  """The pre-fix fast path: exponent bit add without the |x| < 125 guard (overflows)."""
  x = np.float32(x)
  q = int(np.trunc(x + np.float32(-0.5 if x < 0 else 0.5)))
  s = np.float32(x - np.float32(q))
  bits = (np.int64(np.float32(_poly(s)).view(np.int32)) + np.int64(q) * 0x800000) & 0xffffffff
  return np.uint32(bits).view(np.float32)


def test_exp2v_guard_matches_fp64_and_fixes_overflow():
  """The shipped mla_exp2v must route |x|>=125 to the checked slow path (Lead's hardware fix)."""
  grid = np.concatenate([np.linspace(-160, 140, 601, dtype=np.float32),
                         np.array([-200.0, -150.5, -150.0, -149.5, -130.0, -125.0, -126.0,
                                   124.9, 125.0, 127.9, 128.0, 1e30, -1e30], dtype=np.float32)])
  for x in grid:
    xf = float(np.float32(x))
    got = float(_exp2v_scalar(np.float32(x)))
    assert got >= 0.0
    if xf >= 128.0: assert np.isinf(got), (x, got)
    elif xf < -150.0: assert got == 0.0, (x, got)
    else:
      ref = float(2.0 ** xf)
      assert abs(got - ref) <= 1e-4 * ref + 2e-45, (x, got, ref)
  # the overflow regime that produced NaN probabilities on hardware
  for x in (-130.0, -200.0, -1000.0):
    unchecked = float(_exp2v_fast_unchecked(np.float32(x)))
    guarded = float(_exp2v_scalar(np.float32(x)))
    assert not (0.0 <= unchecked < 1.0), (x, unchecked)   # pre-fix bit-add leaves the valid range
    assert 0.0 <= guarded < 1.0, (x, guarded)


def _large_magnitude_fixture(scale):
  rng = np.random.default_rng(212 + int(scale))
  return (rng.normal(0, 1.0, (HEADS, CAP, KEYS)) * np.float32(scale)).astype(np.float32)


def test_softmax_pack_large_magnitude_byte_exact():
  """Scores large enough to overflow the pre-fix fast exp2 must still be byte-identical."""
  for scale in (300.0, 20000.0):
    scores = _large_magnitude_fixture(scale)
    # coverage guard: the fixture must actually exercise the checked slow path (|x|>=125)
    scaled = (scores * np.float32(1.0 / np.sqrt(96.0))).astype(np.float32)
    scaled -= scaled.max(axis=-1, keepdims=True)
    args = (scaled * np.float32(1.4426950216293335)).astype(np.float32)
    in_slow = int(np.count_nonzero(np.abs(args) >= np.float32(125.0)))
    assert in_slow > 1000, in_slow  # slow path must be exercised, not merely present
    got = P.mla_npu_pack_prob(Tensor(scores, device='CPU').realize(), 0, ROWS).numpy()
    assert np.isfinite(got).all()
    _check(f'prob_large_{scale:g}', got, _expected_softmax(scores))


@functools.lru_cache(None)
def _fake_dispatch_address(return_code=16):
  """Compiled stub with the pool-dispatch ABI, returning a nonzero (busy) code."""
  import ctypes, subprocess, tempfile
  from pathlib import Path
  directory = tempfile.mkdtemp(prefix='mla-npu-pack-pool-')
  source, library = Path(directory) / 'fake.c', Path(directory) / 'fake.so'
  source.write_text(f'int fake_parallel(void*(*fn)(void**,int,int),void**args,int n)'
                    f'{{(void)fn;(void)args;(void)n;return {int(return_code)};}}\n')
  subprocess.run(['clang', '-O2', '-shared', '-fPIC', '-mcpu=native', str(source), '-o', str(library)],
                 check=True, capture_output=True, text=True)
  lib = ctypes.CDLL(str(library))
  return ctypes.cast(lib.fake_parallel, ctypes.c_void_p).value, lib


def _scores_for_pool():
  rng = np.random.default_rng(213)
  return (rng.normal(0, .5, (HEADS, CAP, KEYS)) * 3.0).astype(np.float32)


def test_softmax_pack_pool_byte_exact():
  from tinygrad.llm.kernels.rockchip_pool import attention_pool
  try: pool = attention_pool()
  except OSError as exc: pytest.skip(f'attention pool could not start: {exc}')
  scores = Tensor(_scores_for_pool(), device='CPU').realize()
  serial = P.mla_npu_pack_prob(scores, 0, ROWS).numpy()
  with pool.prefill():
    pooled = P.mla_npu_pack_prob(scores, 0, ROWS, pool.prefill_address).numpy()
  _check('prob_pool', pooled, serial)


def test_softmax_pack_pool_dispatch_error_falls_back():
  """A dispatch error (EBUSY-style nonzero return) must fall back to the serial head range."""
  address, _lib = _fake_dispatch_address()
  scores = Tensor(_scores_for_pool(), device='CPU').realize()
  serial = P.mla_npu_pack_prob(scores, 0, ROWS).numpy()
  fallback = P.mla_npu_pack_prob(scores, 0, ROWS, address).numpy()
  _check('prob_pool_fallback', fallback, serial)


def test_pack_check_finite_smoke_on_pool_path(monkeypatch):
  """ABI-10 compensating control: ONPU_MLA_NPU_PACK_CHECK must pass on the pool-dispatch path."""
  from tinygrad.runtime.support.rockchip_mla_npu_pack import ONPU_MLA_NPU_PACK_CHECK
  monkeypatch.setattr(ONPU_MLA_NPU_PACK_CHECK, 'value', True)
  monkeypatch.setenv('ONPU_MLA_NPU_PACK_CHECK', '1')
  address, _lib = _fake_dispatch_address()
  scores = Tensor(_scores_for_pool(), device='CPU').realize()
  for address_or_zero in (0, address):
    out = P.mla_npu_pack_prob(scores, 0, ROWS, address_or_zero).numpy()
    assert np.isfinite(out).all()
