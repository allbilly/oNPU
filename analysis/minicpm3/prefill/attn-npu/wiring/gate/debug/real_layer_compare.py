"""Real-layer comparison for the FP16 NPU MLA prefill path (hardware, eager JIT=0, tokens=2).

For block 0 only, run the EXACT hook code path, then compare every stage against a numpy
reference of the intended unabsorbed math built from the REAL layer tensors, and finally the
FP16 v-projected context against the shipped CPU exact path (projections.query -> fused
attention -> projections.value) in the same layer.
"""
import os, sys
import numpy as np

TREE = '/home/orangepi/tg-exp-attnnpu'
sys.path.insert(0, TREE)
os.environ['PYTHONPATH'] = TREE
os.environ['JIT'] = '0'
os.environ['DEV'] = 'CPU'
WIN_ENV = ('ONPU_MLA_CAUSAL_WORK=1 ONPU_MLA_FUSED_SOFTMAX=1 ONPU_CPU_MLA_PROJECTION_POOL=1 '
  'ONPU_SWIGLU_PREFILL_ROWS=4 ONPU_FFN_PACKED_UPLOAD=1 ONPU_INT8_NATURAL2304=1 ONPU_NPU_DOMAINS=3 ONPU_NPU_DOMAIN_BYTES=3221225472 '
  'ONPU_CPU_TOKEN_INPUTS=1 ONPU_ZERO_PAD_VIEWS=1 ONPU_REPLAY_BORROW_OUTPUTS=1 ONPU_REPLAY_BORROW_BATCH=1 ONPU_REPLAY_NATIVE_FROM=1 '
  'ONPU_REPLAY_NATIVE_FROM_LARGE=1 ONPU_INT8_DECODE_NARROW_CBUF=0 ONPU_SWIGLU_K_SPLIT=0 ONPU_SHARED_HOST_POOL=0 ONPU_MERGE_SUBMITS=2 '
  'ONPU_REPLAY_FAST_VALID=1 ONPU_BLOCK_DOMAIN_ORDER=1 ONPU_MLA_HEAD_BLOCK=4 ONPU_MLA_PROJ_BLOCKED=1 ONPU_MLA_QK_SOFTMAX=1 '
  'ONPU_MLA_FUSED_ATTN=1 ONPU_MLA_FUSED_QUERY=1 ONPU_CPU_RMS_ALL_WIDTHS=1 ONPU_HOST_REALIZE_NORM_WEIGHTS=1 ONPU_NORM_QUANT_DECODE=1 '
  'ONPU_FFN_GROUP_POOL_ALL=1 ONPU_FFN_DOWN_MERGE=1 ONPU_CPU_RMS_ALL_ROWS=1 ONPU_CPU_DECODE_POOL=1 ONPU_HOST_POOL_WFE=1 '
  'ONPU_DECODE_HOST_WFE=0 ONPU_EXP2_SCALE_BITS=1 ONPU_INT8_SDK_PREFILL=0 ONPU_ATTN_FP16_NPU=1 ONPU_STATIC_PREFILL=1').split()
for kv in WIN_ENV:
    k, _, v = kv.partition('=')
    os.environ[k] = v

from tinygrad import Tensor, dtypes
from tinygrad.llm.kernels import rockchip_mla_npu_attn as M
from tinygrad.runtime.support import rockchip_mla_npu_pack as P

H, CAP, NOPE, ROPE, VD, LAT = 40, 128, 64, 32, 64, 256

_orig_init = M.MLANPUAttention.__init__
_orig_call = M.MLANPUAttention.__call__
_orig_configure = M.configure_prefill
_dbg = {'done': False}

def patched_init(self, key_b, value_b, pool=None):
    _orig_init(self, key_b, value_b, pool)
    try:
        self.dbg_key = np.asarray(key_b.numpy(), dtype=np.float32)     # (h, latent, nope)
        self.dbg_val = np.asarray(value_b.numpy(), dtype=np.float32)   # (h, v, latent)
    except Exception as e:
        self.dbg_key = None; self.dbg_val = None
        print('DBG weights unavailable', e)

def patched_configure(model, pool=None):
    n = _orig_configure(model, pool)
    from tinygrad.llm.model import MLATransformerBlock
    blocks = [b for b in getattr(model, 'blk', []) if isinstance(b, MLATransformerBlock)]
    for i, b in enumerate(blocks):
        h = getattr(b, 'npu_mla_prefill_attn', None)
        if h is not None:
            h.block_index = i
            h.block = b
    print(f'DBG installed {n} hooks on {len(blocks)} blocks')
    return n

def np_(t):
  """numpy of a tensor whose shape dims are bound-symbolic PARAMs: realize, then read the buffer
  with the (known) max_shape instead of t.data()'s all-int assertion."""
  try: return np.asarray(t.numpy())
  except AssertionError:
    tc = t.contiguous()
    buf = tc._buffer()
    return np.asarray(buf.as_memoryview().cast(tc.dtype.fmt, tc.max_shape))


def diff(name, a, b):
    a = np.asarray(a, dtype=np.float32); b = np.asarray(b, dtype=np.float32)
    if a.shape != b.shape:
        print(f'DBG {name}: SHAPE MISMATCH {a.shape} vs {b.shape}'); return
    d = np.abs(a - b)
    print(f'DBG {name}: max|d|={d.max():.4e} rel={(d.max()/(np.abs(b).max()+1e-9)):.3e} '
          f'finite={np.isfinite(a).all()}/{np.isfinite(b).all()}')

def patched_call(self, q_nope, q_rope, c_kv, k_rope, start, rows):
    if getattr(self, 'block_index', None) != 0 or _dbg.get('done'):
        return _orig_call(self, q_nope, q_rope, c_kv, k_rope, start, rows)
    _dbg['done'] = True
    from tinygrad.llm.kernels.rockchip_padding import capacity_input
    ri = rows if isinstance(rows, int) else self.capacity
    dense_q = capacity_input(q_nope).contiguous(); dense_r = capacity_input(q_rope).contiguous()
    dense_k = capacity_input(c_kv).contiguous(); dense_kr = capacity_input(k_rope).contiguous()
    def opt(fn, *a):
        try: return fn(*a, self.capacity)
        except TypeError: return fn(*a)
    qa = opt(P.mla_npu_pack_query, dense_q, dense_r, ri)
    exp_lhs = opt(P.mla_npu_pack_expand_lhs, dense_k, ri)
    k_nope = M._grouped_fp16(exp_lhs, self.kb, self.nope, static_rhs=True)
    v_exp = M._grouped_fp16(exp_lhs, self.vb, self.v_dim, static_rhs=True)
    ka = P.mla_npu_pack_k(k_nope, dense_kr, self.capacity).to('ROCKCHIP')
    va = P.mla_npu_pack_v(v_exp, self.capacity).to('ROCKCHIP')
    scores = M._grouped_fp16(qa, ka, self.capacity)
    prob = P.mla_npu_pack_prob(scores, 0, ri, self._pool_address())
    ctx = M._grouped_fp16(prob, va, self.v_dim)
    out = P.mla_npu_unpack_context(ctx, ri)
    result = out.reshape(1, self.capacity, self.heads * self.v_dim)
    _dbg['stash'] = dict(q_nope=q_nope, q_rope=q_rope, c_kv=c_kv, k_rope=k_rope,
                         k_nope=k_nope, v_exp=v_exp, qa=qa, scores=scores, prob=prob, ctx=ctx, out=out)
    _dbg['weights'] = (self.dbg_key, self.dbg_val)
    return result


M.MLANPUAttention.__init__ = patched_init
M.MLANPUAttention.__call__ = patched_call
M.configure_prefill = patched_configure

# run the stock benchmark eagerly, 2 output tokens
import tinygrad.llm.kernels.rockchip_mla_attention as ra
ra.configure = (lambda orig: (lambda *a, **k: orig(*a, **k)))(ra.configure)
ckpt = '/home/orangepi/vlm-bench/baseline-20261021/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf'
tok = '/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens'
flags = ["--checkpoint", ckpt, "--input", tok, "--tokens", "2", "--runs", "1", "--report", "/tmp/minicpm/debug/report.json",
         "--device", "CPU", "--precision", "int8", "--prefill", "on", "--decode", "on", "--context", "512", "--chunk-size", "128",
         "--tile-columns", "24384", "--defer-weight-realization", "--file-backed-cpu-weights", "--share-projection-weights",
         "--fuse-projections", "--cpu-attention", "--native-replay", "--fused-ffn", "--fused-qkv", "--cpu-norm", "--split-down",
         "--cpu-pool", "--cpu-prefill-pool", "--cpu-fast-softmax", "--cache-cleaning", "--wake-helper", "--cpu-mla-weights",
         "--cpu-mla-attention", "--cpu-mla-projections", "--cpu-mla-pack-once", "--cpu-mla-decode-pool",
         "--trim-preparation-cache", "--fused-swiglu-ffn", "--fused-swiglu-decode", "--warmups", "1", "--runs", "1"]
os.makedirs('/tmp/minicpm/debug', exist_ok=True)
sys.argv = [sys.argv[0]] + flags
from extra.rockchip import benchmark_inference as bi
bi.main()

# ---- post-run: realize stashed intermediates (outside any capture/worker context) and compare ----
stash = _dbg.get('stash')
if not stash:
    print('DBG no stash captured'); raise SystemExit(0)
print('DBG post-run comparison (block 0, layer 0)')
for k, t in list(stash.items()):
    try:
        t.realize()
    except Exception as e:
        print('DBG realize failed', k, e)
vals = {k: np_(t) for k, t in stash.items()}
key_b, val_b = _dbg['weights']
c = vals['c_kv'].astype(np.float32)[0]
T = c.shape[0]
qn = vals['q_nope'].astype(np.float32)[0]; qr = vals['q_rope'].astype(np.float32)[0]
kr = vals['k_rope'].astype(np.float32)[0, 0]
k_ref = np.einsum('rk,hkn->hrn', c, key_b)
v_ref = np.einsum('rk,hvk->hrv', c, val_b)
diff('exp k_nope', vals['k_nope'][:, :T], k_ref)
diff('exp v', vals['v_exp'][:, :T], v_ref)
K_np = np.concatenate([k_ref, np.broadcast_to(kr[None], (H, T, ROPE))], axis=-1)
qa_np = vals['qa'].astype(np.float32)
s_ref = np.einsum('hrk,htk->hrt', qa_np[:, :T], K_np)
diff('QK scores', vals['scores'][:, :T, :T], s_ref)
sc = s_ref * (1 / np.sqrt(96)); mask = np.triu(np.ones((T, T), dtype=bool), 1)
scm = np.where(mask[None], -np.inf, sc)
e = np.exp(scm - scm.max(-1, keepdims=True)); p_ref = e / e.sum(-1, keepdims=True)
diff('softmax P', vals['prob'][:, :T, :T], p_ref)
c_ref = np.einsum('hrt,htv->hrv', p_ref, v_ref)
diff('PV ctx (vs numpy ref)', vals['ctx'][:, :T], c_ref)
ref_final = np.zeros((T, H * VD), dtype=np.float32)
for h in range(H): ref_final[:, h * VD:(h + 1) * VD] = c_ref[h]
diff('FINAL context vs numpy ref', vals['out'][:T], ref_final)
# also: does our context match the numpy ref computed from OUR NPU k_nope/v_exp?
c_ref2 = np.einsum('hrt,htv->hrv', vals['prob'][:, :T, :T].astype(np.float32), vals['v_exp'].astype(np.float32)[:, :T])
ref2 = np.zeros((T, H * VD), dtype=np.float32)
for h in range(H): ref2[:, h * VD:(h + 1) * VD] = c_ref2[h]
diff('FINAL context vs own-stage ref', vals['out'][:T], ref2)
