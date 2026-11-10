#!/usr/bin/env python3
"""Independent validity-gate checker for a soak-v* artifact (verifier tool).

Model profiles:
  chatglm3  (default) - the shipped ChatGLM3-6B INT8 decode soak.
  minicpm3          - the MiniCPM3-4B INT8 soak; adds the checkpoint/prompt identity
                      checks, the MiniCPM3 placement signature, the 64-token id
                      reference recorded on hardware, decode submits/token and the
                      prefill/TTFT scoreboard (MiniCPM3 is measured on BOTH phases).

Checks, against `run_soak_coldstart.py`'s documented protocol:
  1. every oNPU trial's generated_ids == the model's 64-token reference
  2. the model's placement signature (see PROFILES below)
  3. temperature-matched pairs (start gap <= max_temp_gap / --max-gap)
  4. clocks pinned at every trial start (npu 1 GHz or 800 MHz bucket, cpu6 pinned)
  5. native replay engaged (decode runs > 0, no fallback reason)
  6. checkpoint / tokenised-prompt identity where a profile pins them
  7. recomputes the scoreboard: per-pair medians, median of pair medians, ratio,
     ms/token gap, decode submits/token and (when the artifact records them)
     TTFT + prefill tok/s for both arms.

Usage:
  verify_soak_gates.py <soak.json> [--profile {chatglm3,minicpm3}] [--tokens 64]
                       [--max-gap 2] [--expect-submits N] [--verbose]

Exit code 0 = all hard gates pass; 1 = a hard gate failed; 2 = usage/IO error.
Read-only: never touches hardware.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import statistics
import sys
from pathlib import Path

# ---------------------------------------------------------------- references --
# ChatGLM3-6B: 64-token greedy reference (HANDOFF section 9).
REF_CHATGLM3 = [6181, 290, 267, 1603, 5611, 2116, 1580, 906, 3013, 30994, 918, 2, 353, 30910, 30943, 30940,
                30940, 30969, 1930, 906, 3013, 30994, 1580, 6974, 422, 906, 3013, 30994, 906, 3013, 30994, 293,
                16429, 906, 3013, 30994, 1580, 401, 3351, 291, 267, 1725, 7419, 293, 1725, 2000, 30930, 353, 1930,
                2684, 3621, 5982, 428, 12838, 293, 401, 260, 3191, 2587, 1663, 30930, 445, 30910, 30943]
# MiniCPM3-4B: 64-token greedy reference recorded on hardware (clean cohort
# runs/clean-minicpm-onpu-20261106, and identical on all four q-split A/B cohorts).
REF_MINICPM3 = [59320, 0, 1345, 28191, 1377, 1358, 2017, 59320, 0, 1345, 59342, 1697, 1523, 5361, 1510, 1358,
                59320, 59349, 59344, 59344, 59384, 26835, 12163, 2861, 23288, 12163, 59320, 72, 59320, 0, 1345,
                17529, 9184, 1377, 1358, 59320, 59349, 59344, 59344, 59384, 2017, 59320, 0, 1345, 59342, 1697,
                1523, 5361, 1510, 1358, 59320, 59349, 59344, 59344, 59384, 26835, 12163, 2861, 23288, 12163,
                59320, 72, 59320, 0]

# MiniCPM3 recipe identity (recorded 2026-11-06; re-verified from the checkpoint and
# the tokenised prompt in the run artifacts on 2026-11-10).
MINICPM3_CHECKPOINT_SHA256 = "a7741eca9cf158d51c7a55da432b0609382b16fe9134aa7e1308f09784f56215"
MINICPM3_PROMPT_SHA256 = "94b0666f55abe512eafed3f4cb0e3f60eb4dfeec1ee42a3cfa98a4c8b4ee78dc"  # sha256 of json.dumps(128 ids, separators=(',',':'))
MINICPM3_TOKENS_SHA256 = "045dee778d566ed85cf95ddce32744d9eb847a3167e8e4f7c9ae1a259c865d47"
MINICPM3_DECODE_SUBMITS_PER_TOKEN = 438.0   # 27594 submits / 63 decode steps, clean cohort
MINICPM3_PREFILL_SUBMITS_PER_TOKEN = 7.30   # 934 submits / 128 prompt tokens, clean cohort

PROFILES: dict[str, dict] = {
  "chatglm3": {
    "ref": REF_CHATGLM3,
    # key -> expected; hard=False is printed/reported but not failed (lever-dependent)
    "placement": {"fused_swiglu_ffn_blocks": (28, True), "cpu_norms": (57, True)},
    "checkpoint_sha256": None,
    "prompt_sha256": None,
    "recorded_decode_submits_per_token": 114.0,
  },
  "minicpm3": {
    "ref": REF_MINICPM3,
    "placement": {
      "fused_swiglu_ffn_blocks": (62, True),
      "cpu_mla_weights": (124, True),
      "cpu_mla_attention_blocks": (62, True),
      "cpu_mla_projection_blocks": (62, True),
      "cpu_norms": (125, True),
      "tile_columns": (24384, True),
      "share_projection_weights": (True, True),
      # informational: these depend on which levers are enabled in the tree
      "fused_swiglu_decode_blocks": (62, False),
      "prepared_qkv_blocks": (0, False),
      "grouped_split_layers": (0, False),
    },
    "checkpoint_sha256": MINICPM3_CHECKPOINT_SHA256,
    "prompt_sha256": MINICPM3_PROMPT_SHA256,
    "recorded_decode_submits_per_token": MINICPM3_DECODE_SUBMITS_PER_TOKEN,
  },
}


def npu_clock(trial: dict, key: str = "clocks_before") -> int | None:
  value = (trial.get(key) or {}).get("/sys/class/devfreq/fdab0000.npu/cur_freq")
  return int(value) if value else None


def trial_records(raw: dict) -> list[dict]:
  """Trials from an oNPU backend report (raw/trials) or an RKLLM report (measured)."""
  return raw.get("trials") or raw.get("measured") or raw.get("runs") or []


def prefill_metrics(raw: dict) -> tuple[float | None, float | None]:
  """(median first_token_ms, median prefill tok/s) from whichever report shape is present."""
  trials = [t for t in trial_records(raw) if not t.get("warmup")]
  ttft = [t["first_token_ms"] for t in trials if isinstance(t.get("first_token_ms"), (int, float))]
  prefill = [t["prefill_tps"] for t in trials if isinstance(t.get("prefill_tps"), (int, float))]
  return (statistics.median(ttft) if ttft else None, statistics.median(prefill) if prefill else None)


def submits_per_token(trial: dict) -> float | None:
  """Decode submits per generated token step (first token comes from prefill)."""
  submits, ids = trial.get("decode_submits"), trial.get("generated_ids")
  if not isinstance(submits, int) or not ids or len(ids) < 2:
    return None
  return submits / (len(ids) - 1)


def main() -> int:
  ap = argparse.ArgumentParser()
  ap.add_argument("soak")
  ap.add_argument("--profile", choices=sorted(PROFILES), default="chatglm3")
  ap.add_argument("--tokens", type=int, default=64)
  ap.add_argument("--max-gap", type=float, default=None, help="override the artifact's max_temp_gap_c")
  ap.add_argument("--expect-submits", type=float, default=None,
                  help="hard-check decode submits/token against this value")
  ap.add_argument("--ids-ref", default=None,
                  help="override the generated-ids reference with a JSON list / .npy file "
                       "(used for a build whose prefill numerics changed and whose ids were re-recorded)")
  ap.add_argument("--verbose", action="store_true")
  args = ap.parse_args()
  profile = PROFILES[args.profile]
  ref = profile["ref"][:args.tokens]
  if args.ids_ref:
    try:
      path = Path(args.ids_ref)
      if path.suffix == ".npy":
        import numpy as np
        ref = [int(v) for v in np.load(path).reshape(-1)[:args.tokens]]
      else:
        data = json.loads(path.read_text())
        if isinstance(data, dict):
          data = data.get("generated_ids") or data.get("ids") or data
        ref = [int(v) for v in list(data)[:args.tokens]]
    except Exception as exc:
      print(f"ERROR: cannot load --ids-ref {args.ids_ref}: {exc}")
      return 2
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
  max_gap = args.max_gap if args.max_gap is not None else data.get("max_temp_gap_c", 2)

  onpu_all: list[float] = []
  rkllm_all: list[float] = []
  pair_ratios: list[float] = []
  ttft_ratios: list[float] = []
  clock_rows: list[tuple[str, int, int | None, float]] = []
  submits_seen: list[float] = []
  prefill_submits_seen: list[float] = []
  print(f"profile={args.profile} checkpoint={profile['checkpoint_sha256'] or 'n/a'}")
  print(f"{'pair':5s} {'oNPU med':>9s} {'RKLLM med':>10s} {'ratio':>8s} {'dT':>4s} {'ids':>6s} {'place':>6s} {'npu clocks (oNPU)':>22s}")
  for pair in pairs:
    onpu, rkllm = pair.get("onpu"), pair.get("rkllm")
    if not onpu or not rkllm:
      hard_failures.append(f"pair {pair.get('pair')} incomplete")
      continue
    raw = onpu["raw"]
    trials = trial_records(raw)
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
        hard_failures.append(f"pair {pair.get('pair')} trial {trial.get('index')} ids differ from {args.profile} reference")
    if not measured:
      hard_failures.append(f"pair {pair.get('pair')} has no measured oNPU trials")
      continue
    # 2. identity + placement signature
    if profile["checkpoint_sha256"] is not None:
      got = raw.get("checkpoint_sha256")
      if got != profile["checkpoint_sha256"]:
        hard_failures.append(f"pair {pair.get('pair')} checkpoint_sha256={got} (expected {profile['checkpoint_sha256'][:16]}...)")
    if profile["prompt_sha256"] is not None:
      prompt = raw.get("input_ids")
      if prompt is not None:
        got = hashlib.sha256(json.dumps(prompt, separators=(",", ":")).encode()).hexdigest()
        if got != profile["prompt_sha256"]:
          hard_failures.append(f"pair {pair.get('pair')} prompt sha256={got[:16]}... (not the recorded {args.profile} prompt)")
    placement = raw.get("placement") or {}
    place_ok = True
    for key, (expected, hard) in profile["placement"].items():
      got = placement.get(key)
      if got == expected and type(got) is type(expected):
        continue
      place_ok = place_ok and not hard
      message = f"pair {pair.get('pair')} placement {key}={got} (expected {expected})"
      (hard_failures if hard else warnings).append(message)
    # 3. temperature matching (if recorded)
    dt = abs(onpu.get("temp_before_c", 0) - rkllm.get("temp_before_c", 0))
    if dt > max_gap:
      hard_failures.append(f"pair {pair.get('pair')} temperature gap {dt}C > {max_gap}C")
    # 4. clocks
    for trial in measured:
      # clock buckets use the FINISHING clock: the driver drops to 800 MHz mid-trial,
      # so clocks_before is almost always 1 GHz.
      npu = npu_clock(trial, "clocks_after") or npu_clock(trial)
      cpu6 = (trial.get("clocks_before") or {}).get("/sys/devices/system/cpu/cpufreq/policy6/scaling_cur_freq")
      clock_rows.append((f"p{pair.get('pair')}", trial.get("index"), npu, trial["decode_tps"]))
      if npu not in (1000000000, 800000000):
        warnings.append(f"pair {pair.get('pair')} trial {trial.get('index')} unexpected npu clock {npu}")
      if cpu6 not in ("2256000", "2208000"):
        warnings.append(f"pair {pair.get('pair')} trial {trial.get('index')} cpu6={cpu6} (not pinned)")
      if (value := submits_per_token(trial)) is not None:
        submits_seen.append(value)
      if isinstance(trial.get("prefill_submits"), int) and isinstance(prompt_len := raw.get("input_ids"), list) and prompt_len:
        prefill_submits_seen.append(trial["prefill_submits"] / len(prompt_len))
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
    onpu_ttft, _ = prefill_metrics(raw)
    rkllm_ttft, _ = prefill_metrics(rkllm.get("raw") or {})
    if onpu_ttft and rkllm_ttft:
      ttft_ratios.append(rkllm_ttft / onpu_ttft)  # <1 means oNPU prefill slower

    def clock_tag(trial: dict) -> str:
      value = npu_clock(trial, "clocks_after") or npu_clock(trial)
      return "1G" if value == 1000000000 else "800M" if value == 800000000 else "?"

    clocks = ",".join(clock_tag(t) for t in measured)
    print(f"{pair.get('pair'):<5} {om:9.4f} {rm:10.4f} {om / rm:8.4f} {dt:4d} {str(ids_ok):>6s} {str(place_ok):>6s} {clocks:>22s}")
    if args.verbose:
      print(f"      oNPU trials={[round(t['decode_tps'], 4) for t in measured]} warmups={[round(t['decode_tps'], 4) for t in warmups]}")
      print(f"      RKLLM trials={[round(v, 4) for v in rkllm['trial_tps']]}")
      print(f"      prefill: oNPU TTFT={onpu_ttft and round(onpu_ttft, 1)} ms, RKLLM TTFT={rkllm_ttft and round(rkllm_ttft, 1)} ms")

  if onpu_all and rkllm_all:
    mo, mr = statistics.median(onpu_all), statistics.median(rkllm_all)
    print()
    print(f"median-of-pair-medians: oNPU {mo:.4f} tok/s ({1000/mo:.2f} ms/token), "
          f"RKLLM {mr:.4f} ({1000/mr:.2f} ms/token)")
    print(f"paired median ratio {statistics.median(pair_ratios):.4f} "
          f"({100*(statistics.median(pair_ratios)-1):+.2f}%), decode gap {1000/mo - 1000/mr:+.2f} ms/token")
    if len(pair_ratios) > 1:
      print(f"ratio spread {min(pair_ratios):.4f}..{max(pair_ratios):.4f} (sd {statistics.stdev(pair_ratios):.4f})")
  if ttft_ratios:
    print(f"prefill (TTFT) paired median oNPU/RKLLM = {statistics.median(ttft_ratios):.4f}"
          f" ({100*(statistics.median(ttft_ratios)-1):+.2f}% oNPU vs RKLLM; <1 = oNPU slower)")

  if submits_seen:
    med = statistics.median(submits_seen)
    recorded = profile["recorded_decode_submits_per_token"]
    print(f"decode submits/token: {med:.1f} (recorded {args.profile} recipe: {recorded:.1f}; "
          f"informational unless --expect-submits is given)")
    if args.expect_submits is not None and abs(med - args.expect_submits) > 0.51:
      hard_failures.append(f"decode submits/token {med:.1f} != expected {args.expect_submits:.1f}")
  if prefill_submits_seen:
    print(f"prefill submits/prompt-token: {statistics.median(prefill_submits_seen):.2f} "
          f"(recorded {args.profile} recipe: {MINICPM3_PREFILL_SUBMITS_PER_TOKEN if args.profile == 'minicpm3' else 3.74:.2f})")

  # clock buckets (informational; never a rejection reason per HANDOFF)
  for bucket, label in ((1000000000, "1 GHz"), (800000000, "800 MHz")):
    values = [tps for _, _, npu, tps in clock_rows if npu == bucket]
    if values:
      print(f"clock bucket {label:8s}: {len(values):2d} trials, median {statistics.median(values):.4f} tok/s")
  extra = data.get("extra_env")
  meta = {k: data.get(k) for k in ("tree", "tokens", "target_c", "runs", "recipe")}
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
