#!/usr/bin/env python3
"""Score the exp2 arms: does the fast path reduce the CPU phase, and by how much?

The exp2 fast path accelerates `rockchip_exp2_vector`, which appears in the CPU
SwiGLU sigmoid (2.248 ms of the 10.704 ms CPU phase). End-to-end decode is only
a ~0.5% effect on a 221 ms token, so this reports BOTH:
  * end-to-end bucket-matched decode (the decision number)
  * any CPU-phase evidence present in the artifact (the mechanism check)

A mechanism that fires but does not move the wall is a null result; a wall move
with no mechanism is suspicious. Require both to agree before calling a win.
"""
from __future__ import annotations

import collections
import json
import statistics
import sys
from pathlib import Path

RUN = Path("/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs/"
           "chatglm-pinned-20261110-v1")
NPU = "/sys/class/devfreq/fdab0000.npu/cur_freq"
CPU6 = "/sys/devices/system/cpu/cpufreq/policy6/scaling_cur_freq"

ARMS = [("A-control", "control"),
        ("M-exp2", "ONPU_EXP2_FAST_PATH"),
        ("N-exp2-scale0", "+ SCALE_BITS=0")]


def load(arm: str):
    p = RUN / arm / "backend.json"
    if not p.exists():
        return None
    d = json.loads(p.read_text())
    trials = [x for x in d.get("trials", []) if not x.get("warmup")]
    if not trials:
        return None
    buckets: dict[str, list[float]] = collections.defaultdict(list)
    for x in trials:
        buckets[str(x["clocks_after"].get(NPU))].append(x["decode_tps"])
    clk, vals = max(buckets.items(), key=lambda kv: len(kv[1]))
    ids = {tuple(x.get("generated_ids") or ()) for x in trials}
    return {
        "n": len(trials), "complete": d.get("complete"),
        "clk": clk, "vals": vals,
        "median": statistics.median(vals),
        "cpu6": sorted({x["clocks_before"].get(CPU6) for x in trials}),
        "ids_ok": len(ids) == 1, "ids": ids,
        "pre": trials[0].get("prefill_submits"),
        "dec": trials[0].get("decode_submits"),
        "raw": d,
    }


def main() -> int:
    data = {a: load(a) for a, _ in ARMS}
    print(f"{'arm':16s} {'n':>3s} {'bucket':>12s} {'median':>9s} "
          f"{'decsub':>7s} {'cpu6':>22s}")
    print("-" * 78)
    for a, lbl in ARMS:
        d = data[a]
        if d is None:
            print(f"{a:16s} {'not ready':>40s}")
            continue
        print(f"{a:16s} {d['n']:3d} {d['clk']:>12s} {d['median']:9.4f} "
              f"{str(d['dec']):>7s} {','.join(str(c) for c in d['cpu6']):>22s}")

    ctl = data["A-control"]
    if ctl is None:
        print("\ncontrol missing")
        return 1

    print()
    print("=== GATE 1: exactness ===")
    for a, _ in ARMS[1:]:
        d = data[a]
        if d is None:
            print(f"  {a:16s} pending")
            continue
        ok = d["ids_ok"] and d["ids"] == ctl["ids"]
        print(f"  {a:16s} {'PASS' if ok else 'FAIL'} (ids "
              f"{'match' if ok else 'differ'})")

    print()
    print("=== GATE 2: end-to-end, bucket-matched ===")
    for a, lbl in ARMS[1:]:
        d = data[a]
        if d is None:
            print(f"  {a:16s} pending")
            continue
        if d["clk"] != ctl["clk"]:
            print(f"  {a:16s} clock mismatch ({d['clk']} vs {ctl['clk']})")
        delta = 100 * (d["median"] / ctl["median"] - 1)
        ov = not (max(d["vals"]) < min(ctl["vals"])
                  or max(ctl["vals"]) < min(d["vals"]))
        print(f"  {a:16s} {ctl['median']:.4f} -> {d['median']:.4f} = {delta:+.2f}%"
              f"   ranges {'overlap' if ov else 'SEPARATED'}")
        if abs(delta) < 1.0 or ov:
            print(f"  {'':16s} -> inside noise; NOT a win")
        elif delta > 0:
            ms = 1000 / ctl["median"] - 1000 / d["median"]
            print(f"  {'':16s} -> real gain {ms:+.3f} ms/token "
                  f"({100 * ms / 10.704:.0f}% of the 10.704 ms CPU phase)")

    print()
    print("=== mechanism check: is a CPU-phase delta visible anywhere? ===")
    for a, _ in ARMS:
        d = data[a]
        if not d or "raw" not in d:
            continue
        raw = d["raw"]
        keys = [k for k in raw if "cpu" in str(k).lower() or "phase" in str(k).lower()]
        if keys:
            print(f"  {a:16s} cpu-ish keys: {keys[:6]}")
        else:
            print(f"  {a:16s} no per-CPU-phase timing recorded in the artifact")
    return 0


if __name__ == "__main__":
    sys.exit(main())
