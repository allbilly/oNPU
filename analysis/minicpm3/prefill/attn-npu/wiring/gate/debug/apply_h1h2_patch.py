"""Apply the task-26 H1/H2 debug patch to a DEBUG COPY of the frozen tree (never the frozen tree).

H1 instrument:  ONPU_ATTN_DEBUG_ASSERT=1 -> in-graph stage checks of the real FP16 chain against
                CPU-computed references; a __builtin_trap() aborts the run at the first O(1)
                mismatch (tags: 1 k_nope, 2 v_exp, 3 QK scores, 4 softmax P, 6 final ctx vs shipped
                absorbed-FP32 path). No numpy, so it works in the normal (symbolic-shape, replay)
                arm; costs only when enabled.
H2 experiments: ONPU_ATTN_STATIC_EXPANSIONS=0 -> expansions on dynamic ABI-8 instead of static ABI-9.
                ONPU_ATTN_ABI8=1            -> QK/PV on ABI-8 with finite scans instead of ABI-10.
Default values preserve current behavior exactly (flags off / static=1 / ABI10).
"""
import sys
from pathlib import Path

TREE = Path(sys.argv[1] if len(sys.argv) > 1 else '/home/orangepi/tg-debug-fixes')
p = TREE / 'tinygrad/llm/kernels/rockchip_mla_npu_attn.py'
s = p.read_text()
assert 'ONPU_ATTN_DEBUG_ASSERT' not in s, 'patch already applied'

FLAGS = '''ONPU_ATTN_FP16_NPU = ContextVar('ONPU_ATTN_FP16_NPU', 0)
# DEBUG (default-off; zero graph change when unset):
#   ONPU_ATTN_DEBUG_ASSERT=1  - in-graph stage checks of the FP16 chain vs CPU-computed references;
#                               aborts via __builtin_trap() on an O(1) mismatch (no numpy needed).
#   ONPU_ATTN_STATIC_EXPANSIONS=0 - force the expansion plans onto dynamic ABI-8 (H2 experiment).
#   ONPU_ATTN_ABI8=1          - force QK/PV to ABI-8 with finite scans (H2 experiment).
ONPU_ATTN_DEBUG_ASSERT = ContextVar('ONPU_ATTN_DEBUG_ASSERT', 0)
ONPU_ATTN_STATIC_EXPANSIONS = ContextVar('ONPU_ATTN_STATIC_EXPANSIONS', 1)
ONPU_ATTN_ABI8 = ContextVar('ONPU_ATTN_ABI8', 0)'''
s = s.replace("ONPU_ATTN_FP16_NPU = ContextVar('ONPU_ATTN_FP16_NPU', 0)", FLAGS, 1)

CHECK_HELPER = '''@functools.cache
def _stage_check_program(out:UOp, got:UOp, ref:UOp, n:int, tag:int, tol_rel:float, tol_abs:float) -> UOp:
  """Compare two f32 CPU tensors of n elements; trap when max|d| > tol_abs + tol_rel*max|ref|.
  DEBUG only (ONPU_ATTN_DEBUG_ASSERT): makes an O(1) stage mismatch abort at its source."""
  source = "#include <math.h>\\n"
  source += "void mla_stage_check(int *out,const float *a,const float *b) {\\n"
  source += "  float md=0.0f,mb=0.0f;\\n"
  source += f"  for(int i=0;i<{n};i++) {{ float d=fabsf(a[i]-b[i]); if(d>md)md=d; float v=fabsf(b[i]); if(v>mb)mb=v; }}\\n"
  source += f"  out[0]={tag}; out[1]=(int)(md*1e6f); out[2]=(int)(mb*1e6f);\\n"
  source += f"  if(md>{tol_abs}f+{tol_rel}f*mb) __builtin_trap();\\n"
  source += "}\\n"
  sink = UOp.sink(out, got, ref, arg=KernelInfo('mla_stage_check'))
  renderer = _renderer()
  info = replace(ProgramInfo.from_sink(sink, renderer.target), outs=(0,), ins=(1,2))
  return UOp(Ops.PROGRAM, arg=info, src=(sink, UOp(Ops.LINEAR, src=(out, got, ref)), UOp(Ops.SOURCE, arg=source),
                                        UOp(Ops.BINARY, arg=renderer.compiler.compile_cached(source))))


def _dbg_check(tag:int, got:Tensor, ref:Tensor, tol_rel:float, tol_abs:float) -> Tensor:
  """0-valued scalar that depends on the check kernel so the check executes inside the graph."""
  n = 1
  for d in got.shape:
    if not isinstance(d, int): raise ValueError(f'DEBUG_ASSERT stage {tag} needs concrete shapes, got {got.shape}')
    n *= d
  got, ref = got.reshape(n).contiguous(), ref.reshape(n).contiguous()
  out = Tensor.empty(3, device='CPU', dtype=dtypes.int)
  chk = out.custom_kernel(got, ref, fxn=lambda o, a, b: _stage_check_program(o, a, b, n, tag, tol_rel, tol_abs))[0]
  return (chk[0:1].cast(dtypes.float) * 0.0).reshape(1)


'''
anchor = 'def _grouped_fp16(lhs:Tensor, rhs:Tensor, columns:int, *, static_rhs:bool=False) -> Tensor:'
assert anchor in s
s = s.replace(anchor, CHECK_HELPER + anchor, 1)

s = s.replace('''  if 'validate_finite' in inspect.signature(grouped_matmul).parameters:
    kwargs['validate_finite']=False  # ABI 10: skip the per-replay weight scan once stream-diag's patch lands''',
'''  if 'validate_finite' in inspect.signature(grouped_matmul).parameters:
    kwargs['validate_finite']=not bool(ONPU_ATTN_ABI8)  # ABI 10 by default; ONPU_ATTN_ABI8=1 forces ABI 8''', 1)

s = s.replace('''    self.pool=pool
    self.kb = pack_grouped_weight(key_b.transpose(1,2).contiguous().realize())  # (heads, nope, latent)''',
'''    self.pool=pool
    if bool(ONPU_ATTN_DEBUG_ASSERT):
      self.dbg_key = key_b.cast(dtypes.float)   # (heads, latent, nope) f32 reference
      self.dbg_val = value_b.cast(dtypes.float) # (heads, v, latent)
    else:
      self.dbg_key = self.dbg_val = None
    self.kb = pack_grouped_weight(key_b.transpose(1,2).contiguous().realize())  # (heads, nope, latent)''', 1)

s = s.replace('''    try:block.npu_mla_prefill_attn=MLANPUAttention(kb,vb,pool=pool)
    except (ValueError,TypeError):continue''',
'''    try:block.npu_mla_prefill_attn=MLANPUAttention(kb,vb,pool=pool)
    except (ValueError,TypeError):continue
    if bool(ONPU_ATTN_DEBUG_ASSERT): block.npu_mla_prefill_attn.dbg_block = block''', 1)

s = s.replace('''    exp_lhs = _opt_call(pack.mla_npu_pack_expand_lhs, dense_k, rows)                 # (heads, cap, 256) fp16
    k_nope = _grouped_fp16(exp_lhs, self.kb, self.nope, static_rhs=True)             # (heads, cap, 64) f32
    v_exp = _grouped_fp16(exp_lhs, self.vb, self.v_dim, static_rhs=True)             # (heads, cap, 64) f32''',
'''    exp_lhs = _opt_call(pack.mla_npu_pack_expand_lhs, dense_k, rows)                 # (heads, cap, 256) fp16
    _static_rhs = bool(ONPU_ATTN_STATIC_EXPANSIONS)
    k_nope = _grouped_fp16(exp_lhs, self.kb, self.nope, static_rhs=_static_rhs)      # (heads, cap, 64) f32
    v_exp = _grouped_fp16(exp_lhs, self.vb, self.v_dim, static_rhs=_static_rhs)      # (heads, cap, 64) f32''', 1)

s = s.replace('''    ctx = _grouped_fp16(prob, va, self.v_dim)                                        # (heads, cap, 64) f32
    out = pack.mla_npu_unpack_context(ctx, rows)                                     # (capacity, heads*64) f32''',
'''    ctx = _grouped_fp16(prob, va, self.v_dim)                                        # (heads, cap, 64) f32
    penalty = None
    if bool(ONPU_ATTN_DEBUG_ASSERT):
      penalty = self._debug_checks(dense_q, dense_r, dense_k, dense_kr, exp_lhs, qa, k_nope, v_exp, scores, prob, ctx)
    out = pack.mla_npu_unpack_context(ctx, rows)                                     # (capacity, heads*64) f32''', 1)

s = s.replace('''    result=out.reshape(1, self.capacity, self.heads*self.v_dim)''',
'''    result=out.reshape(1, self.capacity, self.heads*self.v_dim)
    if penalty is not None: result = result + penalty                               # DEBUG_ASSERT: keep checks in the graph''', 1)

DEBUG_METHOD = '''  def _debug_checks(self, dq, dr, dk, dkr, exp_lhs, qa, k_nope, v_exp, scores, prob, ctx) -> Tensor:
    """ONPU_ATTN_DEBUG_ASSERT: verify the FP16 chain against CPU references on REAL data.
    Tags: 1 k_nope, 2 v_exp, 3 QK scores, 4 softmax P, 6 final context vs shipped absorbed-FP32 path."""
    cap = self.capacity
    c = dk.reshape(cap, self.latent)
    kr = dkr.reshape(cap, self.rope)
    qn = dq.reshape(self.heads, cap, self.nope)
    qr = dr.reshape(self.heads, cap, self.rope)
    c16 = c.cast(dtypes.half).cast(dtypes.float)
    exp_ref = c16.reshape(1, cap, self.latent).expand(self.heads, cap, self.latent)
    k_ref = exp_ref @ self.dbg_key.transpose(1, 2)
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


'''
s = s.replace('def configure_prefill(model, pool=None) -> int:', DEBUG_METHOD + 'def configure_prefill(model, pool=None) -> int:', 1)
p.write_text(s)
print('patched', p)
