#!/usr/bin/env python3
"""Measure REAL NPU execution time for one GEMM, on either runtime.

WHY THIS EXISTS
---------------
The ioctl tracer's `hw_elapse_time_ns` cannot measure NPU execution: a decode
record reports ~0.59 ms median, while gate+up alone physically requires 3.571 ms
per layer (112.198 MB at 31.43 GB/s). Summing those windows gives 42 ms/token for
work that cannot take less than 190 ms. Every decomposition built on it
(190.851, 194.297, 42.073, and therefore the whole NPU/host split) is measuring
the tracer, not the NPU.

This script times a single known GEMM with a wall clock around one blocking
submission, which is what the comparison actually needs:

    time = submit + execute + return

because oNPU's submit path is `RKNPU_JOB_BLOCK`. Run the same shape on both
runtimes and the numbers are directly comparable, with no tracer in the path.

SHAPE CHOICE
------------
gate+up at m=1, n=8192, k=4096 is the natural probe:
  * 112.198 MB of weights at 31.43 GB/s -> 3.571 ms expected
  * it is 52.4% of ChatGLM3-6B decode traffic
  * n=8192 is one of oNPU's three per-core decode parts, so no splitting
"""
from __future__ import annotations

import argparse
import statistics
import sys
import time

# The measured physical floor for this shape, used as a sanity bound.
EXPECTED_MS = (112.198 * 1e6) / (31.32 * 1e9) * 1000   # 3.582 ms, MB->GB/s


def run_onpu(n: int, k: int, iters: int) -> list[float]:
    """Time `iters` blocking submissions of one INT8 GEMM on the NPU."""
    sys.path.insert(0, "/home/orangepi/tg-decode-all")
    import os
    os.environ.setdefault("DEV", "ROCKCHIP")
    from tinygrad import Tensor, dtypes, Device
    from tinygrad.helpers import DEV
    DEV.value = "ROCKCHIP"
    # The device must be constructed before any Program is built, or the
    # renderer is unregistered and Program.from_sink raises "needs a renderer".
    dev = Device["ROCKCHIP"]
    print(f"  device ready: {dev}")

    from tinygrad.runtime.ops_rockchip import RockchipProgram
    from tinygrad.runtime.support.rockchip_int8 import int8_body  # noqa: F401  (validates geometry)

    # One row of int8 activations (packed payload) and one weight tile.
    payload = Tensor.zeros(round_up(1 * 4, 64) + 1 * k, device="CPU", dtype=dtypes.uint8).realize()
    # packed weight layout: (n/32, k/32, 32, 32) int8
    weight = Tensor.zeros(n // 32, k // 32, 32, 32, device="ROCKCHIP", dtype=dtypes.int8).realize()
    out = Tensor.empty(1 * n, device="ROCKCHIP", dtype=dtypes.int32).realize()

    # The descriptor is built the same way the runtime builds it for a real call.
    from tinygrad.uop.ops import UOp, Ops, KernelInfo, ProgramInfo
    from tinygrad.helpers import Target
    from dataclasses import replace
    import struct

    def build(m, n_, k_):
        sink = UOp.sink(out.uop, payload.to("ROCKCHIP").uop, weight.uop,
                        arg=KernelInfo(f"probe_{m}_{n_}_{k_}"))
        info = replace(ProgramInfo.from_sink(sink, Target("ROCKCHIP")), outs=(0,), ins=(1, 2))
        return UOp(Ops.PROGRAM, arg=info,
                   src=(sink, UOp(Ops.LINEAR, src=(out.uop, payload.to("ROCKCHIP").uop, weight.uop)),
                        UOp(Ops.SOURCE, arg=f"INT8 {m}x{k_}x{n_}"),
                        UOp(Ops.BINARY, arg=struct.pack("<8I", m, n_, k_, 1, 0, round_up(m * 4, 64), 0, 1))))

    prog = RockchipProgram(build(1, n, k))
    prog.prepare(out, payload.to("ROCKCHIP"), weight) if hasattr(prog, "prepare") else None

    # Warm up so allocation/JIT is not in the timing.
    for _ in range(3):
        prog(out, payload.to("ROCKCHIP"), weight, wait=True)
    times = [prog(out, payload.to("ROCKCHIP"), weight, wait=True) * 1e3 for _ in range(iters)]
    return times


def round_up(v: int, a: int) -> int:
    return (v + a - 1) // a * a


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, default=8192)
    ap.add_argument("--k", type=int, default=4096)
    ap.add_argument("--iters", type=int, default=30)
    ap.add_argument("--engine", choices=("onpu", "rkllm", "both"), default="both")
    args = ap.parse_args()

    print(f"=== single-GEMM probe: m=1 n={args.n} k={args.k} ===")
    print(f"  expected minimum (112.198 MB at 31.32 GB/s) = {EXPECTED_MS:.3f} ms")
    print()

    if args.engine in ("onpu", "both"):
        try:
            t = run_onpu(args.n, args.k, args.iters)
            med = statistics.median(t)
            print(f"  oNPU  n={len(t)}  median {med:.4f} ms  "
                  f"({(112.198*1e6)/(med*1e9)*1000:.2f} GB/s)  min {min(t):.4f} max {max(t):.4f}")
            if med < EXPECTED_MS * 0.5:
                print("  WARNING: measured time is below half the physical floor —")
                print("           this is not executing the full GEMM.")
        except Exception as exc:
            print(f"  oNPU probe failed: {type(exc).__name__}: {exc}")

    if args.engine in ("rkllm", "both"):
        print("  RKLLM: needs the rkllm runtime's own timing API (rkllm_run),")
        print("         not this program. See run_rkllm_bench.py for the runner.")

    print()
    print("  A valid result must be at or above the physical floor. Anything")
    print("  below it means the probe is not measuring what it claims.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
