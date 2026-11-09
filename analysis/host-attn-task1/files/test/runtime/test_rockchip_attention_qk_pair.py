"""Bit-exactness of `ONPU_CPU_ATTN_QK_PAIR` (two prefix positions per QK iteration).

The decode head-slice kernel loads each query vector once per prefix position:
`for t { for c { 8 query loads + 1 key; 8 FMA } }`. The opt-in paired form processes two
positions per iteration and reuses each query vector for both keys, which halves the
query loads. Every per-head dot keeps the same ascending `c` order and the same
`((a0+a1)+a2)+a3` lane reduction, so the output must be bit-identical.

The generated source is memoised per geometry and the flag is not part of that key, so
each variant is generated after clearing the module caches (in production one flag value
is fixed per process).
"""
import ctypes, unittest
import numpy as np
from tinygrad import Tensor
from tinygrad.device import Device, TinyELF
from tinygrad.helpers import Context
from tinygrad.engine.realize import compile_linear
from tinygrad.uop.ops import Ops
from tinygrad.llm.kernels import rockchip_cpu as rcpu
from tinygrad.llm.kernels.rockchip_cpu import _cpu_attention, _renderer

HEADS, KV, DIM, CONTEXT = 32, 2, 128, 512
# Single-threaded stand-in for the worker pool: runs all four head slices in order, so a
# plain-CPU test covers the whole 32-head output without spawning threads.
FAKE_POOL = 'int fake_pool(void(*fn)(void**,int,int),void**a,int t){for(int w=0;w<4;w++)fn(a,t,w);return 0;}'


class TestAttentionQKPair(unittest.TestCase):
  @classmethod
  def setUpClass(cls):
    renderer = _renderer()
    cls._keep = Device['CPU'].runtime(TinyELF(renderer.compiler.compile_cached(FAKE_POOL), 'fake_pool', renderer.target, ()))
    cls.pool = ctypes.cast(cls._keep.fxn, ctypes.c_void_p).value
    rng = np.random.default_rng(20261117)
    cls.q = Tensor(rng.normal(0, .8, (1, HEADS, 1, DIM)).astype(np.float32), device='CPU').realize()
    cls.cache = Tensor(rng.normal(0, .5, (2, 1, KV, CONTEXT, DIM)).astype(np.float16), device='CPU').realize()

  def build(self, ctx:int, pair:int):
    rcpu._decode_head_slice.cache_clear(); rcpu._attention.cache_clear()
    with Context(ONPU_CPU_DECODE_POOL=1, ONPU_CPU_ATTN_QK_PAIR=pair):
      out = _cpu_attention(self.q, self.cache, ctx, True, pool=self.pool, fast_softmax=True)
      src = None
      for call in compile_linear(out.schedule_linear()).toposort():
        if call.op.name == 'CALL' and call.src[0].op.name == 'PROGRAM':
          candidate = next((u.arg for u in call.src[0].src if u.op is Ops.SOURCE), None)
          if candidate and 'pool_head_part' in candidate: src = candidate
      out.realize()
    return src, out.numpy()

  def test_paired_qk_is_bit_exact(self):
    """Even, odd and tiny prefix lengths must all reproduce the shipped kernel exactly."""
    for ctx in (1, 2, 7, 8, 63, 64, 192, 511, 512):
      off_src, off = self.build(ctx, 0)
      on_src, on = self.build(ctx, 1)
      self.assertNotIn('t+=2', off_src, f'ctx={ctx}: paired loop emitted with the flag off')
      self.assertIn('t+=2', on_src, f'ctx={ctx}: paired loop missing with the flag on')
      np.testing.assert_array_equal(off, on, err_msg=f'ctx={ctx}')

  def test_paired_qk_keeps_lane_reduction_and_c_order(self):
    """Guard the exact arithmetic shape the bit-exactness argument depends on."""
    on_src, _ = self.build(192, 1)
    body = on_src[on_src.index('static void pool_head_part'):]
    # one fused reduction per head per position, both positions written in prefix order
    for head in range(8):
      self.assertIn(f'p[{head}][t]=(((a{head}[0]+a{head}[1])+a{head}[2])+a{head}[3])', body)
      self.assertIn(f'p[{head}][t+1]=(((b{head}[0]+b{head}[1])+b{head}[2])+b{head}[3])', body)
    # query reused for both keys in one ascending c loop, one paired loop, one odd tail
    self.assertIn('a0=a0+q0[c]*k0;b0=b0+q0[c]*k1;', body)
    self.assertEqual(body.count('a0=a0+q0[c]*k0;b0=b0+q0[c]*k1;'), 1, 'query must be loaded once for two keys')
    self.assertEqual(body.count('for(;t+1<total;t+=2)'), 1, 'exactly one paired loop')
    self.assertEqual(body.count('for(;t<total;t++)'), 1, 'exactly one unpaired odd-tail loop')


if __name__ == '__main__':
  unittest.main()
