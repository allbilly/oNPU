#!/usr/bin/env python3
"""Independent CPU oracle audit of the four FP16 MLA attention grouped packs (task-28 item 2/3).

Run:  DEV=CPU python abiaudit/audit_packs_oracle.py --tree /home/orangepi/tg-exp-attnnpu
(CPU only, no NPU; compiles the pack kernels once, low RSS, < 10 s warm).

For each plan it builds realistic operands (same shapes/scales as the MiniCPM3-4B MLA prefill
chunk), runs the real pack kernel, then *simulates the device ABI semantics* in numpy exactly as
`RockchipGroupedMatmul`/`_matmul_body(row_major=True)` executes it:

    per group g: out[g] (m x n, f32, row-major) = lhs[g] (m x k, fp16 row-major) @ W[g]^T
    where W[g] (n x k, fp16) is the 5-D N16K32 blocked payload in `rhs[g]` (n*k*2 bytes).

and compares against the intended absorbed/unabsorbed FP32 math. Also checks the unpack inverse
((G,cap,64) f32 -> (cap, G*64) token-major, [r, h*64+d]) and the softmax pack (mask end=start+row+1,
zero tail, scale 1/sqrt(96), exact-order fp32 with the shipped exp2 two-path) up to fp16 ulp.

Verdicts printed per plan: OK / SUSPECT (<evidence>).
"""
import argparse, sys
import numpy as np

ap = argparse.ArgumentParser()
ap.add_argument('--tree', default='/home/orangepi/tg-exp-attnnpu')
ap.add_argument('--tol', type=float, default=2e-3, help='gross-error threshold vs fp32 oracle')
a = ap.parse_args()
sys.path.insert(0, a.tree)

G, CAP, NOPE, ROPE, VDIM, LAT, QKD = 40, 128, 64, 32, 64, 256, 96
SCALE = np.float32(1.0 / np.sqrt(96.0))
LOG2E = np.float32(1.4426950216293335)

verdicts = []
def verdict(item, ok, detail):
  verdicts.append((item, ok, detail))
  print(f'  [{ "OK    " if ok else "SUSPECT"}] {item}: {detail}')


def blocked_to_nk(blocked, n, k):
  """5-D N16K32 per-group payload -> row-major (n,k) matrix the device multiplies against."""
  return np.asarray(blocked, np.float32).reshape(n // 16, k // 32, 16, 32).transpose(0, 2, 1, 3).reshape(n, k)


def n16k32(a2d, n, k):
  return np.asarray(a2d, np.float16).reshape(n // 16, 16, k // 32, 32).transpose(0, 2, 1, 3).reshape(n // 16, k // 32, 16, 32)


def exp2_ref(x):
  return np.exp2(np.float64(x))


def softmax_ref(scores, start=0, rows=CAP):
  out = np.zeros((G, CAP, CAP), np.float16)
  for h in range(G):
    for r in range(rows):
      end = start + r + 1
      sc = (scores[h, r, :end].astype(np.float32) * SCALE).astype(np.float32)
      mx = np.float32(-3.402823466e+38)
      for t in range(end): mx = mx if mx >= sc[t] else sc[t]
      e = np.float32(0.0); ev = np.empty(end, np.float32)
      for t in range(end):
        ev[t] = np.float32(exp2_ref(np.float32((sc[t] - mx) * LOG2E)))
        e = np.float32(e + ev[t])
      out[h, r, :end] = np.asarray(ev / e, dtype=np.float16)
  return out


def rel(got, want):
  got, want = np.asarray(got, np.float32), np.asarray(want, np.float32)
  den = float(np.abs(want).max()) + 1e-9
  return float(np.abs(got - want).max() / den)


def main():
  from tinygrad import Tensor
  from tinygrad.runtime.support import rockchip_mla_npu_pack as P
  rng = np.random.default_rng(2803)

  # ---- operands at realistic scale (rmsnorm'd latent ~N(0,1), raw q ~N(0,8), weights fp16 ~N(0,0.06))
  c = rng.normal(0, 1.0, (CAP, LAT)).astype(np.float32)
  qn = rng.normal(0, 8.0, (G, CAP, NOPE)).astype(np.float32)
  qr = rng.normal(0, 8.0, (G, CAP, ROPE)).astype(np.float32)
  kr = rng.normal(0, 1.0, (CAP, ROPE)).astype(np.float32)
  wk = rng.normal(0, 0.06, (G, NOPE, LAT)).astype(np.float16)   # attn_k_b: (h, latent, nope)
  wv = rng.normal(0, 0.06, (G, VDIM, LAT)).astype(np.float16)   # attn_v_b: (h, v, latent)

  # ================= expansion K: c_kv @ W_kb =================
  exp_lhs = P.mla_npu_pack_expand_lhs(Tensor(c, device='CPU').realize(), CAP, CAP).numpy()  # (G,CAP,LAT)
  wkb_dev = n16k32(np.stack([wk[h].T for h in range(G)]).reshape(G * NOPE, LAT), NOPE, LAT)  # 5-D (G,4,8,16,32)
  got = np.stack([exp_lhs[h].astype(np.float16) @ blocked_to_nk(wkb_dev[h], NOPE, LAT).T for h in range(G)])
  want = np.stack([c.astype(np.float16).astype(np.float32) @ wk[h].T.astype(np.float32) for h in range(G)])
  e1 = rel(got, want)
  verdict('expansion k_nope (ABI-9 rows=CAP cols=NOPE depth=LAT)', e1 <= a.tol, f'rel={e1:.2e}')
  kn = got

  # ================= expansion V: c_kv @ W_vb =================
  wvb_dev = n16k32(np.stack([wv[h] for h in range(G)]).reshape(G * VDIM, LAT), VDIM, LAT)
  got = np.stack([exp_lhs[h].astype(np.float16) @ blocked_to_nk(wvb_dev[h], VDIM, LAT).T for h in range(G)])
  want = np.stack([c.astype(np.float16).astype(np.float32) @ wv[h].astype(np.float32).T for h in range(G)])
  e2 = rel(got, want)
  verdict('expansion v (ABI-9 rows=CAP cols=VDIM depth=LAT)', e2 <= a.tol, f'rel={e2:.2e}')
  ve = got

  # ================= QK K pack: nope(64)+rope(32) k-order =================
  ka = P.mla_npu_pack_k(Tensor(kn.astype(np.float32), device='CPU').realize(),
                        Tensor(kr, device='CPU').realize(), CAP).numpy()   # (G,8,3,16,32)
  ka_nk = np.stack([blocked_to_nk(ka[h], CAP, QKD) for h in range(G)])    # (G,CAP,96)
  want_k = np.empty((G, CAP, QKD), np.float32)
  want_k[:, :, :NOPE] = kn.astype(np.float16).astype(np.float32)
  want_k[:, :, NOPE:] = kr.astype(np.float16)[None]
  e3 = rel(ka_nk, want_k)
  verdict('QK K RHS N16K32 k-order nope(64)+rope(32)', e3 <= a.tol, f'rel={e3:.2e}')

  # ================= QK scores: qa @ ka^T =================
  qa = P.mla_npu_pack_query(Tensor(qn, device='CPU').realize(), Tensor(qr, device='CPU').realize(), CAP, CAP).numpy()
  want_qa = np.concatenate([qn.astype(np.float16), qr.astype(np.float16)], -1)
  e4 = rel(qa, want_qa)
  verdict('QK LHS row-major q_nope(64)+q_rope(32)', e4 <= a.tol, f'rel={e4:.2e}')
  probs = np.stack([qa[h].astype(np.float16).astype(np.float32) @ ka_nk[h].T for h in range(G)])  # (G,CAP,CAP)
  want_scores = np.einsum('hmk,hnk->hmn', want_qa.astype(np.float32), want_k.astype(np.float32), optimize=True)
  e5 = rel(probs, want_scores)
  verdict('QK device semantics (row-major lhs x blocked rhs)', e5 <= a.tol, f'rel={e5:.2e}')

  # ================= softmax pack (mask/scale/tail) =================
  prob = P.mla_npu_pack_prob(Tensor(probs, device='CPU').realize(), 0, CAP).numpy()
  want_prob = softmax_ref(probs)
  bad_bits = int(np.count_nonzero(prob.view(np.uint16) != want_prob.view(np.uint16)))
  maxabs = float(np.abs(prob.astype(np.float32) - want_prob.astype(np.float32)).max())
  verdict('softmax pack causal end=start+row+1, scale 1/sqrt96, zero tail',
          maxabs <= 2e-3, f'fp16-bit diffs={bad_bits}/{prob.size} max|d|={maxabs:.2e}')
  e6 = rel(prob, want_prob)
  verdict('softmax vs oracle (gross)', e6 <= a.tol, f'rel={e6:.2e}')

  # ================= PV V pack + device semantics =================
  va = P.mla_npu_pack_v(Tensor(ve.astype(np.float32), device='CPU').realize(), CAP).numpy()  # (G,4,4,16,32)
  va_nk = np.stack([blocked_to_nk(va[h], VDIM, CAP) for h in range(G)])  # (G,VDIM,CAP)
  want_v = np.stack([ve[h].astype(np.float16).astype(np.float32).T for h in range(G)])
  e7 = rel(va_nk, want_v)
  verdict('PV V RHS N16K32 (v_dim rows, keys cols)', e7 <= a.tol, f'rel={e7:.2e}')
  ctx = np.stack([prob[h].astype(np.float32) @ va_nk[h].T for h in range(G)])  # (G,CAP,VDIM)
  want_ctx = np.stack([want_prob[h].astype(np.float32) @ want_v[h].T for h in range(G)])
  e8 = rel(ctx, want_ctx)
  verdict('PV device semantics (row-major P x blocked V)', e8 <= a.tol, f'rel={e8:.2e}')

  # ================= unpack inverse (token-major h*64+d) =================
  out = P.mla_npu_unpack_context(Tensor(ctx.astype(np.float32), device='CPU').realize(), CAP).numpy()
  want_out = np.full((CAP, G * VDIM), np.nan, np.float32)
  for r in range(CAP):
    for h in range(G):
      want_out[r, h * VDIM:(h + 1) * VDIM] = want_ctx[h, r]
  e9 = rel(out, want_out)
  verdict('unpack (capacity, G*64) token-major, [r, h*64+d]', e9 <= a.tol, f'rel={e9:.2e}')

  # ================= absorbed-reference equivalence (final context) =================
  # unabsorbed P @ (c_kv W_vb^T) must equal absorbed (P @ c_kv) @ W_vb^T
  ctx_abs = np.stack([(want_prob[h].astype(np.float32) @ c.astype(np.float16).astype(np.float32)) @ wv[h].astype(np.float32).T
                      for h in range(G)])
  e10 = rel(want_ctx, ctx_abs)
  verdict('unabsorbed == absorbed FP32 reference math', e10 <= 1e-2, f'rel={e10:.2e}')

  fails = [v for v in verdicts if not v[1]]
  print()
  if fails:
    print(f'AUDIT SUSPECT: {len(fails)}/{len(verdicts)} checks failed: ' + ', '.join(v[0] for v in fails))
    return 1
  print(f'AUDIT OK: all {len(verdicts)} pack/ABI/unpack/softmax checks within tolerance (rel <= {a.tol})')
  return 0


if __name__ == '__main__':
  sys.exit(main())
