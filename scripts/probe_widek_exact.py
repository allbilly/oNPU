"""Verify one wide-K int8 matmul is numerically exact, before any model run.

WHY
---
The wide-K route (single k=13696 -> padded 13824 task instead of four k=4096
partial GEMMs) changes the quantization grouping: one scale block over 13824
channels instead of four over 4096 each. That is NOT bit-exact by construction,
so the first question is not "is it fast" but "is it the same integer result".

This checks the primitive in isolation against an independent int32 matmul,
mirroring the v2 probe (int8-decode-cbuf-v2/results/full-depth.json), which
reported valid:true with steady_allocations:0 at k=4608..8192.

METHOD
------
Quantize a (n,k) int8 weight and a (1,k) int8 activation payload at the wide
depth, submit one task, compare against the exact int32 product. Repeats with
adversarial activations (-128/127 alternating), like the existing narrow test.

USAGE
    python3 probe_widek_exact.py --k 13824 --n 4096
"""
from __future__ import annotations

import argparse
import os
import sys
from pathlib import Path

TREE = Path("/home/orangepi/tg-decode-all")
sys.path.insert(0, str(TREE))


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--k", type=int, default=13824)
    ap.add_argument("--n", type=int, default=4096)
    ap.add_argument("--steps", type=int, default=4)
    args = ap.parse_args()

    os.environ.setdefault("DEV", "CPU")
    os.environ.setdefault("ONPU_INT8_WIDEK_MAX", str(args.k))

    import numpy as np
    from tinygrad import Tensor, dtypes, TinyJit
    from tinygrad.llm.kernels.rockchip_int8 import raw_int8_matmul

    k, n = args.k, args.n
    print(f"=== wide-K exactness probe: k={k} n={n} ===")
    print(f"  ONPU_INT8_WIDEK_MAX={os.environ['ONPU_INT8_WIDEK_MAX']}")

    rng = np.random.default_rng(4025)
    values = rng.integers(-127, 128, (n, k), dtype=np.int8)
    packed = values.reshape(n // 32, 32, k // 32, 32).transpose(0, 2, 1, 3).copy()
    weight = Tensor(packed, device="ROCKCHIP").realize()

    run = TinyJit(lambda payload: raw_int8_matmul(payload, weight, 1, n).realize())
    ok = True
    for step in range(args.steps):
        source = rng.integers(-128, 128, (1, k), dtype=np.int8)
        if step == args.steps - 1:
            source[:, ::2], source[:, 1::2] = -128, 127
        payload = np.zeros(64 + k, dtype=np.uint8)
        payload[:4] = np.array([1], dtype=np.float32).view(np.uint8)
        payload[64:] = source.ravel().view(np.uint8)
        actual = run(Tensor(payload, device="CPU", dtype=dtypes.uint8).realize()).numpy()
        expected = source.astype(np.int32) @ values.astype(np.int32).T
        same = np.array_equal(actual, expected.ravel())
        ok &= same
        print(f"  step {step}: exact={same}")
    print()
    print(f"  ALL STEPS EXACT: {ok}")
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
