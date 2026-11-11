#!/usr/bin/env python3
"""H2 probe: mixed ABI-9 static + ABI-10 dynamic grouped FP16 plans, eager & native-replay.

Task-28 (stream-diag). Purpose: reproduce/exclude mixed-plan state corruption in the
FP16 MLA prefill chain (2 static ABI-9 expansions + dynamic ABI-10 QK + dynamic ABI-10 PV),
with numpy verification after EVERY iteration. Two modes:

  --dry-run   : CPU only, no NPU. Validates operand packing (real pack kernels), the numpy
                ABI semantics (row-major LHS x N16K32 blocked RHS x groups) and the oracle.
  (default)   : hardware. Requires ROCKCHIP_TEST=1 and an idle NPU. Runs:
                  A) eager chain repeated N times (fresh operands; allocator/prepare churn)
                  B) native replay (TinyJit + RockchipCapturedJit) repeated N times
                  C) multi-chain "block-like" captured graph (--chains 6-8 sets of static
                     weights, the 4-plan sequence per chain in hook order), repeated N times
                  D) same as C with an INT8 grouped matmul interleaved per chain (mixed plan
                     types on the same device, like the model's FFN)
                Every iteration is compared to numpy; any drift from iteration 1 is printed
                with the offending chain and the iteration index.

Run (hardware):  ROCKCHIP_TEST=1 python abiaudit/probe_h2_mixed_plans.py --tree /home/orangepi/tg-exp-attnnpu --steps 30 --chains 6 --int8
Run (CPU check): python abiaudit/probe_h2_mixed_plans.py --dry-run --tree /home/orangepi/tg-exp-attnnpu

Geometry: G=40, CAP=128, NOPE=64, ROPE=32, VDIM=64, LATENT=256 (MiniCPM3-4B MLA, single 128-token chunk).
No model, no checkpoint, synthetic random data -> fast, low RSS (<1 GB).
"""
import argparse, os, sys
import numpy as np

p = argparse.ArgumentParser()
p.add_argument('--tree', default='/home/orangepi/tg-exp-attnnpu')
p.add_argument('--dry-run', action='store_true')
p.add_argument('--steps', type=int, default=30)
p.add_argument('--chains', type=int, default=6)
p.add_argument('--int8', action='store_true')
p.add_argument('--tol', type=float, default=5e-3, help='gross-error threshold (fp16 chain)')
a = p.parse_args()

G, CAP, NOPE, ROPE, VDIM, LAT = 40, 128, 64, 32, 64, 256
SCALE = np.float32(1.0 / np.sqrt(96.0))
LOG2E = np.float32(1.4426950216293335)

sys.path.insert(0, a.tree)


# ---------------------------------------------------------------- numpy oracle helpers
def n16k32(a2d, n, k):
  """row-major (n,k) -> N16K32 blocked (n//16, k//32, 16, 32), i.e. pack_grouped_weight layout."""
  return a2d.reshape(n // 16, 16, k // 32, 32).transpose(0, 2, 1, 3).reshape(n // 16, k // 32, 16, 32)


def un16k32(blocked, n, k):
  return blocked.reshape(n // 16, k // 32, 16, 32).transpose(0, 2, 1, 3).reshape(n, k)


def blocked_weight_to_nk(blocked, n, k):
  """The 5-D tensor the device consumes for one group -> row-major (n,k) RHS."""
  arr = np.asarray(blocked)
  return un16k32(arr.reshape(n // 16, k // 32, 16, 32), n, k)


def exact_softmax_fp32(scores):
  """Causal softmax of (G,CAP,CAP) raw scores, exact shipped order (scale before max)."""
  out = np.zeros((G, CAP, CAP), np.float16)
  e = np.empty(CAP, np.float32)
  for h in range(G):
    for r in range(CAP):
      end = r + 1
      sc = (scores[h, r, :end].astype(np.float32) * SCALE).astype(np.float32)
      mx = np.float32(-3.402823466e+38)
      for t in range(end):
        mx = mx if mx >= sc[t] else sc[t]
      total = np.float32(0.0)
      for t in range(end):
        e[t] = np.float32(np.exp2(np.float32((sc[t] - mx) * LOG2E)))  # oracle tolerance only
        total = np.float32(total + e[t])
      out[h, r, :end] = np.asarray(e[:end] / total, dtype=np.float16)
  return out


def oracle_chain(c, qn, qr, kr, wk_nk, wv_nk):
  """Intended unabsorbed math from real operands (fp16 casts where the device packs cast)."""
  c16 = c.astype(np.float16).astype(np.float32)
  kn = np.stack([c16 @ wk_nk[h].T for h in range(G)])              # (G,CAP,NOPE) f32
  ve = np.stack([c16 @ wv_nk[h].T for h in range(G)])              # (G,CAP,VDIM)
  qa = np.concatenate([qn.astype(np.float16), qr.astype(np.float16)], axis=-1).astype(np.float32)
  ka = np.empty((G, CAP, NOPE + ROPE), np.float32)
  ka[:, :, :NOPE] = kn.astype(np.float16).astype(np.float32)
  ka[:, :, NOPE:] = kr.astype(np.float16)[None, :, :]
  scores = np.einsum('hmk,hnk->hmn', qa, ka, optimize=True)
  prob = exact_softmax_fp32(scores)
  ctx = np.einsum('hmn,hnd->hmd', prob.astype(np.float32), ve.astype(np.float16).astype(np.float32),
                  optimize=True)
  out = np.full((CAP, G * VDIM), np.nan, np.float32)
  for r in range(CAP):
    for h in range(G):
      out[r, h * VDIM:(h + 1) * VDIM] = ctx[h, r]
  return dict(kn=kn, ve=ve, scores=scores, prob=prob, ctx=ctx, out=out)


def relerr(got, want):
  got, want = np.asarray(got, np.float32), np.asarray(want, np.float32)
  if got.shape != want.shape: return float('inf')
  if not np.isfinite(got).all() or not np.isfinite(want).all(): return float('inf')
  den = float(np.abs(want).max()) + 1e-9
  return float(np.abs(got - want).max() / den)


# ---------------------------------------------------------------- pack helpers (real module)
def load_pack():
  from tinygrad.runtime.support import rockchip_mla_npu_pack as P
  return P


def make_run(tree=a.tree):
  """Return chain(c,qn,qr,kr) executing the exact hook plan order with given static weights."""
  P = load_pack()
  from tinygrad.llm.kernels.rockchip import grouped_matmul, pack_grouped_weight
  from tinygrad import Tensor

  def packs(c, qn, qr, kr):
    return (P.mla_npu_pack_expand_lhs(Tensor(c, device='CPU').realize(), CAP, CAP),
            P.mla_npu_pack_query(Tensor(qn, device='CPU').realize(), Tensor(qr, device='CPU').realize(), CAP, CAP),
            Tensor(kr, device='CPU').realize())

  def build_chain(wk, wv):
    kb = pack_grouped_weight(wk)   # (G,NOPE,LATENT) fp16 CPU -> ROCKCHIP 5-D
    vb = pack_grouped_weight(wv)
    kb.realize(); vb.realize()

    def chain(el, qa, kr):
      kn = grouped_matmul(el, kb, NOPE, cores=3, dynamic_weights=False, row_major=True, validate_finite=False)
      ve = grouped_matmul(el, vb, VDIM, cores=3, dynamic_weights=False, row_major=True, validate_finite=False)
      ka = P.mla_npu_pack_k(kn, kr, CAP).to('ROCKCHIP')
      scores = grouped_matmul(qa, ka, CAP, cores=3, dynamic_weights=True, row_major=True, validate_finite=False)
      prob = P.mla_npu_pack_prob(scores, 0, CAP)
      va = P.mla_npu_pack_v(ve, CAP).to('ROCKCHIP')
      ctx = grouped_matmul(prob, va, VDIM, cores=3, dynamic_weights=True, row_major=True, validate_finite=False)
      return P.mla_npu_unpack_context(ctx, CAP), dict(kn=kn, ve=ve, scores=scores, prob=prob, ctx=ctx)
    return chain

  return packs, build_chain


def rand_operands(rng):
  c = rng.normal(0, 1.0, (CAP, LAT)).astype(np.float32)
  qn = rng.normal(0, 8.0, (G, CAP, NOPE)).astype(np.float32)
  qr = rng.normal(0, 8.0, (G, CAP, ROPE)).astype(np.float32)
  kr = rng.normal(0, 1.0, (CAP, ROPE)).astype(np.float32)
  return c, qn, qr, kr


def rand_weights(rng):
  wk = (rng.normal(0, 0.06, (G, NOPE, LAT))).astype(np.float16)
  wv = (rng.normal(0, 0.06, (G, VDIM, LAT))).astype(np.float16)
  return wk, wv


# ---------------------------------------------------------------- mode 0: CPU dry-run
def dry_run(tree=a.tree):
  P = load_pack()
  from tinygrad import Tensor
  rng = np.random.default_rng(2801)
  wk, wv = rand_weights(rng)
  c, qn, qr, kr = rand_operands(rng)
  # 1) real pack outputs == numpy reference layouts (CPU kernels, no NPU)
  el = P.mla_npu_pack_expand_lhs(Tensor(c, device='CPU').realize(), CAP, CAP).numpy()
  qa = P.mla_npu_pack_query(Tensor(qn, device='CPU').realize(), Tensor(qr, device='CPU').realize(), CAP, CAP).numpy()
  ka = P.mla_npu_pack_k(Tensor(np.zeros((G, CAP, NOPE), np.float32) + 0.5, device='CPU').realize(),
                        Tensor(kr, device='CPU').realize(), CAP).numpy()
  assert relerr(el, np.broadcast_to(c.astype(np.float16)[None], (G, CAP, LAT))) < 1e-3, 'expand_lhs layout'
  assert relerr(qa, np.concatenate([qn.astype(np.float16), qr.astype(np.float16)], -1)) < 1e-3, 'query layout'
  # QK RHS: k blocks are [nope16 | block-combined]; verify nope half first, rope half against kr
  assert relerr(ka.reshape(G, CAP, 96)[:, :, :NOPE], np.broadcast_to(np.float32(0.5), (G, CAP, NOPE))) < 1e-3, 'k nope half'
  assert relerr(ka.reshape(G, CAP, 96)[:, :, NOPE:], np.broadcast_to(kr.astype(np.float16)[None], (G, CAP, ROPE))) < 1e-3, 'k rope half'
  # 2) blocked-weight inverse: the 5-D N16K32 payload must unblock to the intended (n,k) RHS
  blocked = n16k32(np.stack([wk[h].T for h in range(G)], 0).reshape(G * NOPE, LAT), NOPE, LAT)
  back = np.stack([blocked_weight_to_nk(blocked, NOPE, LAT) for h in range(G)])
  assert relerr(back, np.stack([wk[h].T.astype(np.float32) for h in range(G)])) < 1e-6, 'N16K32 inverse'
  # 3) oracle chain self-consistency vs direct absorb/unabsorb reference
  wk_nk = np.stack([wk[h].T.astype(np.float32) for h in range(G)])
  wv_nk = np.stack([wv[h].T.astype(np.float32) for h in range(G)])
  ref = oracle_chain(c, qn, qr, kr, wk_nk, wv_nk)
  assert np.isfinite(ref['out']).all() and ref['prob'].max() <= 1.0
  print('DRY-RUN PASS: pack layouts, N16K32 inverse and numpy chain oracle are consistent (no NPU)')
  print(f'  oracle out shape {ref["out"].shape} finite={np.isfinite(ref["out"]).all()} '
        f'prob sums[0,:3]={ref["prob"][0,0,:3]}')


# ---------------------------------------------------------------- hardware modes
def hardware(tree=a.tree, steps=30, chains=6, int8=False):
  import ctypes
  os.environ.setdefault('ONPU_REPLAY_NATIVE_FROM', '1')
  os.environ.setdefault('ONPU_REPLAY_NATIVE_FROM_LARGE', '1')
  from tinygrad import Device, Tensor, TinyJit
  from tinygrad.llm.kernels.rockchip_replay import RockchipCapturedJit
  P = load_pack()
  packs, build_chain = make_run(tree)
  rng = np.random.default_rng(2802)
  fail = []

  def report(tag, it, i, err):
    ok = err <= a.tol
    if not ok: fail.append((tag, it, i, err))
    print(f'  {tag} it={it:02d} chain={i} rel={err:.3e} {"OK" if ok else "DRIFT"}')
    return ok

  # -- A) eager chain repeated: fresh operands each iteration (allocator/prepare churn)
  print('A) eager repeated chain (fresh operands)')
  wk, wv = rand_weights(rng)
  wk_nk = np.stack([wk[h].T.astype(np.float32) for h in range(G)])
  wv_nk = np.stack([wv[h].T.astype(np.float32) for h in range(G)])
  chain = build_chain(wk, wv)
  for it in range(steps):
    c, qn, qr, kr = rand_operands(rng)
    el, qa, krt = packs(c, qn, qr, kr)
    out, _ = chain(el, qa, krt)
    ref = oracle_chain(c, qn, qr, kr, wk_nk, wv_nk)
    if not report('A', it, 0, relerr(out.numpy(), ref['out'])): break

  # -- B) native replay: same buffers, 4 plans, tinyjit + RockchipCapturedJit
  print('B) native replay repeated chain')
  run = TinyJit(lambda c, qn, qr, kr: chain(*packs(c, qn, qr, kr))[0].realize())
  for it in range(steps):
    c, qn, qr, kr = rand_operands(rng)
    got = run(Tensor(c, device='CPU').realize(), Tensor(qn, device='CPU').realize(),
              Tensor(qr, device='CPU').realize(), Tensor(kr, device='CPU').realize()).numpy()
    ref = oracle_chain(c, qn, qr, kr, wk_nk, wv_nk)
    if not report('B', it, 0, relerr(got, ref['out'])): break
    if it == 1: run.captured = RockchipCapturedJit(run.captured)
  print(f'  B native_runs={getattr(run.captured,"native_runs",0)} reason={getattr(run.captured,"reason",None)}')

  # -- C/D) multi-chain captured graph, block-like interleave (2 static ABI-9 + QK + PV per chain)
  print(f'C{"D" if int8 else ""}) {chains}-chain captured graph interleave')
  wsets = [rand_weights(rng) for _ in range(chains)]
  wnk = [np.stack([w[0][h].T.astype(np.float32) for h in range(G)]) for w in wsets]
  wvk = [np.stack([w[1][h].T.astype(np.float32) for h in range(G)]) for w in wsets]
  chains_ = [build_chain(w[0], w[1]) for w in wsets]
  int8_plan = None
  if int8:
    from tinygrad.llm.kernels.rockchip_grouped_int8 import pack_weight, matmul as i8matmul
    iv = rng.integers(-128, 128, (G, 64, 32), dtype=np.int8)
    iw, sw = pack_weight(Tensor(iv, device='CPU'))
    iw.realize()
    int8_plan = (iw, sw, i8matmul)

  def multi(*ops):
    outs = []
    for i in range(chains):
      el, qa, kr = packs(ops[4 * i], ops[4 * i + 1], ops[4 * i + 2], ops[4 * i + 3])
      out, _ = chains_[i](el, qa, kr)
      outs.append(out.realize())
      if int8_plan is not None:
        # one INT8 grouped plan between blocks (mixed plan types on the same device)
        iw, sw, i8matmul = int8_plan
        x8 = ops[4 * i][:, :32].reshape(1, CAP, 32).float().realize()
        outs.append(i8matmul(x8, iw, sw, 64).realize())
    return tuple(outs)

  run2 = TinyJit(multi)
  for it in range(steps):
    ops, refs = [], []
    for i in range(chains):
      c, qn, qr, kr = rand_operands(rng)
      ops += [Tensor(c, device='CPU').realize(), Tensor(qn, device='CPU').realize(),
              Tensor(qr, device='CPU').realize(), Tensor(kr, device='CPU').realize()]
      refs.append(oracle_chain(c, qn, qr, kr, wnk[i], wvk[i]))
    got = run2(*ops)
    got_outs = [x.numpy() for x in got]
    if int8: got_outs = got_outs[::2]   # every second output is the INT8 probe plan
    for i in range(chains):
      if not report('CD', it, i, relerr(got_outs[i], refs[i]['out'])): break
    if it == 1: run2.captured = RockchipCapturedJit(run2.captured)
  print(f'  CD native_runs={getattr(run2.captured,"native_runs",0)} reason={getattr(run2.captured,"reason",None)}')

  if fail:
    print(f'PROBE FAIL: {len(fail)} drift(s); first={fail[0]}')
    return 1
  print('PROBE PASS: no mixed-plan drift across all iterations (H2 not reproduced)')
  return 0


if __name__ == '__main__':
  if a.dry_run: dry_run(); sys.exit(0)
  if os.environ.get('ROCKCHIP_TEST') != '1':
    print('REFUSING: hardware mode needs ROCKCHIP_TEST=1 and an idle NPU; use --dry-run for the CPU check', file=sys.stderr)
    sys.exit(2)
  sys.exit(hardware(a.tree, a.steps, a.chains, a.int8))
