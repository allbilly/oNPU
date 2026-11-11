#!/usr/bin/env python3
"""Offline prefill graph/label dump (NO NPU execution).

Builds a 2-block MiniCPM3-shaped Transformer on CPU, runs the int8 `configure()`
placement used by the winning benchmark recipe, and captures the prefill linear
without executing it: `tinygrad.engine.realize.run_linear` is intercepted for the
forward pass only.  Every CALL is printed/recorded with its replay label, operand
dtypes/shapes/numels and — when the program carries one — the generated C source.

This is the CPU replacement for ONPU_REPLAY_DUMP_DTYPES: the replay labels are
the compiled CPU kernel names, identical in kind to the ones in the prefill
profile.

Run from the tree root:
  DEV=CPU ROCKCHIP_TEST=0 PYTHONPATH=$PWD python scripts/dump_prefill_labels.py /tmp/prefill-graph.jsonl
"""
from __future__ import annotations
import json, os, sys
sys.path.insert(0, os.getcwd())
os.environ.setdefault('DEV', 'CPU'); os.environ.setdefault('ROCKCHIP_TEST', '0')
os.environ.setdefault('JIT', '0')
# winning-stack ContextVars read at import time
WIN = {
  'ONPU_MLA_CAUSAL_WORK':1,'ONPU_MLA_FUSED_SOFTMAX':1,'ONPU_CPU_MLA_PROJECTION_POOL':1,
  'ONPU_SWIGLU_PREFILL_ROWS':4,'ONPU_FFN_PACKED_UPLOAD':1,'ONPU_INT8_NATURAL2304':1,
  'ONPU_INT8_DECODE_NARROW_CBUF':0,'ONPU_SWIGLU_K_SPLIT':0,'ONPU_SHARED_HOST_POOL':0,
  'ONPU_MERGE_SUBMITS':2,'ONPU_REPLAY_FAST_VALID':1,'ONPU_BLOCK_DOMAIN_ORDER':1,
  'ONPU_MLA_HEAD_BLOCK':4,'ONPU_MLA_PROJ_BLOCKED':1,'ONPU_MLA_QK_SOFTMAX':1,
  'ONPU_MLA_FUSED_ATTN':1,'ONPU_MLA_FUSED_QUERY':1,
  'ONPU_CPU_RMS_ALL_WIDTHS':1,'ONPU_HOST_REALIZE_NORM_WEIGHTS':1,'ONPU_NORM_QUANT_DECODE':1,
  'ONPU_FFN_GROUP_POOL_ALL':1,'ONPU_FFN_DOWN_MERGE':1,'ONPU_CPU_RMS_ALL_ROWS':1,
  'ONPU_CPU_DECODE_POOL':1,'ONPU_HOST_POOL_WFE':1,'ONPU_DECODE_HOST_WFE':0,'ONPU_EXP2_SCALE_BITS':1,
}
for k, v in WIN.items(): os.environ.setdefault(k, str(v))

from tinygrad import Tensor, dtypes, nn
from tinygrad.engine import realize as R
from tinygrad.helpers import getenv
from tinygrad.uop.ops import Ops
from tinygrad.device import Device
from types import SimpleNamespace
from tinygrad.llm.model import Transformer, TransformerConfig
from tinygrad.llm.kernels.rockchip import configure

class _FakeAlloc:
  def free_cache(self): pass
  def alloc(self, size, options): return SimpleNamespace(size=size)
  def free(self, storage, options): pass
  def _alloc(self, size, options): return SimpleNamespace(size=size)
  def _free(self, storage, options): pass
  def _copyin(self, dest, src): pass
  def _copyout(self, dest, src): pass

class _FakeRockchipDevice:
  """Stands in for the (exclusively owned) RKNPU device: graph construction and
  scheduling only, no allocation and no submission."""
  def __init__(self, device): self.device, self.allocator = device, _FakeAlloc(); self.host = 'CPU'
  def synchronize(self, *a, **k): pass
  def check_domain(self, *a, **k): pass
  def finalize(self): pass
  def reset(self): pass

from tinygrad.device import _Device
_orig_get_class = _Device.get_class
def _get_class(self, ix):
  return _FakeRockchipDevice if ix.split(':')[0] == 'ROCKCHIP' else _orig_get_class(self, ix)
_Device.get_class = _get_class

CAPTURE: list = []
_capture_on = [False]
_orig_run_linear = R.run_linear

def _uop_devices(u, depth=0):
  try:
    dev = getattr(u, 'device', None)
    if isinstance(dev, str): yield dev
    if u.op is Ops.BUFFER and u.arg.buffer is not None and isinstance(getattr(u.arg.buffer, 'device', None), str):
      yield u.arg.buffer.device
  except Exception: pass
  if depth < 6:
    for src in getattr(u, 'src', ()): yield from _uop_devices(src, depth + 1)

def _has_npu(linear) -> bool:
  for call in linear.src:
    if call.op is not Ops.CALL: continue
    if call.body.op is Ops.PROGRAM and str(call.device).split(':')[0] == 'ROCKCHIP': return True
    if any(str(d).split(':')[0] == 'ROCKCHIP' for d in _uop_devices(call.body)): return True
  return False

_EXECUTABLE = ('CPU', 'NPY', 'PYTHON', 'DISK')

def run_linear_patched(linear, *args, **kwargs):
  if _capture_on[0]:
    CAPTURE.append(linear)
    return []
  # Never execute a graph that contains NPU work (the device is owned by another
  # worker); pure-CPU graphs still run normally for weight preparation.
  devices = {str(c.device).split(':')[0] for c in linear.src if c.op is Ops.CALL}
  if _has_npu(linear) or any(d not in _EXECUTABLE for d in devices): return []
  try: return _orig_run_linear(linear, *args, **kwargs)
  except (AttributeError, TypeError, KeyError, RuntimeError, ValueError): return []
R.run_linear = run_linear_patched
import tinygrad.tensor as _tensor_mod
_tensor_mod.run_linear = run_linear_patched
import tinygrad.device as _device_mod
_device_mod.run_linear = None  # device.py re-imports it lazily, patched below
_orig_device_finalize = None

def label_of(call) -> str:
  if call.body.op is Ops.PROGRAM:
    return f'{call.device}:{call.body.src[0].arg.function_name}'
  return f'COPY:{call.src[2].device}->{call.src[1].device}'

def source_of(call):
  try:
    for u in call.body.src:
      if u.op is Ops.SOURCE: return u.arg
  except Exception: pass
  return None

def main() -> int:
  outpath = sys.argv[1] if len(sys.argv) > 1 else '/tmp/prefill-graph.jsonl'
  vocab, blocks, seq = 233, 2, 128
  cfg = TransformerConfig(num_blocks=blocks, dim=2560, hidden_dim=6400, n_heads=40, n_kv_heads=40,
                          norm_eps=1e-5, vocab_size=vocab, head_dim=96, rope_theta=1e6, rope_dim=32,
                          v_head_dim=64, max_context=512, q_lora_rank=768, kv_lora_rank=256)
  model = Transformer(cfg)
  rng = Tensor.rand
  for name, p in nn.state.get_state_dict(model).items():
    if p.device != 'CPU': continue
    shape = tuple(int(n) for n in p.shape)
    value = Tensor.rand(*shape, dtype=dtypes.float16) + 1.0 if 'norm' in name else Tensor.rand(*shape, dtype=dtypes.float16) * 0.02
    p.replace(value.realize())
  placement = configure(model, prefill='on', decode='on', precision='int8', tile_columns=24384,
    fuse_projections=True, cpu_attention=True, native_replay=True, fused_ffn=True, fused_qkv=True,
    cpu_norm=True, split_down=True, cpu_pool=False, cpu_prefill_pool=False, cpu_fast_softmax=True,
    cache_cleaning=True, wake_helper=True, cpu_mla_weights=True, cpu_mla_attention=True,
    cpu_mla_projections=True, cpu_mla_pack_once=True, cpu_mla_decode_pool=False,
    fused_swiglu_ffn=True, fused_swiglu_decode=True, share_projection_weights=True)
  sys.stderr.write(f'placement: layers={placement.get("layers")} fused_groups={placement.get("fused_groups")} '
                   f'mlaproj={placement.get("cpu_mla_projection_blocks")} attn={placement.get("cpu_mla_attention_blocks")}\n')
  tokens = Tensor([[1] * seq], dtype=dtypes.int32, device='CPU')
  _capture_on[0] = True
  try:
    model.logits(tokens, 0).realize()
  finally:
    _capture_on[0] = False
  rows = []
  for linear in CAPTURE:
    for call in linear.src:
      if call.op is not Ops.CALL: continue
      row = {'label': label_of(call), 'ins': []}
      for u in call.src[1:]:
        try: row['ins'].append({'dtype': getattr(u.dtype, 'name', str(u.dtype)), 'shape': str(u.shape),
                                'numel': u.numel()})
        except Exception as exc: row['ins'].append({'err': str(exc)})
      src = source_of(call)
      if src: row['src'] = src
      rows.append(row)
  with open(outpath, 'w') as f:
    for row in rows: f.write(json.dumps(row) + '\n')
  from collections import Counter
  cpu = Counter(r['label'] for r in rows if r['label'].startswith('CPU:'))
  sys.stderr.write(f'calls={len(rows)} linears={len(CAPTURE)} cpu_labels={len(cpu)}\n')
  for label, count in cpu.most_common(24):
    print(f'{label:42s} {count:5d}')
  return 0

if __name__ == '__main__':
  raise SystemExit(main())
