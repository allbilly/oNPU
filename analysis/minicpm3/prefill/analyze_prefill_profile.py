#!/usr/bin/env python3
"""Turn a MiniCPM3 prefill-only native profile into a measured per-label budget.

Inputs (see probe_prefill_profile.sh):
  --report  minicpm3-backend.json  trials[].first_token_ms, prefill_submits,
                                   native_execution.runs, placement
  --profile profile.jsonl          cumulative {labels,ns,counts,submits,tasks}
                                   snapshots, one per native replay run

The prefill replay's NativeReplay writes one cumulative snapshot per native run,
so the LAST snapshot whose `submits` is the prefill submit count holds the whole
prefill phase; divide by the number of such snapshots to get ms per prefill.
Decode rows (438 submits) are ignored.
"""
from __future__ import annotations

import argparse
import json
import statistics
from collections import Counter


def load_jsonl(path):
  try:
    with open(path) as profile_file:
      return [json.loads(l) for l in profile_file if l.strip()]
  except FileNotFoundError:
    return []


def main():
  ap = argparse.ArgumentParser()
  ap.add_argument('--report', required=True)
  ap.add_argument('--profile', required=True)
  args = ap.parse_args()

  with open(args.report) as report_file:
    rep = json.load(report_file)
  trials = rep.get('trials', [])
  measured = [t for t in trials if not t.get('warmup')]
  print('== report ==')
  print('complete:', rep.get('complete'), ' placement.phase flags:',
        {k: rep.get('placement', {}).get(k) for k in
         ('prefill_layers', 'fused_swiglu_ffn_blocks', 'cpu_mla_projection_blocks',
          'cpu_mla_attention_blocks', 'native_replay', 'tile_columns')})
  for t in trials:
    print(f"  call {t.get('index')} warmup={t.get('warmup')} ttft={t.get('first_token_ms'):.1f} ms "
          f"prefill_submits={t.get('prefill_submits')} decode_submits={t.get('decode_submits')}")
  ttfts = [t['first_token_ms'] for t in measured if t.get('first_token_ms')]
  ttft = statistics.median(ttfts) if ttfts else None
  print('  measured TTFT median:', None if ttft is None else round(ttft, 1), 'ms')
  ne = rep.get('native_execution') or {}
  for phase, v in ne.items():
    print(f"  native_execution[{phase}]: runs={v.get('runs')} reason={v.get('reason')}")

  rows = load_jsonl(args.profile)
  if not rows:
    print('\n== profile == NO PROFILE ROWS (native prefill replay did not engage).')
    print('Fallback: TTFT above is still valid; per-label split needs the CPU-only')
    print('kernel timing harness (analysis/minicpm3/prefill/cpu_kernel_times.py).')
    return
  # classify snapshots: prefill has ~934 submits, decode 438
  sub = Counter(r.get('submits') for r in rows)
  print('\n== profile == snapshots by submits:', dict(sub))
  psubmit = max(sub, key=lambda s: s or 0)  # prefill has the larger count
  pref = [r for r in rows if r.get('submits') == psubmit]
  n = len(pref)
  last = pref[-1]
  ns, counts = last['ns'], last['counts']
  print(f'prefill snapshots={n} submits={psubmit} tasks={last.get("tasks")}')
  print(f'label sum / snapshot = {sum(ns.values())/n/1e6:.2f} ms')
  if ttft:
    print(f'TTFT - label sum = {ttft - sum(ns.values())/n/1e6:.2f} ms (>=0: additive, <0: overlap)')

  cat = Counter()
  for label, v in ns.items():
    cat[label.split(':')[0]] += v/n/1e6
  print('\n== category ms per prefill ==')
  for k, v in sorted(cat.items(), key=lambda kv: -kv[1]):
    print(f'  {k:10s} {v:9.2f}  ({v/ (ttft or 1) *100:5.1f}% of TTFT)')

  print('\n== per-label ms per prefill ==')
  print(f"{'label':54s} {'ms':>9s} {'calls':>6s} {'us/call':>8s}")
  for label, v in sorted(ns.items(), key=lambda kv: -kv[1]):
    c = counts.get(label, 0)
    print(f'{label:54s} {v/n/1e6:9.2f} {c:6d} {v/c/1e3 if c else 0:8.1f}')

  # group the CPU MLA + copy work for the lever table
  def group(prefixes):
    return sum(v for l, v in ns.items() if l.startswith(prefixes))
  groups = {
    'CPU MLA projections': group(('CPU:rockchip_cpu_mla_projection',)),
    'CPU MLA qk': group(('CPU:rockchip_cpu_mla_qk',)),
    'CPU MLA pv': group(('CPU:rockchip_cpu_mla_pv',)),
    'CPU MLA softmax': group(('CPU:rockchip_cpu_mla_softmax',)),
    'CPU quantize': group(('CPU:rockchip_quantize',)),
    'CPU dequantize': group(('CPU:rockchip_dequantize', 'CPU:rockchip_grouped_dequantize')),
    'CPU rmsnorm': group(('CPU:rockchip_cpu_rmsnorm',)),
    'CPU swiglu/ffn pack': group(('CPU:rockchip_int8_swiglu', 'CPU:rockchip_swiglu')),
    'COPY': group(('COPY:',)),
    'NPU submits': group(('ROCKCHIP:',)),
  }
  print('\n== lever groups ms per prefill ==')
  for k, v in sorted(groups.items(), key=lambda kv: -kv[1]):
    print(f'  {k:24s} {v/n/1e6:9.2f}')


if __name__ == '__main__':
  main()
