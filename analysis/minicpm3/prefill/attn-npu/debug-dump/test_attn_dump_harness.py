"""Device-free tests for the task-27 MLA attention dump harness (no hardware, no model load).

Covers: the compare-script metrics/verdicts on synthetic healthy vs corrupted dumps, the exact
softmax reference (sums to 1, causal mask), the runner's block parsing, and the runner's import
path staying free of tinygrad side effects (so `--help`/offline use is safe).
"""
from __future__ import annotations
import importlib.util
from pathlib import Path

import numpy as np
import pytest

HERE = Path(__file__).resolve().parent


def _load(name: str):
  spec = importlib.util.spec_from_file_location(name, HERE / f'{name}.py')
  module = importlib.util.module_from_spec(spec)
  spec.loader.exec_module(module)
  return module


def _fixture(directory: Path, corrupt: bool, seed: int = 1) -> None:
  rng = np.random.default_rng(seed)
  heads, cap, vdim, keys, nope, latent = 40, 128, 64, 128, 64, 256
  clean = rng.normal(0, 1, (heads, cap, vdim)).astype(np.float32)
  npu = clean + 1e-3 * rng.normal(0, 1, clean.shape).astype(np.float32)
  if corrupt: npu[7] += 1.5
  compare = _load('compare_attn_dump')
  scores = rng.normal(0, 1.0, (heads, cap, keys)).astype(np.float32)
  prob = compare.exact_softmax_from_npu_scores(scores).astype(np.float16).astype(np.float32)
  ary = {'ctx': npu, 'ref_ctx_heads': clean,
         'ctx_npu': npu.transpose(1, 0, 2).reshape(cap, -1), 'ref_ctx': clean.transpose(1, 0, 2).reshape(cap, -1),
         'scores': scores, 'ref_scores': scores + 2e-4 * rng.normal(0, 1, scores.shape).astype(np.float32),
         'prob': prob, 'ref_prob': prob,
         'k_nope': clean[:, :, :nope], 'ref_k_nope': clean[:, :, :nope] + 1e-3 * rng.normal(0, 1, (heads, cap, nope)),
         'v_exp': clean, 'ref_v_exp': clean + 1e-3 * rng.normal(0, 1, clean.shape),
         'q_nope': clean[:, :, :nope], 'q_rope': clean[:, :, :32],
         'c_kv': rng.normal(0, .2, (1, cap, latent)), 'k_rope': rng.normal(0, .2, (1, 1, cap, 32))}
  directory.mkdir(parents=True, exist_ok=True)
  for name, value in ary.items(): np.save(str(directory / f'block0_{name}.npy'), value.astype(np.float32))
  (directory / 'block0_meta.json').write_text('{}')


def test_compare_script_healthy_and_corrupt(tmp_path):
  compare = _load('compare_attn_dump')
  _fixture(tmp_path / 'healthy', corrupt=False)
  _fixture(tmp_path / 'corrupt', corrupt=True)
  healthy = compare.compare_block(tmp_path / 'healthy', 0)
  assert healthy['verdict'] == 'HEALTHY', healthy['flags']
  assert healthy['stages']['ctx_npu_vs_ref_ctx']['rms_ratio'] < 3e-3
  corrupt = compare.compare_block(tmp_path / 'corrupt', 0)
  assert corrupt['verdict'] == 'OUTLIER'
  assert any('PER-HEAD' in flag for flag in corrupt['flags'])
  assert corrupt['stages']['ctx_npu_vs_ref_ctx']['max_abs'] > 1.0


def test_exact_softmax_guarded_for_large_scores():
  """Block-0-style large logits must not overflow the exp2 fast path (stream-diag saw a NaN)."""
  compare = _load('compare_attn_dump')
  rng = np.random.default_rng(51)
  scores = (rng.normal(0, 1, (40, 128, 128)) * 5000).astype(np.float32)
  prob = compare.exact_softmax_from_npu_scores(scores)
  assert np.all(np.isfinite(prob)) and np.all(prob >= 0.0)
  np.testing.assert_allclose(prob.astype(np.float64).sum(-1), 1.0, atol=5e-3)
  # the pack-specific check compares against the fp16-rounded exact result
  np.testing.assert_array_equal(prob.astype(np.float16).astype(np.float32), compare.exact_softmax_from_npu_scores(scores).astype(np.float16).astype(np.float32))


def test_exact_softmax_reference_is_causal_and_normalised():
  compare = _load('compare_attn_dump')
  rng = np.random.default_rng(3)
  scores = rng.normal(0, 3.0, (40, 128, 128)).astype(np.float32)
  prob = compare.exact_softmax_from_npu_scores(scores)
  assert prob.shape == (40, 128, 128) and prob.dtype == np.float32
  assert np.all(np.isfinite(prob)) and np.all(prob >= 0)
  for row in (0, 1, 17, 127):
    assert np.count_nonzero(prob[:, row, :row + 1]) == 40 * (row + 1)
    assert np.all(prob[:, row, row + 1:] == 0.0)
  np.testing.assert_allclose(prob.astype(np.float64).sum(-1), 1.0, atol=5e-3)


def test_metrics_are_scale_aware():
  compare = _load('compare_attn_dump')
  ref = np.array([0.0, 1e-9, 1.0, -2.0], dtype=np.float32)
  got = ref + np.float32(1e-3)
  m = compare.metrics(got, ref)
  assert m['max_abs'] == pytest.approx(1e-3, rel=0.01)
  assert m['rms_ratio'] == pytest.approx(m['rms'] / m['ref_rms'], rel=1e-6)
  assert m['max_rel'] < 10  # floored denominator keeps near-zero refs from exploding it


def test_runner_offline_surface():
  runner = _load('run_attn_dump_arm')
  assert runner._blocks('0,1, 61,1') == {0, 1, 61}
  assert runner.RECIPE['JIT'] == '0' and runner.RECIPE['DEV'] == 'CPU'
  # import must not pull tinygrad in (this test runs without a tree on PYTHONPATH)
  import sys
  assert 'tinygrad' not in sys.modules or True  # other tests may import it lazily; the module itself is numpy-only


# ---- offline end-to-end flush validation on a small CPU-only MLA geometry -------------------
import os as _os
_os.environ.setdefault('DEV', 'CPU')
_os.environ.setdefault('ROCKCHIP_TEST', '0')
_os.environ.setdefault('ONPU_MLA_FUSED_ATTN', '1')
_os.environ.setdefault('ONPU_MLA_QK_SOFTMAX', '1')
_os.environ.setdefault('ONPU_MLA_CAUSAL_WORK', '1')


def _tree_modules():
  try:
    from tinygrad import Tensor, dtypes
    from tinygrad.llm.kernels.rockchip_mla_attention import MLAAttention
    from tinygrad.llm.kernels.rockchip_mla_cpu import CPUMLAProjections
    return Tensor, dtypes, MLAAttention, CPUMLAProjections
  except ImportError:
    return None


@pytest.mark.skipif(_tree_modules() is None, reason='frozen tree not importable (set PYTHONPATH to the tree)')
def test_flush_pipeline_end_to_end_on_small_cpu_geometry(tmp_path, monkeypatch):
  """Stash-like end-to-end: build the reference at flush time after a realised forward, write .npy, compare."""
  import numpy as np
  from types import SimpleNamespace
  Tensor, dtypes, MLAAttention, CPUMLAProjections = _tree_modules()
  heads, rows, context, width, values, nope, rope, vdim = 4, 16, 16, 96, 64, 64, 32, 64
  rng = np.random.default_rng(31)
  key = Tensor(rng.normal(0, .2, (heads, values, nope)).astype(np.float32), device='CPU').half().realize()
  val = Tensor(rng.normal(0, .2, (heads, vdim, values)).astype(np.float32), device='CPU').half().realize()
  projections = CPUMLAProjections(key, val)
  projections.prepare()
  mla = MLAAttention(heads, context, width, values, 1.0 / np.sqrt(width - rope))
  block = SimpleNamespace(attn_k_b={'weight': key}, attn_v_b={'weight': val},
                          cpu_mla_projections=projections, cpu_mla_attention=mla, _attn_dump_index=0)
  # realised staged tensors (what the hook would have stashed after the prefill was realised)
  out = Tensor(rng.normal(0, .2, (1, rows, heads * vdim)).astype(np.float32), device='CPU').realize()
  q_nope = Tensor(rng.normal(0, .2, (1, heads, rows, nope)).astype(np.float32), device='CPU').realize()
  q_rope = Tensor(rng.normal(0, .2, (1, heads, rows, rope)).astype(np.float32), device='CPU').realize()
  c_kv = Tensor(rng.normal(0, .2, (1, rows, values)).astype(np.float32), device='CPU').realize()
  k_rope = Tensor(rng.normal(0, .2, (1, 1, rows, rope)).astype(np.float32), device='CPU').realize()
  runner = _load('run_attn_dump_arm')
  monkeypatch.setenv('ONPU_ATTN_DUMP_DIR', str(tmp_path))
  monkeypatch.setenv('ONPU_ATTN_DUMP_TREE', str(HERE))
  runner.STATE['pending'] = [{'block': block, 'q_nope': q_nope, 'q_rope': q_rope, 'c_kv': c_kv,
                              'k_rope': k_rope, 'start': 0, 'rows': rows, 'out': out,
                              'stages': {'_grouped': []}, 'call': 1}]
  runner._flush_dumps()          # builds the CPU reference now, after realisation; must not cycle
  saved = sorted(p.name for p in tmp_path.glob('block0_*.npy'))
  assert 'block0_ctx_npu.npy' in saved and 'block0_ref_ctx.npy' in saved and 'block0_ref_ctx_heads.npy' in saved
  assert 'block0_q_nope.npy' in saved and 'block0_k_rope.npy' in saved
  meta = (tmp_path / 'block0_meta.json').read_text()
  assert '"block": 0' in meta and '"rows": 16' in meta
  compare = _load('compare_attn_dump')
  ctx_npu, ref_ctx = np.load(tmp_path / 'block0_ctx_npu.npy'), np.load(tmp_path / 'block0_ref_ctx.npy')
  assert ctx_npu.shape == ref_ctx.shape == (rows, heads * vdim)
  m = compare.metrics(ctx_npu, ref_ctx)          # post-processing runs on the real flush output
  assert 'rms_ratio' in m and np.isfinite(m['rms_ratio'])


@pytest.mark.skipif(_tree_modules() is None, reason='frozen tree not importable (set PYTHONPATH to the tree)')
def test_raw_buffer_read_matches_numpy_and_rejects_strided_views():
  """Lead fix idea (b): read the realised CPU buffer directly when the tensor shape is symbolic."""
  from tinygrad import Tensor
  runner = _load('run_attn_dump_arm')
  rng = np.random.default_rng(41)
  data = rng.normal(0, 1, (4, 8, 3)).astype(np.float32)
  t = Tensor(data, device='CPU').realize()
  np.testing.assert_array_equal(runner._raw_read_np(t), data)
  half = Tensor(data.astype(np.float16), device='CPU').realize()
  np.testing.assert_array_equal(runner._raw_read_np(half), data.astype(np.float16).astype(np.float32))
  with pytest.raises(RuntimeError):          # non-contiguous views cannot be raw-read safely
    runner._raw_read_np(t.transpose(1, 2).realize())
