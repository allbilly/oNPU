"""Exact-byte layout verification for the MLA NPU-attention host pack/unpack kernels.

CPU-only. Recomputes every packed destination buffer from the dumped source buffers with numpy
(f16 = IEEE binary16 round-to-nearest-even, matching __fp16 casts) and compares byte-for-byte.
Also recomputes the exact-order softmax and the fused unpack+quantize.

Run: python3 verify_attn_pack_layout.py [checkout_dir]
Exits non-zero on any mismatch.
"""
import sys
from pathlib import Path
import numpy as np

HEADS, CAP, ROWS, PAD = 40, 128, 128, 128
NOPE, ROPE, VDIM, LATENT = 64, 32, 64, 256
QKD = NOPE + ROPE
d = Path(sys.argv[1] if len(sys.argv) > 1 else 'checkout')

def load(name, dt): return np.fromfile(d / name, dtype=dt)
q_nope = load('q_nope.f32', '<f4'); q_rope = load('q_rope.f32', '<f4')
knope = load('knope.f32', '<f4'); v = load('v.f32', '<f4'); krope = load('krope.f32', '<f4')
cache = load('cache.f32', '<f4'); scores = load('scores.f32', '<f4'); pv = load('pv.f32', '<f4')
qa = load('qa.f16', '<f2'); ka = load('ka.f16', '<f2'); va = load('va.f16', '<f2')
prob = load('prob.f16', '<f2'); exp_payload = load('exp_payload.f16', '<f2')
quant = load('quant.i8', np.int8); qscale = load('quant_scale.f32', '<f4')

def h(x): return np.asarray(x, dtype=np.float32).astype(np.float16)
fails = []
def check(name, got, want):
    got = np.asarray(got); want = np.asarray(want)
    if got.shape != want.shape:
        fails.append((name, 'shape', got.shape, want.shape)); return
    bad = np.count_nonzero(got.view(np.uint16) != want.view(np.uint16)) if got.dtype == np.float16 \
        else np.count_nonzero(got != want)
    print(f'{name:28s} {"OK" if bad == 0 else "MISMATCH"} elements={got.size} bad={bad}')
    if bad: fails.append((name, 'value', int(bad)))

# 1. qa: row-major (heads, cap, qk_dim) fp16 = [q_nope | q_rope]
q_n = q_nope.reshape(HEADS, CAP, NOPE); q_r = q_rope.reshape(HEADS, CAP, ROPE)
want_qa = np.concatenate([q_n.astype(np.float16), q_r.astype(np.float16)], axis=-1)
check('qa (q row-major payload)', qa.reshape(HEADS, CAP, QKD), want_qa)

# 2. ka: (heads, nblock=cap/16, kblock=qkd/32, ninner=16, kinner=32) fp16
#    source (key, dim) = knope[key][head*NOPE+dim] / krope[key][dim-NOPE]
kn = knope.reshape(CAP, HEADS, NOPE); kr = krope.reshape(CAP, ROPE)
want_ka = np.zeros((HEADS, CAP, QKD), dtype=np.float16)
for hh in range(HEADS):
    want_ka[hh, :, :NOPE] = kn[:, hh, :].astype(np.float16)
    want_ka[hh, :, NOPE:] = kr.astype(np.float16)
want_ka = want_ka.reshape(HEADS, CAP // 16, 16, QKD // 32, 32).transpose(0, 1, 3, 2, 4).reshape(-1)
check('ka (QK RHS N16K32)', ka, want_ka)

# 3. va: (heads, nblock=v/16, kblock=cap/32, ninner=16, kinner=32) fp16 ; n=v-dim, k=key
vv = v.reshape(CAP, HEADS, VDIM)
want_va = np.zeros((HEADS, VDIM, CAP), dtype=np.float16)  # [head][vdim][key]
for hh in range(HEADS): want_va[hh] = vv[:, hh, :].T.astype(np.float16)
want_va = want_va.reshape(HEADS, VDIM // 16, 16, CAP // 32, 32).transpose(0, 1, 3, 2, 4).reshape(-1)
check('va (PV RHS N16K32)', va, want_va)

# 4. prob: exact-order causal softmax, probs rounded to fp16, masked positions zero
SCALE = np.float32(1.0 / np.sqrt(96.0))   # MLA score scale
POLY = [np.float32(x) for x in (0.00015359208919107914, 0.0013392627006396651, 0.009618384763598442,
                                0.055503472685813904, 0.24022644758224487, 0.6931471824645996, 1.0)]
def exp2v(x32):
    x = np.float32(x32)
    q = np.trunc(x + np.float32(-0.5 if x < 0 else 0.5)).astype(np.int32)
    s = np.float32(x - np.float32(q))
    y = POLY[0]
    for c in POLY[1:]: y = np.float32(y * s + c)
    yi = y.view(np.int32) + (q.astype(np.int32) * np.int32(0x800000))
    return yi.astype(np.int32).view(np.float32)
want_prob = np.zeros((HEADS, CAP, PAD), dtype=np.float16)
for hh in range(HEADS):
    for r in range(CAP):
        end = r + 1
        sc = (scores.reshape(HEADS, CAP, PAD)[hh, r, :end].astype(np.float32) * SCALE).astype(np.float32)
        maximum = np.float32(np.max(sc))
        e = np.empty(end, dtype=np.float32); ssum = np.float32(0.0); t = 0
        while t + 4 <= end:
            for j in range(4):
                e[t + j] = exp2v(np.float32((sc[t + j] - maximum) * np.float32(1.4426950216293335)))
                ssum = np.float32(ssum + e[t + j])
            t += 4
        while t < end:
            e[t] = exp2v(np.float32((sc[t] - maximum) * np.float32(1.4426950216293335)))
            ssum = np.float32(ssum + e[t]); t += 1
        want_prob[hh, r, :end] = np.asarray(e / ssum, dtype=np.float16)
check('prob (exact-order softmax fp16)', prob.reshape(HEADS, CAP, PAD), want_prob)

# 5. exp_payload: (heads=40, cap, LATENT) fp16 replication of c_kv = cache[:, :256]
c_kv = cache.reshape(CAP, 288)[:, :LATENT].astype(np.float16)
want_exp = np.broadcast_to(c_kv, (HEADS, CAP, LATENT)).reshape(-1)
check('exp_payload (lhs replication)', exp_payload, want_exp)

# 6. unpack+quantize: token-major row + exact dynamic quantize of the PV result
pvm = pv.reshape(HEADS, CAP, VDIM)
want_q = np.zeros((ROWS, HEADS * VDIM), dtype=np.int8); want_s = np.zeros(ROWS, dtype=np.float32)
for r in range(ROWS):
    row = np.concatenate([pvm[hh, r] for hh in range(HEADS)]).astype(np.float32)
    largest = np.float32(np.max(np.abs(row)))
    scale = np.float32(largest / np.float32(127.0))
    if scale < np.float32(1e-8): scale = np.float32(1e-8)
    inv = np.float32(np.float32(1.0) / scale)
    q = np.rint((row * inv).astype(np.float32)).astype(np.int32)
    want_q[r] = np.clip(q, -127, 127); want_s[r] = scale
check('quant codes (PV unpack+quant)', quant.reshape(ROWS, HEADS * VDIM), want_q)
check('quant scales', qscale, want_s)

print()
if fails:
    print('FAILED:', fails); sys.exit(1)
print('ALL LAYOUT/ARITHMETIC CHECKS PASS (byte-exact against independent numpy reference)')
