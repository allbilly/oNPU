#!/usr/bin/env python3
"""Triptych TF comparison: FP32 control vs FP16 NPU chain vs CPU_EMU intended-fp16 chain.

Reads /tmp/minicpm/tf2/{fp32_tf16,fp16_tf16,cpu_emu_tf16}.npz (teacher-forced 16 rows, JIT=0)
and prints per-row d_max / d_mean / dNLL / KL / top1-flip against the control, plus the
fp16-vs-cpu_emu same-prefix delta (the implementation-faithfulness question) and a verdict.

Usage: python3 analyse_cpuemu_tf.py
"""
import sys
import numpy as np

TF2 = '/tmp/minicpm/tf2'
REF = '/tmp/minicpm/gate2/ref_fp32.norm.npz'


def load(path):
    z = np.load(path)
    return np.array(z['logits'], np.float32), np.array(z['ids'])


def logsm(x):
    x = x - x.max(-1, keepdims=True)
    return x - np.log(np.exp(x).sum(-1, keepdims=True))


def rows(arm, ctl, ref_ids):
    out = []
    for t in range(min(len(arm), len(ctl))):
        a, c = arm[t], ctl[t]
        d = np.abs(a - c)
        ls_c, ls_a = logsm(c), logsm(a)
        tid = int(ref_ids[t])
        out.append(dict(t=t, dmax=float(d.max()), dmean=float(d.mean()),
                        flip=int(a.argmax() != c.argmax()),
                        dnll=float(-ls_a[tid] + ls_c[tid]),
                        kl=float(np.sum(np.exp(ls_c) * (ls_c - ls_a)))))
    return out


def agg(rs):
    return dict(dmax_max=max(r['dmax'] for r in rs), dmed=float(np.median([r['dmax'] for r in rs])),
                dnll_mean=float(np.mean([r['dnll'] for r in rs])), kl_mean=float(np.mean([r['kl'] for r in rs])),
                flips=sum(r['flip'] for r in rs))


def main():
    ref = np.load(REF)
    rids = np.array(ref['ids'])
    C, ci = load(f'{TF2}/fp32_tf16.npz')
    F, fi = load(f'{TF2}/fp16_tf16.npz')
    try:
        U, ui = load(f'{TF2}/cpu_emu_tf16.npz')
    except OSError as e:
        print(f'MISSING cpu_emu_tf16.npz ({e}); cannot run the triptych yet'); return 2
    n = min(len(C), len(F), len(U))
    print(f'rows control={len(C)} fp16={len(F)} cpu_emu={len(U)} (using {n}); '
          f'control ids==ref[:n]? {np.array_equal(ci[:n], rids[:n])} '
          f'cpu_emu forced ids==ref[:n]? {np.array_equal(ui[:n], rids[:n])}')
    print('control bit-vs-ref[:n]?', np.array_equal(C[:n], np.array(ref['logits'], np.float32)[:n]))
    rf = rows(F[:n], C[:n], rids)
    ru = rows(U[:n], C[:n], rids)
    print('\nstep | FP16: dmax  dmean  dNLL   KL    flip | CPU_EMU: dmax  dmean  dNLL   KL    flip')
    for f, u in zip(rf, ru):
        print(f"{f['t']:4d} | {f['dmax']:6.2f} {f['dmean']:6.3f} {f['dnll']:+6.3f} {f['kl']:6.3f} {f['flip']:4d} "
              f"| {u['dmax']:8.3f} {u['dmean']:6.3f} {u['dnll']:+6.3f} {u['kl']:6.3f} {u['flip']:4d}")
    af, au = agg(rf), agg(ru)
    fv = {k: (round(v, 4) if isinstance(v, float) else v) for k, v in af.items()}
    uv = {k: (round(v, 4) if isinstance(v, float) else v) for k, v in au.items()}
    print(f'\nFP16   aggregate: {fv}')
    print(f'CPU_EMU aggregate: {uv}')
    print(f'ratios fp16/cpu_emu: dmax_max {af["dmax_max"]/au["dmax_max"]:.2f}x, '
          f'dmed {af["dmed"]/au["dmed"]:.2f}x, mean_dNLL {af["dnll_mean"]/au["dnll_mean"]:.2f}x, '
          f'mean_KL {af["kl_mean"]/au["kl_mean"]:.2f}x')
    # Same-prefix implementation-faithfulness delta: fp16 vs cpu_emu rows (both share forced prefixes)
    dup = []
    for t in range(n):
        d = np.abs(F[t] - U[t])
        dup.append((t, float(d.max()), float(d.mean())))
    print('\nFP16 vs CPU_EMU same-prefix delta (implementation faithfulness):')
    for t, dm, dme in dup:
        print(f'  step {t:2d}: d_max={dm:.3f} d_mean={dme:.4f}')
    print(f'  aggregate d_max={max(d[1] for d in dup):.3f} mean_d_mean={np.mean([d[2] for d in dup]):.4f}')
    # Verdict heuristic
    if au['dnll_mean'] < 0.5 * af['dnll_mean'] and au['dmax_max'] < 0.5 * af['dmax_max']:
        print('\nVERDICT: CPU_EMU much closer to control than the NPU chain => the NPU plans add '
              'systematic error beyond intended fp16 rounding (precision fix worth hunting / H2-ish).')
    elif au['dmax_max'] <= 1.5 * af['dmax_max'] and abs(au['dnll_mean'] - af['dnll_mean']) < max(0.3, 0.3 * abs(af['dnll_mean'])):
        print('\nVERDICT: CPU_EMU deltas same class as the NPU chain => NPU chain is faithful to the '
              'intended fp16 math; the lever is precision-limited (GREY/quality decision).')
    else:
        print('\nVERDICT: intermediate/inconclusive - compare row0 and the same-prefix delta above.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
