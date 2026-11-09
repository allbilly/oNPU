#!/usr/bin/env python3
"""How much does an IOMMU-domain switch between two consecutive NPU submits cost?

WHY
---
The rknpu driver only re-attaches the IOMMU domain when a submit's iommu_domain_id
differs from the current one (and the refcount is 0). Re-attach is
`iommu_detach_device` + `iommu_attach_device` (arm-smmu domain switch + TLB), plus a
`LOG_INFO("switch iommu domain ...")` printk.  The shipped decode weight placement
puts a layer's projections in different domains (qkv dom0, attn_out dom1, gate+up
dom0, ffn_down dom1), so after the submit merge the 113 submits/token may alternate
domain on ~84-112 of them. If that costs S us, it is 0.5-2 ms/token.

This probe prepares REAL prepared INT8 matmul plans in two/three iommu domains
(via Device['ROCKCHIP'], ['ROCKCHIP:1'], ['ROCKCHIP:2']) and times individual
submits in same-domain vs alternating-domain sequences. The kernels are identical,
so the difference is the switch cost.

HARDWARE: Lead runs this. Nothing else may be running.
  /home/orangepi/tinygrad/.venv/bin/python scripts/probe_domain_cost.py --json-out /tmp/domain_cost.json
"""
from __future__ import annotations

import argparse
import ctypes
import json
import os
import statistics
import sys
import time

TREE = "/home/orangepi/tg-exp-stream"
sys.path.insert(0, TREE)
os.environ.setdefault("DEV", "ROCKCHIP")
os.environ.setdefault("PYTHONPATH", TREE)

import numpy as np  # noqa: E402
from tinygrad import Tensor, dtypes, Device  # noqa: E402
from tinygrad.helpers import round_up  # noqa: E402
from tinygrad.runtime.autogen import rockchip as rk  # noqa: E402
from tinygrad.runtime.ops_rockchip import RockchipMatmul  # noqa: E402

SUBMIT_FLAGS = rk.RKNPU_JOB_PC | rk.RKNPU_JOB_BLOCK | rk.RKNPU_JOB_PINGPONG


def submit(dev, plan) -> float:
  subs = (*plan.subcores, *((0, 0),) * (5 - len(plan.subcores)))
  t0 = time.perf_counter()
  rk.DRM_IOCTL_RKNPU_SUBMIT(dev.fd, flags=SUBMIT_FLAGS, timeout=6000, task_start=0,
                            task_number=plan.tasks, task_counter=0, priority=0,
                            task_obj_addr=plan.task.meta.obj_addr,
                            iommu_domain_id=dev.domain, task_base_addr=0, hw_elapse_time=0,
                            core_mask=plan.core_mask, fence_fd=-1,
                            subcore_task=(rk.struct_rknpu_subcore_task * 5)(
                              *(rk.struct_rknpu_subcore_task(*s) for s in subs)))
  return (time.perf_counter() - t0) * 1e3


def make_plan(dev_name: str, n: int, k: int, seed: int):
  """Prepare one real INT8 matmul plan whose weight/output buffers live in dev_name."""
  from tinygrad.llm.kernels.rockchip_int8 import quantize, raw_int8_matmul
  dev = Device[dev_name]
  rng = np.random.default_rng(seed)
  x = Tensor(rng.standard_normal((1, k)).astype(np.float32), device="CPU").realize()
  payload, _ = quantize(x, k)
  codes = rng.integers(-127, 128, size=(n, k), dtype=np.int8)
  packed = Tensor(codes.reshape(n // 32, 32, k // 32, 32).transpose(0, 2, 1, 3).copy(),
                  device=dev_name, dtype=dtypes.int8).realize()
  before = set(dev.programs)
  out = raw_int8_matmul(payload, packed, 1, n)
  vals = out.numpy()
  plan = (set(dev.programs) - before).pop()
  assert type(plan) is RockchipMatmul and plan.tasks == 3, (type(plan), getattr(plan, "tasks", None))
  return dev, plan, vals


def run_seq(items, rounds: int) -> list[float]:
  times = []
  for _ in range(rounds):
    for dev, plan in items:
      times.append(submit(dev, plan))
  return times


def main() -> int:
  ap = argparse.ArgumentParser()
  ap.add_argument("--n", type=int, default=4096, help="output columns (16.8 MB at k=4096)")
  ap.add_argument("--k", type=int, default=4096)
  ap.add_argument("--rounds", type=int, default=25)
  ap.add_argument("--json-out", default=None)
  args = ap.parse_args()
  devs = {}
  plans = {}
  for name in ("ROCKCHIP", "ROCKCHIP:1", "ROCKCHIP:2"):
    try:
      devs[name], plans[name], _v = make_plan(name, args.n, args.k, seed=hash(name) % 1000)
      print(f"prepared plan on {name} (iommu domain {devs[name].domain})", flush=True)
    except Exception as exc:  # noqa: BLE001
      print(f"skip {name}: {type(exc).__name__}: {exc}", flush=True)
  names = [n for n in devs if n in plans]
  if len(names) < 2:
    print("need at least two domains"); return 2
  d0, d1 = names[0], names[1]
  d2 = names[2] if len(names) > 2 else None
  seqs = {
    "same_d0": [(devs[d0], plans[d0])] * 4,
    "same_d1": [(devs[d1], plans[d1])] * 4,
    "alt_01": [(devs[d0], plans[d0]), (devs[d1], plans[d1])] * 2,
    "pair_01": [(devs[d0], plans[d0]), (devs[d0], plans[d0]), (devs[d1], plans[d1]), (devs[d1], plans[d1])],
  }
  if d2 is not None:
    seqs["alt_012"] = [(devs[d0], plans[d0]), (devs[d1], plans[d1]), (devs[d2], plans[d2])] * 2
  # warmup
  for items in seqs.values():
    run_seq(items, 2)
  out = {}
  for name, items in seqs.items():
    times = run_seq(items, args.rounds)
    out[name] = {"median_us": round(statistics.median(times) * 1e3, 2),
                 "min_us": round(min(times) * 1e3, 2),
                 "per_slot_us": [round(t * 1e3, 2) for t in times[:len(items)]]}
    print(name, out[name], flush=True)
  base = statistics.median([out["same_d0"]["median_us"], out["same_d1"]["median_us"]])
  for k in ("alt_01", "pair_01", "alt_012"):
    if k in out:
      out[f"switch_cost_us_{k}"] = round(out[k]["median_us"] - base, 2)
  out["same_baseline_us"] = round(base, 2)
  print("\nDERIVED:", json.dumps({k: v for k, v in out.items() if k.startswith(("switch_cost", "same_baseline"))}))
  print("\nSwitches/token in shipped decode (if placement alternates 3 per layer): ~84; "
        "expected ms/token = 84 * switch_cost_us / 1000")
  if args.json_out:
    open(args.json_out, "w").write(json.dumps(out, indent=1))
  return 0


if __name__ == "__main__":
  sys.exit(main())
