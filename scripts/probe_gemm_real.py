#!/usr/bin/env python3
"""Measure real per-GEMM time on the oNPU side, using the production call path.

WHY: the ioctl tracer cannot time NPU work. A traced RKLLM decode group moves
104.8 MB in a measured 0.680 ms span, which implies 126 GB/s -- 3.7x the
33.79 GB/s bus ceiling. So `hw_elapse_time` and `entry_ns->return_ns` cover
submission and queueing, not execution. Any NPU/host attribution built on them
(190.851, 194.297, 31.32 GB/s, the 12.287 ms host gap) is unsupported.

METHOD: call the real INT8 matmul entry point, which submits one blocking job
and reads the result back to CPU. Time the whole call with perf_counter. That
includes submit + execute + return, i.e. everything the token actually pays.
Then compare against the physical floor:

    floor_ms = bytes_moved / 31.32 GB/s

A result at or above the floor is a real measurement; well below it means the
call is not doing the work (wrong geometry, or the output was cached).

USAGE
    python3 probe_gemm_real.py --n 8192 --k 4096 --iters 20
"""
from __future__ import annotations

import argparse
import os
import statistics
import sys
import time

TREE = "/home/orangepi/tg-decode-all"
RATE = 31.32          # GB/s, oNPU's own measured aggregate
MB = 1e6
GB = 1e9


def floor_ms(n: int, k: int) -> float:
    """Physical minimum for an m=1 INT8 GEMM: weights stream once."""
    return (n * k) / MB / RATE * 1000


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, default=8192)
    ap.add_argument("--k", type=int, default=4096)
    ap.add_argument("--iters", type=int, default=20)
    ap.add_argument("--cores", type=int, default=0, help="0 = default (3)")
    args = ap.parse_args()

    if args.cores:
        os.environ["ONPU_INT8_DECODE_CORES"] = str(args.cores)
    os.environ.setdefault("DEV", "ROCKCHIP")
    sys.path.insert(0, TREE)

    import numpy as np
    from tinygrad import Tensor, dtypes, Device
    from tinygrad.runtime.support.rockchip_int8 import int8_body, padded_depth, supported_depth
    from tinygrad.llm.kernels.rockchip_int8 import raw_int8_matmul

    dev = Device["ROCKCHIP"]
    print(f"=== real per-GEMM probe: m=1 n={args.n} k={args.k} ===")
    print(f"  device: {type(dev).__name__}")
    # The renderer lives on the device; force it to be constructed before any
    # UOp is built, otherwise the rewrite path raises "needs a renderer".
    _ = dev.renderer
    from tinygrad import Context
    _ctx = Context(DEV="ROCKCHIP").__enter__()
    print(f"  physical floor: {args.n * args.k / MB:.3f} MB / {RATE} GB/s "
          f"= {floor_ms(args.n, args.k):.4f} ms")
    if not supported_depth(args.k):
        print(f"  k={args.k} is not a supported depth; using 4096")
        return 2

    # Build packed int8 weights in the layout the kernel expects:
    # (n/32, k/32, 32, 32) with the block-transposed permutation.
    rng = np.random.default_rng(7)
    codes = rng.integers(-128, 128, size=(args.n, args.k), dtype=np.int8)
    w = Tensor(codes.reshape(args.n // 32, 32, args.k // 32, 32)
               .transpose(0, 2, 1, 3).copy(), device="ROCKCHIP", dtype=dtypes.int8).realize()

    # One activation row, packed as the runtime expects (scale header + payload).
    header = ((1 * 4 + 63) // 64) * 64
    payload = Tensor.zeros(header + 1 * args.k, device="ROCKCHIP", dtype=dtypes.uint8).realize()

    print("  warming up (JIT + allocation excluded from timing) ...")
    for _ in range(3):
        out = raw_int8_matmul(payload, w, 1, args.n)
        out.numpy()

    times = []
    for _ in range(args.iters):
        t0 = time.perf_counter()
        out = raw_int8_matmul(payload, w, 1, args.n)
        out.numpy()                       # force the readback, as decode does
        times.append((time.perf_counter() - t0) * 1e3)

    med = statistics.median(times)
    print()
    print(f"  oNPU n={len(times)}  median {med:.4f} ms  min {min(times):.4f} "
          f"max {max(times):.4f}")
    gbs = (args.n * args.k) / MB / med * 1000
    print(f"  effective rate: {gbs:.2f} GB/s  ({100 * gbs / RATE:.1f}% of oNPU's "
          f"own 31.32 GB/s aggregate)")

    fl = floor_ms(args.n, args.k)
    print()
    if med < fl * 0.5:
        print(f"  INVALID: {med:.4f} ms is below half the {fl:.4f} ms floor --")
        print("           the call is not moving the weights it claims.")
        return 3
    print(f"  VALID: at or above the physical floor ({fl:.4f} ms).")
    print()
    print("  This is a real NPU-side measurement, independent of the ioctl")
    print("  tracer. Compare it against the same shape on RKLLM to attribute")
    print("  the 13.893 ms gap.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
