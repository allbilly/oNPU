#!/usr/bin/env python3
"""Task-27: one-arm per-block FP16-vs-CPU MLA attention dump (hardware, JIT=0 eager).

Runs the frozen FP16 NPU-attention tree through ONE concrete eager prefill forward and, for
the requested blocks, dumps the FP16 hook inputs/stages and the exact FP32 CPU reference to
float32 .npy files. NO tree edit: everything is monkeypatched from this file at import time,
so `/home/orangepi/tg-exp-attnnpu` stays hash-locked/frozen.

Usage (single command, hardware, single-owner):
  PYTHONPATH=<tree> JIT=0 <WIN_ENV...> ONPU_ATTN_DUMP_DIR=/tmp/minicpm3-attn-dump \
    python3 run_attn_dump_arm.py --tree <tree> --checkpoint <gguf> --input <tokens> \
      --out /tmp/minicpm3-attn-dump --blocks 0,1 [--tokens 2] [--warmups 1] [--runs 1]
then:
  python3 compare_attn_dump.py --dir /tmp/minicpm3-attn-dump
"""
from __future__ import annotations

import argparse
import importlib
import json
import os
import sys
from pathlib import Path

import numpy as np

RECIPE = {
  'ONPU_MLA_CAUSAL_WORK': '1', 'ONPU_MLA_FUSED_SOFTMAX': '1', 'ONPU_CPU_MLA_PROJECTION_POOL': '1',
  'ONPU_SWIGLU_PREFILL_ROWS': '4', 'ONPU_FFN_PACKED_UPLOAD': '1', 'ONPU_INT8_NATURAL2304': '1',
  'ONPU_INT8_SDK_PREFILL': '0', 'ONPU_NPU_DOMAINS': '3', 'ONPU_NPU_DOMAIN_BYTES': '3221225472',
  'ONPU_CPU_TOKEN_INPUTS': '1', 'ONPU_ZERO_PAD_VIEWS': '1', 'ONPU_REPLAY_BORROW_OUTPUTS': '1',
  'ONPU_REPLAY_BORROW_BATCH': '1', 'ONPU_REPLAY_NATIVE_FROM': '1', 'ONPU_REPLAY_NATIVE_FROM_LARGE': '1',
  'ONPU_INT8_DECODE_NARROW_CBUF': '0', 'ONPU_SWIGLU_K_SPLIT': '0', 'ONPU_SHARED_HOST_POOL': '0',
  'ONPU_MERGE_SUBMITS': '2', 'ONPU_REPLAY_FAST_VALID': '1', 'ONPU_BLOCK_DOMAIN_ORDER': '1',
  'ONPU_MLA_HEAD_BLOCK': '4', 'ONPU_MLA_PROJ_BLOCKED': '1', 'ONPU_MLA_QK_SOFTMAX': '1',
  'ONPU_MLA_FUSED_ATTN': '1', 'ONPU_MLA_FUSED_QUERY': '1', 'ONPU_CPU_RMS_ALL_WIDTHS': '1',
  'ONPU_HOST_REALIZE_NORM_WEIGHTS': '1', 'ONPU_NORM_QUANT_DECODE': '1', 'ONPU_FFN_GROUP_POOL_ALL': '1',
  'ONPU_FFN_DOWN_MERGE': '1', 'ONPU_CPU_RMS_ALL_ROWS': '1', 'ONPU_CPU_DECODE_POOL': '1',
  'ONPU_HOST_POOL_WFE': '1', 'ONPU_DECODE_HOST_WFE': '0', 'ONPU_EXP2_SCALE_BITS': '1', 'DEV': 'CPU',
  'HALF': '1', 'CAPTURING': '1', 'PARALLEL': '8', 'JIT': '0',
}
BENCH_FLAGS = [
  # --decode on is REQUIRED by benchmark_inference validation for --share-projection-weights
  # (and --fused-swiglu-decode); no decode token is ever executed here because
  # Transformer.generate is monkeypatched to one concrete prefill forward + dummy ids.
  '--device', 'CPU', '--precision', 'int8', '--prefill', 'on', '--decode', 'on',
  '--context', '512', '--chunk-size', '128', '--tile-columns', '24384',
  '--defer-weight-realization', '--file-backed-cpu-weights', '--share-projection-weights',
  '--fuse-projections', '--cpu-attention', '--native-replay', '--fused-ffn', '--fused-qkv',
  '--cpu-norm', '--split-down', '--cpu-pool', '--cpu-prefill-pool', '--cpu-fast-softmax',
  '--cache-cleaning', '--wake-helper', '--cpu-mla-weights', '--cpu-mla-attention',
  '--cpu-mla-projections', '--cpu-mla-pack-once', '--cpu-mla-decode-pool',
  '--trim-preparation-cache', '--fused-swiglu-ffn',
]

STATE = {'busy': False, 'block': None, 'stages': {}, 'calls': {}, 'dumped': set(), 'pending': [],
         'flush_blocks': 0, 'flush_failed': [], 'dense': []}
BLOCKS: set[int] = {0, 1}
ALL_CALLS = False
STAGES = True


def _blocks(spec: str) -> set[int]:
  return {int(p) for p in spec.split(',') if p.strip()}


def _enabled(block) -> bool:
  return getattr(block, '_attn_dump_index', -1) in BLOCKS


def _raw_read_np(t) -> np.ndarray:
  """Read a realised CPU tensor's buffer directly, bypassing the symbolic shape evaluator.

  Valid for the dump's stage set: every dumped tensor is either a full stage buffer or a view that
  starts at offset 0 with a C-contiguous layout over `max_shape` (the capacity extent). A
  non-contiguous/symbolic-stride stage is rejected (and the block's remaining stages still dump).
  """
  from tinygrad import dtypes
  from tinygrad.uop.ops import Ops
  if getattr(t, 'device', 'CPU') != 'CPU': raise RuntimeError('raw buffer read requires a CPU tensor')
  shape = tuple(int(n) for n in t.max_shape)

  def prefix_view(node) -> bool:
    """True when the uop chain only reshapes/bitcasts/after-wraps/start-0-shrinks a base buffer."""
    while True:
      if node.op is Ops.BUFFER: return True
      if node.op in (Ops.RESHAPE, Ops.BITCAST, Ops.AFTER, Ops.CONTIGUOUS_BACKWARD, Ops.DETACH,
                     Ops.STAGE) and node.src: node = node.src[0]; continue
      if node.op is Ops.SHRINK and node.arg is not None:
        if any(int(start) != 0 for start, _ in node.arg): return False
        node = node.src[0]; continue
      return False

  if not prefix_view(t.uop):
    raise RuntimeError('stage is not a start-0/prefix view of a realised buffer; cannot raw-read a '
                       'symbolic-shape view safely')
  fmt = np.float16 if t.dtype is dtypes.half else np.float32 if t.dtype is dtypes.float else None
  if fmt is None: raise RuntimeError(f'unsupported dump dtype {t.dtype}')
  node = t.uop
  while node.op is not Ops.BUFFER and node.src: node = node.src[0]
  if node.op is not Ops.BUFFER or node.arg.buffer is None:
    raise RuntimeError('no realised base BUFFER reachable from the stage view')
  buf = node.arg.buffer
  count = int(np.prod(shape))
  if buf.nbytes < count * np.dtype(fmt).itemsize:
    raise RuntimeError(f'buffer too small: {buf.nbytes} < {count * np.dtype(fmt).itemsize}')
  a = np.frombuffer(buf.as_memoryview(), dtype=fmt, count=count).reshape(shape)
  return np.array(a, dtype=np.float32, copy=True)


def _np(t) -> np.ndarray:
  """Materialise a realised stage tensor to a C-order float32 numpy array.

  Preferred path: ordinary `numpy()` (concrete int shapes). Fallback for the traced prefill:
  the staged tensors keep a symbolic `toks` extent even though their graph is realised, so the
  shape evaluator cannot bind the variable ("eval failed to be a single number ... in toks").
  In that case read the realised CPU buffer directly (no shape evaluation) and reshape with the
  integer `max_shape` (capacity extent), as suggested by the Lead's fix idea (b). Only CPU stages
  can be raw-read; NPU-device stages are skipped by the caller when this path is needed.
  """
  from tinygrad import dtypes
  try:
    if getattr(t, 'device', 'CPU') != 'CPU': t = t.to('CPU')
    if t.dtype is not dtypes.float: t = t.float()
    return np.array(t.numpy(), dtype=np.float32, copy=True)
  except Exception:
    if getattr(t, 'device', 'CPU') != 'CPU':
      raise RuntimeError('symbolic shape on a non-CPU stage; cannot raw-read it') from None
    return _raw_read_np(t)




def _write_array(directory: Path, block: int, tag: str, array, meta: dict) -> None:
  """Write one already-materialised float32 stage (numpy array) as .npy."""
  if array is None: return
  call = STATE['calls'].get(block, 0)
  if not ALL_CALLS and (block, tag) in STATE['dumped']: return
  a = np.ascontiguousarray(np.asarray(array, dtype=np.float32))
  np.save(str(directory / f'block{block}_{tag}.npy'), a)
  meta['stages'][tag] = {'shape': list(a.shape), 'dtype': 'float32', 'call': call}
  STATE['dumped'].add((block, tag))


def _reference(block, q_nope, q_rope, c_kv, k_rope, rows: int, cache_override=None):
  """Exact FP32 shipped path on the same operands + per-stage references."""
  from tinygrad import Tensor
  projections = getattr(block, 'cpu_mla_projections', None)
  mla = getattr(block, 'cpu_mla_attention', None)
  if projections is None or mla is None:
    raise RuntimeError('ONPU_ATTN_DUMP: CPU MLA projections/attention hooks are missing; pass --cpu-mla-attention --cpu-mla-projections')
  def concrete(array):
    return Tensor(np.ascontiguousarray(np.asarray(array, dtype=np.float32)), device='CPU').realize()
  q_nope = concrete(q_nope[:, :, :rows, :])
  q_rope = concrete(q_rope[:, :, :rows, :])
  c_kv = concrete(c_kv[:, :rows, :])
  k_rope = concrete(k_rope[:, :, :rows, :])
  # first-chunk cache reconstruction (k_store for start=0 over a full chunk), padded to the
  # whole context: the shipped CPU attention validates cache.shape==(1,1,context,288).
  if cache_override is not None:
    cache = concrete(cache_override)
  else:
    latent, rope_width = int(c_kv.shape[-1]), int(k_rope.shape[-1])
    k_store = Tensor.cat(c_kv.reshape(1, 1, rows, latent).float(),
                         k_rope.reshape(1, 1, rows, rope_width).float(), dim=-1)
    context = int(getattr(mla, 'context', rows))
    cache = k_store.cat(Tensor.zeros(1, 1, context - rows, k_store.shape[-1], device='CPU'), dim=2) \
      if context > rows else k_store
    # the shipped CPU attention requires a whole-storage cache (the model's cache is a realised
    # ASSIGN target); materialise the reconstructed cache once here, after the forward, before use.
    cache = cache.realize()
  q_abs = projections.query(q_nope)
  # mirror the shipped branch selection so the reference also works on geometries where the fused
  # kernels are not qualified (e.g. small offline dry-run geometries); the production MLA shape
  # uses the fused path.
  if getattr(mla, 'fused_attn', False):
    cctx = mla.query_key_softmax_value(q_abs, cache, 0, rope=q_rope)
  elif getattr(mla, 'qk_softmax', False):
    cctx = mla.weighted_value(mla.query_key_softmax(q_abs, cache, 0, rope=q_rope), cache, 0)
  else:
    cctx = mla.weighted_value(mla.softmax(mla.query_key(q_abs, cache, 0, rope=q_rope), 0), cache, 0)
  value_out = projections.value(cctx)                       # (1, heads, rows, 64) head-major
  stages: dict[str, object] = {'ref_ctx_heads': value_out.squeeze(0),
                               'ref_ctx': value_out.transpose(1, 2).reshape(rows, -1), 'cache': cache}
  # reference raw QK scores on the same operands (absorbed query x full cache), FP32 matmul;
  # the shipped attention applies the 1/sqrt(96) scale inside its kernel, so keep scores unscaled here.
  k_full = cache[:, :, 0:rows, :]
  q_full = q_abs.cat(q_rope, dim=-1)
  stages['ref_scores'] = q_full @ k_full.transpose(-1, -2)
  if getattr(mla, 'qk_softmax', False):
    stages['ref_prob'] = mla.query_key_softmax(q_abs, cache, 0, rope=q_rope)
  # reference expansions: k_nope = c_kv @ W_kb, v_exp = c_kv @ W_vb^T (FP32)
  kb = (getattr(block, 'attn_k_b', None) or {}).get('weight') if isinstance(getattr(block, 'attn_k_b', None), dict) else None
  vb = (getattr(block, 'attn_v_b', None) or {}).get('weight') if isinstance(getattr(block, 'attn_v_b', None), dict) else None
  dense = c_kv.reshape(rows, -1).float()
  if kb is not None:
    stages['ref_k_nope'] = Tensor.einsum('rl,hnl->hrn', dense, kb.float().reshape(kb.shape[0], -1, kb.shape[-1]))
  if vb is not None:
    stages['ref_v_exp'] = Tensor.einsum('rl,hvl->hrv', dense, vb.float().reshape(vb.shape[0], vb.shape[1], -1))
  return {key: value.numpy() for key, value in stages.items()}


def _dump(block, q_nope, q_rope, c_kv, k_rope, start, rows, hook, out, stage_map,
          pool_address: int = 0, rows_hint: int | None = None, call: int = 1) -> None:
  """Materialise collected stage references and write the per-block .npy set + meta.

  All tensors are converted through `_np`, which falls back to a direct realised-buffer read for
  the symbolic `toks` extent of the traced prefill (Lead fix idea (b)); the CPU reference is then
  rebuilt from those CONCRETE numpy operands. `rows_hint` is the concrete prompt length from the
  tokens file (the hook's `rows` argument is symbolic during the traced prefill).
  """
  directory = Path(os.environ['ONPU_ATTN_DUMP_DIR'])
  directory.mkdir(parents=True, exist_ok=True)
  idx = int(getattr(block, '_attn_dump_index'))
  if isinstance(start, int) and start != 0:
    raise RuntimeError(f'ONPU_ATTN_DUMP supports the first prefill chunk only (start={start})')
  rows = int(rows_hint) if rows_hint is not None else int(rows)
  import hashlib
  tree = Path(os.environ.get('ONPU_ATTN_DUMP_TREE', '.'))
  try: runner_sha = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
  except OSError: runner_sha = 'unknown'
  try: capture_sha = hashlib.sha256((tree / 'extra/rockchip/benchmark_inference.py').read_bytes()).hexdigest()
  except OSError: capture_sha = 'unknown'
  meta = {'block': idx, 'start': int(start) if isinstance(start, int) else str(start), 'rows': rows,
          'pool_address': int(pool_address), 'pool_address_used': int(pool_address), 'call': int(call),
          'runner_sha256': runner_sha,
          'capture_sha256': capture_sha, 'capture_file': 'extra/rockchip/benchmark_inference.py',
          'flags': {k: os.environ.get(k) for k in ('ONPU_ATTN_FP16_NPU', 'JIT')}, 'stages': {},
          'tree_sha256': {f: hashlib.sha256((tree / f).read_bytes()).hexdigest()
                          for f in ('tinygrad/llm/model.py', 'tinygrad/llm/kernels/rockchip_mla_npu_attn.py',
                                    'tinygrad/llm/kernels/rockchip_mla_attention.py',
                                    'tinygrad/runtime/support/rockchip_mla_npu_pack.py') if (tree / f).is_file()}}
  skipped = []
  def materialise(tag, tensor):
    if tensor is None: return None
    try: return _np(tensor)
    except Exception as exc:  # noqa: BLE001 - skip this stage, keep the block
      skipped.append(f'{tag}: {type(exc).__name__}: {exc}')
      print(f'[attn-dump] block {idx} stage {tag} skipped: {type(exc).__name__}: {exc}', file=sys.stderr)
      return None
  inputs = {}
  for tag, tensor in (('q_nope', q_nope), ('q_rope', q_rope), ('c_kv', c_kv), ('k_rope', k_rope)):
    inputs[tag] = materialise(tag, tensor)
    _write_array(directory, idx, tag, inputs[tag], meta)
  out_arr = materialise('out', out)
  grouped = stage_map.get('_grouped', [])
  ctx_arr = None
  for tag, tensor in zip(('k_nope', 'v_exp', 'scores', 'ctx'), grouped):
    array = materialise(tag, tensor)
    if tag == 'ctx': ctx_arr = array
    _write_array(directory, idx, tag, array, meta)
  # token-major NPU context: derive from the dumped head-major ctx (stream-diag fix 2) instead of
  # raw-reading the symbolic reshape of the hook output.
  if ctx_arr is not None and ctx_arr.ndim == 3:
    ctx_npu = np.ascontiguousarray(ctx_arr.transpose(1, 0, 2).reshape(ctx_arr.shape[1], -1)[:rows])
    _write_array(directory, idx, 'ctx_npu', ctx_npu, meta)
  elif out_arr is not None:
    _write_array(directory, idx, 'ctx_npu', out_arr.reshape(-1, out_arr.shape[-1])[:rows], meta)
  for tag in ('qa', 'exp_lhs', 'ka', 'va', 'prob'):
    _write_array(directory, idx, tag, materialise(tag, stage_map.get(tag)), meta)
  # CPU reference rebuilt from the CONCRETE numpy operands (no symbolic shapes anywhere)
  refs = {}
  if all(inputs.get(tag) is not None for tag in ('q_nope', 'q_rope', 'c_kv', 'k_rope')):
    try:
      refs = _reference(block, inputs['q_nope'], inputs['q_rope'], inputs['c_kv'], inputs['k_rope'], rows)
    except Exception as exc:  # noqa: BLE001 - report, keep the block
      print(f'[attn-dump] block {idx}: reference failed: {type(exc).__name__}: {exc}', file=sys.stderr)
  for tag, array in refs.items():
    _write_array(directory, idx, tag, array, meta)
  if skipped: meta['skipped_stages'] = skipped
  (directory / f'block{idx}_meta.json').write_text(json.dumps(meta, indent=2, sort_keys=True) + '\n')
  print(f'[attn-dump] block {idx} dumped: ' + ', '.join(sorted(meta['stages'])), flush=True)


def _flush_dumps(rows_hint: int | None = None) -> bool:
  """Dump stashed blocks after the forward realised the graph (outside @function/worker contexts).

  Loud by design: a flush failure must not look like a successful arm. Per-block failures are
  reported with traceback, counted in STATE['flush_failed'], and main() writes a
  `dump_incomplete.json` sentinel plus a non-zero exit code when any requested block produced no
  meta.json.
  """
  if not STATE['pending']: return True
  import traceback
  from tinygrad.helpers import Context
  with Context(ALLOW_DEVICE_USAGE=1):
    while STATE['pending']:
      item = STATE['pending'].pop(0)
      index = getattr(item['block'], '_attn_dump_index', '?')
      try:
        _dump(item['block'], item['q_nope'], item['q_rope'], item['c_kv'], item['k_rope'],
              item['start'], item['rows'], None, item['out'], item['stages'],
              pool_address=int(item.get('pool_address', 0)), rows_hint=rows_hint,
              call=int(item.get('call', 1)))
        STATE['flush_blocks'] += 1
      except Exception as exc:  # noqa: BLE001 - report loudly, keep going, fail the exit code
        STATE['flush_failed'].append({'block': index, 'error': f'{type(exc).__name__}: {exc}',
                                      'traceback': traceback.format_exc()})
        print(f'[attn-dump] FLUSH FAILED block {index}: {type(exc).__name__}: {exc}', file=sys.stderr)
        traceback.print_exc()
  print(f'[attn-dump] FLUSH {"OK" if not STATE["flush_failed"] else "INCOMPLETE"}: '
        f'{STATE["flush_blocks"]} block(s) dumped, {len(STATE["flush_failed"])} failed', flush=True)
  return not STATE['flush_failed']


def patch(tree: Path) -> None:
  """Install every monkeypatch before the benchmark builds/configure the model."""
  import tinygrad
  from tinygrad import Tensor
  from tinygrad.llm.model import Transformer
  hook = importlib.import_module('tinygrad.llm.kernels.rockchip_mla_npu_attn')
  pack = importlib.import_module('tinygrad.runtime.support.rockchip_mla_npu_pack')

  # NOTE: Transformer.generate is intentionally NOT patched. The dump arm runs the real benchmark
  # trial flow with JIT=0 (eager TinyJit "ignore" branch), exactly like verify/capture_logits.py.
  # Hand-rolling `self(tokens, 0, None)` built a prefill graph with a plain-int cache position and
  # hit `cycle detected in assign graph` on hardware; the shipped generate binds start_pos/toks
  # variables and owns the cache/assign ordering.

  # padded-operand recorder: the hook wraps its inputs with capacity_input() before packing; those
  # outputs have concrete `max_shape` so they can be dumped even when the raw hook inputs are
  # symbolic views (stream-diag fix 1). Record them during the hook window, in call order.
  padding = importlib.import_module('tinygrad.llm.kernels.rockchip_padding')
  original_capacity_input = padding.capacity_input
  def capacity_input_recorder(x):
    result = original_capacity_input(x)
    if STATE['busy']: STATE['dense'].append(result)
    return result
  padding.capacity_input = capacity_input_recorder

  # stage recorder #1: module-level grouped FP16 matmuls (k_nope, v_exp, scores, ctx)
  orig_grouped = hook._grouped_fp16
  def grouped_wrapper(*args, **kwargs):
    result = orig_grouped(*args, **kwargs)
    if STATE['busy']: STATE['stages'].setdefault('_grouped', []).append(result)
    return result
  hook._grouped_fp16 = grouped_wrapper

  # stage recorder #2: pack module outputs (qa, exp_lhs, ka, va, prob, token-major out)
  for name, tag in (('mla_npu_pack_query', 'qa'), ('mla_npu_pack_expand_lhs', 'exp_lhs'),
                    ('mla_npu_pack_k', 'ka'), ('mla_npu_pack_v', 'va'),
                    ('mla_npu_pack_prob', 'prob'), ('mla_npu_unpack_context', 'out')):
    original = getattr(pack, name)
    setattr(pack, name, _recorder(original, tag))

  # attach block/index to installed hooks (configure_prefill runs inside benchmark configure)
  orig_configure = hook.configure_prefill
  def configure_prefill(model, pool=None):
    count = orig_configure(model, pool)
    for index, block in enumerate(model.blk):
      block._attn_dump_index = index
      installed = getattr(block, 'npu_mla_prefill_attn', None)
      if installed is not None: installed._dump_block = block
    return count
  hook.configure_prefill = configure_prefill

  # dump around the hook call (inputs + stages + reference vs NPU output)
  orig_call = hook.MLANPUAttention.__call__
  def call(self, q_nope, q_rope, c_kv, k_rope, start, rows):
    block = getattr(self, '_dump_block', None)
    if block is None or not _enabled(block):
      return orig_call(self, q_nope, q_rope, c_kv, k_rope, start, rows)
    STATE.update(busy=True, block=block, stages={}, dense=[])
    try:
      out = orig_call(self, q_nope, q_rope, c_kv, k_rope, start, rows)
    finally:
      STATE['busy'] = False
    dense = list(STATE['dense'])[:4]
    if len(dense) == 4:
      q_nope, q_rope, c_kv, k_rope = dense
    else:
      print(f'[attn-dump] block {getattr(block, "_attn_dump_index", "?")}: padded-operand capture '
            f'incomplete ({len(dense)}/4); falling back to the raw hook inputs', file=sys.stderr)
    if out is not None and STAGES:
      idx = int(getattr(block, '_attn_dump_index'))
      STATE['calls'][idx] = STATE['calls'].get(idx, 0) + 1
      if ALL_CALLS or STATE['calls'][idx] == 1:
        # Realising/compiling inside this call site would run in a @function/worker context where
        # tinygrad sets ALLOW_DEVICE_USAGE=0 (device access asserts). Stash the tensors and flush
        # after the prefill forward has realised the graph, outside that context.
        try: pool_address = int(self._pool_address()) if hasattr(self, '_pool_address') else 0
        except Exception: pool_address = 0
        STATE['pending'].append({'block': block, 'q_nope': q_nope, 'q_rope': q_rope, 'c_kv': c_kv,
                                 'k_rope': k_rope, 'start': start, 'rows': rows, 'out': out,
                                 'stages': dict(STATE['stages']), 'call': STATE['calls'][idx],
                                 'pool_address': pool_address})
    return out
  hook.MLANPUAttention.__call__ = call


def _recorder(original, tag: str):
  def wrapped(*args, **kwargs):
    result = original(*args, **kwargs)
    if STATE['busy']: STATE['stages'][tag] = result
    return result
  return wrapped




def main() -> int:
  ap = argparse.ArgumentParser()
  ap.add_argument('--tree', required=True, help='frozen FP16-attention tree (read-only)')
  ap.add_argument('--checkpoint', required=True)
  ap.add_argument('--input', required=True)
  ap.add_argument('--out', required=True, help='dump directory (also used as benchmark report dir)')
  ap.add_argument('--blocks', default=os.environ.get('ONPU_ATTN_DUMP_BLOCKS', '0,1'))
  ap.add_argument('--tokens', type=int, default=2)
  ap.add_argument('--warmups', type=int, default=1)
  ap.add_argument('--runs', type=int, default=1)
  ap.add_argument('--all-calls', action='store_true')
  ap.add_argument('--no-stages', action='store_true')
  args = ap.parse_args()
  global BLOCKS, ALL_CALLS, STAGES
  BLOCKS, ALL_CALLS, STAGES = _blocks(args.blocks), args.all_calls, not args.no_stages
  tree = Path(args.tree).resolve()
  out = Path(args.out).resolve()
  out.mkdir(parents=True, exist_ok=True)
  for key, value in RECIPE.items(): os.environ.setdefault(key, value)
  os.environ['JIT'] = '0'
  os.environ['PYTHONPATH'] = str(tree)
  os.environ['PYTHONDONTWRITEBYTECODE'] = '1'
  os.environ['ONPU_ATTN_DUMP_DIR'] = str(out)
  os.environ['ONPU_ATTN_DUMP_TREE'] = str(tree)
  os.environ['ONPU_ATTN_FP16_NPU'] = '1'
  sys.path.insert(0, str(tree))
  if not (tree / 'extra/rockchip/benchmark_inference.py').is_file():
    print(f'ERROR: {tree} does not look like a benchmark tree', file=sys.stderr); return 2
  patch(tree)
  report = out / 'report.json'
  sys.argv = [sys.argv[0], '--checkpoint', args.checkpoint, '--input', args.input,
              '--tokens', str(args.tokens), '--warmups', str(args.warmups), '--runs', str(args.runs),
              '--report', str(report)] + BENCH_FLAGS
  from extra.rockchip import benchmark_inference as bench
  try:
    prompt_rows = len(Path(args.input).read_text().split())
  except OSError:
    prompt_rows = None
  flush_ok = False
  try:
    bench.main()
  finally:
    # The real benchmark flow runs the prefill eagerly (JIT=0); the staged tensors are realised by
    # then and still referenced from STATE, so the dump flush happens here, on the main thread,
    # outside any @function/compile/worker context and after the graph work is complete.
    try: flush_ok = _flush_dumps(rows_hint=prompt_rows)
    except Exception as exc:  # noqa: BLE001 - loud sentinel below
      import traceback
      traceback.print_exc()
      STATE['flush_failed'].append({'block': 'all', 'error': f'{type(exc).__name__}: {exc}',
                                    'traceback': traceback.format_exc()})
      print(f'[attn-dump] FLUSH FAILED: {type(exc).__name__}: {exc}', file=sys.stderr)
      flush_ok = False
    expected = sorted(BLOCKS)
    produced = sorted(int(p.name[5:].split('_')[0]) for p in out.glob('block*_meta.json'))
    missing = [b for b in expected if b not in produced]
    missing_stages = {}
    for meta_path in out.glob('block*_meta.json'):
      try:
        meta = json.loads(meta_path.read_text())
        if meta.get('skipped_stages'): missing_stages[str(meta.get('block'))] = meta['skipped_stages']
      except Exception:  # noqa: BLE001
        continue
    reference_complete = all((out / f'block{b}_ref_ctx.npy').is_file() for b in expected) if expected else False
    sentinel = {'complete': bool(flush_ok and not missing), 'reference_complete': bool(reference_complete),
                'requested_blocks': expected, 'dumped_blocks': produced, 'missing_blocks': missing,
                'missing_stages': missing_stages,
                'npy_files': len(list(out.glob('block*.npy'))),
                'failures': STATE['flush_failed'], 'out': str(out)}
    (out / 'dump_incomplete.json').write_text(__import__('json').dumps(sentinel, indent=2, sort_keys=True) + '\n')
    if not sentinel['complete']:
      print(f'[attn-dump] FLUSH FAILED — see {out / "dump_incomplete.json"}', file=sys.stderr)
    elif not reference_complete:
      print('[attn-dump] WARNING: stage dumps are complete but the CPU reference/inputs are missing '
            f'(see missing_stages in {out / "dump_incomplete.json"}); device-math stages are still certifiable',
            file=sys.stderr)
  ids = []
  try: ids = [t.get('generated_ids') for t in json.loads(report.read_text()).get('trials', [])]
  except Exception: pass
  print(f'[attn-dump] done: {out} ; generated ids: {ids}')
  return 0 if flush_ok else 1


if __name__ == '__main__':
  raise SystemExit(main())
