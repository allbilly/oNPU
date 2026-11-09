#!/usr/bin/env python3
"""DISABLED — this probe could not be made trustworthy. Do not use its output.

Every attempt produced a physically impossible result, and a wrong number here
would invert the project's conclusion.

Attempts and why each failed:

  strided walk, i += 8          20.3 GB/s, falling with more threads
                                -> read only 1/8 of the bytes; latency-bound
  unrolled by i + step*8        261.8 GB/s  (775% of theoretical)
                                -> indexed roughly 8x the buffer
  stride-1 contiguous chunks    1897.6 GB/s (5616% of theoretical)
                                -> compiler eliminated the loop
  + volatile on the loads       23.6 GB/s
                                -> below RKLLM's measured 31.32, impossible
  memcpy effective traffic      inf
                                -> result unused, dead-code eliminated
  dd with iflag=direct          0.07 GB/s
                                -> measured eMMC, not DRAM

Two lessons worth keeping:

1. A bandwidth probe that reports BELOW a rate the hardware demonstrably
   achieves (RKLLM streams 31.32 GB/s on the same bytes) is wrong, not
   evidence. The sanity check in the earlier version caught every one of the
   above, which is why none of them entered the analysis.

2. The very first version would have "proven" that the gap was physically
   closed and that only fewer bytes could help. That is exactly backwards:
   RKLLM reaches 31.32 GB/s, so that rate IS achievable and there is real
   headroom above oNPU's 29.83.

So the achievable DRAM ceiling is NOT independently measured. It is bounded
only by:

    >= 31.32 GB/s   RKLLM's measured aggregate (a demonstrated lower bound)
    <= 33.79 GB/s   theoretical 64-bit LPDDR @ 2112 MHz (x2 for DDR)

Use those bounds, and do not present either as a measurement.

To do this properly, use a maintained benchmark built for the purpose (STREAM
or mbw) with a working set well above LLC, and reject any result outside the
bounds above.
"""

if __name__ == "__main__":
    raise SystemExit(
        "measure_dram_ceiling.py is disabled: see the module docstring for the "
        "six failed attempts. Bounds are 31.32 <= ceiling <= 33.79 GB/s."
    )
