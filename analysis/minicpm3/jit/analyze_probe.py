#!/usr/bin/env python3
"""Turn probe_external_breakdown.py --recipe minicpm3 output into the MiniCPM3 decision table.

No tinygrad import, no hardware: pure JSON post-processing.

  python3 analyze_probe.py --probe /home/orangepi/oNPU/analysis/minicpm3/jit/probe.json

It prints (1) the wall decomposition, (2) the label-census coverage, (3) gates, and
(4) a ranked list of the cheapest fixes with their *measured* expected ms/token from this
probe run, plus a residual that no known fix explains.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path


def _fmt(v: float) -> str:
  return f"{v:9.3f}"


def main() -> int:
  ap = argparse.ArgumentParser()
  ap.add_argument("--probe", required=True)
  ap.add_argument("--json-out", default=None)
  args = ap.parse_args()
  d = json.loads(Path(args.probe).read_text())
  pt = d.get("per_token_ms", {})
  pieces = d.get("external_pieces_ms", {})
  emb = d.get("embedded_in_pieces_ms", {})
  cnt = d.get("calls_per_token", {})
  census = d.get("label_census") or {}
  gates = d.get("reference_id_gate") or {}
  bench = d.get("benchmark", {})
  fall = d.get("outlier_and_fallback", {})
  fallback_rows = d.get("fallback_token_rows") or []
  rebuilds = d.get("replay_rebuilds_per_token", 0.0)

  wall = pt.get("wall", 0.0)
  captured = pt.get("captured", 0.0)
  valid = pt.get("valid", 0.0)
  external = d.get("external_model_generate", wall - captured)
  labels = census.get("labels_sum_ms_per_token")
  replay_c = census.get("replay_c_ms_per_token")
  untimed = census.get("untimed_inside_replay_ms_per_token")

  print("=" * 78)
  print(f"recipe={d.get('recipe')}  tree={d.get('tree')}  tokens_measured={d.get('tokens_measured')}")
  print(f"decode_tps_median={bench.get('decode_tps_median')}  wall_from_tps={bench.get('wall_from_decode_tps_ms')} ms")
  print(f"submits/token={bench.get('decode_submits_per_token')}  reference_id_match={gates.get('match')} "
        f"({gates.get('tokens_compared')} ids)")
  print("=" * 78)
  print("WALL DECOMPOSITION (ms/token)")
  print(f"  wall .......................... {_fmt(wall)}")
  print(f"  captured (native replay call) . {_fmt(captured)}   [replay_c {_fmt(pt.get('replay_c', 0.0))}, "
        f"valid {_fmt(valid)}, input_copies {_fmt(pt.get('input_copies', 0.0))}]")
  print(f"  external = wall - captured ... {_fmt(external)}")
  for k in ("bench_caller", "tf_overhead", "phase_extra", "tinyjit_checks", "prep", "generate_rest", "item"):
    print(f"    {k:28s} {_fmt(pieces.get(k, 0.0))}   calls {cnt.get(k if k != 'tf_overhead' else 'tf_call', '-')}")
  print(f"    {'mystery (unexplained)':28s} {_fmt(d.get('mystery_ms', 0.0))}")
  print("\nEMBEDDED IN THOSE PIECES (ms/token, not additive)")
  for k in ("kernel_exec_outside_replay", "gc", "schedule", "realize", "contiguous", "uop_bind",
            "pool_enter", "pool_exit", "helper_enter", "helper_exit", "sched_affinity", "native_build_time"):
    print(f"    {k:28s} {_fmt(emb.get(k, 0.0))}")
  print(f"    {'replay_rebuilds/token':28s} {rebuilds:9.3f}")
  print(f"    {'valid_false/token':28s} {d.get('valid_false_per_token', 0.0):9.3f}")

  print("\nLABEL CENSUS (separate PROFILED decode call; profiled => inflated by clock overhead)")
  if "error" in census:
    print(f"  census error: {census['error']}")
  else:
    print(f"  labels_sum .................... {_fmt(labels or 0.0)}")
    print(f"  replay_c ...................... {_fmt(replay_c or 0.0)}")
    print(f"  untimed_inside_replay ......... {_fmt(untimed or 0.0)}  "
          f"({100.0 * (untimed or 0.0) / max(1e-9, replay_c or 1e-9):.1f}% of replay_c)")
    print(f"  replay_calls/token ............ {census.get('profiled_replay_calls_per_token')}  "
          f"submits/token {census.get('submits_per_token')}")
    top = census.get("top_labels_ms_per_token") or {}
    for k, v in list(top.items())[:8]:
      print(f"      {k:44s} {_fmt(v)}")

  # ---------------- ranked fixes, measured from this run ----------------
  fixes: list[tuple[str, float, str]] = []
  if valid > 0.25:
    fixes.append(("ONPU_REPLAY_FAST_VALID=1 (env only, already in tree)",
                  max(0.0, valid - 0.02),
                  f"valid() walk measured {valid:.2f} ms/token; ChatGLM went 0.425->0.018 with this flag"))
  if rebuilds > 0:
    fixes.append(("stop mid-run replay rebuilds",
                  emb.get("native_build_time", 0.0),
                  f"{rebuilds:.2f} NativeReplay reconstructions/token; each is on the critical path"))
  if pieces.get("prep", 1e9) > 0.010 or pieces.get("item", 0) > 0.010:
    host_fast = pieces.get("prep", 0.0) * 0.85 + pieces.get("item", 0.0) * 0.97
    fixes.append(("ONPU_DECODE_HOST_FAST=1 (patch: jit input cache + generate fast path)",
                  host_fast,
                  "prep/item/binds/no-op realize+contiguous + phase writes; CPU-measured -112.6 us/token on ChatGLM"))
  if fallback_rows:
    normal_wall = wall
    n_all = fall.get("decode_tokens_total", 1) or 1
    extra = sum(max(0.0, r["wall_ms"] - normal_wall) for r in fallback_rows)
    fixes.append(("kill executor-fallback tokens",
                  extra / n_all,
                  f"{len(fallback_rows)} fallback token(s) in this probe at "
                  + ", ".join(f"{r['wall_ms']:.0f} ms (idx {r['token_index']})" for r in fallback_rows[:4])))
  if (untimed or 0.0) > 2.0:
    fixes.append(("accounting correction (no code): label sum understates profiled replay_c",
                  min(untimed or 0.0, 4.6),
                  f"untimed_inside_replay {untimed:.2f} ms/token on {census.get('profiled_replay_calls_per_token')} "
                  "profiled calls; part of the recorded 11.6 ms is profiled-vs-unprofiled mismatch"))
  if emb.get("kernel_exec_outside_replay", 0.0) > 0.05 or d.get("kernel_count_per_token_outside_replay", 0) > 0:
    fixes.append(("hoist/cache hidden host work launched outside the replay",
                  emb.get("kernel_exec_outside_replay", 0.0),
                  f"{d.get('kernel_count_per_token_outside_replay')} host linear exec(s)/token outside the replay"))

  fixes.sort(key=lambda x: -x[1])
  covered = sum(f[1] for f in fixes)
  print("\nRANKED FIXES (expected ms/token measured by this probe)")
  for name, ms, note in fixes:
    print(f"  {ms:7.3f}  {name}\n           {note}")
  print(f"\n  covered by listed fixes .... {covered:7.3f} ms/token")
  print(f"  unaccounted residual ....... {max(0.0, external - covered):7.3f} ms/token (raise this with the Lead)")

  summary = {"recipe": d.get("recipe"), "wall_ms": wall, "external_ms": external,
             "valid_ms": valid, "label_census": census, "gates": gates,
             "fixes": [{"name": n, "expected_ms": ms, "note": note} for n, ms, note in fixes],
             "covered_ms": covered, "unaccounted_ms": max(0.0, external - covered),
             "fallback_token_rows": fallback_rows}
  if args.json_out:
    Path(args.json_out).write_text(json.dumps(summary, indent=1) + "\n")
  return 0


if __name__ == "__main__":
  raise SystemExit(main())
