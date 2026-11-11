"""MiniCPM3 prefill: fold the block-output / attention residual adds into the dequantizers.

`ONPU_PREFILL_RESIDUAL_FUSE=1` registers the CPU prefill part-dequantizers of the INT8
projections and, when the consumer is `h + value*residual_scale`, emits ONE custom kernel
that dequantizes every part in registers, sums them in the reference order, scales and adds
the residual. That removes the `rockchip_dequantize` launches for the ffn_down parts AND the
bandwidth-bound elementwise residual add (profile label CPU:E_28toks2A256029, 35.9 ms / 123
calls) that re-reads their f32 outputs.

Every assertion compares against the REAL reference chain (`dequantize_tiles` + Tensor adds +
`h + value*scale`) bit-exactly via a uint32 view, so +0.0/-0.0 and NaN payload bits must match.
"""
import numpy as np
import pytest
from tinygrad import Tensor, dtypes
from tinygrad.helpers import Context, round_up
from tinygrad.llm.kernels import rockchip_int8
from tinygrad.llm.kernels.rockchip_int8 import (dequantize_tiles, _register_prefill_dequant,
                                                _register_prefill_sum, _walk_registered, try_prefill_residual)

COLUMNS = 2560            # minicpm3.embedding_length = ffn_down output width
PARTS = (4096, 2304)      # ffn_down K parts
SCALE = 1.4/np.sqrt(62)   # minicpm3 residual_scale
_FLAG = dict(ONPU_PREFILL_RESIDUAL_FUSE=1)
_OFF = dict(ONPU_PREFILL_RESIDUAL_FUSE=0)


def _bits(t:Tensor) -> np.ndarray:
  return t.realize().numpy().view(np.uint32)


def _part_inputs(counts, kind='typical', seed=7):
  """(raw_tiles, scale_tiles, weight_scales) for one prefill part at the given row tiles."""
  rng = np.random.default_rng(seed)
  raws, sas = [], []
  for count in counts:
    if kind == 'typical':
      raws.append(Tensor(rng.integers(-2**20, 2**20, (count, COLUMNS)).astype(np.int32), device='CPU').realize())
      sas.append(Tensor(rng.uniform(.005, .02, count).astype(np.float32), device='CPU').realize())
    elif kind == 'zeros':
      raws.append(Tensor(np.zeros((count, COLUMNS), np.int32), device='CPU').realize())
      sas.append(Tensor(np.ones(count, np.float32), device='CPU').realize())
    elif kind == 'nonfinite':
      raw = rng.integers(-2**31, 2**31-1, (count, COLUMNS)).astype(np.int32)
      raw[0, 3] = 0
      raws.append(Tensor(raw, device='CPU').realize())
      sa = np.full(count, 3e30, np.float32)
      sa[0] = np.nan
      sas.append(Tensor(sa, device='CPU').realize())
    else: raise ValueError(kind)
  sw = Tensor(rng.uniform(1e-3, 1e-2, COLUMNS).astype(np.float32), device='CPU').realize()
  return raws, sas, sw


def _reference(hidden, part_inputs, counts, scale):
  parts = [dequantize_tiles(raws, sas, sw, list(counts), COLUMNS) for raws, sas, sw in part_inputs]
  feed = parts[0]
  for part in parts[1:]:feed = feed+part
  return (hidden+feed*scale).realize(), feed, parts


@pytest.mark.parametrize('kind', ['typical', 'zeros', 'nonfinite'])
@pytest.mark.parametrize('counts', [(64, 64), (64, 32)])
def test_fused_residual_add_matches_the_real_chain(counts, kind):
  rows = sum(counts)
  rng = np.random.default_rng(9)
  hidden = Tensor(rng.normal(0, .3, (1, rows, COLUMNS)).astype(np.float32), device='CPU').realize()
  part_inputs = [_part_inputs(counts, kind, seed=10+index) for index in range(len(PARTS))]
  with Context(**_OFF):
    reference, feed_off, _ = _reference(hidden, part_inputs, counts, SCALE)
    reference_bits = _bits(reference)
    assert try_prefill_residual(hidden, feed_off, SCALE) is None, 'flag off must never fold'
  with Context(**_FLAG):
    rockchip_int8._pending_dequant.clear()
    parts = []
    for raws, sas, sw in part_inputs:
      dequant = dequantize_tiles(raws, sas, sw, list(counts), COLUMNS)
      _register_prefill_dequant(dequant, raws, sas, sw, list(counts), COLUMNS)
      parts.append(dequant)
    feed = parts[0]
    for part in parts[1:]:feed = feed+part
    _register_prefill_sum(feed, [_walk_registered(part.uop) for part in parts], COLUMNS, rows)
    fused = try_prefill_residual(hidden, feed, SCALE)
  assert fused is not None, 'registered sum must fold'
  assert fused.shape == reference.shape
  fused_bits = _bits(fused)
  assert np.array_equal(fused_bits, reference_bits), f'{kind} un-equal'
  # NaN rows: compare with equal_nan too so failures report which rows differ
  assert np.array_equal(fused.numpy().reshape(-1), reference.numpy().reshape(-1), equal_nan=True)


def test_single_part_attention_residual_is_folded():
  rows, counts = 128, (64, 64)
  rng = np.random.default_rng(13)
  hidden = Tensor(rng.normal(0, .3, (1, rows, COLUMNS)).astype(np.float32), device='CPU').realize()
  part_inputs = (_part_inputs(counts, 'typical', seed=17),)
  with Context(**_OFF):
    reference, attention, _ = _reference(hidden, part_inputs, counts, SCALE)
    reference_bits = _bits(reference)
  with Context(**_FLAG):
    rockchip_int8._pending_dequant.clear()
    raws, sas, sw = part_inputs[0]
    attention = dequantize_tiles(raws, sas, sw, list(counts), COLUMNS)
    _register_prefill_dequant(attention, raws, sas, sw, list(counts), COLUMNS)
    fused = try_prefill_residual(hidden, attention, SCALE)
  assert fused is not None
  assert np.array_equal(_bits(fused), reference_bits)


def test_fold_requires_a_registration_matching_the_prefill_geometry():
  rows, counts = 128, (64, 64)
  rng = np.random.default_rng(19)
  hidden = Tensor(rng.normal(0, .3, (1, rows, COLUMNS)).astype(np.float32), device='CPU').realize()
  raws, sas, sw = _part_inputs(counts, 'typical', seed=23)
  with Context(**_FLAG):
    rockchip_int8._pending_dequant.clear()
    assert try_prefill_residual(hidden, hidden*1.0, SCALE) is None, 'unregistered value must fall back'
    dequant = dequantize_tiles(raws, sas, sw, list(counts), COLUMNS)
    _register_prefill_dequant(dequant, raws, sas, sw, list(counts), COLUMNS)
    assert try_prefill_residual(hidden[:, :64], dequant, SCALE) is None, 'wrong residual shape must fall back'
    one_row = Tensor(rng.normal(0, .3, (1, 1, COLUMNS)).astype(np.float32), device='CPU').realize()
    assert try_prefill_residual(one_row, dequant, SCALE) is None, 'decode rows are not folded'
    # a plain materialized tensor that was never registered must not fold
    assert try_prefill_residual(hidden, Tensor(hidden.numpy().copy(), device='CPU').realize(), SCALE) is None


def test_split_linear_prefill_path_registers_and_folds(monkeypatch):
  """End-to-end through the real classes: two-part ffn_down, CPU-emulated matmuls."""
  from tinygrad.llm.kernels.rockchip_int8 import RockchipInt8Linear, RockchipInt8SplitLinear
  rows = 128
  rng = np.random.default_rng(29)
  parts = []
  for depth, blocks in ((PARTS[0], 128), (PARTS[1], 72)):
    part = RockchipInt8Linear.__new__(RockchipInt8Linear)
    part.packed = [Tensor.empty(80, blocks, 32, 32, device='CPU', dtype=dtypes.int8)]
    part.scales = [Tensor.ones(COLUMNS, device='CPU')]
    part.depth, part.columns, part.bias, part.input_scale = depth, COLUMNS, None, None
    part.k_parts, part._grouped_chunks, part.decode_packed, part.decode_scales = [], [], [], []
    part.tile_columns, part.decode_tile_columns, part.phase, part.shared_projection = depth, depth, 'prefill', None
    parts.append(part)
  down = RockchipInt8SplitLinear.__new__(RockchipInt8SplitLinear)
  down.parts, down.depth, down.columns, down.bias = parts, sum(PARTS), COLUMNS, None
  down.input_scale, down.phase, down.shared_projection = None, 'prefill', None
  down.grouped_weight, down.grouped_scale, down.grouped_count = None, None, 0
  x = Tensor(rng.normal(0, .3, (1, rows, sum(PARTS))).astype(np.float32), device='CPU').realize()
  hidden = Tensor(rng.normal(0, .3, (1, rows, COLUMNS)).astype(np.float32), device='CPU').realize()
  state = {'n': 0}
  def fake_raw(payload, weight, rows_, columns, column_offset=0, **kwargs):
    state['n'] += 1
    n = round_up(columns, 32)
    return Tensor(np.random.default_rng(state['n']).integers(-2**20, 2**20, rows_*n).astype(np.int32),
                  device='CPU', dtype=dtypes.int32)
  monkeypatch.setattr(rockchip_int8, 'raw_int8_matmul', fake_raw)
  reference = fused = None
  for flag in (0, 1):
    state['n'] = 0
    with Context(ONPU_PREFILL_RESIDUAL_FUSE=flag):
      rockchip_int8._pending_dequant.clear()
      feed = down.npu(x)
      if flag: fused = try_prefill_residual(hidden, feed, SCALE)
      else: reference = (hidden+feed*SCALE).realize()
  assert fused is not None, 'registered two-part prefill output must fold'
  assert np.array_equal(_bits(fused), _bits(reference)), 'fused residual add differs from the real chain'
  # with the flag off nothing may be registered: the graph must be unchanged
  for flag in (0,):
    state['n'] = 0
    with Context(ONPU_PREFILL_RESIDUAL_FUSE=flag):
      rockchip_int8._pending_dequant.clear()
      down.npu(x).realize()
    assert len(rockchip_int8._pending_dequant) == 0, 'flag off must not register anything'
