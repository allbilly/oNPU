"""Independent numpy reference for the MiniCPM3 MLA prefill NPU-attention host packs.

CPU-only. Ported from npu-fuse's verified `verify_attn_pack_layout.py` (byte-exact
against the C prototype `attn_pack_bench_check.c`), extended with:

* the production API layouts (head-major expansion inputs, token-major context unpack),
* the **shipped** softmax arithmetic from `tinygrad/llm/kernels/rockchip_mla_attention.c`
  (`mla_qk_softmax_part`, the kernel behind `CPU:rockchip_cpu_mla_fused_attn`):
  causal end = start+row+1, `-inf` tail inside [0,total), sequential max over all
  total keys, `(s-max)*log2e`, the `rockchip_exp2_vector` polynomial with the
  `ONPU_EXP2_FAST_PATH=1 ONPU_EXP2_SCALE_BITS=1` (shipped A/B) branch structure,
  sequential lane sum, per-element divide,
* the exact `rockchip_exp2_vector` bit-level semantics (fast path + the
  slow/checked path used for |x| >= 125, +-inf and NaN), which matters for the
  masked tail and for full-range safety.

All arithmetic is done with numpy float32 scalar/array ops, one rounding per
operation (no FMA), matching the kernel compiled with `-ffp-contract=off` (the
required integration detail npu-fuse measured: default FMA contraction flips
8/655360 probability elements by 1 fp16 ulp).

Geometry (production): heads=40, capacity=128, nope=64, rope=32, v=64, latent=256,
context<=512.  Logical output layouts:
  query  (heads, capacity, 96)       fp16 row-major LHS
  expand (heads, capacity, 256)      fp16 row-major LHS (c_kv replicated)
  k      (heads, 8, 3, 16, 32)       fp16 N16K32 QK RHS  (n=keys, k=96)
  v      (heads, 4, 4, 16, 32)       fp16 N16K32 PV RHS  (n=v, k=keys)
  prob   (heads, capacity, 128)      fp16 PV LHS
  out    (rows, heads*64)            fp32 token-major
"""
from __future__ import annotations
import math
import numpy as np

HEADS, CAPACITY, PAD = 40, 128, 128
NOPE, ROPE, QKD = 64, 32, 96
VDIM, LATENT = 64, 256
LOG2E = np.float32(1.4426950216293335)
QK_SCALE = np.float32(1.0 / math.sqrt(float(QKD)))
F16 = np.float16
# shipped exp2 polynomial (rockchip_cpu._EXP2_POLYNOMIAL), constants as fp32
_POLY = tuple(np.float32(v) for v in (0.00015359208919107914, 0.0013392627006396651,
                                     0.009618384763598442, 0.055503472685813904,
                                     0.24022644758224487, 0.6931471824645996, 1.0))
_FAST_ABS_LIMIT = 0x42fa0000   # 125.0f bits


def _fp32(x) -> np.ndarray: return np.asarray(x, dtype=np.float32)


def _exp2_poly(s: np.ndarray) -> np.ndarray:
  y = _POLY[0]
  for c in _POLY[1:]: y = np.float32(y * s + c)
  return y


def _exp2_slow(x: np.ndarray) -> np.ndarray:
  """`rockchip_exp2_slow`: checked range/NaN path of the shipped kernel."""
  x = _fp32(x)
  nan = x != x
  inf = np.isinf(x)
  safe = np.where(inf | nan, np.float32(0.0), x)
  q = np.trunc(safe + np.where(safe < 0, np.float32(-0.5), np.float32(0.5))).astype(np.int32)
  q1 = q >> 1                                     # gcc arithmetic shift
  s = _fp32(safe - q.astype(np.float32))
  y = _exp2_poly(s).astype(np.float32)
  y = _fp32(y * ((q1 + 127) << 23).astype(np.int32).view(np.float32))
  y = _fp32(y * ((q - q1 + 127) << 23).astype(np.int32).view(np.float32))
  y = np.where(x >= np.float32(128.0), np.float32(np.inf), y)
  y = np.where(x < np.float32(-150.0), np.float32(0.0), y)
  y = np.where(nan, np.float32(np.nan), y)
  return y.astype(np.float32)


def exp2_vec(x: np.ndarray) -> np.ndarray:
  """`rockchip_exp2_vector` with the shipped ONPU_EXP2_FAST_PATH/SCALE_BITS path.

  The real kernel decides per 4-lane vector; value-wise both paths agree for
  |x| < 125 by construction, so this lane-wise form is equivalent.
  """
  x = _fp32(x)
  mag = (x.copy().view(np.int32) & np.int32(0x7fffffff)).astype(np.int64)
  if x.size and int(mag.max()) >= _FAST_ABS_LIMIT: return _exp2_slow(x)
  q = np.trunc(x + np.where(x < 0, np.float32(-0.5), np.float32(0.5))).astype(np.int32)
  s = _fp32(x - q.astype(np.float32))
  y = _exp2_poly(s).astype(np.float32)
  yb = y.copy().view(np.int32).astype(np.int64)
  bits = (yb + q.astype(np.int64) * 0x800000).astype(np.uint32)
  return bits.view(np.float32).astype(np.float32)


def softmax_prob(scores: np.ndarray, start: int = 0, rows: int = CAPACITY) -> np.ndarray:
  """Exact shipped-arithmetic causal softmax -> fp16 P payload (head, row, key<=PAD).

  scores: (HEADS, rows, PAD) float32 QK results (raw dots, no scale applied).
  Keys >= start+row+1 are -inf-masked exactly like `mla_qk_softmax_part`; the
  output tail [start+rows, PAD) is zero.
  """
  scores = np.asarray(scores, dtype=np.float32)
  if scores.shape != (HEADS, rows, PAD): raise ValueError(f'Unsupported score shape {scores.shape}')
  total = start + rows
  if not 1 <= total <= PAD: raise ValueError('Softmax window exceeds the padded score buffer')
  out = np.zeros((HEADS, rows, PAD), dtype=F16)
  for h in range(HEADS):
    for r in range(rows):
      end = start + r + 1
      sc = np.empty(total, dtype=np.float32)
      sc[:end] = (scores[h, r, :end] * QK_SCALE).astype(np.float32)
      if end < total: sc[end:] = np.float32(-np.inf)
      maximum = np.float32(-np.inf)
      for k in range(total):
        if maximum < sc[k]: maximum = sc[k]
      e = np.empty(total, dtype=np.float32)
      ssum = np.float32(0.0)
      k = 0
      while k + 4 <= total:
        x = ((sc[k:k + 4] - maximum).astype(np.float32) * LOG2E).astype(np.float32)
        ev = exp2_vec(x)
        e[k:k + 4] = ev
        ssum = np.float32(ssum + ev[0]); ssum = np.float32(ssum + ev[1])
        ssum = np.float32(ssum + ev[2]); ssum = np.float32(ssum + ev[3])
        k += 4
      while k < total:
        x = np.float32((sc[k] - maximum) * LOG2E)
        ev = exp2_vec(np.full(4, x, dtype=np.float32))
        e[k] = ev[0]; ssum = np.float32(ssum + ev[0])
        k += 1
      p = (e / ssum).astype(np.float32)
      out[h, r, :total] = p.astype(F16)
  return out


# ---- 6 production packers ---------------------------------------------------

def pack_query(q_nope: np.ndarray, q_rope: np.ndarray, rows: int = CAPACITY) -> np.ndarray:
  """(1,heads,cap,64)+(1,heads,cap,32) f32 -> (heads,rows,96) fp16 row-major LHS."""
  qn = np.asarray(q_nope, dtype=np.float32).reshape(HEADS, -1, NOPE)[:, :rows]
  qr = np.asarray(q_rope, dtype=np.float32).reshape(HEADS, -1, ROPE)[:, :rows]
  out = np.empty((HEADS, rows, QKD), dtype=F16)
  out[..., :NOPE] = qn.astype(F16)
  out[..., NOPE:] = qr.astype(F16)
  return out


def pack_expand_lhs(c_kv: np.ndarray, rows: int = CAPACITY) -> np.ndarray:
  """(1,rows,256) f32 c_kv -> (heads,rows,256) fp16 replicated row-major LHS."""
  ck = np.asarray(c_kv, dtype=np.float32).reshape(rows, LATENT)
  return np.broadcast_to(ck.astype(F16), (HEADS, rows, LATENT)).copy()


def pack_k(k_nope: np.ndarray, k_rope: np.ndarray, rows: int = CAPACITY) -> np.ndarray:
  """k_nope (heads,rows,64) f32 + k_rope (1,1,rows,32) f32 -> QK RHS (heads,8,3,16,32) fp16."""
  kn = np.asarray(k_nope, dtype=np.float32).reshape(HEADS, -1, NOPE)[:, :rows]
  kr = np.asarray(k_rope, dtype=np.float32).reshape(rows, ROPE)
  k = np.empty((HEADS, rows, QKD), dtype=F16)
  k[..., :NOPE] = kn.astype(F16)
  k[..., NOPE:] = kr.astype(F16)[None]
  return k.reshape(HEADS, PAD // 16, 16, QKD // 32, 32).transpose(0, 1, 3, 2, 4).copy()


def pack_v(v_exp: np.ndarray, rows: int = CAPACITY) -> np.ndarray:
  """v expansion (heads,rows,64) f32 -> PV RHS (heads,4,4,16,32) fp16 (n=v, k=keys)."""
  v = np.asarray(v_exp, dtype=np.float32).reshape(HEADS, -1, VDIM)[:, :rows]
  vk = np.transpose(v, (0, 2, 1)).astype(F16)          # (heads, vdim, keys)
  return vk.reshape(HEADS, VDIM // 16, 16, PAD // 32, 32).transpose(0, 1, 3, 2, 4).copy()


def unpack_context(ctx: np.ndarray, rows: int = CAPACITY) -> np.ndarray:
  """PV result (heads,rows,64) f32 -> token-major (rows, heads*64) f32."""
  c = np.asarray(ctx, dtype=np.float32).reshape(HEADS, -1, VDIM)[:, :rows]
  return np.transpose(c, (1, 0, 2)).reshape(rows, HEADS * VDIM).astype(np.float32)


PACKERS = {
  'query': pack_query, 'expand_lhs': pack_expand_lhs, 'k': pack_k, 'v': pack_v,
  'prob': softmax_prob, 'unpack': unpack_context,
}
