"""Per-row teacher-forced comparison: FP32 reference vs FP16 NPU vs CPU-emulated FP16 chain.

Usage:
  python compare_tf_triptych.py --ref <fp32_tf16.npz> --fp16 <fp16_tf16.npz> [--cpu <cpu_emu_tf16.npz>]

All npz files come from verify/capture_logits.py --teacher-force (logits (rows,vocab) f32, ids).
Prints per-row d_max / d_mean / dNLL / KL / flip and the aggregate the verifier uses, plus a
side-by-side CPU_EMU-vs-FP16 verdict (CPU_EMU deltas ~= FP16 deltas => NPU chain faithful to the
intended fp16 math; much smaller => NPU plans add systematic error beyond fp16 rounding).
"""
import argparse, json
from pathlib import Path
import numpy as np


def softmax(x, axis=-1):
    x = x.astype(np.float64)
    x = x - x.max(axis=axis, keepdims=True)
    e = np.exp(x)
    return e / e.sum(axis=axis, keepdims=True)


def metrics(ref, got):
    rows = []
    for t in range(ref.shape[0]):
        r, g = ref[t], got[t]
        top = int(np.argmax(r))
        dmx = float(np.max(np.abs(g - r)))
        dmean = float(np.mean(np.abs(g - r)))
        p, q = softmax(r), softmax(g)
        dnll = float(-np.log(q[top] + 1e-30) + np.log(p[top] + 1e-30))
        kl = float(np.sum(p * (np.log(p + 1e-30) - np.log(q + 1e-30))))
        rows.append(dict(step=t, d_max=dmx, d_mean=dmean, dNLL=dnll, KL=kl,
                         flip=int(int(np.argmax(g)) != top)))
    return rows


def summary(rows):
    dmax = np.array([r["d_max"] for r in rows])
    return dict(d_max_max=float(dmax.max()), d_max_median=float(np.median(dmax)),
                d_mean_mean=float(np.mean([r["d_mean"] for r in rows])),
                dnll_mean=float(np.mean([r["dNLL"] for r in rows])),
                dnll_absmax=float(np.max(np.abs([r["dNLL"] for r in rows]))),
                kl_mean=float(np.mean([r["KL"] for r in rows])),
                kl_max=float(np.max([r["KL"] for r in rows])),
                flips=int(sum(r["flip"] for r in rows)), rows=len(rows))


def show(name, rows):
    print(f"== {name}")
    print("step  d_max      d_mean     dNLL      KL        flip")
    for r in rows:
        print(f"{r['step']:4d}  {r['d_max']:9.4f}  {r['d_mean']:8.4f}  {r['dNLL']:+8.4f}  {r['KL']:8.4f}  {r['flip']}")
    s = summary(rows)
    print(f"-- {name} aggregate: d_max_max {s['d_max_max']:.4f} median_dmax {s['d_max_median']:.4f} "
          f"d_mean_mean {s['d_mean_mean']:.4f} mean_dNLL {s['dnll_mean']:+.4f} |dNLL|max {s['dnll_absmax']:.4f} "
          f"mean_KL {s['kl_mean']:.4f} max_KL {s['kl_max']:.4f} flips {s['flips']}/{s['rows']}")
    return s


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ref", required=True)
    ap.add_argument("--fp16", required=True)
    ap.add_argument("--cpu", default=None)
    ap.add_argument("--env-json", default="/tmp/minicpm/tf2/envelope16.json")
    a = ap.parse_args()
    ref = np.load(a.ref)["logits"].astype(np.float32)
    fp16 = np.load(a.fp16)["logits"].astype(np.float32)
    print(f"ref rows {ref.shape}, fp16 rows {fp16.shape}")
    if (env := Path(a.env_json)).is_file():
        try:
            e = json.loads(env.read_text())
            print("envelope bands:", {k: v for k, v in e.items() if k in
                  ("d_max_max", "d_max_median", "dnll_mean", "kl_mean", "flips", "rows")})
        except Exception as exc:
            print("envelope parse failed", exc)
    s_fp16 = show("FP16 NPU chain", metrics(ref, fp16))
    if a.cpu:
        cpu = np.load(a.cpu)["logits"].astype(np.float32)
        print(f"cpu rows {cpu.shape}")
        s_cpu = show("CPU_EMU fp16 chain", metrics(ref, cpu))
        print("== verdict")
        ratio = lambda x, y: (x / y) if y else float("inf")
        print(f"CPU_EMU / FP16: d_max_max {ratio(s_cpu['d_max_max'], s_fp16['d_max_max']):.3f}x  "
              f"median_dmax {ratio(s_cpu['d_max_median'], s_fp16['d_max_median']):.3f}x  "
              f"mean_dNLL {ratio(s_cpu['dnll_mean'], s_fp16['dnll_mean']):.3f}x  "
              f"mean_KL {ratio(s_cpu['kl_mean'], s_fp16['kl_mean']):.3f}x")
        if s_cpu["d_max_max"] <= 1.5 * s_fp16["d_max_max"] and s_cpu["dnll_mean"] <= 1.5 * s_fp16["dnll_mean"]:
            print("VERDICT: CPU_EMU deltas are the same class as FP16 -> NPU chain faithful to the intended "
                  "fp16 math; lever is precision-limited (no plan-level fix to hunt).")
        elif s_cpu["d_max_max"] < 0.5 * s_fp16["d_max_max"] and s_cpu["dnll_mean"] < 0.5 * s_fp16["dnll_mean"]:
            print("VERDICT: CPU_EMU deltas are MUCH smaller than FP16 -> the NPU plans add systematic error "
                  "beyond fp16 rounding; a precision-oriented wiring fix is worth hunting.")
        else:
            print("VERDICT: mixed/no clear separation - report the tables.")


if __name__ == "__main__":
    main()
