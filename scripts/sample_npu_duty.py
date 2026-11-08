#!/usr/bin/env python3
"""Measure ACTUAL NPU duty cycle during decode, independently of the ioctl tracer.

WHY: the ioctl tracer shows RKLLM's NPU busy only 15.3% of its wall, which is
physically impossible for a machine streaming 5.98 GB in 198 ms. The tracer
therefore reports submit counts faithfully but not occupancy. This sampler uses
the driver's own devfreq `load` counter instead, which is maintained by the
kernel regardless of how userspace submits.

METHOD: poll /sys/class/devfreq/fdab0000.npu/load at a fixed interval while a
benchmark runs, and record (timestamp, load%). The count of nonzero samples gives
the NPU-busy fraction. Compare oNPU against RKLLM under the same protocol.

`load` format is "<percent>@<freq>Hz", one percentage per core or a single
aggregate depending on the driver; both are handled.

SAFETY: refuses to start a benchmark it cannot own; this only samples, so it is
safe to run alongside a benchmark.
"""
from __future__ import annotations

import argparse
import json
import statistics
import subprocess
import sys
import time
from pathlib import Path

LOAD = Path("/sys/class/devfreq/fdab0000.npu/load")
ZONE = Path("/sys/class/thermal/thermal_zone0/temp")


def read_load() -> tuple[int, int] | None:
    try:
        text = LOAD.read_text().strip()
    except OSError:
        return None
    # e.g. "100@1000000000Hz" or "45 12 30@1000000000Hz" for per-core
    body = text.split("@")[0]
    parts = [p for p in body.replace(",", " ").split() if p]
    vals = []
    for p in parts:
        try:
            vals.append(int(float(p.rstrip("%"))))
        except ValueError:
            pass
    if not vals:
        return None
    freq = 0
    if "@" in text:
        try:
            freq = int(text.split("@")[1].replace("Hz", "").strip())
        except ValueError:
            pass
    return max(vals), freq


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--seconds", type=float, default=120)
    ap.add_argument("--interval", type=float, default=0.02,
                    help="sample period in seconds (20 ms default)")
    ap.add_argument("--out", default="/tmp/opencode/npu_load.jsonl")
    args = ap.parse_args()

    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    print(f"=== NPU duty sampler: {args.seconds}s at {args.interval*1000:.0f} ms ===")
    print(f"  polling {LOAD}")
    first = read_load()
    print(f"  initial load reading: {first}")

    t0 = time.monotonic()
    samples = []
    with out.open("w") as f:
        while time.monotonic() - t0 < args.seconds:
            t = time.monotonic() - t0
            r = read_load()
            if r is not None:
                pct, freq = r
                try:
                    temp = int(ZONE.read_text().strip()) // 1000
                except OSError:
                    temp = -1
                rec = {"t": round(t, 4), "load": pct, "freq": freq, "temp_c": temp}
                samples.append(rec)
                f.write(json.dumps(rec) + "\n")
            time.sleep(args.interval)

    if not samples:
        print("  no samples read")
        return 1

    loads = [s["load"] for s in samples]
    busy = sum(1 for v in loads if v > 0)
    print()
    print(f"  samples           : {len(samples)}")
    print(f"  load distribution : min {min(loads)}  median {statistics.median(loads)}  "
          f"max {max(loads)}  mean {statistics.mean(loads):.1f}")
    print(f"  NPU busy samples  : {busy}/{len(samples)} = {100*busy/len(samples):.1f}% duty")
    print(f"  mean load when up : "
          f"{statistics.mean([v for v in loads if v > 0]):.1f}%" if busy else "  n/a")
    print()
    print(f"  written to {out}")
    print()
    print("  Interpretation: duty% here is the fraction of wall time the kernel")
    print("  reports nonzero NPU load. That is measured occupancy, not a tracer")
    print("  window, so it settles whether RKLLM's NPU really idles 85% of the time.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
