#!/usr/bin/env python3
"""Independent CPU audit of the fused-query split (the one wiring edge the isolated probes skip).

The FP16 hook consumes `q_nope_raw, q_rope_raw` that come from `MLAAttention.split_query(...)` when
ONPU_MLA_FUSED_QUERY=1 (the arm's env). Every hardware probe so far fed q directly and never ran
split_query. If that kernel's layout/RoPE disagrees with the shipped non-fused path
(`reshape -> transpose -> apply_rope`), the hook packs wrong q operands => degenerate attention,
with all isolated plan checks still passing.

Run (CPU only, ~2 s, no NPU, no model checkpoint):
  DEV=CPU ONPU_MLA_FUSED_QUERY=1 python abiaudit/audit_fused_query_split.py --tree /home/orangepi/tg-exp-attnnpu
Exit 0 = OK, 1 = SUSPECT (prints per-head/max diffs), 2 = skipped (geometry/flag mismatch).
"""
import argparse, os, sys
import numpy as np

ap = argparse.ArgumentParser()
ap.add_argument('--tree', default='/home/orangepi/tg-exp-attnnpu')
ap.add_argument('--start', type=int, default=0)
ap.add_argument('--rows', type=int, default=128)
a = ap.parse_args()
os.environ.setdefault('DEV', 'CPU')
os.environ['ONPU_MLA_FUSED_QUERY'] = '1'
sys.path.insert(0, a.tree)

HEADS, CAP, NOPE, ROPE, LAT = 40, 128, 64, 32, 256
WIDTH, VALUES = LAT + ROPE, LAT          # 288, 256
SCALE = 1.0 / np.sqrt(96.0)


def main():
  from tinygrad import Tensor, dtypes
  from tinygrad.llm.kernels.rockchip_mla_attention import MLAAttention
  from tinygrad.llm.model import apply_rope, precompute_freqs_cis

  attn = MLAAttention(HEADS, 512, WIDTH, VALUES, SCALE)
  if not attn.fused_query:
    print('SKIP: fused_query not enabled for this geometry (env/geometry)')
    return 2

  rng = np.random.default_rng(2804)
  T = a.rows
  q_proj = rng.normal(0, 1.0, (1, T, HEADS * 96)).astype(np.float32)     # q_b output, full 128 rows
  freqs = precompute_freqs_cis(ROPE, 512, 10000.0).realize()

  # --- fused path: split_query ---
  q_nope_f, q_rope_f = attn.split_query(Tensor(q_proj, device='CPU').realize(), freqs, a.start)
  q_nope_f = q_nope_f.realize().numpy()
  q_rope_f = q_rope_f.realize().numpy()

  # --- shipped non-fused path: reshape -> transpose -> apply_rope ---
  q = np.asarray(q_proj).reshape(1, T, HEADS, 96).transpose(0, 2, 1, 3)   # (1,H,T,96)
  q_nope_r = q[..., :NOPE].transpose(1, 2, 0, 3) if False else q[..., :NOPE]  # (1,H,T,64)
  q_rope_ref = apply_rope(Tensor(q[..., NOPE:].copy(), device='CPU').realize(),
                          freqs[a.start:a.start + T]).realize().numpy()

  ok = True
  def cmp(name, got, want, atol=2e-5):
    nonlocal ok
    got = np.asarray(got, np.float32)
    want = np.asarray(want, np.float32)
    if got.shape != want.shape:
      print(f'FAIL {name}: shape {got.shape} != {want.shape}'); ok = False; return
    d = np.abs(got - want)
    mx = float(d.max()); rms = float(np.sqrt(np.mean(d ** 2)))
    good = mx <= atol and np.isfinite(got).all()
    ok &= good
    print(f'{"PASS" if good else "FAIL"} {name}: shape={got.shape} max|d|={mx:.3e} rms={rms:.3e} finite={np.isfinite(got).all()}')
    if not good:
      bad = np.argwhere(d > atol)
      print('  first bad idx', bad[:5].tolist(), 'worst', np.unravel_index(int(d.argmax()), d.shape) if d.size else None)

  # split_query returns (1,H,rows,nope) / (1,H,rows,rope); the model path keeps (1,H,T,d)
  cmp('q_nope fused-vs-shipped', q_nope_f.reshape(1, HEADS, -1, NOPE), q_nope_r)
  cmp('q_rope fused-vs-shipped (RoPE)', q_rope_f.reshape(1, HEADS, -1, ROPE), q_rope_ref)

  # separate real-run danger: huge q_b magnitudes -> fp16 pack saturation in qa
  for mag in (1.0, 20.0, 200.0, 1000.0):
    big = (q * mag).astype(np.float32)
    nope = np.asarray(big[..., :NOPE], np.float32)
    print(f'  info: q_nope |max| at mag {mag:6.1f} = {np.abs(nope).max():.3e} '
          f'(fp16 max 65504 -> {"saturates" if np.abs(nope).max() > 65504 else "ok"})')

  print('\nFUSED-QUERY SPLIT:', 'OK' if ok else 'SUSPECT')
  return 0 if ok else 1


if __name__ == '__main__':
  sys.exit(main())
