"""CPU tests for the opt-in phase split of the MLA absorbed projections.

Default OFF (`ONPU_MLA_NPU_PROJECTION_PREFILL` unset): only the CPU projection hooks are
installed and the graph is unchanged.
Flag ON: the grouped NPU hooks own PREFILL, the CPU hooks keep DECODE. The NPU grouped
operations are emulated on CPU (fp16 inputs, fp32 accumulation) so no RKNPU device is
required; every numeric claim about the real grouped path is the same contract the
device implementation provides (x.half() then grouped matmul).
"""
import struct
from types import SimpleNamespace
import numpy as np
import pytest
from tinygrad import Tensor, dtypes
from tinygrad.device import TinyELF
from tinygrad.helpers import Target
from tinygrad.runtime.ops_rockchip import RockchipGroupedMatmul
from tinygrad.llm.kernels import rockchip
from tinygrad.llm.kernels.rockchip import ONPU_MLA_NPU_PROJECTION_PREFILL, resolve_mla_projection_phases
from tinygrad.llm.kernels.rockchip_mla_projections import ONPU_MLA_NPU_PROJECTION_ROW_MAJOR
from tinygrad.llm.kernels.rockchip_mla_cpu import supported as cpu_mla_supported
from tinygrad.llm.kernels.rockchip_mla_projections import MLAProjections
from tinygrad.llm.model import Transformer, TransformerConfig, mla_projection_hook
from unittest.mock import patch

FLAG = ONPU_MLA_NPU_PROJECTION_PREFILL
HEADS, KV_LORA, QK_NOPE, V_HEAD = 2, 64, 64, 64


def build_model():
  config = TransformerConfig(2, 192, 384, HEADS, HEADS, 1e-5, 64, 96, 10000., 32, V_HEAD,
                             max_context=16, q_lora_rank=64, kv_lora_rank=KV_LORA)
  model = Transformer(config)
  rng = np.random.default_rng(2711)
  for block in model.blk:
    block.attn_k_b['weight'] = Tensor(rng.normal(0, .1, (HEADS, KV_LORA, QK_NOPE)).astype(np.float16),
                                      device='CPU').realize()
    block.attn_v_b['weight'] = Tensor(rng.normal(0, .1, (HEADS, V_HEAD, KV_LORA)).astype(np.float16),
                                      device='CPU').realize()
  return model


@pytest.fixture
def emulate_npu(monkeypatch):
  """Emulate the grouped NPU path on CPU: fp16 activations/weights, fp32 accumulation."""
  calls = []

  def grouped(x, weight, columns, cores=3, **kwargs):
    calls.append((tuple(x.shape), kwargs))
    out = x.half().float() @ weight.float().transpose(-1, -2)
    return out[..., :columns]

  monkeypatch.setattr(rockchip, 'pack_grouped_weight', lambda w: w.contiguous().realize())
  monkeypatch.setattr(rockchip, 'grouped_matmul', grouped)
  return calls


def _configure(model, **kwargs):
  params = dict(prefill='off', decode='off', cpu_mla_projections=True, cpu_mla_pack_once=False,
                cpu_mla_decode_pool=False)
  params.update(kwargs)
  return rockchip.configure(model, **params)


@pytest.mark.parametrize('cpu,npu_prefill,npu_decode', [
  (False, False, False), (False, True, False), (True, False, False), (True, False, True)])
def test_phase_resolution_flag_off_is_identity(cpu, npu_prefill, npu_decode, monkeypatch):
  monkeypatch.setattr(FLAG, 'value', False)
  assert resolve_mla_projection_phases(cpu, npu_prefill, npu_decode, 'fp16') == (npu_prefill, npu_decode, False)


def test_phase_resolution_flag_on_requires_cpu_hooks(monkeypatch):
  monkeypatch.setattr(FLAG, 'value', True)
  # No CPU hooks: raw CLI semantics are preserved (no forced split).
  assert resolve_mla_projection_phases(False, False, False, 'fp16') == (False, False, False)
  assert resolve_mla_projection_phases(False, True, False, 'fp16') == (True, False, False)
  # CPU hooks present: prefill moves to the NPU, decode stays on the CPU.
  assert resolve_mla_projection_phases(True, False, False, 'fp16') == (True, False, True)
  # The split is an explicit prefill-only decision.
  with pytest.raises(ValueError): resolve_mla_projection_phases(True, False, True, 'fp16')
  with pytest.raises(ValueError): resolve_mla_projection_phases(True, False, False, 'int8')


def test_flag_off_installs_only_cpu_hooks(emulate_npu, monkeypatch):
  monkeypatch.setattr(FLAG, 'value', False)
  model = build_model()
  placement = _configure(model, cpu_mla_decode_pool=False)
  assert placement['npu_mla_projection_blocks'] == 0
  assert placement['npu_mla_prefill'] is False and placement['npu_mla_decode'] is False
  assert placement['npu_mla_projection_phase_split'] is False
  assert placement['cpu_mla_projection_blocks'] == 2
  assert all(getattr(block, 'npu_mla_projections', None) is None for block in model.blk)
  for block in model.blk:
    # A hook that owns no phase must fall back to the CPU kernel hook.
    block.npu_mla_projections = SimpleNamespace(prefill=False, decode=False, phase='prefill')
    assert mla_projection_hook(block) is block.cpu_mla_projections
    del block.npu_mla_projections
    assert mla_projection_hook(block) is block.cpu_mla_projections


def test_flag_on_installs_prefill_npu_and_decode_cpu(emulate_npu, monkeypatch):
  monkeypatch.setattr(FLAG, 'value', True)
  model = build_model()
  placement = _configure(model)
  assert placement['npu_mla_projection_blocks'] == 2
  assert placement['npu_mla_prefill'] is True and placement['npu_mla_decode'] is False
  assert placement['npu_mla_projection_phase_split'] is True
  assert placement['npu_mla_packed_weight_bytes'] > 0
  assert placement['cpu_mla_projection_blocks'] == 2
  for block in model.blk:
    npu = block.npu_mla_projections
    assert npu.prefill and not npu.decode and npu.phase is None
    npu.phase = 'prefill'
    assert mla_projection_hook(block) is npu
    npu.phase = 'decode'
    assert mla_projection_hook(block) is block.cpu_mla_projections
    npu.phase = None
    assert mla_projection_hook(block) is block.cpu_mla_projections


def test_phase_wrapper_drives_routing_and_resets(emulate_npu, monkeypatch):
  monkeypatch.setattr(FLAG, 'value', True)
  model = build_model()
  observed = []

  def sample(*args, **kwargs):
    observed.append(tuple(mla_projection_hook(block) is getattr(block, 'npu_mla_projections', None)
                          for block in model.blk))
    observed.append(tuple(getattr(getattr(block, 'npu_mla_projections', None), 'phase', None) for block in model.blk))
    if kwargs.get('fail'): raise RuntimeError('test phase reset')

  model.greedy_prefill_jit = sample
  model.greedy_rollout_jit = sample
  _configure(model)
  model.greedy_prefill_jit()
  model.greedy_rollout_jit()
  assert observed[0] == (True, True) and observed[1] == ('prefill', 'prefill')
  assert observed[2] == (False, False) and observed[3] == ('decode', 'decode')
  with pytest.raises(RuntimeError): model.greedy_prefill_jit(fail=True)
  assert all(getattr(block.npu_mla_projections, 'phase', None) is None for block in model.blk)


def test_flag_on_requires_cpu_supported_tables(emulate_npu, monkeypatch):
  monkeypatch.setattr(FLAG, 'value', True)
  model = build_model()
  model.blk[-1].attn_v_b['weight'] = model.blk[-1].attn_v_b['weight'].float()
  with pytest.raises(ValueError): _configure(model)


def test_grouped_projection_matches_fp16_input_contract(emulate_npu):
  rng = np.random.default_rng(88)
  key = Tensor(rng.normal(0, .1, (HEADS, KV_LORA, QK_NOPE)).astype(np.float16), device='CPU').realize()
  value = Tensor(rng.normal(0, .1, (HEADS, V_HEAD, KV_LORA)).astype(np.float16), device='CPU').realize()
  hook = MLAProjections(key, value, prefill=True, decode=False, precision='fp16', projections='both')
  hook.prepare()
  hook.phase = 'prefill'
  for rows in (1, 17, 128):
    x = Tensor(rng.normal(0, .2, (1, HEADS, 128, QK_NOPE)).astype(np.float32), device='CPU').realize()
    actual = hook.query(x[:, :, :rows])
    expected = x.numpy()[:, :, :rows].astype(np.float16).astype(np.float32) @ key.numpy().astype(np.float32).swapaxes(-1, -2)
    # Same fp16-input product; BLAS summation order may differ by ~1 ulp, so compare
    # within fp32 round-off (the fp16 input rounding is orders of magnitude larger).
    np.testing.assert_allclose(actual.numpy(), expected, rtol=1e-5, atol=1e-6)
    # Numeric profile vs the exact FP32 CPU projection (what the decode path keeps).
    reference = x.numpy()[:, :, :rows] @ key.numpy().astype(np.float32).swapaxes(-1, -2)
    scale = max(float(np.abs(reference).max()), 1e-12)
    assert float(np.abs(actual.numpy() - reference).max()) / scale < 2e-3


def test_grouped_projection_numeric_profile_real_shapes(emulate_npu):
  """Synthetic profile at the real MiniCPM3 prefill shapes (40 heads, 128 rows)."""
  rng = np.random.default_rng(4096)
  key = Tensor((rng.normal(0, .05, (40, 256, 64))).astype(np.float16), device='CPU').realize()
  value = Tensor((rng.normal(0, .05, (40, 64, 256))).astype(np.float16), device='CPU').realize()
  hook = MLAProjections(key, value, prefill=True, decode=False, precision='fp16', projections='both')
  hook.prepare()
  hook.phase = 'prefill'
  q = Tensor(rng.normal(0, .2, (1, 40, 128, 64)).astype(np.float32), device='CPU').realize()
  ctx = Tensor(rng.normal(0, .2, (1, 40, 128, 256)).astype(np.float32), device='CPU').realize()
  for x, weight, kind in ((q, key, 'key'), (ctx, value, 'value')):
    actual = (hook.query(x) if kind == 'key' else hook.value(x)).numpy()
    exact = x.numpy() @ weight.numpy().astype(np.float32).swapaxes(-1, -2)
    err = np.abs(actual - exact)
    scale = max(float(np.abs(exact).max()), 1e-12)
    print(f"MLA NPU-fp16 {kind}: max_abs={err.max():.3e} max_rel_to_peak={err.max()/scale:.3e} "
          f"mean_abs={err.mean():.3e} peak={scale:.3f}")
    assert err.max() / scale < 2e-3


def test_row_major_fast_path_is_default_for_mla_shapes(emulate_npu):
  rng = np.random.default_rng(7)
  key = Tensor(rng.normal(0, .1, (HEADS, KV_LORA, QK_NOPE)).astype(np.float16), device='CPU').realize()
  value = Tensor(rng.normal(0, .1, (HEADS, V_HEAD, KV_LORA)).astype(np.float16), device='CPU').realize()
  hook = MLAProjections(key, value, prefill=True, decode=False, precision='fp16', projections='both')
  hook.prepare()
  hook.phase = 'prefill'
  x = Tensor(rng.normal(0, .2, (1, HEADS, 128, QK_NOPE)).astype(np.float32), device='CPU').realize()
  hook.query(x)
  hook.value(x)
  assert len(emulate_npu) == 2
  for shape, kwargs in emulate_npu:
    assert kwargs.get('row_major') is True and kwargs.get('dynamic_weights', False) is False


def test_row_major_fast_path_opt_out(emulate_npu, monkeypatch):
  monkeypatch.setattr(ONPU_MLA_NPU_PROJECTION_ROW_MAJOR, 'value', False)
  rng = np.random.default_rng(8)
  key = Tensor(rng.normal(0, .1, (HEADS, KV_LORA, QK_NOPE)).astype(np.float16), device='CPU').realize()
  value = Tensor(rng.normal(0, .1, (HEADS, V_HEAD, KV_LORA)).astype(np.float16), device='CPU').realize()
  hook = MLAProjections(key, value, prefill=True, decode=False, precision='fp16', projections='both')
  hook.prepare()
  hook.phase = 'prefill'
  hook.query(Tensor(rng.normal(0, .2, (1, HEADS, 128, QK_NOPE)).astype(np.float32), device='CPU').realize())
  assert emulate_npu[-1][1].get('row_major', False) is False


@pytest.mark.parametrize('version,row_major,dynamic', [(9, True, False), (8, True, True), (7, False, True), (1, False, False)])
def test_grouped_matmul_abi_variants(version, row_major, dynamic):
  lib = struct.pack('<8I', 128, 256, 64, 3, 40, 64, 0x47524d4d, version)
  mat = RockchipGroupedMatmul(SimpleNamespace(programs=set()), TinyELF(lib, 'grouped', Target('ROCKCHIP'), ()))
  assert mat.row_major is row_major and mat.dynamic_weights is dynamic
  assert (mat.m, mat.n, mat.k, mat.groups, mat.tile) == (128, 256, 64, 40, 64)
