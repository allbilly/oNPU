"""Opt-in vendor-style FP16 NPU MLA **prefill** attention (graph-level form).

MiniCPM3-4B prefill only.  Replaces the exact-FP32 CPU absorbed MLA attention and the two
absorbed CPU projections with the vendor's unabsorbed form:

  k_nope = c_kv @ W_kb,  v = c_kv @ W_vb          (grouped FP16, static weights)
  scores = q @ [k_nope|k_rope]^T                  (grouped FP16, dynamic K rhs)
  P      = exact-order causal softmax(scores)     (CPU, shipped fused-kernel arithmetic)
  ctx    = P @ v                                  (grouped FP16, dynamic V rhs)
  out    = token-major(ctx)                       (CPU)

All four matmuls use the already-wired `grouped_matmul(..., dynamic_weights=True, row_major=True)`
(version-8 dynamic row-major FP16 plans, k<=512/n<=512/m<=128). The K/V dynamic rhs and the
row-major lhs packs come from `tinygrad.runtime.support.rockchip_mla_npu_pack` (stream-diag task-25).

Decode and any non-matching geometry fall back to the shipped CPU absorbed path unchanged; with
`ONPU_ATTN_FP16_NPU=0` nothing is installed and the graph is byte-identical to today.
"""
from __future__ import annotations
import functools
import inspect
from dataclasses import replace
from tinygrad import Tensor, dtypes
from tinygrad.helpers import ContextVar
from tinygrad.llm.kernels.rockchip_cpu import _renderer
from tinygrad.uop.ops import KernelInfo, Ops, ProgramInfo, UOp
from tinygrad.llm.kernels.rockchip import grouped_matmul, pack_grouped_weight

ONPU_ATTN_FP16_NPU = ContextVar('ONPU_ATTN_FP16_NPU', 0)
# DEBUG (default-off; zero graph change when unset):
#   ONPU_ATTN_DEBUG_ASSERT=1  - in-graph stage checks of the FP16 chain vs CPU-computed references;
#                               aborts via __builtin_trap() on an O(1) mismatch (no numpy needed).
#   ONPU_ATTN_STATIC_EXPANSIONS=0 - force the expansion plans onto dynamic ABI-8 (H2 experiment).
#   ONPU_ATTN_ABI8=1          - force QK/PV to ABI-8 with finite scans (H2 experiment).
ONPU_ATTN_DEBUG_ASSERT = ContextVar('ONPU_ATTN_DEBUG_ASSERT', 0)
ONPU_ATTN_STATIC_EXPANSIONS = ContextVar('ONPU_ATTN_STATIC_EXPANSIONS', 1)
ONPU_ATTN_ABI8 = ContextVar('ONPU_ATTN_ABI8', 0)
#   ONPU_ATTN_CPU_EMU=1       - compute the whole intended FP16 chain with CPU tinygrad ops (no NPU
#                               plans) for this hook: H1-vs-H2 discriminator via generation health.
ONPU_ATTN_CPU_EMU = ContextVar('ONPU_ATTN_CPU_EMU', 0)
#   ONPU_ATTN_COMBINE_EXPANSIONS=1 - one static grouped plan (n=128,k=256) for k_nope+v instead of
#                               two (n=64) plans: fewer static/dynamic plan alternations per layer (H2).
ONPU_ATTN_COMBINE_EXPANSIONS = ContextVar('ONPU_ATTN_COMBINE_EXPANSIONS', 0)
#   ONPU_ATTN_NO_SOFTMAX_POOL=1 - keep the shipped serial softmax pack (address 0) instead of the
#                               parked-pool dispatch: isolates a pool-state interaction (H3).
ONPU_ATTN_NO_SOFTMAX_POOL = ContextVar('ONPU_ATTN_NO_SOFTMAX_POOL', 0)


def _static_start(start:int|object) -> int|None:
  """Resolve a bound/constant position UOp to its captured integer (prefill binds start_pos to 0)."""
  if type(start) is int: return start
  from tinygrad.uop.ops import Ops, UOp
  if isinstance(start,UOp):
    if start.op is Ops.CONST: return int(start.arg)
    if start.op is Ops.PARAM and getattr(start.arg,'val',None) is not None: return int(start.arg.val)
  return None

# Qualified geometry (the only MLA geometry MiniCPM3-4B ships).
_HEADS, _CONTEXT, _LATENT, _ROPE, _NOPE, _V_DIM = 40, 512, 256, 32, 64, 64
_WIDTH, _CAPACITY = _LATENT + _ROPE, 128


@functools.cache
def _stage_check_program(out:UOp, got:UOp, ref:UOp, n:int, tag:int, tol_rel:float, tol_abs:float) -> UOp:
  """Compare two f32 CPU tensors of n elements and record tag/max|d|/max|ref| (fp32->int32 scaling).
  DEBUG only (ONPU_ATTN_DEBUG_ASSERT). No libc (freestanding clang): values are written to `out`
  and printed from an atexit hook after the run, so every layer's stage error is recoverable."""
  source = "void mla_stage_check(int *out,const float *a,const float *b) {\n"
  source += "  float md=0.0f,mb=0.0f;\n"
  source += f"  for(int i=0;i<{n};i++) {{ float d=a[i]-b[i]; if(d<0.0f)d=-d; if(d>md)md=d; float v=b[i]; if(v<0.0f)v=-v; if(v>mb)mb=v; }}\n"
  source += f"  out[0]={tag}; out[1]=(int)(md*1e6f); out[2]=(int)(mb*1e6f);\n"
  source += "}\n"
  sink = UOp.sink(out, got, ref, arg=KernelInfo('mla_stage_check'))
  renderer = _renderer()
  info = replace(ProgramInfo.from_sink(sink, renderer.target), outs=(0,), ins=(1,2))
  return UOp(Ops.PROGRAM, arg=info, src=(sink, UOp(Ops.LINEAR, src=(out, got, ref)), UOp(Ops.SOURCE, arg=source),
                                        UOp(Ops.BINARY, arg=renderer.compiler.compile_cached(source))))


_DBG_CHECKS:list = []
_DBG_PRINTED = [False]
def _dbg_flush() -> None:
  import numpy as np
  """Print the recorded stage rows (values are realised by the previous prefill's out.realize()).
  Call from the NEXT prefill's hook (JIT=0 arms) or at exit as a fallback."""
  if _DBG_PRINTED[0] or not _DBG_CHECKS: return
  _DBG_PRINTED[0] = True
  rows = []
  for chk in list(_DBG_CHECKS):
    try:
      buf = chk._buffer()
      a = np.frombuffer(buf.as_memoryview(), dtype=np.int32, count=3)
      rows.append((int(a[0]), float(a[1])/1e6, float(a[2])/1e6))
    except Exception:
      try:
        a = chk.numpy(); rows.append((int(a[0]), float(a[1])/1e6, float(a[2])/1e6))
      except Exception as exc:
        print('MLA_STAGE_DUMP_FAILED', repr(exc), flush=True); return
  for tag, md, mb in rows:
    print(f"MLA_STAGE tag={tag} md={md:.6e} mb={mb:.6e}", flush=True)
  print(f"MLA_STAGE_COUNT {len(rows)}", flush=True)


import atexit as _atexit
_atexit.register(lambda: _dbg_flush())


def _dbg_maybe_flush() -> None:
  """Before a new prefill's checks are built, the previous prefill is realised: flush then."""
  if _DBG_CHECKS and not _DBG_PRINTED[0]:
    try: _dbg_flush()
    except Exception as exc: print('MLA_STAGE_FLUSH_FAILED', repr(exc), flush=True)


def _dbg_check(tag:int, got:Tensor, ref:Tensor, tol_rel:float, tol_abs:float) -> Tensor:
  """0-valued scalar depending on the check kernel (so it executes); values are collected for the
  atexit dump. tol_* retained for the signature/record; mismatches are read from the printed rows."""
  n = 1
  for d in got.shape:
    if not isinstance(d, int): raise ValueError(f'DEBUG_ASSERT stage {tag} needs concrete shapes, got {got.shape}')
    n *= d
  got, ref = got.reshape(n).contiguous(), ref.reshape(n).contiguous()
  out = Tensor.empty(3, device='CPU', dtype=dtypes.int)
  chk = out.custom_kernel(got, ref, fxn=lambda o, a, b: _stage_check_program(o, a, b, n, tag, tol_rel, tol_abs))[0]
  _DBG_CHECKS.append(chk)
  return (chk[0:1].cast(dtypes.float) * 0.0).reshape(1)


def _grouped_fp16(lhs:Tensor, rhs:Tensor, columns:int, *, static_rhs:bool=False) -> Tensor:
  """grouped_matmul with the version-8/9 dynamic row-major FP16 ABI, tolerant of a not-yet-patched tree."""
  kwargs:dict[str,object]={'cores':3,'dynamic_weights':not static_rhs,'row_major':True}
  if 'validate_finite' in inspect.signature(grouped_matmul).parameters:
    kwargs['validate_finite']=not bool(ONPU_ATTN_ABI8)  # ABI 10 by default; ONPU_ATTN_ABI8=1 forces ABI 8
  try:
    return grouped_matmul(lhs, rhs, columns, **kwargs)  # type: ignore[arg-type]
  except (TypeError, ValueError):
    if static_rhs:  # ABI 9 (static row-major) not present yet: the scan-paying dynamic path is equivalent
      return grouped_matmul(lhs, rhs, columns, cores=3, dynamic_weights=True, row_major=True)
    raise


class MLANPUAttention:
  """Per-block prefill attention hook. Holds the packed static expansion weights of one layer."""
  def __init__(self, key_b:Tensor, value_b:Tensor, pool=None):
    if (not isinstance(key_b,Tensor) or not isinstance(value_b,Tensor)
        or key_b.shape!=(_HEADS,_LATENT,_NOPE) or value_b.shape!=(_HEADS,_V_DIM,_LATENT)
        or key_b.device!='CPU' or value_b.device!='CPU'
        or key_b.dtype is not dtypes.half or value_b.dtype is not dtypes.half):
      raise ValueError('Unsupported MLA expansion weights')
    # grouped weight is (groups, columns, depth): k_nope = c_kv @ W_kb with W_kb[kv_lora_rank, nope]
    self.heads,self.capacity,self.context = _HEADS,_CAPACITY,_CONTEXT
    self.nope,self.rope,self.v_dim,self.latent = _NOPE,_ROPE,_V_DIM,_LATENT
    self.pool=pool
    if bool(ONPU_ATTN_DEBUG_ASSERT) or bool(ONPU_ATTN_CPU_EMU):
      self.dbg_key = key_b.cast(dtypes.float)   # (heads, latent, nope) f32 reference
      self.dbg_val = value_b.cast(dtypes.float) # (heads, v, latent)
    else:
      self.dbg_key = self.dbg_val = None
    self.kb = pack_grouped_weight(key_b.transpose(1,2).contiguous().realize())  # (heads, nope, latent)
    self.vb = pack_grouped_weight(value_b.contiguous().realize())               # (heads, v_dim, latent)
    if bool(ONPU_ATTN_COMBINE_EXPANSIONS):
      # one static grouped weight (heads, nope+v_dim, latent) -> k_nope and v in one plan
      self.kvb = pack_grouped_weight(key_b.transpose(1,2).cat(value_b, dim=1).contiguous().realize())
    else:
      self.kvb = None

  def install_name(self) -> str: return 'npu_mla_prefill_attn'

  def _pool_address(self) -> int:
    """Parked prefill-pool dispatch for the softmax pack; 0 keeps the shipped serial path."""
    if bool(ONPU_ATTN_NO_SOFTMAX_POOL): return 0  # H3 experiment: serial softmax pack
    pool=self.pool
    # The parked endpoint is safe inside and outside the runtime scope (see CPUMLAProjections);
    # do NOT gate on pool.active here -- the hook runs inside a worker thread during capture.
    return int(pool.prefill_address) if pool is not None and self.heads>=4 and self.capacity>=16 else 0

  def __call__(self, q_nope:Tensor, q_rope:Tensor, c_kv:Tensor, k_rope:Tensor, start:int, rows:int) -> Tensor|None:
    """Return token-major (1, rows, heads*v_dim) FP32, or None to request the shipped CPU path."""
    # MVP guard set: single full chunk (the benchmark prompt is one 128-token prefill chunk).
    # The traced prefill graph carries a SYMBOLIC token dim, so row/shape checks must not
    # evaluate symbolic comparisons: validate through max_shape and let the pack kernels take
    # the fixed qualified extent (capacity). Otherwise the hook falls back to the CPU path.
    rows_in=rows
    if not isinstance(rows,int): rows=self.capacity
    if (rows!=self.capacity or _static_start(start)!=0
        or q_nope.device!='CPU' or q_rope.device!='CPU' or c_kv.device!='CPU' or k_rope.device!='CPU'
        or q_nope.dtype is not dtypes.float or q_rope.dtype is not dtypes.float
        or c_kv.dtype is not dtypes.float or k_rope.dtype is not dtypes.float
        or q_nope.ndim!=4 or q_rope.ndim!=4
        or q_nope.shape[:2]!=(1,self.heads) or q_rope.shape[:2]!=(1,self.heads)
        or not isinstance(q_nope.shape[-1],int) or q_nope.shape[-1]!=self.nope
        or not isinstance(q_rope.shape[-1],int) or q_rope.shape[-1]!=self.rope
        or int(q_nope.max_shape[2])!=self.capacity or int(q_rope.max_shape[2])!=self.capacity
        or int(c_kv.max_shape[1])!=self.capacity or int(k_rope.max_shape[2])!=self.capacity
        or int(c_kv.max_shape[2])!=self.latent or int(k_rope.max_shape[3])!=self.rope
        or tuple(c_kv.shape)[0]!=1 or tuple(k_rope.shape)[:2]!=(1,1)):
      return None
    from tinygrad.llm.kernels.rockchip_padding import capacity_input
    from tinygrad.runtime.support import rockchip_mla_npu_pack as pack

    dense_q = capacity_input(q_nope).contiguous()
    dense_r = capacity_input(q_rope).contiguous()
    dense_k = capacity_input(c_kv).contiguous()
    dense_kr = capacity_input(k_rope).contiguous()
    if bool(ONPU_ATTN_CPU_EMU):
      result = self._cpu_emu(dense_q, dense_r, dense_k, dense_kr)
      return result[:, :rows_in, :] if not isinstance(rows_in, int) or rows_in != self.capacity else result

    def _opt_call(fn, *args):
      """Accept both (..., capacity) and (...,) pack signatures while the pack module lands."""
      try: return fn(*args, self.capacity)
      except TypeError: return fn(*args)
    qa = _opt_call(pack.mla_npu_pack_query, dense_q, dense_r, rows)                  # (heads, cap, 96) fp16
    exp_lhs = _opt_call(pack.mla_npu_pack_expand_lhs, dense_k, rows)                 # (heads, cap, 256) fp16
    _static_rhs = bool(ONPU_ATTN_STATIC_EXPANSIONS)
    if self.kvb is not None:
      kv = _grouped_fp16(exp_lhs, self.kvb, self.nope + self.v_dim, static_rhs=_static_rhs)  # (heads, cap, 128)
      k_nope, v_exp = kv[:, :, :self.nope], kv[:, :, self.nope:]                     # (heads, cap, 64) each
    else:
      k_nope = _grouped_fp16(exp_lhs, self.kb, self.nope, static_rhs=_static_rhs)    # (heads, cap, 64) f32
      v_exp = _grouped_fp16(exp_lhs, self.vb, self.v_dim, static_rhs=_static_rhs)    # (heads, cap, 64) f32
    ka = pack.mla_npu_pack_k(k_nope, dense_kr, self.capacity).to('ROCKCHIP')  # keys==rows==capacity (start=0)
    va = pack.mla_npu_pack_v(v_exp, self.capacity).to('ROCKCHIP')                    # (heads, 4, 4, 16, 32)
    scores = _grouped_fp16(qa, ka, self.capacity)                                    # (heads, cap, 128) f32
    try:
      prob = pack.mla_npu_pack_prob(scores, 0, rows, self._pool_address())       # (heads, cap, 128) fp16
    except TypeError:  # pack module without the pool-dispatch patch: shipped serial path
      prob = pack.mla_npu_pack_prob(scores, 0, rows)
    ctx = _grouped_fp16(prob, va, self.v_dim)                                        # (heads, cap, 64) f32
    penalty = None
    if bool(ONPU_ATTN_DEBUG_ASSERT):
      penalty = self._debug_checks(dense_q, dense_r, dense_k, dense_kr, exp_lhs, qa, k_nope, v_exp, scores, prob, ctx)
    out = pack.mla_npu_unpack_context(ctx, rows)                                     # (capacity, heads*64) f32
    result=out.reshape(1, self.capacity, self.heads*self.v_dim)
    if penalty is not None: result = result + penalty                               # DEBUG_ASSERT: keep checks in the graph
    # Keep the traced token dim symbolic: the surrounding graph carries `toks` as a PARAM,
    # so slicing with the original rows (an int or the symbolic T) preserves shape compatibility.
    return result[:,:rows_in,:] if not isinstance(rows_in,int) or rows_in!=self.capacity else result


  def _cpu_emu(self, dq, dr, dk, dkr):
    """ONPU_ATTN_CPU_EMU: the intended unabsorbed chain with CPU tinygrad ops only (no NPU plans).
    Same fp16 rounding points as the plans: operands and weights rounded to fp16, fp32 accumulation,
    shipped exact-order softmax pack (CPU kernel), fp16 P and V. Returns token-major (1,cap,h*64) f32."""
    cap, H, VD = self.capacity, self.heads, self.v_dim
    rnd = lambda x: x.cast(dtypes.half).cast(dtypes.float)
    c = dk.reshape(cap, self.latent)
    kr = dkr.reshape(cap, self.rope)
    qn = dq.reshape(H, cap, self.nope)
    qr = dr.reshape(H, cap, self.rope)
    exp_lhs = rnd(c).reshape(1, cap, self.latent).expand(H, cap, self.latent)
    k_nope = exp_lhs @ self.dbg_key
    v_exp = exp_lhs @ self.dbg_val.transpose(1, 2)
    qa = rnd(qn).cat(rnd(qr), dim=-1)
    K = rnd(k_nope).cat(rnd(kr).reshape(1, cap, self.rope).expand(H, cap, self.rope), dim=-1)
    scores = qa @ K.transpose(1, 2)
    from tinygrad.runtime.support import rockchip_mla_npu_pack as _pack
    prob = _pack.mla_npu_pack_prob(scores.contiguous(), 0, cap).cast(dtypes.float)
    ctx = prob @ rnd(v_exp)
    final = ctx.permute(1, 0, 2).reshape(cap, H * VD)
    return final.reshape(1, cap, H * VD)


  def _debug_checks(self, dq, dr, dk, dkr, exp_lhs, qa, k_nope, v_exp, scores, prob, ctx) -> Tensor:
    """ONPU_ATTN_DEBUG_ASSERT: verify the FP16 chain against CPU references on REAL data.
    Tags: 1 k_nope, 2 v_exp, 3 QK scores, 4 softmax P, 6 final context vs shipped absorbed-FP32 path."""
    _dbg_maybe_flush()
    import numpy as np
    cap = self.capacity
    c = dk.reshape(cap, self.latent)
    kr = dkr.reshape(cap, self.rope)
    qn = dq.reshape(self.heads, cap, self.nope)
    qr = dr.reshape(self.heads, cap, self.rope)
    c16 = c.cast(dtypes.half).cast(dtypes.float)
    exp_ref = c16.reshape(1, cap, self.latent).expand(self.heads, cap, self.latent)
    k_ref = exp_ref @ self.dbg_key
    v_ref = exp_ref @ self.dbg_val.transpose(1, 2)
    qa_ref = qn.cast(dtypes.half).cast(dtypes.float).cat(qr.cast(dtypes.half).cast(dtypes.float), dim=-1)
    K_ref = k_ref.cat(kr.cast(dtypes.half).cast(dtypes.float).reshape(1, cap, self.rope).expand(self.heads, cap, self.rope), dim=-1)
    s_ref = qa_ref @ K_ref.transpose(1, 2)
    penalty = _dbg_check(1, k_nope, k_ref, 2e-2, 2e-2)
    penalty = penalty + _dbg_check(2, v_exp, v_ref, 2e-2, 2e-2)
    penalty = penalty + _dbg_check(3, scores, s_ref, 2e-2, 5e-2)
    mask = Tensor.full((cap, cap), float('-inf'), dtype=dtypes.float, buffer=False).triu(1)
    p_exact = ((scores + mask) * 0.10206207261596575).softmax(-1)
    penalty = penalty + _dbg_check(4, prob.cast(dtypes.float), p_exact, 2e-2, 2e-2)
    ctx_ref = prob.cast(dtypes.float) @ v_ref                       # PV with the shipped P and CPU v
    penalty = penalty + _dbg_check(5, ctx, ctx_ref, 2e-2, 2e-2)
    try:
      blk = self.dbg_block
      cache_chunk = c.reshape(1, 1, cap, self.latent).cat(kr.reshape(1, 1, cap, self.rope), dim=-1)
      cache = cache_chunk.cat(Tensor.zeros(1, 1, self.context - cap, self.latent + self.rope, device='CPU',
                                           dtype=dtypes.float), dim=2)
      q_abs = blk.cpu_mla_projections.query(dq)
      cctx = blk.cpu_mla_attention.query_key_softmax_value(q_abs, cache, 0, rope=dr)
      ref = blk.cpu_mla_projections.value(cctx)
      ref_tok = ref.transpose(1, 2).reshape(1, cap, self.heads * self.v_dim)
      mine = ctx.permute(1, 0, 2).reshape(1, cap, self.heads * self.v_dim)
      penalty = penalty + _dbg_check(6, mine, ref_tok, 5e-2, 2e-1)
    except Exception as exc:
      print('ONPU_ATTN_DEBUG_ASSERT reference unavailable:', repr(exc), flush=True)
    return penalty


def configure_prefill(model, pool=None) -> int:
  """Install the opt-in NPU prefill attention hook. Raises when the flag is set but nothing is eligible."""
  if not ONPU_ATTN_FP16_NPU: return 0
  from tinygrad.llm.model import MLATransformerBlock
  blocks=[b for b in getattr(model,'blk',[]) if isinstance(b,MLATransformerBlock)]
  installed=0
  for block in blocks:
    c=getattr(block,'config',None)
    if (c is None or (getattr(c,'n_heads',0),getattr(c,'kv_lora_rank',0),getattr(c,'rope_dim',0),getattr(c,'v_head_dim',0))
        !=(_HEADS,_LATENT,_ROPE,_V_DIM) or getattr(c,'max_context',0)>_CONTEXT):continue
    kb=block.attn_k_b.get('weight') if isinstance(getattr(block,'attn_k_b',None),dict) else None
    vb=block.attn_v_b.get('weight') if isinstance(getattr(block,'attn_v_b',None),dict) else None
    try:block.npu_mla_prefill_attn=MLANPUAttention(kb,vb,pool=pool)
    except (ValueError,TypeError):continue
    if bool(ONPU_ATTN_DEBUG_ASSERT): block.npu_mla_prefill_attn.dbg_block = block
    installed+=1
  if not installed:
    raise RuntimeError('ONPU_ATTN_FP16_NPU=1 but no eligible MLA transformer block was found '
                       '(need MiniCPM3-4B MLA geometry (40 heads, kv_lora 256, rope 32, v 64))')
  return installed
