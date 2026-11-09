#!/usr/bin/env python3
"""Independent validity-gate checker for a soak-v* artifact (verifier tool).

Checks, against `run_soak_coldstart.py`'s documented protocol:
  1. every oNPU trial's generated_ids == the 64-token reference (HANDOFF section 9)
  2. fused_swiglu_ffn_blocks == 28 in every pair's placement
  3. temperature-matched pairs (start gap <= max_temp_gap if recorded)
  4. clocks pinned at every trial start (npu 1 GHz, cpu6 2.256 GHz)
  5. native replay engaged (decode runs > 0, no fallback reason)
  6. recomputes the scoreboard: per-pair medians, median of pair medians, ratio,
     ms/token gap, and the NPU clock bucket of every trial.
  7. records which trials ran at 800 MHz (never a rejection reason, per HANDOFF) and
     lets the caller compare arms within a bucket.

Usage: python3 verify_soak_gates.py <soak.json> [--tokens 64]
Exit code 0 = all hard gates pass; 1 = a hard gate failed; 2 = usage/IO error.

This tool is read-only: it never touches hardware.
"""
from __future__ import annotations

import argparse
import json
import statistics
import sys

REF = [6181, 290, 267, 1603, 5611, 2116, 1580, 906, 3013, 30994, 918, 2, 353, 30910, 30943, 30940,
       30940, 30969, 1930, 906, 3013, 30994, 1580, 6974, 422, 906, 3013, 30994, 906, 3013, 30994, 293,
       16429, 906, 3013, 30994, 1580, 401, 3351, 291, 267, 1725, 7419, 293, 1725, 2000, 30930, 353, 1930,
       2684, 3621, 5982, 428, 12838, 293, 401, 260, 3191, 2587, 1663, 30930, 445, 30910, 30943]


def npu_clock(trial: dict, key: str = "clocks_before") -> int | None:
  value = (trial.get(key) or {}).get("/sys/class/devfreq/fdab0000.npu/cur_freq")
  return int(value) if value else None


def main() -> int:
  ap = argparse.ArgumentParser()
  ap.add_argument("soak")
  ap.add_argument("--tokens", type=int, default=64)
  ap.add_argument("--verbose", action="store_true")
  args = ap.parse_args()
  ref = REF[:args.tokens]
  try:
    data = json.load(open(args.soak))
  except (OSError, json.JSONDecodeError) as exc:
    print(f"ERROR: cannot read {args.soak}: {exc}")
    return 2

  hard_failures: list[str] = []
  warnings: list[str] = []
  pairs = data.get("pairs") or []
  if not pairs:
    hard_failures.append("no pairs in soak.json")
  max_gap = data.get("max_temp_gap_c", 2)

  onpu_all: list[float] = []
  rkllm_all: list[float] = []
  pair_ratios: list[float] = []
  clock_rows: list[tuple[str, int, int | None, float]] = []
  print(f"{'pair':5s} {'oNPU med':>9s} {'RKLLM med':>10s} {'ratio':>8s} {'dT':>4s} {'ids':>6s} {'fused':>6s} {'npu clocks (oNPU)':>22s}")
  for pair in pairs:
    onpu, rkllm = pair.get("onpu"), pair.get("rkllm")
    if not onpu or not rkllm:
      hard_failures.append(f"pair {pair.get('pair')} incomplete")
      continue
    raw = onpu["raw"]
    trials = raw.get("trials") or []
    measured = [t for t in trials if not t.get("warmup")]
    warmups = [t for t in trials if t.get("warmup")]
    # 1. bit-exact ids (measured and warmup, every trial that recorded them)
    ids_ok = True
    for trial in trials:
      if not trial.get("generated_ids"):
        continue
      if len(trial["generated_ids"]) != args.tokens:
        ids_ok = False
        hard_failures.append(f"pair {pair.get('pair')} trial {trial.get('index')} has {len(trial['generated_ids'])} ids")
      if trial["generated_ids"] != ref:
        ids_ok = False
        hard_failures.append(f"pair {pair.get('pair')} trial {trial.get('index')} ids differ from reference")
    if not measured:
      hard_failures.append(f"pair {pair.get('pair')} has no measured oNPU trials")
      continue
    # 2. placement
    fused = (raw.get("placement") or {}).get("fused_swiglu_ffn_blocks")
    if fused != 28:
      hard_failures.append(f"pair {pair.get('pair')} fused_swiglu_ffn_blocks={fused} (expected 28)")
    # 3. temperature matching (if recorded)
    dt = abs(onpu.get("temp_before_c", 0) - rkllm.get("temp_before_c", 0))
    if dt > max_gap:
      hard_failures.append(f"pair {pair.get('pair')} temperature gap {dt}C > {max_gap}C")
    # 4. clocks
    for trial in measured:
      # clock buckets use the FINISHING clock: the driver drops to 800 MHz mid-trial,
      # so clocks_before is almost always 1 GHz (HANDOFF section 2.1).
      npu = npu_clock(trial, "clocks_after") or npu_clock(trial)
      cpu6 = (trial.get("clocks_before") or {}).get("/sys/devices/system/cpu/cpufreq/policy6/scaling_cur_freq")
      clock_rows.append((f"p{pair.get('pair')}", trial.get("index"), npu, trial["decode_tps"]))
      if npu not in (1000000000, 800000000):
        warnings.append(f"pair {pair.get('pair')} trial {trial.get('index')} unexpected npu clock {npu}")
      if cpu6 not in ("2256000", "2208000"):
        warnings.append(f"pair {pair.get('pair')} trial {trial.get('index')} cpu6={cpu6} (not pinned)")
    # 5. native replay
    native = raw.get("native_execution") or {}
    decode_runs = (native.get("decode") or {}).get("runs", 0)
    prefill_runs = (native.get("prefill") or {}).get("runs", 0)
    if not isinstance(decode_runs, int) or decode_runs <= 0:
      hard_failures.append(f"pair {pair.get('pair')} native decode replay did not engage: {decode_runs}")
    if not isinstance(prefill_runs, int) or prefill_runs < 0:
      warnings.append(f"pair {pair.get('pair')} prefill native runs={prefill_runs}")
    om = statistics.median(t["decode_tps"] for t in measured)
    rm = statistics.median(rkllm["trial_tps"])
    pair_ratios.append(om / rm)
    onpu_all.append(om)
    rkllm_all.append(rm)
    def clock_tag(trial: dict) -> str:
      value = npu_clock(trial, "clocks_after") or npu_clock(trial)
      return "1G" if value == 1000000000 else "800M" if value == 800000000 else "?"

    clocks = ",".join(clock_tag(t) for t in measured)
    print(f"{pair.get('pair'):<5} {om:9.4f} {rm:10.4f} {om / rm:8.4f} {dt:4d} {str(ids_ok):>6s} {str(fused):>6s} {clocks:>22s}")
    if args.verbose:
      print(f"      oNPU trials={[round(t['decode_tps'], 4) for t in measured]} warmups={[round(t['decode_tps'], 4) for t in warmups]}")
      print(f"      RKLLM trials={[round(v, 4) for v in rkllm['trial_tps']]}")

  if onpu_all and rkllm_all:
    mo, mr = statistics.median(onpu_all), statistics.median(rkllm_all)
    print()
    print(f"median-of-pair-medians: oNPU {mo:.4f} tok/s ({1000/mo:.2f} ms/token), "
          f"RKLLM {mr:.4f} ({1000/mr:.2f} ms/token)")
    print(f"paired median ratio {statistics.median(pair_ratios):.4f} "
          f"({100*(statistics.median(pair_ratios)-1):+.2f}%), gap {1000/mo - 1000/mr:+.2f} ms/token")
    if len(pair_ratios) > 1:
      print(f"ratio spread {min(pair_ratios):.4f}..{max(pair_ratios):.4f} (sd {statistics.stdev(pair_ratios):.4f})")

  # clock buckets (informational; never a rejection reason per HANDOFF)
  for bucket, label in ((1000000000, "1 GHz"), (800000000, "800 MHz")):
    values = [tps for _, _, npu, tps in clock_rows if npu == bucket]
    if values:
      print(f"clock bucket {label:8s}: {len(values):2d} trials, median {statistics.median(values):.4f} tok/s")
  extra = data.get("extra_env")
  meta = {k: data.get(k) for k in ("tree", "tokens", "target_c", "runs")}
  print(f"config: {json.dumps(meta)}" + (f" extra_env={json.dumps(extra)}" if extra else ""))

  if warnings:
    print("\nWARNINGS:")
    for warning in warnings:
      print(f"  - {warning}")
  if hard_failures:
    print("\nHARD GATE FAILURES:")
    for failure in hard_failures:
      print(f"  - {failure}")
    print("\nVERDICT: FAIL")
    return 1
  print("\nVERDICT: PASS (all hard gates)")
  return 0


if __name__ == "__main__":
  sys.exit(main())
