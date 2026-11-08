#!/usr/bin/env python3
"""Measure CPU-thread concurrency during decode, with no ioctl tracer involved.

QUESTION THIS ANSWERS
---------------------
Does RKLLM overlap its CPU work with NPU execution using multiple threads, while
oNPU serialises? The ioctl tracer cannot answer it: it reports RKLLM's NPU busy
only 15.3% of its wall, which is impossible for a machine streaming 5.98 GB in
198 ms, so its timing is unreliable even though its submit counts are fine.

METHOD (tracer-free)
--------------------
Sample /proc/<pid>/task/<tid>/stat utime+stime for every thread twice, dt apart.
For each thread compute the CPU-time delta. Then:

  concurrent_threads = threads whose CPU time advanced by >= 50% of dt
  cpu_seconds_per_wall = sum(deltas) / dt

`cpu_seconds_per_wall > 1.0` proves genuine multi-core execution, and
`concurrent_threads >= 2` proves overlap. Both are read straight from the kernel
scheduler's accounting, so they cannot be distorted by an LD_PRELOAD shim.

USAGE
    python3 sample_thread_concurrency.py --pid <pid> --seconds 60
    python3 sample_thread_concurrency.py --cmd "<benchmark command>" --seconds 60
"""
from __future__ import annotations

import argparse
import json
import os
import shlex
import statistics
import subprocess
import sys
import time
from pathlib import Path

CLK_TCK = os.sysconf("SC_CLK_TCK")


def thread_cpu(pid: int) -> dict[int, float]:
    """Return {tid: cpu_seconds} for every thread of pid."""
    out: dict[int, float] = {}
    base = Path(f"/proc/{pid}/task")
    try:
        tids = [int(p.name) for p in base.iterdir() if p.name.isdigit()]
    except OSError:
        return out
    for tid in tids:
        try:
            fields = (base / str(tid) / "stat").read_text().rsplit(")", 1)[1].split()
        except (OSError, IndexError):
            continue
        # after the comm field: state is [0], utime [11], stime [12]
        try:
            out[tid] = (int(fields[11]) + int(fields[12])) / CLK_TCK
        except (IndexError, ValueError):
            continue
    return out


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--pid", type=int)
    ap.add_argument("--cmd", help="launch this command and measure it")
    ap.add_argument("--seconds", type=float, default=60)
    ap.add_argument("--interval", type=float, default=0.1)
    ap.add_argument("--out", default="/tmp/opencode/thread_conc.jsonl")
    args = ap.parse_args()

    proc = None
    pid = args.pid
    if args.cmd:
        proc = subprocess.Popen(shlex.split(args.cmd), stdout=subprocess.DEVNULL,
                                stderr=subprocess.DEVNULL)
        pid = proc.pid
        time.sleep(1.0)
    if not pid:
        print("need --pid or --cmd")
        return 2
    if not Path(f"/proc/{pid}").exists():
        print(f"pid {pid} not found")
        return 2

    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    print(f"=== thread concurrency: pid {pid} for {args.seconds}s ===")

    def family(root: int) -> set[int]:
        """pid plus all descendants: a shell wrapper hides the real workers."""
        pids = {root}
        for _ in range(4):
            for d in Path("/proc").iterdir():
                if not d.name.isdigit():
                    continue
                try:
                    st = (d / "stat").read_text().rsplit(")", 1)[1].split()
                    ppid = int(st[1])
                except (OSError, IndexError, ValueError):
                    continue
                if ppid in pids:
                    pids.add(int(d.name))
        return pids

    def family_cpu(root: int) -> dict[int, float]:
        acc: dict[int, float] = {}
        for q in family(root):
            for tid, sec in thread_cpu(q).items():
                acc[tid] = sec
        return acc

    # discard the first interval: startup threads appear
    prev = family_cpu(pid)
    time.sleep(args.interval)
    prev = family_cpu(pid)

    recs = []
    t0 = time.monotonic()
    with out.open("w") as f:
        while time.monotonic() - t0 < args.seconds and (proc is None or proc.poll() is None):
            time.sleep(args.interval)
            cur = family_cpu(pid)
            dt = time.monotonic() - t0 if not recs else None
            deltas = {tid: cur.get(tid, 0.0) - prev.get(tid, 0.0) for tid in cur}
            active = [t for t, d in deltas.items() if d >= 0.5 * args.interval]
            rec = {"n_threads": len(cur), "n_active": len(active),
                   "cpu_per_wall": round(sum(deltas.values()) / args.interval, 3),
                   "total_cpu_s": round(sum(cur.values()), 3)}
            recs.append(rec)
            f.write(json.dumps(rec) + "\n")
            prev = cur

    if proc is not None and proc.poll() is None:
        proc.terminate()
        try:
            proc.wait(timeout=10)
        except subprocess.TimeoutExpired:
            proc.kill()

    if not recs:
        print("  no samples")
        return 1
    act = [r["n_active"] for r in recs]
    cpw = [r["cpu_per_wall"] for r in recs]
    print()
    print(f"  samples                 : {len(recs)}")
    print(f"  threads (final)         : {recs[-1]['n_threads']}")
    print(f"  active threads          : median {statistics.median(act):.0f}  "
          f"max {max(act)}")
    print(f"  cpu-seconds per wall-sec: median {statistics.median(cpw):.2f}  "
          f"max {max(cpw):.2f}")
    print()
    multi = sum(1 for c in cpw if c > 1.2)
    print(f"  samples with >1.2 cores busy: {multi}/{len(cpw)} "
          f"({100*multi/len(cpw):.1f}%)")
    print()
    print("  >=2 active threads and cpu/wall >1.2 means the process genuinely")
    print("  runs CPU work on multiple cores at once. That is measured")
    print("  concurrency, not a tracer window.")
    print(f"  written to {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
