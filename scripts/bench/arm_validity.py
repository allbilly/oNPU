"""Validity gate for a hardware arm: report which measured trials finished below NPU 1 GHz.

Usage: arm_validity.py OUT KING(rkllm|onpu) [NAME]
Exit 0 = clean, 3 = some trials throttled, 4 = arm missing.
"""
import json, os, sys
kind = sys.argv[2]
name = sys.argv[3] if len(sys.argv) > 3 else None
if kind == 'rkllm':
    p = f'{sys.argv[1]}/rkllm/{name}.json'
else:
    p = f'{sys.argv[1]}/onpu/onpu.json'
if not os.path.exists(p):
    print(f'  VALIDITY: {kind} arm missing'); raise SystemExit(4)
d = json.load(open(p))
if kind == 'rkllm':
    tr = d.get('measured', []); key = lambda t: t['clocks']['npu_hz']
else:
    tr = [t for t in d.get('trials', []) if not t.get('warmup')]
    key = lambda t: int(t.get('clocks_after', {}).get('/sys/class/devfreq/fdab0000.npu/cur_freq') or 0)
bad = [t for t in tr if key(t) != 1000000000]
print(f'  VALIDITY {kind}{"/"+name if name else ""}: {len(bad)}/{len(tr)} trials below 1GHz')
raise SystemExit(3 if bad else 0)
