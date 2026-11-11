#!/usr/bin/env python3
"""CPU-only cost of the fp16 MLA grouped-payload pack, row-major vs blocked ABI.

Run in the patched tree:  DEV=CPU PYTHONPATH=<tree> python measure_mla_pack_cpu.py
No NPU device is used: only the CPU fp32->fp16 payload conversion that feeds
grouped_matmul is timed. The .to('ROCKCHIP') upload and the grouped NPU program are not
timed here (the hardware profile in npumla-ab/D1 measured those separately).
"""
import json, statistics, time
import numpy as np
from tinygrad import Tensor, TinyJit

SHAPES = {'key': (1, 40, 128, 64), 'value': (1, 40, 128, 256)}  # MiniCPM3 prefill, 128 rows
LAYERS = 62  # one key + one value projection call per block


def bench(fn, n=30, warm=8):
  for _ in range(warm): fn()
  samples = []
  for _ in range(n):
    start = time.perf_counter(); fn(); samples.append((time.perf_counter() - start) * 1000)
  return statistics.median(samples)


def main():
  rng = np.random.default_rng(9)
  result = {'layers': LAYERS}
  total_row_major = 0.0
  for name, shape in SHAPES.items():
    x = Tensor(rng.normal(0, .2, shape).astype(np.float32), device='CPU').realize()
    dense = x.pad_to((1, 40, 128, shape[-1])).reshape(40, 128, shape[-1])
    row_major = TinyJit(lambda a: a.half().pad(((0, 0), (0, 0), (0, 0))).contiguous().realize())
    ms = bench(lambda: row_major(dense))
    total_row_major += ms * LAYERS
    result[name] = {'row_major_pack_ms_per_call': round(ms, 4), 'prefill_ms': round(ms * LAYERS, 2)}
  result['row_major_pack_total_ms_per_prefill'] = round(total_row_major, 2)
  print(json.dumps(result, indent=1))
  return result


if __name__ == '__main__':
  main()
