"""MiniCPM3 prefill: memoized INT8 activation quantize for projections that share an input.

`MLATransformerBlock._attention` calls `attn_q_a(x)` and `attn_kv_a_mqa(x)` on the SAME
normalized hidden state, and both INT8 linears quantize it with the same
k = padded_depth(2560) = 2560. Per 64-row prefill tile that is two byte-identical quantize
launches (payload + activation scales) plus two identical CPU->NPU payload uploads. The
`ONPU_PREFILL_QUANT_REUSE` memo shares them for one forward pass.

Every assertion here is bit-exact against the un-memoized path; the memo cannot change a
value because the second consumer reads exactly the bytes the first consumer produced.
"""
import numpy as np
import pytest
from tinygrad import Tensor, dtypes
from tinygrad.helpers import Context, round_up
from tinygrad.llm.kernels import rockchip_int8
from tinygrad.llm.kernels.rockchip_int8 import quantize, clear_quantize_reuse, _reuse_key, _quantize_reuse
from tinygrad.llm.kernels.rockchip_padding import capacity_input

HIDDEN = 2560          # minicpm3.embedding_length
ROWS = 128             # prefill prompt rows
TILE = 64              # prefill row tile for k>2048
K = 2560
_FLAG = dict(ONPU_PREFILL_QUANT_REUSE=1)
_OFF = dict(ONPU_PREFILL_QUANT_REUSE=0)


def _hidden(seed=5):
  return Tensor(np.random.default_rng(seed).normal(0, .3, (1, ROWS, HIDDEN)).astype(np.float32),
                device='CPU').realize()


def _projection_part(x, start, depth=HIDDEN, tile=TILE):
  """Exactly what RockchipInt8Linear.raw_projection does before quantize()."""
  dense = capacity_input(x).reshape(-1, depth)
  return dense[start:start+tile]


def test_shared_projection_views_have_equal_keys():
  """The whole win depends on the two layers' independently built views colliding."""
  x = _hidden()
  with Context(**_FLAG):
    first = _reuse_key(_projection_part(x, 0), K, False)
    second = _reuse_key(_projection_part(x, 0), K, False)
    other_tile = _reuse_key(_projection_part(x, TILE), K, False)
    other_buffer = _reuse_key(_projection_part(_hidden(6), 0), K, False)
  assert first is not None
  assert first == second, 'identical views of one buffer must share a key'
  assert first != other_tile, 'different row tiles must not share a key'
  assert first != other_buffer, 'different buffers must not share a key'
  # the k/padded and sdk layout both separate payload layouts
  assert first != _reuse_key(_projection_part(x, 0), K, True)


def test_memo_returns_one_payload_and_is_bit_exact():
  x = _hidden()
  reference = {}
  with Context(**_OFF):
    for start in (0, TILE):
      payload, scales = quantize(_projection_part(x, start), K)
      reference[start] = (payload.realize().numpy().copy(), scales.realize().numpy().copy())
  with Context(**_FLAG):
    clear_quantize_reuse()
    for start in (0, TILE):
      first = quantize(_projection_part(x, start), K)
      second = quantize(_projection_part(x, start), K)
      # the memo hands back the same graph nodes: one quantize launch for both consumers
      assert first[0].uop is second[0].uop and first[1].uop is second[1].uop
      payload, scales = first[0].realize().numpy(), first[1].realize().numpy()
      assert np.array_equal(payload, reference[start][0]), f'tile {start} payload differs'
      assert np.array_equal(scales, reference[start][1], equal_nan=True), f'tile {start} scales differ'
    assert len(_quantize_reuse) == 2


def test_memo_is_off_by_default_and_cleared_per_forward():
  x = _hidden()
  with Context(**_OFF):
    clear_quantize_reuse()
    a = quantize(_projection_part(x, 0), K)
    b = quantize(_projection_part(x, 0), K)
    assert a[0].uop is not b[0].uop, 'flag off must keep two independent quantize launches'
    assert len(_quantize_reuse) == 0
  with Context(**_FLAG):
    clear_quantize_reuse()
    quantize(_projection_part(x, 0), K)
    assert len(_quantize_reuse) == 1
    clear_quantize_reuse()
    assert len(_quantize_reuse) == 0 and len(rockchip_int8._payload_upload_reuse) == 0


@pytest.mark.parametrize('kind', ['typical', 'zeros', 'nonfinite'])
def test_memoized_payload_matches_for_edge_inputs(kind):
  rng = np.random.default_rng(11)
  if kind == 'typical': values = rng.normal(0, .3, (1, ROWS, HIDDEN)).astype(np.float32)
  elif kind == 'zeros': values = np.zeros((1, ROWS, HIDDEN), np.float32)
  else:
    values = rng.normal(0, .3, (1, ROWS, HIDDEN)).astype(np.float32)
    values[0, 3, 7] = np.inf
    values[0, 70, 11] = np.nan
  x = Tensor(values, device='CPU').realize()
  with Context(**_OFF):
    reference = [(quantize(_projection_part(x, start), K)[0].realize().numpy(),
                  quantize(_projection_part(x, start), K)[1].realize().numpy()) for start in (0, TILE)]
  with Context(**_FLAG):
    clear_quantize_reuse()
    for index, start in enumerate((0, TILE)):
      payload, scales = quantize(_projection_part(x, start), K)
      payload, scales = payload.realize().numpy(), scales.realize().numpy()
      assert np.array_equal(payload, reference[index][0], equal_nan=True)
      assert np.array_equal(scales, reference[index][1], equal_nan=True)


def test_memo_does_not_alias_distinct_data_with_the_same_shape():
  """Two different activations of the same geometry must never share a payload."""
  x1, x2 = _hidden(21), _hidden(22)
  with Context(**_FLAG):
    clear_quantize_reuse()
    p1 = quantize(_projection_part(x1, 0), K)[0].realize().numpy()
    p2 = quantize(_projection_part(x2, 0), K)[0].realize().numpy()
  assert not np.array_equal(p1, p2), 'distinct activations must produce distinct payloads'
  assert len(_quantize_reuse) == 2


def test_two_mla_projections_on_one_hidden_state_share_one_quantize(monkeypatch):
  """The real prefill path: q_a and kv_a on the same x must produce bit-identical outputs
  with one quantize launch instead of two, and one memo entry per row tile."""
  from tinygrad import nn
  from tinygrad.llm.kernels.rockchip_int8 import RockchipInt8Linear
  with monkeypatch.context() as patch:
    patch.setattr('tinygrad.runtime.ops_rockchip.int8_weight_device', lambda n: 'CPU')
    rng = np.random.default_rng(31)
    hidden = Tensor(rng.normal(0, .3, (1, ROWS, HIDDEN)).astype(np.float32), device='CPU').realize()
    x = Tensor(np.random.default_rng(32).normal(0, .3, (1, ROWS, HIDDEN)).astype(np.float32),
               device='CPU').realize()
    layers = []
    for columns in (768, 288):
      source = nn.Linear(HIDDEN, columns, bias=False)
      source.weight = Tensor(rng.uniform(-1, 1, (columns, HIDDEN)).astype(np.float32), device='CPU').realize()
      layer = RockchipInt8Linear(source, 'on', 'on', 24384)
      layer.phase = 'prefill'
      layer.prepare()
      layers.append(layer)

    def fake_raw(payload, weight, rows, columns, column_offset=0, **kwargs):
      k = weight.shape[1]*32
      codes = payload.numpy()[round_up(rows*4, 64):].view(np.int8).reshape(rows, k).astype(np.int32)
      packed = weight.numpy().transpose(0, 2, 1, 3).reshape(-1, k).astype(np.int32)
      width = round_up(columns, 32)
      return Tensor((codes @ packed[column_offset:column_offset+width].T).reshape(-1),
                    device='CPU', dtype=dtypes.int32)
    patch.setattr(rockchip_int8, 'raw_int8_matmul', fake_raw)
    launches = {'n': 0}
    original_quantize_program = rockchip_int8._quantize
    def counted(*args, **kwargs):
      launches['n'] += 1
      return original_quantize_program(*args, **kwargs)
    patch.setattr(rockchip_int8, '_quantize', counted)

    outputs = {}
    for flag in (0, 1):
      launches['n'] = 0
      with Context(ONPU_PREFILL_QUANT_REUSE=flag):
        clear_quantize_reuse()
        outputs[flag] = [layer.npu(x).realize().numpy() for layer in layers]
        launches[flag] = launches['n']
    # k=2560 > 2048 -> two 64-row tiles per projection
    assert launches[0] == 4, f'expected 4 quantize launches without the memo, got {launches[0]}'
    assert launches[1] == 2, f'expected 2 quantize launches with the memo, got {launches[1]}'
    for index, columns in enumerate((768, 288)):
      assert outputs[0][index].shape == (1, ROWS, columns)
      assert np.array_equal(outputs[0][index], outputs[1][index], equal_nan=True), \
          f'projection {columns} output changed'
