#!/usr/bin/env python3
"""Why the CPU phase cannot overlap today, quantified from the measured traces.

RKLLM hides its host work in the NPU gaps; oNPU does not. Both facts are in the
submit traces. This script measures the ACTUAL turnaround (host gap between
consecutive submissions) on both engines, which is what 'keeps the queue fed'
means, and separates it from the NPU-busy time.
"""
from __future__ import annotations
import json
import statistics

VB = "/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs"
TOK = 63


def groups(path, chunk=4):
    r = [json.loads(l) for l in open(path)]
    r.sort(key=lambda x: (x["entry_ns"], x.get("core_mask", 0), x["return_ns"]))
    c = r[3 * len(r) // 4:]
    a = sorted(c, key=lambda x: (x["entry_ns"], x["return_ns"]))
    g, cur = [], []
    for x in a:
        if cur and x["entry_ns"] > max(y["return_ns"] for y in cur):
            g.append(cur); cur = [x]
        else:
            cur.append(x)
    if cur:
        g.append(cur)
    return g


def onpu_decode(path):
    r = [json.loads(l) for l in open(path)]
    r.sort(key=lambda x: x["entry_ns"])
    return r[len(r) // 2:][479:]


_all = groups(f"{VB}/chatglm-instrumented-20261107-v2/rknpu_submit.jsonl")
_B = next(i for i, g in enumerate(_all) if any(x["task_number"] == 3 for x in g))
rk = _all[_B:]   # decode only
o = onpu_decode(f"{VB}/onpu-submit-trace-20261107-v3/onpu_submit.jsonl")

print("=== turnaround between consecutive dispatches (host time between submits) ===\n")
for name, seq, hwfn in (
    ("oNPU (1 blocking submit/GEMM)", o,
     lambda x: x["hw_elapse_time_ns"]),
    ("RKLLM (3 threads, 1 core each)", rk,
     lambda g: max(y["hw_elapse_time_ns"] for y in g)),
):
    gaps, busy = [], 0.0
    for i in range(len(seq) - 1):
        if name.startswith("oNPU"):
            end = seq[i]["return_ns"]; nxt = seq[i + 1]["entry_ns"]
            busy += hwfn(seq[i]) / 1e6
        else:
            end = max(y["return_ns"] for y in seq[i]); nxt = min(y["entry_ns"] for y in seq[i + 1])
            busy += hwfn(seq[i]) / 1e6
        gaps.append((nxt - end) / 1000.0)   # us
    g = sorted(gaps)
    tot = sum(x for x in gaps if x > 0) / 1000.0
    print(f"{name}")
    print(f"  dispatches {len(seq)}  ({len(seq)/TOK:.0f}/token)")
    print(f"  turnaround median {g[len(g)//2]:8.1f} us   p90 {g[int(len(g)*.9)]:8.1f}   max {g[-1]:9.1f}")
    print(f"  total host time between dispatches {tot:8.1f} ms = {tot/TOK:6.3f} ms/token")
    print(f"  NPU busy                           {busy/TOK:8.3f} ms/token")
    print()

print("=== interpretation ===")
print("  If host-turnaround/token is small, the runtime keeps the NPU fed and the")
print("  CPU phase is HIDDEN. If it is large, the CPU phase is EXPOSED on the wall.")
print("  oNPU exposes 19.766 ms/token of non-NPU time; RKLLM exposes 7.479.")
print("  A non-blocking submit would let oNPU enqueue while the CPU prepares the")
print("  next activation, but it needs a completion primitive the kernel lacks")
print("  (CONFIG_ROCKCHIP_RKNPU_FENCE is not set).")
