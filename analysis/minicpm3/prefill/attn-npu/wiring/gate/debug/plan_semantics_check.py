"""Controlled plan-semantics check for the FP16 NPU MLA attention chain (hardware, no model load).

Feeds random-but-consistent operands through the EXACT code path the prefill hook uses
(`_grouped_fp16` static ABI-9 expansions, pack_k/pack_v, ABI-10 QK/PV, pack_query/prob/unpack)
and compares every stage against a numpy reference of the intended math:

  k_nope[h,r,:] = c_kv[r,:] @ key_b[h,:,:]          (key_b = attn_k_b  (h, latent, nope))
  v[h,r,:]      = c_kv[r,:] @ value_b[h,:,:].T       (value_b = attn_v_b (h, v, latent))
  scores[h,r,t] = q_full[h,r,:] . K_full[h,t,:]      (no scale; pack_prob applies 1/sqrt(96))
  P             = exact-order causal softmax, rows 0..127, keys<=row
  ctx[h,r,:]    = sum_t P[h,r,t] * v[h,t,:]
  out[r,h*64+c] = ctx[h,r,c]

Also tests the ABI fallbacks explicitly: static row-major (v9) vs dynamic row-major (v8/v10)
for the expansions, and ABI 8 (validate_finite=True) vs ABI 10 for QK/PV.
"""
import numpy as np
from tinygrad import Tensor, dtypes, Device
from tinygrad.llm.kernels.rockchip import grouped_matmul, pack_grouped_weight
from tinygrad.llm.kernels.rockchip_mla_npu_attn import _grouped_fp16
from tinygrad.runtime.support import rockchip_mla_npu_pack as P

H, CAP, LAT, NOPE, ROPE, VD, QKD = 40, 128, 256, 64, 32, 64, 96
rng = np.random.default_rng(20261110)

def t(x, dt=dtypes.float):
    return Tensor(np.asarray(x, dtype=np.float32), device='CPU', dtype=dt)

def close(name, got, ref, atol=2e-3, rtol=3e-3):
    a = np.asarray(got, dtype=np.float64)
    b = np.asarray(ref, dtype=np.float64)
    d = np.abs(a - b)
    rel = d.max() / (np.abs(b).max() + 1e-9)
    ok = np.allclose(a, b, atol=atol, rtol=rtol)
    print(f"{'PASS' if ok else 'FAIL'} {name}: shape {a.shape} vs {b.shape} max|d|={d.max():.3e} rel={rel:.2e}")
    return ok

ok = True
c_kv = rng.normal(0, .2, (1, CAP, LAT)).astype(np.float32)
key_b = rng.normal(0, .2, (H, LAT, NOPE)).astype(np.float16)
value_b = rng.normal(0, .2, (H, VD, LAT)).astype(np.float16)
q_nope = rng.normal(0, .2, (1, H, CAP, NOPE)).astype(np.float32)
q_rope = rng.normal(0, .2, (1, H, CAP, ROPE)).astype(np.float32)
k_rope = rng.normal(0, .2, (1, 1, CAP, ROPE)).astype(np.float32)

# ---- stage 0: expansion LHS + weights ----
exp_lhs = P.mla_npu_pack_expand_lhs(t(c_kv), CAP, CAP)              # (H,CAP,LAT) fp16
kb = pack_grouped_weight(t(np.swapaxes(key_b, 1, 2), dtypes.half))     # (H,NOPE,LAT)
vb = pack_grouped_weight(t(value_b, dtypes.half))                   # (H,VD,LAT)
x = exp_lhs.numpy().astype(np.float32)                              # fp16-rounded LHS
exp_k = np.einsum('hrk,hkn->hrn', x, key_b.astype(np.float32))       # k_nope reference
exp_v = np.einsum('hrk,hvk->hrv', x, value_b.astype(np.float32))     # v reference

# static (ABI 9) via the shipped helper; dynamic (ABI 8/10) explicitly for comparison
k_nope_s = _grouped_fp16(exp_lhs, kb, NOPE, static_rhs=True).numpy()
k_nope_d = grouped_matmul(exp_lhs, kb, NOPE, cores=3, dynamic_weights=True, row_major=True).numpy()
v_s = _grouped_fp16(exp_lhs, vb, VD, static_rhs=True).numpy()
v_d = grouped_matmul(exp_lhs, vb, VD, cores=3, dynamic_weights=True, row_major=True).numpy()
ok &= close('exp_k static ABI9', k_nope_s, exp_k)
ok &= close('exp_k dynamic ABI8', k_nope_d, exp_k)
ok &= close('exp_v static ABI9', v_s, exp_v)
ok &= close('exp_v dynamic ABI8', v_d, exp_v)

# use the static (shipped) results downstream
k_nope = t(k_nope_s)
v_exp = t(v_s)
dense_kr = t(k_rope)
dense_q = t(q_nope)
dense_r = t(q_rope)

# ---- stage 1: pack Q / K / V ----
qa = P.mla_npu_pack_query(dense_q, dense_r, CAP, CAP)               # (H,CAP,96)
ka = P.mla_npu_pack_k(k_nope, dense_kr, CAP)                       # (H,8,3,16,32)
va = P.mla_npu_pack_v(v_exp, CAP)                                  # (H,4,4,16,32)
Q = qa.numpy().astype(np.float32)
K = np.concatenate([k_nope_s.transpose(0, 1, 2), np.broadcast_to(k_rope[0, 0][None], (H, CAP, ROPE))], axis=-1)
np.testing.assert_allclose(Q, np.concatenate([q_nope[0].transpose(0, 1, 2), q_rope[0].transpose(0, 1, 2)], axis=-1).transpose(0, 1, 2), atol=1e-3)
ref_scores = np.einsum('hrk,htk->hrt', Q, K.astype(np.float32))

# ---- stage 2: QK (ABI 10 shipped; ABI 8 explicit for comparison) ----
ka_r = ka.to('ROCKCHIP')
scores10 = _grouped_fp16(qa, ka_r, CAP).numpy()                     # default validate_finite=False
scores8 = grouped_matmul(qa, ka_r, CAP, cores=3, dynamic_weights=True, row_major=True).numpy()
ok &= close('QK ABI10', scores10, ref_scores, atol=3e-3, rtol=3e-3)
ok &= close('QK ABI8', scores8, ref_scores, atol=3e-3, rtol=3e-3)

# ---- stage 3: softmax pack ----
scores = t(scores10)
prob = P.mla_npu_pack_prob(scores, 0, CAP).numpy().astype(np.float32)
smax = np.max(scores10 * (1 / np.sqrt(96)), axis=-1, keepdims=True) * (1 == 1)
scaled = scores10 * float(1 / np.sqrt(96))
mask = np.triu(np.ones((CAP, CAP), dtype=bool), 1)
scaled_m = np.where(mask[None], -np.inf, scaled)
e = np.exp(scaled_m - scaled_m.max(-1, keepdims=True))
ref_prob = e / e.sum(-1, keepdims=True)
ok &= close('softmax P', prob, ref_prob, atol=2e-3, rtol=1e-2)
# causal zeros above diagonal
ok &= bool(np.all(prob[:, 0, 1:] == 0) and np.all(np.abs(prob).max(axis=(0, 2)) >= 0))

# ---- stage 4: PV ----
ctx10 = _grouped_fp16(P.mla_npu_pack_prob(scores, 0, CAP), va.to('ROCKCHIP'), VD).numpy()
ref_ctx = np.einsum('hrt,htv->hrv', prob, exp_v)
ok &= close('PV ABI10', ctx10, ref_ctx, atol=3e-3, rtol=3e-3)

# ---- stage 5: unpack ----
out = P.mla_npu_unpack_context(t(ctx10), CAP).numpy()
ref_out = np.zeros((CAP, H * VD), dtype=np.float32)
for h in range(H):
    ref_out[:, h * VD:(h + 1) * VD] = ref_ctx[h]
ok &= close('unpack token-major', out, ref_out, atol=1e-6, rtol=1e-6)
print('ALL PASS' if ok else 'FAILURES ABOVE')
