#!/usr/bin/env python3
"""Forecast the decode path to RKLLM parity, repeating until a pathway exists.

Every input is either measured or explicitly bounded. The point of this script is
to answer one question honestly: does ANY pathway reach RKLLM's decode rate
under the fixed W8A8 contract, and if not, exactly how large is the shortfall?

Run: python3 forecast_pathway.py
"""
from __future__ import annotations

import json
import statistics
from pathlib import Path

# ---------------------------------------------------------------- measured
RUNS = Path("/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs")
ONPU_RUN = RUNS / "chatglm-pinned-20261110-v1"
RK_MEASURE = RUNS / "rkllm-REMEASURE-pinned-20261108-v1/rkllm-greedy.json"
NPU = "/sys/class/devfreq/fdab0000.npu/cur_freq"

BYTES_GB = 5.9916          # measured, with padding
BYTES_EXACT_GB = 5.9769    # measured, padding removed
PADDING_MS = 0.482         # 14.68 MB at 29.83 GB/s, measured
HOST_MS = 19.766           # measured, clean wall - NPU busy
DRAM_CEILING = 33.79       # theoretical 64-bit LPDDR @2112MHz
RK_ACHIEVED_RATE = 31.32   # RKLLM measured aggregate, a demonstrated lower bound


def bucket(rows, key, value):
    b: dict[str, list[float]] = {}
    for r in rows:
        b.setdefault(key(r), []).append(value(r))
    k = max(b, key=lambda x: len(b[x]))
    return k, statistics.median(b[k]), len(b[k])


def load_onpu() -> tuple[str, float, int]:
    d = json.loads((ONPU_RUN / "A-control/backend.json").read_text())
    t = [x for x in d["trials"] if not x.get("warmup")]
    return bucket(t, lambda x: str(x["clocks_after"].get(NPU)), lambda x: x["decode_tps"])


def load_rkllm() -> tuple[str, float, int]:
    d = json.loads(RK_MEASURE.read_text())
    rows = [x for x in (d.get("measured") or d.get("runs") or []) if not x.get("warmup")]
    return bucket(rows, lambda x: str((x.get("clocks") or {}).get("npu_hz")),
                  lambda x: x["decode_tps"])


def main() -> int:
    oclk, otps, on = load_onpu()
    rclk, rtps, rn = load_rkllm()

    print("=== measured baselines, bucket-matched on NPU clock ===")
    print(f"  oNPU  {oclk:>12}  n={on:2d}  {otps:.4f} tok/s  ({1000/otps:.2f} ms)")
    print(f"  RKLLM {rclk:>12}  n={rn:2d}  {rtps:.4f} tok/s  ({1000/rtps:.2f} ms)")
    same = oclk == rclk
    print(f"  buckets matched: {same}")
    print()

    base_ms = 1000 / otps
    rk_ms = 1000 / rtps
    print(f"=== gap to close: {base_ms - rk_ms:+.3f} ms ({100*(otps/rtps-1):+.2f}%) ===\n")

    # ---------------------------------------------------------- the levers
    # Each entry: (name, ms_saved, status, evidence)
    levers = [
        ("remove all padding (exact 13696 partition)", PADDING_MS,
         "MEASURED NEGATIVE", "narrow tiles lose more rate than bytes saved (+0.196 ms)"),
        ("recover rate 29.83 -> 31.32 GB/s", BYTES_GB * 1000 * (1/29.83 - 1/31.32),
         "BOUNDED, NO LEVER", "4 tiling/CBUF/dispatch attempts failed"),
        ("overlap host with NPU", HOST_MS - 7.479,
         "BLOCKED", "no fence config; driver has no async completion primitive"),
        ("eliminate all copies", 1.827,
         "BELOW NOISE", "measured under the +/-1% floor"),
        ("reduce CPU phase 100%", 10.704,
         "BLOCKED + TESTED NULL", "pool flag -0.4%; H29 blocks only overlap"),
        ("per-phase decode width 13696", 1.173,
         "MEASURED NULL", "4.5229 vs 4.5474, overlapping"),
        ("grouped decode down", -1.831,
         "MEASURED NEGATIVE", "4.4534 vs 4.5229 = -1.54%"),
        ("zero-pad views", 0.0,
         "MEASURED NULL", "4.4017 vs 4.3912 (early cohort)"),
    ]
    print(f"{'lever':44s} {'ms':>8s}  status")
    print("-" * 100)
    total_ms = 0.0
    for name, ms, status, ev in levers:
        total_ms += ms
        print(f"{name:44s} {ms:+8.3f}  {status}")
    print("-" * 100)
    print(f"{'SUM of every lever':44s} {total_ms:+8.3f}")

    # ------------------------------------------------- the honest pathway
    print()
    print("=== pathway search: apply levers until parity, in order of credibility ===")
    # Only count levers that are measured-positive or bounded-achievable.
    credible = [
        ("current measured", 0.0),
        ("+ rate to 31.32 GB/s (RKLLM demonstrates it)", BYTES_GB*1000*(1/29.83 - 1/31.32)),
        ("+ all copies removed", 1.827),
        ("+ padding removed (best case)", PADDING_MS),
        ("+ whole host overlapped (needs kernel change)", HOST_MS - 7.479),
    ]
    cum = 0.0
    print(f"{'step':52s} {'cum ms saved':>13s} {'wall':>9s} {'tok/s':>8s}  vs RKLLM")
    print("-" * 104)
    for name, ms in credible:
        cum += ms
        wall = base_ms - cum
        tps = 1000 / wall
        verdict = "REACHES" if tps >= rtps else f"{-100*(1-tps/rtps):.1f}% short"
        print(f"{name:52s} {cum:13.3f} {wall:9.2f} {tps:8.4f}  {verdict}")

    print()
    print("=== does any pathway reach parity? ===")
    best = base_ms - cum
    best_tps = 1000 / best
    if best_tps >= rtps:
        print(f"  YES: {best:.2f} ms = {best_tps:.4f} tok/s vs RKLLM {rtps:.4f}")
    else:
        print(f"  NO. Even stacking every credible lever:")
        print(f"    wall {best:.2f} ms = {best_tps:.4f} tok/s")
        print(f"    RKLLM {rk_ms:.2f} ms = {rtps:.4f} tok/s")
        print(f"    short by {rk_ms - best:.2f} ms ({100*(best_tps/rtps-1):.2f}%)")
        need = base_ms - rk_ms
        print(f"  To close it, {need:.2f} ms more must come from somewhere.")
        print(f"  Bytes at the RKLLM-achieved rate, with ZERO host cost:")
        floor = BYTES_GB / RK_ACHIEVED_RATE * 1000
        print(f"    {floor:.2f} ms -- which is {'above' if floor > rk_ms else 'still below'} "
              f"RKLLM's whole wall of {rk_ms:.2f} ms")
        print()
        print("  => the remaining gap is INSIDE the weight stream itself.")
        print("     oNPU would have to stream faster than its own best tile")
        print(f"     (30.49 GB/s measured) just to match RKLLM's {RK_ACHIEVED_RATE:.2f}.")
        print("     => only fewer bytes per token can close it (W4 / speculative),")
        print("        which changes the comparison basis.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
