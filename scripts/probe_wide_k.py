#!/usr/bin/env python3
"""Decide empirically whether the NPU accepts a wide-K INT8 task (k > 4096).

WHY THIS EXISTS
---------------
`down` (4096 out x 13696 in) is 35.5% of decode NPU time and runs at 28.25 GB/s
because it is chopped into four k=4096 tiles of ~16.8 MB each, while the
size-dependent rate fit (ms = 0.0937 + 0.031194*MB) says a 73.4 MB tile would
stream at 32.06 GB/s. Making down one task per layer is worth ~6.674 ms.

Two things block it, and they are separable:

  1. CBUF banks. The row-blocked formula gives 0x1b (1 weight bank) above
     k=4096, which is backwards for weight streaming. RKLLM's captures show
     0xb1 (11 weight banks) for every single-row decode matmul, at
     k=768/2560/4096. `ONPU_INT8_WIDE_K_BANKS=1` extends that allocation.

  2. `supported_depth()` caps k at 4096, and no one has ever tested whether
     the hardware accepts more. k is encodable -- 0x1024 stores
     ((k-1)<<16)|k, which fits 32 bits for k=13696 -- so this is an empirical
     question, not a structural one.

THE TEST
--------
Compare a k=13696 GEMM against the same weights computed as 4 separate k=4096
slices summed. If the single task is numerically equal, the hardware accepts
wide K and the 6.674 ms is reachable. If it fails, errors, or mismatches, the
cap is real and the lever is closed permanently.

SAFETY: refuses to run while a benchmark is active. The board is single-owner.
"""
from __future__ import annotations

import argparse
import os
import sys

TREE = "/home/orangepi/tg-decode-all"


def benchmark_active() -> bool:
    from pathlib import Path
    me = os.getpid()
    for entry in Path("/proc").iterdir():
        if not entry.name.isdigit():
            continue
        pid = int(entry.name)
        if pid == me:
            continue
        try:
            cmd = (entry / "cmdline").read_bytes().replace(b"\0", b" ").decode(errors="replace")
        except OSError:
            continue
        argv = cmd.split()
        if "-m" in argv:
            i = argv.index("-m")
            if i + 1 < len(argv) and argv[i + 1] == "extra.rockchip.benchmark_inference":
                return True
        for a in argv[:3]:
            if a.endswith("run_rkllm_bench.py"):
                return True
    return False


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, default=1024, help="output width (keep small)")
    ap.add_argument("--k", type=int, default=13696, help="wide K to test")
    ap.add_argument("--wide-banks", action="store_true", default=True,
                    help="use RKLLM's 0xb1 allocation for m=1")
    args = ap.parse_args()

    if benchmark_active():
        print("ABORT: a benchmark is running; refusing to contend for the NPU")
        return 2

    if args.wide_banks:
        os.environ["ONPU_INT8_WIDE_K_BANKS"] = "1"
    os.environ["ONPU_INT8_WIDE_K"] = "1"
    os.environ.setdefault("DEV", "ROCKCHIP")
    sys.path.insert(0, TREE)

    import numpy as np
    from tinygrad import Tensor, dtypes, Device
    from tinygrad.runtime.support.rockchip_int8 import (
        int8_body, supported_depth, padded_depth)

    print(f"=== wide-K feasibility: n={args.n} k={args.k} ===")
    print(f"  supported_depth({args.k}) = {supported_depth(args.k)}")
    print(f"  padded_depth({args.k})    = {padded_depth(args.k)}")
    print(f"  ONPU_INT8_WIDE_K_BANKS  = {os.environ.get('ONPU_INT8_WIDE_K_BANKS')}")

    # Step 1: does the descriptor builder even accept it?
    # int8_body takes the PADDED depth: the kernel always sees a multiple of
    # 512, so test 13824 (what 13696 pads to), not the logical 13696.
    k_pad = padded_depth(args.k)
    print(f"  testing padded depth {k_pad} (logical {args.k})")
    try:
        body = int8_body(1, args.n, k_pad, 0, 0, 0, args.n)
        banks = (body[0] >> 16) & 0xffffffff
        print(f"  int8_body ACCEPTED, {len(body)} commands, banks=0x{banks:x}")
    except ValueError as exc:
        print(f"  int8_body rejected: {exc}")
        print()
        print("  => the descriptor layer refuses k>4096. Two options:")
        print("     (a) widen supported_depth() and re-test on hardware, or")
        print("     (b) treat the cap as structural and close the lever.")
        print("     Either way this needs a decision before any kernel work.")
        return 3

    print()
    print("  Descriptor builds. The remaining question is hardware acceptance,")
    print("  which requires wiring this into raw_int8_matmul and running one")
    print("  GEMM against a 4-slice reference. That is the next step.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
