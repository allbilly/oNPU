#!/usr/bin/env python3
"""Judge the SDK-decode arm: exactness FIRST, then bucket-matched timing.

The SDK-decode recipe is verified register-identical to RKLLM's captured task at
n=1536, but 91.2% of oNPU's per-token traffic uses widths that were never
captured (n=8192 for gate+up, n=1376 for o_proj/down). If the recipe is wrong
for those widths the output is wrong, not merely slow.

So this report refuses to show a timing conclusion until generated_ids match the
control exactly. A faster-but-wrong arm is not a result.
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
        "clk": clk, "n_bucket": len(vals),
        "median": statistics.median(vals),
        "vals": vals,
        "decsub": trials[0].get("decode_submits"),
        "pre": trials[0].get("prefill_submits"),
        "ids": ids,
        "ids_ok": len(ids) == 1,
    }


def main() -> int:
    arms = ["A-control", "S-sdkdecode", "S2-sdkdecode-repeat"]
    data = {a: load(a) for a in arms}
    print("=== arm status ===")
    for a in arms:
        d = data[a]
        if d is None:
            print(f"  {a:22s} not ready")
            continue
        print(f"  {a:22s} n={d['n']:2d} complete={str(d['complete']):5s} "
              f"bucket={d['clk']} (n={d['n_bucket']}) median={d['median']:.4f} "
              f"decsub={d['decsub']}")

    ctl = data["A-control"]
    if ctl is None:
        print("\ncontrol missing; cannot judge")
        return 1

    print()
    print("=== GATE 1: exactness (must pass before any timing is read) ===")
    for a in ("S-sdkdecode", "S2-sdkdecode-repeat"):
        d = data[a]
        if d is None:
            print(f"  {a:22s} pending")
            continue
        if not d["ids_ok"]:
            print(f"  {a:22s} FAIL: trials disagree with EACH OTHER "
                  f"({len(d['ids'])} distinct id-sets)")
            continue
        same = d["ids"] == ctl["ids"]
        print(f"  {a:22s} {'PASS' if same else 'FAIL'}: "
              f"generated_ids {'match' if same else 'DIFFER from'} control")
        if not same:
            print("    -> output is wrong. Any timing from this arm is void;")
            print("       the recipe does not extrapolate to the uncaptured widths.")

    print()
    print("=== GATE 2: bucket-matched timing (only meaningful if gate 1 passed) ===")
    for a in ("S-sdkdecode", "S2-sdkdecode-repeat"):
        d = data[a]
        if d is None or not d["ids_ok"] or d["ids"] != ctl["ids"]:
            print(f"  {a:22s} not evaluable (exactness not established)")
            continue
        if d["clk"] != ctl["clk"]:
            print(f"  {a:22s} different clock bucket ({d['clk']} vs {ctl['clk']}) "
                  f"-> compare separately, not directly")
        delta = 100 * (d["median"] / ctl["median"] - 1)
        ov = not (max(d["vals"]) < min(ctl["vals"]) or max(ctl["vals"]) < min(d["vals"]))
        print(f"  {a:22s} {ctl['median']:.4f} -> {d['median']:.4f} = {delta:+.2f}%  "
              f"ranges {'overlap' if ov else 'SEPARATED'}")
        if abs(delta) < 1.0 or ov:
            print("      -> inside the +/-1% noise floor; NOT a win")
        elif delta > 0:
            ms = 1000 / ctl["median"] - 1000 / d["median"]
            print(f"      -> real gain: {ms:+.3f} ms/token")
            print(f"      -> of the 9.556 ms rate-recovery step, "
                  f"{100 * ms / 9.556:.0f}% captured")

    print()
    print("=== reference ===")
    print("  A-control 4.5229 / RKLLM 4.8215 (bucket-matched, n=8 each)")
    print("  parity needs +6.19%; the rate step is worth 9.556 ms of 13.692")
    return 0


if __name__ == "__main__":
    sys.exit(main())
