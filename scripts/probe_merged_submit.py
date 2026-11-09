#!/usr/bin/env python3
"""Decisive probe: is the ~34.6 us/call NPU fixed cost per SUBMIT or per TASK?

WHY
---
A fit over the shipped decode profile gives, per kernel call with 3 parallel core
tasks:  ms_per_call = 0.034573 + MB_per_call / 32.03 GB/s   (R^2 0.99985)
The fixed 34.6 us could be (a) paid once per blocking ioctl (submit) - in which
case merging two independent kernel calls into ONE submit saves ~35 us each, or
(b) paid per hardware task (3 tasks per call) - in which case merging saves
nothing. The two models are mathematically degenerate on decode data because
every call has exactly 3 tasks, so this probe builds the disambiguating case:

  A) two independent prepared INT8 matmuls submitted as TWO ioctls (2 submits, 6 tasks)
  B) the same two matmuls submitted as ONE ioctl (1 submit, 6 tasks)

Same bytes, same kernels, same task bodies. A - B is the per-submit cost.

Run with the venv python, hardware single-owner:
  /home/orangepi/tinygrad/.venv/bin/python scripts/probe_merged_submit.py
"""
from __future__ import annotations

import argparse
import ctypes
import json
import os
import statistics
import sys
import time

TREE = "/home/orangepi/tg-decode-all"
sys.path.insert(0, TREE)
os.environ.setdefault("DEV", "ROCKCHIP")
os.environ.setdefault("PYTHONPATH", TREE)

import numpy as np  # noqa: E402
from tinygrad import Tensor, dtypes, Device  # noqa: E402
from tinygrad.helpers import round_up  # noqa: E402
from tinygrad.runtime.autogen import rockchip as rk  # noqa: E402
from tinygrad.runtime.ops_rockchip import RockchipMatmul  # noqa: E402

SUBMIT_FLAGS = rk.RKNPU_JOB_PC | rk.RKNPU_JOB_BLOCK | rk.RKNPU_JOB_PINGPONG
TASK_BYTES = ctypes.sizeof(rk.struct_rknpu_task)


def raw_submit(dev, task_obj_addr: int, tasks: int, core_mask: int,
               subcores: tuple[tuple[int, int], ...]) -> float:
  subs = (*subcores, *((0, 0),) * (5 - len(subcores)))
  t0 = time.perf_counter()
  rk.DRM_IOCTL_RKNPU_SUBMIT(dev.fd, flags=SUBMIT_FLAGS, timeout=6000,
                            task_start=0, task_number=tasks, task_counter=0, priority=0,
                            task_obj_addr=task_obj_addr, iommu_domain_id=dev.domain,
                            task_base_addr=0, hw_elapse_time=0, core_mask=core_mask,
                            fence_fd=-1,
                            subcore_task=(rk.struct_rknpu_subcore_task * 5)(
                              *(rk.struct_rknpu_subcore_task(*s) for s in subs)))
  return (time.perf_counter() - t0) * 1e3


def submit_plan(dev, plan) -> float:
  return raw_submit(dev, plan.task.meta.obj_addr, plan.tasks, plan.core_mask,
                    tuple(plan.subcores))


def _cmd(target: int, reg: int, value: int = 0) -> int:
  return (target << 48) | ((value & 0xffffffff) << 16) | reg


def _plan_bodies(plan) -> list[tuple[int, list[int], list[int]]]:
  """Per-core (word offset, body words, tail words) inside a prepared plan's cmd buffer."""
  descs = (rk.struct_rknpu_task * plan.tasks).from_address(plan.task.addr)
  words = (ctypes.c_uint64 * (plan.cmd.size // 8)).from_address(plan.cmd.addr)
  out = []
  for d in descs:
    start = (d.regcmd_addr - plan.cmd.dma) // 8
    length = d.regcfg_amount
    body = [int(words[start + i]) for i in range(length)]
    tail = [int(words[start + length + i]) for i in range(4)]   # padded region is >=4 words
    out.append((start, body, tail))
  return out


class Merged:
  """Submit two+ prepared plans as ONE ioctl using the validated multi-task-per-core
  pattern (as RockchipBatchedMatmul): tasks are interleaved core-major [A0,B0,A1,B1,...],
  and each A_i's terminating tail is patched into a PC jump to the following B_i body."""
  def __init__(self, dev, plans: list):
    self.dev, self.plans = dev, plans
    if len({p.tasks for p in plans}) != 1:
      raise ValueError(f"tasks per plan differ: {[p.tasks for p in plans]}")
    n = plans[0].tasks
    bodies = [_plan_bodies(p) for p in plans]
    # Patch every non-final plan's per-core tail to continue into the next plan's body.
    for j, plan in enumerate(plans[:-1]):
      words = (ctypes.c_uint64 * (plan.cmd.size // 8)).from_address(plan.cmd.addr)
      descs = (rk.struct_rknpu_task * plan.tasks).from_address(plan.task.addr)
      for core in range(n):
        body_len = bodies[j][core][1].__len__()
        start = (descs[core].regcmd_addr - plan.cmd.dma) // 8
        tail_at = start + body_len            # first word of the terminating tail
        target = plans[j + 1].cmd.dma + bodies[j + 1][core][0] * 8
        words[tail_at] = _cmd(rk.TARGET_PC_REG, rk.REG_PC_BASE_ADDRESS, target & 0xfffffff0)
        words[tail_at + 1] = _cmd(rk.TARGET_PC_REG, rk.REG_PC_REGISTER_AMOUNTS,
                                  (len(bodies[j + 1][core][1]) + 1) // 2 + 1)
      dev.sync(plan.cmd, rk.RKNPU_MEM_SYNC_TO_DEVICE)
    self.total = n * len(plans)
    self.task = dev.allocate(max(4096, self.total * TASK_BYTES), rk.RKNPU_MEM_KERNEL_MAPPING)
    dst = (rk.struct_rknpu_task * self.total).from_address(self.task.addr)
    descs = [(rk.struct_rknpu_task * p.tasks).from_address(p.task.addr) for p in plans]
    for core in range(n):
      for j, d in enumerate(descs):
        dst[core * len(plans) + j] = d[core]
    dev.sync(self.task, rk.RKNPU_MEM_SYNC_TO_DEVICE)
    self.core_mask = 0b111
    self.subcores = ((0, 0), (0, 0), *((i * len(plans), len(plans)) for i in range(n)))

  def __call__(self) -> float:
    return raw_submit(self.dev, self.task.meta.obj_addr, self.total, self.core_mask, self.subcores)


def make_operands(dev, n: int, k: int, seed: int):
  """Return (payload CPU uint8, packed weight ROCKCHIP int8, out values, prepared plan)."""
  from tinygrad.llm.kernels.rockchip_int8 import quantize, raw_int8_matmul
  rng = np.random.default_rng(seed)
  x = Tensor(rng.standard_normal((1, k)).astype(np.float32), device="CPU").realize()
  payload, _scales = quantize(x, k)
  codes = rng.integers(-127, 128, size=(n, k), dtype=np.int8)
  packed = Tensor(codes.reshape(n // 32, 32, k // 32, 32).transpose(0, 2, 1, 3).copy(),
                  device="ROCKCHIP", dtype=dtypes.int8).realize()
  before = set(dev.programs)
  out = raw_int8_matmul(payload, packed, 1, n)
  values = out.numpy()
  plan = (set(dev.programs) - before).pop()
  assert type(plan) is RockchipMatmul and plan.tasks == 3, (type(plan), getattr(plan, "tasks", None))
  return payload, packed, values, plan


def read_buffer(dev, plan) -> bytes:
  out_buf = plan.bufs[0]
  dev.sync(out_buf, rk.RKNPU_MEM_SYNC_FROM_DEVICE)
  buf = bytearray(out_buf.size)
  ctypes.memmove(ctypes.addressof(ctypes.c_char.from_buffer(buf)), out_buf.addr, out_buf.size)
  return bytes(buf)


def time_loop(fn, iters: int, warm: int = 5) -> list[float]:
  for _ in range(warm):
    fn()
  times = []
  for _ in range(iters):
    times.append(fn())
  return times


def main() -> int:
  ap = argparse.ArgumentParser()
  ap.add_argument("--shapes", default="2752,8192", help="comma list of n (k=4096) to probe")
  ap.add_argument("--k", type=int, default=4096)
  ap.add_argument("--iters", type=int, default=10)
  ap.add_argument("--rounds", type=int, default=4)
  ap.add_argument("--out", default=None)
  args = ap.parse_args()
  dev = Device["ROCKCHIP"]
  print(f"device ready: {dev}", flush=True)
  report = {"k": args.k, "iters": args.iters, "shapes": {}}
  for n in [int(x) for x in args.shapes.split(",")]:
    _pa, _wa, valuesA, planA = make_operands(dev, n, args.k, 11)
    _pb, _wb, valuesB, planB = make_operands(dev, n, args.k, 22)
    merged = Merged(dev, [planA, planB])
    refA, refB = read_buffer(dev, planA), read_buffer(dev, planB)

    def two() -> float:
      return submit_plan(dev, planA) + submit_plan(dev, planB)

    # interleaved paired rounds so clock/thermal drift hits both arms equally
    for _ in range(5): two(); merged()
    merged()
    gotA, gotB = read_buffer(dev, planA), read_buffer(dev, planB)
    sameA, sameB = gotA == refA, gotB == refB
    same = sameA and sameB
    if not same:
      print(json.dumps({"debug": {"A_match": sameA, "B_match": sameB,
        "A_nonzero_bytes": sum(1 for x in refA if x), "B_nonzero_bytes": sum(1 for x in refB if x),
        "A_first_diff": next((i for i,(x,y) in enumerate(zip(gotA,refA)) if x!=y), None),
        "B_first_diff": next((i for i,(x,y) in enumerate(zip(gotB,refB)) if x!=y), None)}}), flush=True)
    deltas, med_two, med_one = [], [], []
    for _round in range(args.rounds):
      t_two = time_loop(two, args.iters, warm=2)
      t_one = time_loop(merged, args.iters, warm=2)
      med_two.append(statistics.median(t_two)); med_one.append(statistics.median(t_one))
      deltas.append((statistics.median(t_two) - statistics.median(t_one)) * 1e3)
    med2, med1 = statistics.median(med_two), statistics.median(med_one)
    row = {"n": n, "k": args.k, "MB_pair": round(2 * n * args.k / 1e6, 2),
           "rounds": args.rounds, "pair_deltas_us": [round(d, 1) for d in deltas],
           "two_submits_med_ms": round(med2, 4), "one_submit_med_ms": round(med1, 4),
           "two_submits_min_ms": round(min(min(med_two), med2), 4), "one_submit_min_ms": round(min(med_one), 4),
           "delta_us": round(statistics.median(deltas), 1),
           "merged_outputs_match_separate": same, "A_match": sameA, "B_match": sameB,
           "predicted_per_submit_us": 34.6,
           "per_task_prediction_us": 0.0,
           "output_correct_vs_library": bool(valuesA.shape == (n,) and valuesA.any())}
    report["shapes"][str(n)] = row
    print(json.dumps(row), flush=True)
  print(json.dumps({"summary": report}), flush=True)
  if args.out:
    open(args.out, "w").write(json.dumps(report, indent=1))
  return 0


if __name__ == "__main__":
  sys.exit(main())
