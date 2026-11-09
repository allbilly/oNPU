#!/usr/bin/env python3
"""CPU-only microbenchmark of the TWO components of one replay COPY op.

A COPY in the native replay emits (rockchip_replay.NativeReplay.copy):
  1. one RKNPU_MEM_SYNC ioctl **or** a native EL0 cache-maintenance loop
     (rockchip_cache.c clean_to / clean_from -> dc cvac / dc civac)
  2. one ctypes memmove of `nbytes` between the NPU mapping and a CPU buffer

This script measures component (2) and the native half of (1) on this box,
using the REAL size mix derived from the shipped decode profile, and weighs
them by the per-token call counts. It never opens /dev/rknpu.

Sizes (bytes) and calls/token come from analysis/copy_census/CENSUS.md:
  downloads: qkv 4608*4, attn 4096*4, ffn_main 24576*4, ffn_tail 2816*4,
             down_grouped 3*4096*4, down_tail 1536*4, head 15872*4 / 24576*4
  uploads:   qkv/fdn payloads (aliased in the shipped replay -> memcpy skipped)
"""
from __future__ import annotations

import ctypes
import json
import statistics
import sys
import time
from pathlib import Path

TREE = Path("/home/orangepi/tg-exp-copy")
sys.path.insert(0, str(TREE))

# (name, bytes, calls/token, kind)  kind: 'download' emits civac(sync)+memcpy;
# 'upload' emits cvac only when the copy is aliased into the NPU mapping.
OPS = [
    ("qkv_i32",            4608 * 4, 28, "download"),
    ("attn_out_i32",       4096 * 4, 28, "download"),
    ("ffn_main_i32",      24576 * 4, 28, "download"),
    ("ffn_tail_i32",       2816 * 4, 28, "download"),
    ("down_grouped_i32",   3 * 4096 * 4, 28, "download"),
    ("down_tail_i32",      1536 * 4, 28, "download"),
    ("head_main_i32",     24576 * 4, 2, "download"),
    ("head_tail_i32",     15872 * 4, 1, "download"),
    # uploads (payload written by a CPU kernel aliased into the NPU mapping,
    # so the replay emits the TO_DEVICE clean only, no memcpy):
    ("qkv_payload",        4608 + 128, 28, "upload"),
    ("ffn_payload",       27392 + 128, 28, "upload"),
    ("down_payload",      3 * 4096 + 256, 28, "upload"),
    ("down_tail_payload",  1536 + 128, 28, "upload"),
    ("attn_payload",       4096 + 128, 28, "upload"),
    ("head_payload",       4096 + 128, 1, "upload"),
]

REPS = 400


def bench(fn, reps: int = REPS) -> float:
  """Median per-call seconds over `reps`, taking the mean of 3 medians."""
  meds = []
  for _ in range(3):
    samples = []
    for _ in range(reps):
      t0 = time.perf_counter_ns()
      fn()
      samples.append(time.perf_counter_ns() - t0)
    meds.append(statistics.median(samples))
  return statistics.median(meds) * 1e-9


def main() -> int:
  from tinygrad.llm.kernels.rockchip_cache import cache_cleaner, cache_invalidator

  cleaner = cache_cleaner()
  invalidator = cache_invalidator()

  # page-aligned host buffers, like the replay's CPU scratch allocations
  arena = (ctypes.c_ubyte * (32 * 1024 * 1024))()
  base = (ctypes.addressof(arena) + 63) & ~63
  page_arena = ctypes.c_void_p(base)
  memmove = ctypes.memmove

  out = {"pmachine": __import__("platform").machine(), "reps": REPS, "ops": []}
  tot = {"download": 0.0, "upload": 0.0}
  for name, nbytes, calls, kind in OPS:
    src = ctypes.c_void_p(base)
    dst = ctypes.c_void_p(base + 8 * 1024 * 1024)
    mm = bench(lambda: memmove(dst, src, nbytes))
    if kind == "download":
      inv = bench(lambda: invalidator.clean_from(ctypes.c_void_p(base), nbytes))
      row = {"name": name, "nbytes": nbytes, "calls_per_token": calls, "kind": kind,
             "memcpy_us": round(mm * 1e6, 3), "civac_us": round(inv * 1e6, 3),
             "sync_ioctl_us": None,
             "per_call_us_excl_ioctl": round((mm + inv) * 1e6, 3),
             "ms_per_token_excl_ioctl": round((mm + inv) * calls * 1e3, 4)}
      tot["download"] += (mm + inv) * calls
    else:
      clean = bench(lambda: cleaner.clean_to(ctypes.c_void_p(base), nbytes))
      row = {"name": name, "nbytes": nbytes, "calls_per_token": calls, "kind": kind,
             "memcpy_us": round(mm * 1e6, 3), "cvac_us": round(clean * 1e6, 3),
             "per_call_us_no_memcpy": round(clean * 1e6, 3),
             "ms_per_token_no_memcpy": round(clean * calls * 1e3, 4)}
      tot["upload"] += clean * calls
    out["ops"].append(row)
  # reference: 1 MB memmove bandwidth on this box
  big = bench(lambda: memmove(dst, src, 1024 * 1024), reps=100)
  out["memmove_1mb_us"] = round(big * 1e6, 2)
  out["memmove_1mb_gbs"] = round(1024 * 1024 / big / 1e9, 2)
  out["modelled_ms_per_token"] = {k: round(v * 1e3, 4) for k, v in tot.items()}
  out["modelled_ms_per_token_total_excl_sync_ioctl"] = round(sum(tot.values()) * 1e3, 4)
  out["measured_copy_labels_ms_per_token"] = 0.9376  # profile delta/248, all COPY labels
  print(json.dumps(out, indent=1))
  return 0


if __name__ == "__main__":
  raise SystemExit(main())
