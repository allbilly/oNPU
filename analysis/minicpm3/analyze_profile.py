#!/usr/bin/env python3
"""MiniCPM3-4B decode capture analysis: submits/token, IOMMU-domain switches, host budget.

Reads an ONPU_REPLAY_PROFILE jsonl written by a MiniCPM3 benchmark run
(extra/rockchip/benchmark_inference.py with ONPU_REPLAY_PROFILE=1 and
ONPU_REPLAY_PROFILE_OUT=<path>). Each line is one NativeReplay call (one decoded
token; the prefill replay is interleaved as a line with a very different `submits`
count). `ns`/`counts` are cumulative per NativeReplay instance, so per-token values
are deltas between consecutive decode lines (deltas across a prefill line are skipped).

Reports, for the decode graph:
  * submits/token and tasks/token (from the replay's own counters)
  * NPU calls/token in execution order, their device domains
    (ROCKCHIP=0, ROCKCHIP:1=1, ROCKCHIP:2=2), domain runs and switches/token
    (within one token, and including the wrap between consecutive tokens)
  * repeated NPU pattern detection: the smallest block period, the per-block domain
    pattern, and how many blocks are "uniform" (all submits in one domain)
  * per-label host budget: ms/token and calls/token for CPU/COPY labels
  * NPU vs host split, and (with --report) the wall - labels gap for the same run
Usage:
  python3 analyze_profile.py --profile capture/minicpm3-decode.profile.jsonl \
      [--report capture/minicpm3-backend.json] [--json-out capture/analysis.json]
No NPU use; CPU only.
"""
from __future__ import annotations

import argparse
import json
import statistics
from collections import Counter
from pathlib import Path


def domain_of(label: str) -> int | None:
  if not label.startswith("ROCKCHIP"): return None
  parts = label.split(":")
  if len(parts) == 2: return 0
  try: return int(parts[1])
  except ValueError: return 0


def detect_block_period(names: list[str], max_period: int = 16) -> tuple[int | None, int]:
  """Period of the repeated per-block NPU submit pattern (head submits at the end excluded)."""
  if len(names) < 8: return None, len(names)
  best = (None, len(names))
  for period in range(1, max_period + 1):
    block_end = (len(names) // period) * period
    mismatch = sum(1 for index in range(period, block_end) if names[index] != names[index % period])
    if mismatch < best[1]:
        best = (period, mismatch)
  period, mismatch = best
  return (period if period and mismatch <= max(2, len(names) // 100) else None), mismatch


MERGE_GEOMETRY = {"m": 1}  # mergeable_plan: m==1, int8, 3 one-per-core tasks, same domain


def merge_candidates(labels: list[str]) -> dict:
    """Adjacent NPU calls with no host call between them (the ONPU_MERGE_SUBMITS input)."""
    def npu(label: str) -> bool:
        return label.startswith("ROCKCHIP")

    def dom(label: str) -> int:
        parts = label.split(":")
        return 0 if len(parts) == 2 else int(parts[1])

    def kname(label: str) -> str:
        return label.split(":", 1)[1] if dom(label) == 0 else label.split(":", 2)[2]

    runs = []  # maximal runs of consecutive NPU calls
    current = []
    for label in labels:
        if npu(label):
            current.append(label)
        elif current:
            runs.append(current)
            current = []
    if current: runs.append(current)
    pairs, groups = 0, 0
    run_sizes = Counter()
    for run in runs:
        same = [run[0], *[label for label in run[1:] if dom(label) == dom(run[0])]]
        if len(same) != len(run):  # domains differ inside a run: only same-domain neighbours merge
            same = []
            for left, right in zip(run, run[1:]):
                if dom(left) == dom(right): same.append(right)
        run_sizes[len(same)] += 1
        groups += len(same) // 2
        pairs += len(same) // 2
    detail = []
    for run in runs:
        base = dom(run[0])
        names = [kname(label) for label in run if dom(label) == base]
        if len(names) >= 2:
            detail.append({"size": len(names), "domains": [dom(label) for label in run], "names": names})
    return {"npu_adjacent_pairs": sum(max(0, len(run) - 1) for run in runs),
            "adjacent_runs": len(runs), "run_size_histogram": dict(sorted(run_sizes.items())),
            "merge_groups_level2": groups, "levels_detail_head": detail[:6]}


def analyse(profile: Path, report: Path | None) -> dict:
  lines = [json.loads(line) for line in profile.read_text().splitlines() if line.strip()]
  if not lines: raise SystemExit(f"empty profile: {profile}")
  submits_hist = Counter(line.get("submits") for line in lines)
  decode_submits = submits_hist.most_common(1)[0][0]
  decode_lines = [line for line in lines if line.get("submits") == decode_submits]
  prefill_lines = len(lines) - len(decode_lines)
  if len(decode_lines) < 2: raise SystemExit("need >=2 decode tokens in the capture")
  keys = set(decode_lines[0].get("ns", {}))
  # per-token deltas between consecutive decode lines (skip lines with counter resets/prefill in between)
  deltas = []
  for index in range(1, len(lines)):
    a, b = lines[index - 1], lines[index]
    if a.get("submits") != decode_submits or b.get("submits") != decode_submits: continue
    if any(b.get("counts", {}).get(key, 0) < a.get("counts", {}).get(key, 0) for key in b.get("counts", {})): continue
    deltas.append({key: b["ns"].get(key, 0) - a["ns"].get(key, 0) for key in keys})
  if not deltas: raise SystemExit("no clean decode deltas")
  nt = len(deltas)
  rows = {}
  for key in sorted(keys):
    values = [delta[key] for delta in deltas]
    ms = statistics.mean(values) / 1e6
    calls = decode_lines[0].get("counts", {}).get(key, 0)
    rows[key] = {"ms_per_token": round(ms, 4), "calls_per_token": calls,
                 "us_per_call": round(ms * 1000 / calls, 3) if calls else None}
  npu = {key: row for key, row in rows.items() if domain_of(key) is not None}
  cpu = {key: row for key, row in rows.items() if key.startswith("CPU")}
  copy = {key: row for key, row in rows.items() if key.startswith("COPY")}
  # NPU execution order of the LAST decode token
  last = decode_lines[-1]
  npu_labels = [label for label in last["labels"] if domain_of(label) is not None]
  npu_domains = [domain_of(label) for label in npu_labels]
  npu_names = [label.split(":", 1)[1] if domain_of(label) == 0 else label.split(":", 2)[2] for label in npu_labels]
  runs = []
  for domain in npu_domains:
    if not runs or runs[-1] != domain: runs.append(domain)
  wrap_switch = 1 if npu_domains and npu_domains[-1] != npu_domains[0] else 0
  period, period_mismatch = detect_block_period(npu_names)
  blocks = []
  if period:
    for start in range(0, (len(npu_names) // period) * period, period):
      block_names = npu_names[start:start + period]
      block_domains = npu_domains[start:start + period]
      blocks.append({"names": sorted(set(block_names)), "domains": block_domains,
                     "uniform": len(set(block_domains)) == 1})
  wall_ms = None
  wall_gap_ms = None
  report_info = None
  if report is not None and report.exists():
    data = json.loads(report.read_text())
    trials = [trial for trial in data.get("trials", []) if not trial.get("warmup") and trial.get("decode_tps")]
    if trials:
      wall_ms = statistics.median(1000.0 / trial["decode_tps"] for trial in trials)
      report_info = {"decode_tps": round(statistics.median(trial["decode_tps"] for trial in trials), 4),
                     "first_token_ms": round(statistics.median(trial.get("first_token_ms", 0) for trial in trials), 2),
                     "decode_submits_per_trial": trials[0].get("decode_submits"),
                     "placement": {key: data.get("placement", {}).get(key) for key in
                                   ("fused_groups", "tile_columns", "cpu_mla_attention_blocks", "cpu_mla_projection_blocks",
                                    "fused_swiglu_ffn_blocks", "native_replay", "packed_weight_bytes")}}
  merge = merge_candidates(last["labels"])
  predicted_submits = decode_submits - merge["merge_groups_level2"]
  label_total = sum(row["ms_per_token"] for row in rows.values())
  if wall_ms is not None: wall_gap_ms = round(wall_ms - label_total, 3)
  return {
    "profile": str(profile), "decode_tokens": nt, "prefill_lines": prefill_lines,
    "submits_per_token": decode_submits, "tasks_per_token": decode_lines[0].get("tasks"),
    "tasks_per_submit": round(decode_lines[0].get("tasks", 0) / decode_submits, 4) if decode_submits else None,
    "npu_calls_per_token": len(npu_labels),
    "npu_domain_sequence": runs, "npu_domain_runs": len(runs),
    "domain_switches_within_token": max(0, len(runs) - 1),
    "domain_switches_with_wrap": max(0, len(runs) - 1) + wrap_switch,
    "domain_counts": dict(Counter(npu_domains)),
    "npu_label_pattern_period": period, "period_mismatch": period_mismatch,
    "npu_pattern_head": npu_names[:min(24, len(npu_names))],
    "block_domains_head": [block["domains"] for block in blocks[:4]],
    "merge_candidates": merge,
    "predicted_submits_after_merge_level2": predicted_submits,
    "expected_merge_saving_ms_at_346us": round((decode_submits - predicted_submits) * 0.0346, 2),
    "blocks_detected": len(blocks), "blocks_uniform": sum(1 for block in blocks if block["uniform"]),
    "block_domain_pattern_head": [block["domains"] for block in blocks[:6]],
    "label_total_ms": round(label_total, 3),
    "npu_total_ms": round(sum(row["ms_per_token"] for row in npu.values()), 3),
    "cpu_total_ms": round(sum(row["ms_per_token"] for row in cpu.values()), 3),
    "copy_total_ms": round(sum(row["ms_per_token"] for row in copy.values()), 3),
    "wall_ms_from_report": round(wall_ms, 3) if wall_ms else None,
    "wall_minus_labels_ms": wall_gap_ms,
    "report": report_info,
    "top_cpu_labels": dict(sorted(((key, row["ms_per_token"]) for key, row in cpu.items()),
                                  key=lambda item: -item[1])[:12]),
    "top_copy_labels": dict(sorted(((key, row["ms_per_token"]) for key, row in copy.items()),
                                   key=lambda item: -item[1])[:8]),
    "npu_labels": {key: row["ms_per_token"] for key, row in sorted(npu.items(), key=lambda item: -item[1]["ms_per_token"])[:20]},
    "all_rows": rows,
  }


def main() -> int:
  ap = argparse.ArgumentParser()
  ap.add_argument("--profile", required=True)
  ap.add_argument("--report", default=None)
  ap.add_argument("--json-out", default=None)
  args = ap.parse_args()
  result = analyse(Path(args.profile), Path(args.report) if args.report else None)
  compact = dict(result)
  compact.pop("all_rows", None)
  print(json.dumps(compact, indent=1))
  if args.json_out: Path(args.json_out).write_text(json.dumps(result, indent=1) + "\n")
  return 0


if __name__ == "__main__":
  raise SystemExit(main())
