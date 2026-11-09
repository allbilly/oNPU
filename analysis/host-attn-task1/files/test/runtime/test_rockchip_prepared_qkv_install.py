"""Placement gate for the prepared QKV graph (ChatGLM3 partial-rotary decode path).

Regression for: `prepared_qkv_blocks == 0` on ChatGLM3-6B even with
`ONPU_DECODE_FUSED_QKV_ROPE=1`. The final predicate of the gate demanded
`isinstance(query_weight,Tensor)` unless the model was a full-rotary prefill model,
which contradicts `decode_rotary`'s own requirement `query_weight is None and
key_weight is None`: ChatGLM3-6B has head_dim=128, rope_dim=64 (partial rotary) and no
Q/K normalization tensors, so the partial-rotary branch could never be installed.
"""
import unittest
from types import SimpleNamespace
import numpy as np
from tinygrad import Tensor, dtypes
from tinygrad.engine.realize import compile_linear
from tinygrad.helpers import Context
from tinygrad.llm.kernels.rockchip import RockchipProjections, install_prepared_qkv
from tinygrad.llm.kernels.rockchip_int8 import RockchipInt8PreparedQKV

# ChatGLM3-6B GGUF geometry: head_count=32, head_count_kv=2, embedding 4096 ->
# head_dim 128, rope.dimension_count=64 (half the head), no attn_q_norm/attn_k_norm.
CHATGLM3 = dict(n_heads=32, n_kv_heads=2, head_dim=128, rope_dim=64, qk_norm=0, max_context=512,
                norm_eps=1e-5, attn_output_gate=False, attn_head_gate=False)


def config(**overrides):
  values = dict(CHATGLM3)
  values.update(overrides)
  return SimpleNamespace(**values)


def qkv_group():
  """A RockchipProjections-shaped group without building real weights."""
  group = object.__new__(RockchipProjections)
  # ChatGLM3 QKV joint: one packed INT8 tile and no bias.
  group.joint = SimpleNamespace(packed=[object()], bias=None)
  return group


def block(*, group=True, norm_weights:bool=False, head_dim:int=128, **attrs):
  values = {'attn_qkv': qkv_group() if group else None}
  if norm_weights:
    weight = Tensor.ones(head_dim, device='CPU')   # never realized: only device/dtype/shape are read
    values.update(attn_q_norm=SimpleNamespace(weight=weight), attn_k_norm=SimpleNamespace(weight=weight))
  values.update(attrs)
  return SimpleNamespace(**values)


def kernel_names(tensor:Tensor) -> list[str]:
  names:list[str] = []
  for call in compile_linear(tensor.schedule_linear()).toposort():
    if call.op.name=='CALL' and call.src[0].op.name=='PROGRAM': names.append(call.src[0].src[0].arg.function_name)
  return names


def lazy_qkv_bias(columns:int=4608) -> Tensor:
  """A weight-only fp16 QKV bias that still needs a gather/cast to become contiguous.

  ChatGLM's bias is `cat(half_split(q_bias), half_split(k_bias), v.clone())` over
  deferred GGUF bytes; this strided fp16 view reproduces the same "materialise on
  `.contiguous()`" behaviour without needing the checkpoint.
  """
  return Tensor(np.zeros((columns, 2), dtype=np.float16), device='CPU')[:, 0]


def install(blk, cfg, *, fused_qkv=True, fused_qkv_without_norm=False, precision='int8'):
  return install_prepared_qkv(blk, cfg, fused_qkv=fused_qkv, fused_qkv_without_norm=fused_qkv_without_norm,
                              precision=precision)


class TestPreparedQKVInstall(unittest.TestCase):
  def test_chatglm3_geometry_installs_partial_rotary_decode(self):
    """The regression: flag on + ChatGLM3 geometry must install 28/28 prepared hooks."""
    prepared = 0
    for _ in range(28):
      blk = block()
      with Context(ONPU_DECODE_FUSED_QKV_ROPE=1):
        installed = install(blk, config())
      self.assertTrue(installed, 'ChatGLM3-shaped block did not install the prepared QKV graph')
      prepared += int(installed)
      hook = blk.prepared_qkv
      self.assertIsInstance(hook, RockchipInt8PreparedQKV)
      self.assertEqual(hook.rope_dim, 64, 'partial rotary width must come from config.rope_dim')
      self.assertTrue(hook.decode, 'decode-only opt-in must be recorded on the hook')
    self.assertEqual(prepared, 28, 'placement.prepared_qkv_blocks must be 28 for ChatGLM3-6B')

  def test_default_off_keeps_generic_decode(self):
    blk = block()
    with Context(ONPU_DECODE_FUSED_QKV_ROPE=0):
      self.assertFalse(install(blk, config()))
    self.assertFalse(hasattr(blk, 'prepared_qkv'))

  def test_full_rotary_prefill_path_unchanged_with_and_without_flag(self):
    """Existing full-rotary prefill models keep installing with decode=False, flag or not."""
    for flag in (0, 1):
      blk = block(norm_weights=True)
      with Context(ONPU_DECODE_FUSED_QKV_ROPE=flag):
        self.assertTrue(install(blk, config(rope_dim=128, qk_norm=128)))
      hook = blk.prepared_qkv
      self.assertEqual(hook.rope_dim, 128)
      self.assertFalse(hook.decode, 'prefill-only prepared path must not opt into decode')

  def test_unnormalized_full_rotary_prefill_path_unchanged(self):
    blk = block()
    with Context(ONPU_DECODE_FUSED_QKV_ROPE=0):
      self.assertTrue(install(blk, config(rope_dim=128, qk_norm=0), fused_qkv_without_norm=True))

  def test_guards_still_block(self):
    """With the flag ON and ChatGLM3 geometry, each unrelated guard must still exclude."""
    cases = [
      ('no fused projections group', block(group=False), config(), dict(fused_qkv=False)),
      ('fused projections off', block(), config(), dict(fused_qkv=False)),
      ('attn_output_gate', block(), config(attn_output_gate=True), dict()),
      ('attn_head_gate', block(), config(attn_head_gate=True), dict()),
      ('softcap', block(), config(attn_logit_softcap=50.0), dict()),
      ('context over 4096', block(), config(max_context=8192), dict()),
      ('incompatible block', block(prepared_attention_compatible=False), config(), dict()),
      ('rope width not a multiple of 8', block(), config(rope_dim=60), dict()),
    ]
    for name, blk, cfg, kwargs in cases:
      with Context(ONPU_DECODE_FUSED_QKV_ROPE=1):
        self.assertFalse(install(blk, cfg, **kwargs), name)
      self.assertFalse(hasattr(blk, 'prepared_qkv'), name)

  def test_partial_rotary_requires_absent_norm_weights(self):
    """With Q/K normalizer tensors present the generic decode path must stay in charge."""
    blk = block(norm_weights=True)
    with Context(ONPU_DECODE_FUSED_QKV_ROPE=1):
      self.assertFalse(install(blk, config(qk_norm=128)))

  def test_non_int8_precision_uses_dense_hook(self):
    from tinygrad.llm.kernels.rockchip import RockchipPreparedQKV
    blk = block()
    with Context(ONPU_DECODE_FUSED_QKV_ROPE=1):
      self.assertTrue(install(blk, config(), precision='fp16'))
    self.assertIs(type(blk.prepared_qkv), RockchipPreparedQKV)


  def test_lazy_qkv_bias_materialises_a_kernel_per_call(self):
    """Mechanism: the deferred bias costs one kernel every time it is made contiguous."""
    bias = lazy_qkv_bias()
    self.assertTrue(kernel_names(bias.contiguous()), 'strided bias should need a materialisation kernel')
    resident = bias.contiguous().realize()
    self.assertEqual(kernel_names(resident.contiguous()), [], 'a realised bias must be free to reuse')

  def test_install_realizes_qkv_bias_once(self):
    """The regression: installing the hook must leave a resident, contiguous bias."""
    blk = block()
    blk.attn_qkv.joint.bias = lazy_qkv_bias()
    with Context(ONPU_DECODE_FUSED_QKV_ROPE=1):
      self.assertTrue(install(blk, config()))
    bias = blk.attn_qkv.joint.bias
    self.assertIsInstance(bias, Tensor)
    self.assertEqual(bias.shape, (4608,))
    self.assertIs(bias.dtype, dtypes.half)
    self.assertEqual(kernel_names(bias.contiguous()), [],
                     'per-token bias materialisation kernel must be gone')

  def test_prepare_graph_bit_exact_with_realized_bias_and_no_extra_kernel(self):
    """A realised bias removes the 4608-element materialisation kernel and changes no bits."""
    heads, kv, dim, rope, context = 32, 2, 128, 64, 512
    columns = (heads + 2*kv)*dim
    freqs = Tensor(np.zeros((context, rope), dtype=np.float32), device='CPU').realize()
    raw = Tensor(np.random.default_rng(3).integers(-1000, 1000, (1, columns), dtype=np.int32), device='CPU').realize()
    sa = Tensor(np.array([0.0015], dtype=np.float32), device='CPU').realize()
    sw = Tensor(np.full(columns, 0.001, dtype=np.float32), device='CPU').realize()
    bias = lazy_qkv_bias()
    resident = lazy_qkv_bias().contiguous().realize()   # independent source: never touches `bias`
    cache_a = Tensor(np.zeros((2, 1, kv, context, dim), dtype=np.float16), device='CPU').realize()
    cache_b = Tensor(np.zeros((2, 1, kv, context, dim), dtype=np.float16), device='CPU').realize()
    from tinygrad.llm.kernels.rockchip_qkv import prepare_qkv_int8
    lazy_q, _ = prepare_qkv_int8([raw], [sa], sw, [1], cache_a, None, None, freqs, 0, heads, 1e-6, 1, rope_dim=rope,
                                 bias=bias)
    fixed_q, _ = prepare_qkv_int8([raw], [sa], sw, [1], cache_b, None, None, freqs, 0, heads, 1e-6, 1, rope_dim=rope,
                                  bias=resident)
    lazy_names, fixed_names = kernel_names(lazy_q), kernel_names(fixed_q)
    extra = [name for name in lazy_names if name not in fixed_names]
    self.assertEqual([name for name in fixed_names if name not in lazy_names], [],
                     f'realizing the bias must not add kernels: {fixed_names}')
    self.assertEqual(len(extra), 1, f'lazy bias must add exactly one kernel: {lazy_names} vs {fixed_names}')
    self.assertTrue(extra[0].startswith('E_'), f'expected an elementwise materialisation kernel, got {extra[0]}')
    # The operand itself is unchanged: the realised bias is byte-identical to what the
    # in-graph materialisation produces, so the fused kernel sees the same values and
    # only the *timing* of the cast differs (the fused kernel's own arithmetic is
    # covered bit-for-bit by test_rockchip_qkv_decode_rope.py).
    np.testing.assert_array_equal(bias.contiguous().numpy(), resident.numpy())


if __name__ == '__main__':
  unittest.main()
