#!/usr/bin/env python3
"""Turn a `cpu_decode_emulate.py --dump-graph` artifact into a label->source table.

The emulator records, for every call in the captured decode graph, the replay
label (`CPU:E_1024_4`, `COPY:ROCKCHIP->CPU`, ...) plus per-argument dtype/shape,
and the emitted C for every kernel. This joins the two: for each label it prints
the number of calls, the argument shapes, and the first lines of the C body, which
identifies the op without guessing.

Usage: python3 label_map_from_dump.py /tmp/decode_graph.json [--full E_1024_4]
"""
import argparse
import json
import re
from collections import Counter, defaultdict


def main() -> int:
  ap = argparse.ArgumentParser()
  ap.add_argument("dump")
  ap.add_argument("--full", default=None, help="print the whole C source of this function")
  ap.add_argument("--phase", default="decode")
  args = ap.parse_args()
  dump = json.load(open(args.dump))
  phase = args.phase
  calls = dump.get(phase) or []
  sources = dump.get("sources") or {}
  if args.full:
    print(sources.get(args.full, f"<no source for {args.full}>"))
    return 0
  per_label = defaultdict(list)
  for entry in calls:
    per_label[entry["label"]].append(entry)
  print(f"{'label':44s} {'calls':>5s}  shapes")
  for label in sorted(per_label, key=lambda k: -len(per_label[k])):
    entries = per_label[label]
    shapes = Counter()
    for entry in entries:
      shapes[tuple((arg.get("dtype"), tuple(arg.get("shape") or [])) for arg in entry.get("args") or [])] += 1
    shape_text = " | ".join(f"{n}x {s}" for s, n in shapes.most_common(3))
    print(f"{label:44s} {len(entries):5d}  {shape_text}")
  print("\n=== generic E_* kernel sources (first 4 lines of body) ===")
  seen = set()
  for label in sorted(per_label):
    match = re.match(r"CPU:(E|r)", label)
    if not match:
      continue
    fn = label.split(":", 1)[1]
    if fn in seen or fn not in sources:
      continue
    seen.add(fn)
    body = [line for line in sources[fn].splitlines() if line.strip()]
    head = body[0] if body else ""
    ops = " ".join(body[1:5])
    print(f"\n-- {fn} ({len(per_label[label])} calls)")
    print("   ", head.strip()[:200])
    print("   ", ops[:400])
  return 0


if __name__ == "__main__":
  raise SystemExit(main())
