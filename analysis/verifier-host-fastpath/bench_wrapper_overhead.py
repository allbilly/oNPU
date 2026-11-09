#!/usr/bin/env python3
"""CPU-only microbenchmark: theoretical ceiling of the phase-wrapper fast path.

Times the three pieces the wrapper patch changes, on stand-ins that match the real
counts (197 layers, 28 blocks, one pool-like scope), so the maximum possible saving
can be compared with the probe's per-bucket noise instead of guessed:

  a) 2 x 197 `layer.phase = phase|None` attribute writes   (UNCHANGED by the patch)
  b) 28-block `getattr(block,'npu_mla_projections',None)` scan  (removed when cached)
  c) contextlib.ExitStack, one enter/exit                   (replaced by a plain `with`)

No NPU, no model, no threads: pure Python objects. Safe to run on a busy box (single
core, <2 s), but it is a measurement so run it when the Lead says the box is free.

Usage: python3 bench_wrapper_overhead.py [--iters 20000]
"""
import argparse
import contextlib
import statistics
import time


class Layer:
  phase = None


class Ctx:
  def __enter__(self): return self
  def __exit__(self, *exc): return False


def bench(fn, iters: int) -> float:
  samples = []
  for _ in range(5):
    t0 = time.perf_counter()
    for _ in range(iters): fn()
    samples.append((time.perf_counter() - t0) / iters * 1e6)
  return statistics.median(samples)


def main() -> int:
  ap = argparse.ArgumentParser()
  ap.add_argument("--iters", type=int, default=20000)
  args = ap.parse_args()
  layers = [Layer() for _ in range(197)]
  blocks = [object() for _ in range(28)]
  ctx = Ctx()

  def phase_loops() -> None:
    for layer in layers: layer.phase = 'decode'
    for layer in layers: layer.phase = None

  def projection_scan() -> None:
    return [p for block in blocks if (p := getattr(block, 'npu_mla_projections', None)) is not None]

  cached_projections: list = []
  def projection_cached() -> None:
    if not cached_projections: cached_projections.extend(p for block in blocks if (p := getattr(block, 'npu_mla_projections', None)) is not None)
    return cached_projections

  def exitstack() -> None:
    with contextlib.ExitStack() as scope:
      scope.enter_context(ctx)

  def plain_with() -> None:
    with ctx:
      pass

  rows = {
    "phase_loops (2x197 writes, unchanged)": bench(phase_loops, args.iters),
    "projection_scan (28 getattrs, patch removes)": bench(projection_scan, args.iters),
    "projection_cached (patch cost)": bench(projection_cached, args.iters),
    "ExitStack+enter+exit (patch removes)": bench(exitstack, args.iters),
    "plain with (patch cost)": bench(plain_with, args.iters),
  }
  print(f"iters={args.iters} (us/call, median of 5)")
  for name, value in rows.items():
    print(f"  {name:48s} {value:8.3f}")
  removed = rows["projection_scan (28 getattrs, patch removes)"] - rows["projection_cached (patch cost)"]
  removed += rows["ExitStack+enter+exit (patch removes)"] - rows["plain with (patch cost)"]
  print(f"\n  theoretical maximum saving of the wrapper patch: {removed:.3f} us/token")
  print(f"  (unchanged phase loops alone cost {rows['phase_loops (2x197 writes, unchanged)']:.3f} us/token)")
  return 0


if __name__ == "__main__":
  raise SystemExit(main())
