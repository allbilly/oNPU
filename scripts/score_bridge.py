#!/usr/bin/env python3
"""Score a paired interleaved bridge: pair within thermal window, then compare.

The point of pairing is that a slow drift affects both engines in a pair, so the
WITHIN-PAIR RATIO is far more stable than the difference of two separate medians.
Report both, and say which to believe.
"""
from __future__ import annotations

import collections
import json
import statistics
import sys
from pathlib import Path

NPU = "/sys/class/devfreq/fdab0000.npu/cur_freq"


CPUS = "/sys/devices/system/cpu/cpufreq/policy6/scaling_cur_freq"


def cpu6_bucket(d: Path, kind: str) -> dict[str, list[float]]:
    """Group trials by CPU6 clock: the governor is a second, independent confound."""
    p = d / ("backend.json" if kind == "onpu" else "rkllm-greedy.json")
    if not p.exists():
        return {}
    data = json.loads(p.read_text())
    rows = ([x for x in data.get("trials", []) if not x.get("warmup")] if kind == "onpu"
            else [x for x in (data.get("measured") or data.get("runs") or []) if not x.get("warmup")])
    b: dict[str, list[float]] = collections.defaultdict(list)
    for x in rows:
        clk = (x.get("clocks_after") if kind == "onpu" else (x.get("clocks") or {})).get(CPUS)
        b[str(clk)].append(x["decode_tps"])
    return b


def onpu_median(d: Path) -> tuple[float, str, int] | None:
    p = d / "backend.json"
    if not p.exists():
        return None
    data = json.loads(p.read_text())
    trials = [x for x in data.get("trials", []) if not x.get("warmup")]
    if not trials:
        return None
    b: dict[str, list[float]] = collections.defaultdict(list)
    for x in trials:
        b[str(x["clocks_after"].get(NPU))].append(x["decode_tps"])
    clk, vals = max(b.items(), key=lambda kv: len(kv[1]))
    return statistics.median(vals), clk, len(vals)


def rk_median(d: Path) -> tuple[float, str, int] | None:
    p = d / "rkllm-greedy.json"
    if not p.exists():
        return None
    data = json.loads(p.read_text())
    rows = [x for x in (data.get("measured") or data.get("runs") or []) if not x.get("warmup")]
    if not rows:
        return None
    b: dict[str, list[float]] = collections.defaultdict(list)
    for x in rows:
        b[str((x.get("clocks") or {}).get("npu_hz"))].append(x["decode_tps"])
    clk, vals = max(b.items(), key=lambda kv: len(kv[1]))
    return statistics.median(vals), clk, len(vals)


def main() -> int:
    root = Path(sys.argv[1] if len(sys.argv) > 1 else
                "/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs/"
                "bridge-paired-20261108-v1")
    pairs = sorted({p.name.rsplit("-", 1)[0] for p in root.glob("p*-onpu")} |
                   {p.name.rsplit("-", 1)[0] for p in root.glob("p*-rkllm")})
    if not pairs:
        print(f"no pairs found in {root}")
        return 1

    print(f"{'pair':6s} {'oNPU':>9s} {'bucket':>12s} {'RKLLM':>9s} {'bucket':>12s} "
          f"{'ratio':>8s} {'gap%':>7s}")
    print("-" * 74)
    ratios: list[float] = []
    o_all: list[float] = []
    r_all: list[float] = []
    for pr in pairs:
        o = onpu_median(root / f"{pr}-onpu")
        r = rk_median(root / f"{pr}-rkllm")
        if not o or not r:
            print(f"{pr:6s} {'incomplete':>50s}")
            continue
        om, oclk, on = o
        rm, rclk, rn = r
        # CPU6 must also agree, else the pair measures the governor.
        oc = cpu6_bucket(root / f"{pr}-onpu", "onpu")
        rc = cpu6_bucket(root / f"{pr}-rkllm", "rkllm")
        shared = set(oc) & set(rc)
        note = ""
        if not shared:
            note = "  CPU6 buckets DISJOINT -> invalid pair"
        else:
            best = max(shared, key=lambda k: min(len(oc[k]), len(rc[k])))
            if best != str(None):
                note = f"  cpu6={best}"
        ratio = om / rm
        ratios.append(ratio)
        o_all.append(om)
        r_all.append(rm)
        print(f"{pr:6s} {om:9.4f} {oclk:>12s} {rm:9.4f} {rclk:>12s} "
              f"{ratio:8.4f} {100 * (ratio - 1):+7.2f}{note}")

    if not ratios:
        print("\nno complete pairs")
        return 1

    print()
    print("=== paired analysis (the number to believe) ===")
    med_ratio = statistics.median(ratios)
    print(f"  pairs                : {len(ratios)}")
    print(f"  within-pair ratio     : median {med_ratio:.4f} "
          f"= oNPU {100 * (med_ratio - 1):+.2f}% vs RKLLM")
    if len(ratios) > 1:
        print(f"  ratio spread          : {min(ratios):.4f} .. {max(ratios):.4f} "
              f"(sd {statistics.stdev(ratios):.4f})")

    print()
    print("=== unpaired comparison (what earlier tables used) ===")
    mo = statistics.median(o_all)
    mr = statistics.median(r_all)
    print(f"  oNPU  median of pair-medians : {mo:.4f}")
    print(f"  RKLLM median of pair-medians : {mr:.4f}")
    print(f"  unpaired gap                 : {100 * (mo / mr - 1):+.2f}%")
    print()
    print("  If the two estimates disagree by more than the ratio spread, the")
    print("  unpaired figure is contaminated by thermal drift and must not be")
    print("  quoted. The paired ratio is the defensible one.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
