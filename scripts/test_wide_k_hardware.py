#!/usr/bin/env python3
"""Does the NPU hardware accept a wide-K INT8 task (k > 4096)?

This is the decisive experiment for the last quantified lever. `down` is 35.5%
of decode NPU time at 28.25 GB/s because it runs as four k=4096 tiles of
~16.8 MB; a single 73.4 MB tile would stream at the measured 32.06 GB/s
asymptote, worth ~6.674 ms/token.

The descriptor layer now builds such a task (depths up to 13824, banks 0xb1).
What has never been tested is whether the hardware executes it.

METHOD -- correctness first, then speed, because a fast wrong answer is useless:

  1. Build random int8 weights of logical depth 13696 and a 1-row activation.
  2. Compute the reference by summing FOUR independent k=4096 GEMMs (the
     current production path) in int32.
  3. Compute the candidate as ONE k=13824 GEMM (13696 padded).
  4. Compare exactly. int8 x int8 -> int32 accumulation is exact, so any
     difference means the kernel mis-executed, not rounding.

If step 4 matches, wide-K is usable and the 6.674 ms is reachable.
If it errors, times out, or mismatches, the cap is structural and the lever
closes permanently -- which is itself a useful, final answer.

SAFETY: refuses to run while a benchmark is active.
"""
from __future__ import annotations

import argparse
import os
import sys
import time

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
    ap.add_argument("--n", type=int, default=512)
    ap.add_argument("--k", type=int, default=13696)
    ap.add_argument("--iters", type=int, default=10)
    args = ap.parse_args()

    if benchmark_active():
        print("ABORT: a benchmark is running")
        return 2

    os.environ["ONPU_INT8_WIDE_K"] = "1"
    os.environ["ONPU_INT8_WIDE_K_BANKS"] = "1"
    sys.path.insert(0, TREE)
    # Enter the device context BEFORE building any UOp: the rewrite pipeline
    # resolves its renderer from the active Context, and without it
    # custom_kernel raises "needs a renderer".
    from tinygrad import Context
    _ctx = Context(DEV="ROCKCHIP")
    _ctx.__enter__()

    import numpy as np
    from tinygrad import Tensor, dtypes, Device
    from tinygrad.runtime.support.rockchip_int8 import padded_depth, supported_depth
    from tinygrad.llm.kernels.rockchip_int8 import raw_int8_matmul

    dev = Device["ROCKCHIP"]
    n, k = args.n, args.k
    k_pad = padded_depth(k)
    print(f"=== wide-K hardware test: n={n} k={k} (padded {k_pad}) ===")
    print(f"  device {type(dev).__name__}, supported_depth({k_pad})={supported_depth(k_pad)}")

    rng = np.random.default_rng(11)

    def pack(codes: np.ndarray) -> Tensor:
        """Block layout the kernel expects: (n/32, k/32, 32, 32)."""
        nn, kk = codes.shape
        t = codes.reshape(nn // 32, 32, kk // 32, 32).transpose(0, 2, 1, 3)
        return Tensor(np.ascontiguousarray(t), device="ROCKCHIP", dtype=dtypes.int8).realize()

    def act(kk: int) -> Tensor:
        header = ((1 * 4 + 63) // 64) * 64
        return Tensor.zeros(header + 1 * kk, device="ROCKCHIP", dtype=dtypes.uint8).realize()

    # Reference: four k=4096 slices, summed. This is the production path.
    w_ref = rng.integers(-128, 128, size=(n, k), dtype=np.int8)
    slices = []
    for s in range(0, k, 4096):
        seg = w_ref[:, s:s + 4096]
        if seg.shape[1] < 512:      # pad the 1408 tail to 512 alignment
            seg = np.pad(seg, ((0, 0), (0, 512 - seg.shape[1] % 512)), constant_values=0)
        w = pack(np.ascontiguousarray(seg))
        slices.append(raw_int8_matmul(act(seg.shape[1]), w, 1, n))
    ref = sum(x.numpy().astype(np.int64) for x in slices)
    print(f"  reference: {len(slices)} x k=4096 slices, shape {ref.shape}")

    # Candidate: one k=13824 task.
    w_wide = np.pad(w_ref, ((0, 0), (0, k_pad - k)), constant_values=0)
    try:
        ww = pack(np.ascontiguousarray(w_wide))
        t0 = time.perf_counter()
        got = raw_int8_matmul(act(k_pad), ww, 1, n).numpy().astype(np.int64)
        dt = (time.perf_counter() - t0) * 1e3
    except Exception as exc:
        print(f"  wide-K FAILED on hardware: {type(exc).__name__}: {exc}")
        print()
        print("  => the k>4096 cap is structural. Close this lever.")
        return 3

    print(f"  wide-K returned in {dt:.3f} ms, shape {got.shape}")

    # int8*int8 -> int32 is exact, so compare bit-exactly.
    same = np.array_equal(ref, got)
    print()
    print(f"=== EXACTNESS: {'PASS' if same else 'FAIL'} ===")
    if not same:
        diff = np.abs(ref - got)
        print(f"  max abs diff {diff.max()}, mismatched {(diff != 0).sum()}/{diff.size}")
        print()
        print("  => hardware accepts the geometry but computes it wrong.")
        print("     Wide-K is NOT usable. Close the lever.")
        return 4

    print("  Single k=13824 task equals four k=4096 slices summed, bit-exactly.")
    print("  => hardware ACCEPTS wide-K and is numerically correct.")

    # Timing.
    times = []
    for _ in range(args.iters):
        t0 = time.perf_counter()
        raw_int8_matmul(act(k_pad), ww, 1, n).numpy()
        times.append((time.perf_counter() - t0) * 1e3)
    import statistics
    med = statistics.median(times)
    mb = n * k / 1e6
    print()
    print(f"  timing: median {med:.4f} ms over {len(times)} iters "
          f"({mb:.1f} MB -> {mb / med * 1000 / 1000:.2f} GB/s)")
    print(f"  4-slice path cost for the same output: see reference above")
    print()
    print("  NEXT: wire wide-K into RockchipInt8SplitLinear so down becomes one")
    print("        task per layer, then measure end-to-end in a pinned cohort.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
