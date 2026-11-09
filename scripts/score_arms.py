#!/usr/bin/env python3
"""Reference-free scorer: turns each finished arm into the forecast row it tests.

Runs as arms complete, so progress is visible without waiting for the whole queue.
"""
from __future__ import annotations
import json
import statistics
import sys
from pathlib import Path

OUT = Path(sys.argv[1] if len(sys.argv) > 1 else
           "/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs/chatglm-pinned-20261110-v1")
NPU = "/sys/class/devfreq/fdab0000.npu/cur_freq"

# arm -> (description, expected prefill subs, expected decode subs)
EXPECT = {
    "A-control":            ("baseline, window control", 479, 14301),
    "E-downgrp":            ("grouped decode down (227->171)", None, None),
    "E2-downgrp-repeat":    ("grouped down, repeat", None, None),
    "F-pertile-downgrp":    ("per-phase + grouped down", 479, None),
    "F2-downgrp-reuse":     ("grouped down + reuse-activation", None, None),
    "M-exp2":               ("baseline + EXP2 fast path", 479, 14301),
    "N-exp2-scale0":        ("baseline + EXP2 fast + SCALE_BITS=0", 479, 14301),
    "O-zeropad-borrow":     ("zero-pad + borrow-outputs", 479, 14301),
    "L2-borrowout-repeat":  ("borrow-outputs, repeat", 479, 14301),
    "K2-zeropad-repeat":    ("zero-pad, repeat", 479, 14301),
    "K-zeropad":            ("baseline + zero-pad views", 479, 14301),
    "L-borrowout":          ("baseline + borrow-outputs", 479, 14301),
    "B-pertile":            ("per-phase decode 13696", 479, 14427),
    "G-pertile-repeat":     ("per-phase, repeat", 479, 14427),
    "H-control-2":          ("baseline, closing control", 479, 14301),
    "I-rkllm-a":            ("RKLLM reference A", None, None),
    "J-rkllm-b":            ("RKLLM reference B", None, None),
}


def load(p: Path):
    try:
        d = json.loads(p.read_text())
    except Exception:
        return None
    meas = [t for t in d.get("trials", []) if not t.get("warmup")]
    if not meas:
        return None
    clean = [t for t in meas
             if t["clocks_before"].get(NPU) == "1000000000" and t["clocks_after"].get(NPU) == "1000000000"]
    return {
        "n": len(meas), "complete": d.get("complete"),
        "dec": statistics.median(t["decode_tps"] for t in meas),
        "dec_1g": statistics.median(t["decode_tps"] for t in clean) if clean else None,
        "n_1g": len(clean),
        "ttft": statistics.median(t["first_token_ms"] for t in meas),
        "pre": meas[0].get("prefill_submits"), "decsub": meas[0].get("decode_submits"),
        "ids": tuple(meas[0].get("generated_ids") or ()),
        "temp_end": (meas[-1].get("clocks_after") or {}).get("temperature_millidegrees"),
    }


rows = []
for arm, (desc, ep, ed) in EXPECT.items():
    p = OUT / arm / "backend.json"
    if not p.exists():
        rows.append((arm, desc, None, "pending"))
        continue
    r = load(p)
    if r is None:
        rows.append((arm, desc, None, "incomplete-json"))
        continue
    status = "ok" if r["complete"] and r["n"] >= 10 else f"partial n={r['n']}"
    if r["n_1g"] < r["n"]:
        status += f"  CLOCK-{r['n']-r['n_1g']}LOST"
    rows.append((arm, desc, r, status))

print(f"{'arm':26s} {'n':>3s} {'decode':>8s} {'n1G':>4s} {'1GHz dec':>9s} "
      f"{'TTFT':>8s} {'pre#':>5s} {'dec#':>6s}  status")
print("-" * 104)
for arm, desc, r, st in rows:
    if r is None:
        print(f"{arm:26s} {'':>3s} {'':>8s} {'':>4s} {'':>9s} {'':>8s} {'':>5s} {'':>6s}  {st}")
        continue
    d1 = f"{r['dec_1g']:.4f}" if r["dec_1g"] else "-"
    print(f"{arm:26s} {r['n']:3d} {r['dec']:8.4f} {r['n_1g']:4d} {d1:>9s} "
          f"{r['ttft']:8.1f} {str(r['pre']):>5s} {str(r['decsub']):>6s}  {st}")

print("\n--- gate check (vs A-control where available) ---")
base = next((r for a, _, r, s in rows if a == "A-control" and r), None)
if base is None:
    print("  A-control not finished yet; gates cannot be evaluated")
else:
    print(f"  control: decode {base['dec']:.4f} tok/s, pre# {base['pre']}, dec# {base['decsub']}, TTFT {base['ttft']:.1f} ms")
    for arm, desc, r, st in rows:
        if r is None or arm == "A-control":
            continue
        g1 = "PASS" if r["pre"] == 479 else f"FAIL({r['pre']})"
        g2 = "PASS" if r["ttft"] <= base["ttft"] * 1.02 else f"FAIL({100*(r['ttft']/base['ttft']-1):+.1f}%)"
        g3 = "PASS" if r["decsub"] == 14427 else f"n/a({r['decsub']})"
        g4 = "PASS" if (not base["ids"] or not r["ids"] or base["ids"] == r["ids"]) else "FAIL(ids differ)"
        ra = r["dec_1g"] if r["dec_1g"] else r["dec"]
        ba = base["dec_1g"] if base["dec_1g"] else base["dec"]
        d = 100 * (ra - ba) / ba
        g5 = "PASS" if d > 0 else f"FAIL({d:+.2f}%)"
        print(f"  {arm:26s} G1 pre#={g1:10s} G2 ttft={g2:14s} G3 dec#={g3:12s} "
              f"G4 ids={g4:16s} G5 dec={g5}")

print("\n--- reference ---")
print("  clean baseline   4.5325 tok/s (220.630 ms)")
print("  RKLLM A          5.0421 tok/s (198.330 ms)")
print("  RKLLM B          4.9811 tok/s (200.760 ms)")
