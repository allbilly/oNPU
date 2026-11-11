"""CPU-emulated FP16 chain discriminator for the degenerate MLA prefill output (Lead runs on hardware).

Purpose: separate the two remaining hypotheses WITHOUT a debug tap in the frozen tree.
  H1: the real operands / the chain math are wrong (would reproduce on CPU).
  H2: the NPU plan execution/state is corrupt (chain math on CPU is fine, generation normal).

Mechanism: monkeypatch `MLANPUAttention.__call__` (no tree edit) to compute the SAME intended
unabsorbed math with plain CPU tinygrad ops + the shipped softmax-pack CPU kernel (fp16 rounding
emulated with .half().float() at the same points the NPU rounds). For block 0 it also computes the
shipped CPU-exact reference (projections.query -> fused attention -> projections.value) from the
SAME real tensors, and stashes max|diff| scalars printed after the run.

Run (Lead, hardware; ~2-3 min; not a benchmark for timing):
  cd /home/orangepi/tg-exp-attnnpu
  JIT=0 python /home/orangepi/oNPU/analysis/minicpm3/prefill/attn-npu/wiring/gate/debug/cpu_emu_discriminator.py
Output: the 4 generated ids + `DBG diff ...` lines. Interpret:
  - ids non-degenerate AND block0 final diff ~1e-3  -> H2: NPU plan/state corruption; fix in wiring.
  - ids degenerate OR block0 final diff O(1)        -> H1: operands/math; iterate offline on the dump.
"""
import os, sys
import numpy as np

TREE = '/home/orangepi/tg-exp-attnnpu'
sys.path.insert(0, TREE)
os.environ.setdefault('JIT', '0')
os.environ['DEV'] = 'CPU'
WIN = ('ONPU_MLA_CAUSAL_WORK=1 ONPU_MLA_FUSED_SOFTMAX=1 ONPU_CPU_MLA_PROJECTION_POOL=1 ONPU_SWIGLU_PREFILL_ROWS=4 '
  'ONPU_FFN_PACKED_UPLOAD=1 ONPU_INT8_NATURAL2304=1 ONPU_NPU_DOMAINS=3 ONPU_NPU_DOMAIN_BYTES=3221225472 ONPU_CPU_TOKEN_INPUTS=1 '
  'ONPU_ZERO_PAD_VIEWS=1 ONPU_REPLAY_BORROW_OUTPUTS=1 ONPU_REPLAY_BORROW_BATCH=1 ONPU_REPLAY_NATIVE_FROM=1 ONPU_REPLAY_NATIVE_FROM_LARGE=1 '
  'ONPU_INT8_DECODE_NARROW_CBUF=0 ONPU_SWIGLU_K_SPLIT=0 ONPU_SHARED_HOST_POOL=0 ONPU_MERGE_SUBMITS=2 ONPU_REPLAY_FAST_VALID=1 '
  'ONPU_BLOCK_DOMAIN_ORDER=1 ONPU_MLA_HEAD_BLOCK=4 ONPU_MLA_PROJ_BLOCKED=1 ONPU_MLA_QK_SOFTMAX=1 ONPU_MLA_FUSED_ATTN=1 '
  'ONPU_MLA_FUSED_QUERY=1 ONPU_CPU_RMS_ALL_WIDTHS=1 ONPU_HOST_REALIZE_NORM_WEIGHTS=1 ONPU_NORM_QUANT_DECODE=1 ONPU_FFN_GROUP_POOL_ALL=1 '
  'ONPU_FFN_DOWN_MERGE=1 ONPU_CPU_RMS_ALL_ROWS=1 ONPU_CPU_DECODE_POOL=1 ONPU_HOST_POOL_WFE=1 ONPU_DECODE_HOST_WFE=0 '
  'ONPU_EXP2_SCALE_BITS=1 ONPU_INT8_SDK_PREFILL=0 ONPU_ATTN_FP16_NPU=1 ONPU_STATIC_PREFILL=1').split()
for kv in WIN:
    k, _, v = kv.partition('=')
    os.environ[k] = v

from tinygrad import Tensor, Device, dtypes
from tinygrad.llm.kernels import rockchip_mla_npu_attn as M
from tinygrad.runtime.support import rockchip_mla_npu_pack as P
from tinygrad.llm.kernels.rockchip_padding import capacity_input

H, CAP, NOPE, ROPE, VD, LAT = 40, 128, 64, 32, 64, 256
dbg = {'done': False, 'scalars': {}, 'ids': None}

_orig_init, _orig_call, _orig_conf = M.MLANPUAttention.__init__, M.MLANPUAttention.__call__, M.configure_prefill

def patched_init(self, key_b, value_b, pool=None):
    _orig_init(self, key_b, value_b, pool)
    self.dbg_key = key_b.cast(dtypes.float)      # (h, latent, nope)
    self.dbg_val = value_b.cast(dtypes.float)    # (h, v, latent)

def patched_conf(model, pool=None):
    n = _orig_conf(model, pool)
    from tinygrad.llm.model import MLATransformerBlock
    blocks = [b for b in getattr(model, 'blk', []) if isinstance(b, MLATransformerBlock)]
    for i, b in enumerate(blocks):
        h = getattr(b, 'npu_mla_prefill_attn', None)
        if h is not None:
            h.block_index, h.block = i, b
    print(f'DBG installed {n} hooks')
    return n

def rnd(x):  # fp16 round-trip, the only precision loss the NPU plan applies to its operands
    return x.cast(dtypes.half).cast(dtypes.float)

def patched_call(self, q_nope, q_rope, c_kv, k_rope, start, rows):
    if int(getattr(self, 'block_index', -1)) != 0 or dbg['done']:
        return _orig_call(self, q_nope, q_rope, c_kv, k_rope, start, rows)
    dbg['done'] = True
    dq, dr = capacity_input(q_nope), capacity_input(q_rope)
    dk, dkr = capacity_input(c_kv), capacity_input(k_rope)
    qn = dq.reshape(H, CAP, NOPE); qr = dr.reshape(H, CAP, ROPE)
    c = dk.reshape(CAP, LAT); kr = dkr.reshape(CAP, ROPE)

    # ---- FP16-emulated unabsorbed chain ----
    c16 = rnd(c)
    exp_lhs = c16.reshape(1, CAP, LAT).expand(H, CAP, LAT)
    k_nope = exp_lhs @ self.dbg_key                 # (h,cap,64) fp32 accum
    v_exp = exp_lhs @ self.dbg_val.transpose(1, 2)                  # (h,cap,64)
    qa = rnd(qn).cat(rnd(qr), dim=-1)                               # (h,cap,96)
    K = rnd(k_nope).cat(rnd(kr).reshape(1, CAP, ROPE).expand(H, CAP, ROPE), dim=-1)
    scores = qa @ K.transpose(1, 2)                                 # (h,cap,cap)
    prob = P.mla_npu_pack_prob(scores, 0, CAP).cast(dtypes.float)   # fp16 P (shipped exact-order kernel)
    ctx = prob @ rnd(v_exp)                                         # (h,cap,64)
    final = ctx.permute(1, 0, 2).reshape(CAP, H * VD)               # token-major (cap, h*64+d)
    out = final.reshape(1, CAP, H * VD)
    rows_in = rows

    # ---- CPU-exact reference on the SAME real tensors (block 0 only) ----
    try:
        b = self.block
        cache = c.reshape(1, 1, CAP, LAT).cat(kr.reshape(1, 1, CAP, ROPE), dim=-1)  # == k_store for chunk 0
        q_abs = b.cpu_mla_projections.query(dq)
        cctx = b.cpu_mla_attention.query_key_softmax_value(q_abs, cache, 0, rope=dr)
        ref = b.cpu_mla_projections.value(cctx).transpose(1, 2).reshape(1, CAP, H * VD)
        dbg['scalars']['final_max_abs_diff'] = (out - ref).abs().max()
        # stage diagnostics vs unrounded reference
        exp_ref = c.reshape(1, CAP, LAT).expand(H, CAP, LAT)
        dbg['scalars']['k_nope_max_abs_err'] = (k_nope - exp_ref @ self.dbg_key).abs().max()
        dbg['scalars']['v_max_abs_err'] = (v_exp - exp_ref @ self.dbg_val.transpose(1, 2)).abs().max()
        dbg['scalars']['q_nope_finite'] = qn.reshape(-1).isfinite().all().cast(dtypes.float)
        dbg['scalars']['c_kv_finite'] = c.reshape(-1).isfinite().all().cast(dtypes.float)
    except Exception as exc:
        print('DBG reference failed:', repr(exc), flush=True)

    return out[:, :rows_in, :] if not isinstance(rows_in, int) or rows_in != CAP else out

M.MLANPUAttention.__init__, M.MLANPUAttention.__call__, M.configure_prefill = patched_init, patched_call, patched_conf

ckpt = '/home/orangepi/vlm-bench/baseline-20261021/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf'
tok = '/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens'
os.makedirs('/tmp/minicpm/debug', exist_ok=True)
flags = [f'--checkpoint={ckpt}', f'--input={tok}', '--tokens=4', '--warmups=1', '--runs=1',
         '--report=/tmp/minicpm/debug/cpu_emu_report.json',
         '--device=CPU', '--precision=int8', '--prefill=on', '--decode=on', '--context=512', '--chunk-size=128',
         '--tile-columns=24384', '--defer-weight-realization', '--file-backed-cpu-weights', '--share-projection-weights',
         '--fuse-projections', '--cpu-attention', '--native-replay', '--fused-ffn', '--fused-qkv', '--cpu-norm', '--split-down',
         '--cpu-pool', '--cpu-prefill-pool', '--cpu-fast-softmax', '--cache-cleaning', '--wake-helper', '--cpu-mla-weights',
         '--cpu-mla-attention', '--cpu-mla-projections', '--cpu-mla-pack-once', '--cpu-mla-decode-pool',
         '--trim-preparation-cache', '--fused-swiglu-ffn', '--fused-swiglu-decode']
sys.argv = [sys.argv[0]] + flags
from extra.rockchip import benchmark_inference as bi
bi.main()

print('DBG ===== CPU-emulated FP16 chain result =====', flush=True)
try:
    import json
    r = json.load(open('/tmp/minicpm/debug/cpu_emu_report.json'))
    for t in r.get('trials', []):
        print('DBG ids', 'warmup' if t.get('warmup') else 'measured', t.get('generated_ids'), flush=True)
except Exception as e:
    print('DBG no report', e, flush=True)
for k, v in dbg['scalars'].items():
    try:
        print(f'DBG {k} = {float(v.numpy()):.4e}', flush=True)
    except Exception as e:
        print(f'DBG {k} unrealized ({e})', flush=True)
print('DBG non-degenerate expectation: 4 ids not a 2/3-cycle; final_max_abs_diff ~1e-3 => H2 (NPU state), O(1) => H1 (math/operands)', flush=True)
