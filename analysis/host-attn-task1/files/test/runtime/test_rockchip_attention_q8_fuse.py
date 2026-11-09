"""Bit-exactness of the fused attention -> INT8 activation quantise (ONPU_CPU_ATTN_FUSE_Q8).

The decode attention kernel can emit, as a second phase, exactly the payload + row scale
that `rockchip_int8.quantize(attention_out)` would produce. That removes one launch
(`rockchip_quantize`) plus the FP32 intermediate copy from every layer. These tests pin:

  1. payload bytes and scale are IDENTICAL to the current two-kernel chain, for even, odd
     and tiny prefix lengths (the odd tail and the initial context are the risky cases);
  2. the consumer (`npu_from_quantized`) produces the same projection output as the
     generic `packed_int8_matmul` path for the same weights/payload (with the INT8 matmul
     mocked, since no NPU is allowed here);
  3. `install_attention_q8` installs the hooks only for the supported decode geometry.

No NPU and no hardware benchmarks are used.
"""
import ctypes, unittest
from types import SimpleNamespace
from unittest import mock
import numpy as np
from tinygrad import Tensor, dtypes
from tinygrad.device import Device, TinyELF
from tinygrad.helpers import Context
from tinygrad.llm.kernels import rockchip_cpu as rcpu
from tinygrad.llm.kernels import rockchip_int8 as rint8
from tinygrad.llm.kernels.rockchip_cpu import _cpu_attention, _renderer
from tinygrad.llm.kernels.rockchip_int8 import RockchipInt8Linear, npu_from_quantized, packed_int8_matmul, quantize

HEADS, KV, DIM, CONTEXT = 32, 2, 128, 512
# Single-threaded stand-in for the worker pool: runs all four head slices in order.
FAKE_POOL = 'int pool4(void(*fn)(void**,int,int),void**a,int t){for(int w=0;w<4;w++)fn(a,t,w);return 0;}'
_KEEP: list = []


def pool_address() -> int:
  renderer = _renderer()
  program = Device['CPU'].runtime(TinyELF(renderer.compiler.compile_cached(FAKE_POOL), 'pool4_q8', renderer.target, ()))
  _KEEP.append(program)
  return ctypes.cast(program.fxn, ctypes.c_void_p).value


class TestAttentionQ8Fuse(unittest.TestCase):
  @classmethod
  def setUpClass(cls):
    cls.pool = pool_address()
    rng = np.random.default_rng(20261118)
    cls.q = Tensor(rng.normal(0, .8, (1, HEADS, 1, DIM)).astype(np.float32), device='CPU').realize()
    cls.cache = Tensor(rng.normal(0, .5, (2, 1, KV, CONTEXT, DIM)).astype(np.float16), device='CPU').realize()

  def chain(self, ctx: int):
    """The shipped chain: attention -> (fp32 output) -> quantize."""
    with Context(ONPU_CPU_DECODE_POOL=1):
      attn = _cpu_attention(self.q, self.cache, ctx, True, pool=self.pool, fast_softmax=True)
      attn.realize()
      payload, scale = quantize(attn.reshape(1, HEADS*DIM), HEADS*DIM)
      Tensor.realize(payload, scale)
    return payload, scale

  def fused(self, ctx: int):
    with Context(ONPU_CPU_DECODE_POOL=1):
      payload, scale = _cpu_attention(self.q, self.cache, ctx, True, pool=self.pool, fast_softmax=True, quantize=True)
      Tensor.realize(payload, scale)
    return payload, scale

  def test_fused_payload_and_scale_are_bit_exact(self):
    for ctx in (1, 2, 7, 8, 63, 64, 160, 191, 192, 511, 512):
      ref_payload, ref_scale = self.chain(ctx)
      payload, scale = self.fused(ctx)
      # The payload is a raw buffer: a 64-byte header (scale) followed by int8 codes.
      np.testing.assert_array_equal(ref_payload.numpy().view(np.uint8), payload.numpy().view(np.uint8),
                                    err_msg=f'payload differs at ctx={ctx}')
      np.testing.assert_array_equal(ref_scale.numpy(), scale.numpy(), err_msg=f'scale differs at ctx={ctx}')

  def test_fused_q8_is_bit_exact_with_qk_pair_enabled(self):
    """Both default-off micro-wins must compose: paired QK loop + quantise epilogue."""
    for ctx in (7, 160, 192):
      rcpu._decode_head_slice.cache_clear(); rcpu._attention.cache_clear()
      with Context(ONPU_CPU_DECODE_POOL=1, ONPU_CPU_ATTN_QK_PAIR=0):
        attn = _cpu_attention(self.q, self.cache, ctx, True, pool=self.pool, fast_softmax=True)
        attn.realize()
        ref_payload, ref_scale = quantize(attn.reshape(1, HEADS*DIM), HEADS*DIM)
        Tensor.realize(ref_payload, ref_scale)
      rcpu._decode_head_slice.cache_clear(); rcpu._attention.cache_clear()
      with Context(ONPU_CPU_DECODE_POOL=1, ONPU_CPU_ATTN_QK_PAIR=1):
        payload, scale = _cpu_attention(self.q, self.cache, ctx, True, pool=self.pool, fast_softmax=True, quantize=True)
        Tensor.realize(payload, scale)
      np.testing.assert_array_equal(ref_payload.numpy().view(np.uint8), payload.numpy().view(np.uint8),
                                    err_msg=f'payload differs with qk-pair at ctx={ctx}')
      np.testing.assert_array_equal(ref_scale.numpy(), scale.numpy(), err_msg=f'scale differs with qk-pair at ctx={ctx}')

  def _fake_layer(self):
    layer = object.__new__(RockchipInt8Linear)
    layer.shared_projection = None
    layer.k_parts = ()
    layer._grouped_chunks = ()
    layer.input_scale = None
    layer.columns = layer.depth = 4096
    layer.tile_columns = layer.decode_tile_columns = 24576
    layer.bias = None
    # INT8 packed weight tile as `packed_int8_matmul` validates it; the matmul itself is mocked.
    weight = SimpleNamespace(device='ROCKCHIP', dtype=dtypes.int8, ndim=4, shape=(128, 128, 32, 32))
    layer.packed = [weight]
    layer.scales = [Tensor(np.full(4096, 0.001, dtype=np.float32), device='CPU').realize()]
    return layer

  def test_npu_from_quantized_matches_generic_path(self):
    layer = self._fake_layer()
    rng = np.random.default_rng(7)
    dense = Tensor(rng.normal(0, 1.3, (1, 4096)).astype(np.float32), device='CPU').realize()

    def fake_raw(payload, weight, rows, columns, column_offset=0, **kwargs):
      # Deterministic INT8-matmul stand-in: the NPU is not allowed here.
      codes = payload.numpy().view(np.uint8)[64:].view(np.int8).astype(np.int32)
      return Tensor(codes.reshape(rows, columns), device='CPU').realize()

    payload, scale = quantize(dense, 4096)
    Tensor.realize(payload, scale)
    with mock.patch.object(rint8, 'raw_int8_matmul', fake_raw):
      generic = packed_int8_matmul(dense, layer.packed[0], layer.scales[0], 4096)
      generic.realize()
      fused = npu_from_quantized(layer, payload, scale, batch=1, tokens=1)
      fused.realize()
    # npu_from_quantized returns the projection in the attention-output shape (1,1,4096);
    # packed_int8_matmul returns the flat (1,4096) row that npu() reshapes.
    np.testing.assert_array_equal(generic.numpy(), fused.numpy().reshape(1, 4096))

  def test_install_gate(self):
    from tinygrad.llm.model import TransformerBlock
    from tinygrad.llm.kernels.rockchip import install_attention_q8

    def block(**over):
      layer = self._fake_layer()
      layer.npu_from_quantized = None
      config = SimpleNamespace(n_heads=32, head_dim=128, attn_head_gate=False, attn_output_gate=False,
                               sliding_window=None, attn_logit_softcap=0.0)
      values = {'config': config, 'attn_output': layer, 'decode_attention': object()}
      values.update(over)
      blk = object.__new__(TransformerBlock)
      for name, value in values.items(): setattr(blk, name, value)
      return blk

    ok = block()
    self.assertTrue(install_attention_q8(ok, ok.config, pool=1, cpu_fast_softmax=True))
    self.assertTrue(callable(ok.decode_attention_quant))
    self.assertTrue(callable(ok.attn_output.npu_from_quantized))

    # every unrelated condition must keep the generic path
    for name, blk in (
        ('no decoder attention hook', block(decode_attention=None)),
        ('output gate', block(config=SimpleNamespace(n_heads=32, head_dim=128, attn_head_gate=False, attn_output_gate=True,
                                                     sliding_window=None, attn_logit_softcap=0.0))),
        ('head gate', block(config=SimpleNamespace(n_heads=32, head_dim=128, attn_head_gate=True, attn_output_gate=False,
                                                   sliding_window=None, attn_logit_softcap=0.0))),
        ('not an int8 output layer', block(attn_output=SimpleNamespace())),
    ):
      self.assertFalse(install_attention_q8(blk, blk.config, pool=1, cpu_fast_softmax=True), name)


if __name__ == '__main__':
  unittest.main()
