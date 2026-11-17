#!/usr/bin/env python3
"""Fail-closed structural validator for run_soak_coldstart.py receipts.

This verifies recorded evidence and comparability metadata. It does not qualify
model quality, and it never treats matching clocks or token counts as ID parity.
"""
import argparse
import hashlib
import json
import math
import re
from collections import Counter
from pathlib import Path, PurePosixPath

ONPU_NPU = "/sys/class/devfreq/fdab0000.npu/cur_freq"
ONPU_CPU6 = "/sys/devices/system/cpu/cpufreq/policy6/scaling_cur_freq"
KNOWN_NPU_HZ = {800_000_000, 1_000_000_000}
SHA256_RE = re.compile(r"^[0-9a-f]{64}$")
ONPU_SAMPLING = ("temperature=0; raw IDs; no template; EOS ignored; "
                 "empty KV history each request")
# Mirror the selected runner sources: official rkllm_bench_official.cpp and
# qwen3-bench/rkllm_bench.cpp.
SAMPLERS = {
  "official": {"top_k": 1, "top_p": 0.95, "temperature": 0.8, "repeat_penalty": 1.1,
               "frequency_penalty": 0.0, "presence_penalty": 0.0,
               "ignore_eos": False, "skip_special_token": True},
  "greedy": {"top_k": 1, "top_p": 1.0, "temperature": 0.0, "repeat_penalty": 1.0,
             "frequency_penalty": 0.0, "presence_penalty": 0.0,
             "ignore_eos": True, "skip_special_token": False},
}


def _is_int(value):
  return isinstance(value, int) and not isinstance(value, bool)


def _is_sha256(value):
  return isinstance(value, str) and SHA256_RE.fullmatch(value) is not None


def _is_absolute_path(value):
  return isinstance(value, str) and Path(value).is_absolute()


def _is_finite_number(value):
  if not isinstance(value, (int, float)) or isinstance(value, bool):
    return False
  try:
    return math.isfinite(value)
  except OverflowError:
    return False


def _load_prompt(path, errors):
  if not _is_absolute_path(path):
    return None, None
  try:
    content = Path(path).read_bytes()
  except OSError as error:
    errors.append(f"tokens_file cannot be read: {error}")
    return None, None
  try:
    token_ids = [int(token) for token in content.decode("ascii").split()]
  except (UnicodeDecodeError, ValueError):
    errors.append("tokens_file is not a whitespace-separated integer token list")
    return None, hashlib.sha256(content).hexdigest()
  if len(token_ids) != 128 or any(token < 0 for token in token_ids):
    errors.append(f"tokens_file must contain 128 non-negative token IDs, got {len(token_ids)}")
  return token_ids, hashlib.sha256(content).hexdigest()


def _positive_int(value, label, errors, *, allowed=None):
  if isinstance(value, str) and value.isdecimal():
    value = int(value)
  if not _is_int(value) or value <= 0:
    errors.append(f"{label} must be a positive integer, got {value!r}")
    return None
  if allowed is not None and value not in allowed:
    errors.append(f"{label}={value} is outside recorded NPU clock buckets {sorted(allowed)}")
    return None
  return value


def _check_hash_map(value, label, errors, *, required_key=None):
  if not isinstance(value, dict) or not value:
    errors.append(f"{label} is missing or empty")
    return None
  normalized = {}
  for name, digest in value.items():
    path = PurePosixPath(name) if isinstance(name, str) else None
    if path is None or path.is_absolute() or ".." in path.parts or not path.parts:
      errors.append(f"{label} contains invalid source path {name!r}")
    if not _is_sha256(digest):
      errors.append(f"{label}[{name!r}] is not a lowercase SHA-256")
    normalized[name] = digest
  if required_key is not None and required_key not in value:
    errors.append(f"{label} lacks required source {required_key!r}")
  return normalized


def _clock_bucket(npu_hz, cpu6_khz):
  return f"npu={npu_hz},cpu6={cpu6_khz}"


def _validate_onpu(raw, outer, expected_runs, expected_tokens, label, errors):
  if not isinstance(raw, dict):
    errors.append(f"{label}: raw oNPU report is missing")
    return None
  if raw.get("complete") is not True:
    errors.append(f"{label}: oNPU complete={raw.get('complete')!r}")
  if not _is_int(raw.get("runs")) or raw.get("runs") != expected_runs:
    errors.append(f"{label}: oNPU runs={raw.get('runs')!r}, expected {expected_runs}")
  warmups = raw.get("warmups")
  if not _is_int(warmups) or warmups < 0:
    errors.append(f"{label}: oNPU warmups must be a non-negative integer")
    warmups = 0
  if raw.get("context") != 512:
    errors.append(f"{label}: oNPU context={raw.get('context')!r}, expected 512")
  if raw.get("checkpoint") != outer.get("checkpoint"):
    errors.append(f"{label}: oNPU checkpoint path differs from soak manifest")
  if raw.get("checkpoint_sha256") != outer.get("checkpoint_sha256"):
    errors.append(f"{label}: oNPU checkpoint hash differs from soak manifest")

  prompt_ids = raw.get("input_ids")
  if (not isinstance(prompt_ids, list) or len(prompt_ids) != 128 or
      any(not _is_int(token) or token < 0 for token in prompt_ids)):
    errors.append(f"{label}: oNPU input_ids must contain 128 non-negative integer IDs")
    prompt_ids = None

  if raw.get("sampling") != ONPU_SAMPLING:
    errors.append(f"{label}: oNPU sampling metadata is missing or inconsistent")

  source_hashes = _check_hash_map(raw.get("source_sha256"), f"{label}: oNPU source_sha256",
                                  errors, required_key="extra/rockchip/benchmark_inference.py")
  if not _is_absolute_path(outer.get("tree")):
    errors.append(f"{label}: soak tree path is missing or not absolute")

  trials = raw.get("trials")
  expected_count = warmups + expected_runs
  if not isinstance(trials, list) or len(trials) != expected_count:
    errors.append(f"{label}: oNPU trial count={len(trials) if isinstance(trials, list) else None}, "
                  f"expected {expected_count}")
    trials = trials if isinstance(trials, list) else []

  measured_ids = []
  buckets = Counter()
  for index, trial in enumerate(trials):
    trial_label = f"{label}: oNPU trial {index}"
    if not isinstance(trial, dict):
      errors.append(f"{trial_label} is not an object")
      continue
    expected_warmup = index < warmups
    if (not _is_int(trial.get("index")) or trial.get("index") != index or
        trial.get("warmup") is not expected_warmup):
      errors.append(f"{trial_label} index/warmup ordering is inconsistent")
    if trial.get("prompt_tokens") != 128:
      errors.append(f"{trial_label} prompt_tokens={trial.get('prompt_tokens')!r}, expected 128")
    ids = trial.get("generated_ids")
    if (not isinstance(ids, list) or len(ids) != expected_tokens or
        any(not _is_int(token) or token < 0 for token in ids)):
      errors.append(f"{trial_label} generated_ids must contain {expected_tokens} non-negative integer IDs")
    elif not expected_warmup:
      measured_ids.append(tuple(ids))
    for field in ("clocks_before", "clocks_after"):
      clocks = trial.get(field)
      if not isinstance(clocks, dict):
        errors.append(f"{trial_label} {field} is missing")
        continue
      npu = _positive_int(clocks.get(ONPU_NPU), f"{trial_label} {field} NPU clock",
                           errors, allowed=KNOWN_NPU_HZ)
      cpu6 = _positive_int(clocks.get(ONPU_CPU6), f"{trial_label} {field} CPU6 clock", errors)
      if field == "clocks_after" and not expected_warmup and npu is not None and cpu6 is not None:
        buckets[_clock_bucket(npu, cpu6)] += 1

  if measured_ids and any(ids != measured_ids[0] for ids in measured_ids[1:]):
    errors.append(f"{label}: oNPU measured generated_ids differ between repeated requests")
  return {"prompt_ids": prompt_ids, "source_hashes": source_hashes,
          "clock_buckets": buckets, "measured_ids": measured_ids}


def _validate_rkllm(raw, outer, expected_runs, expected_tokens, warmups, prompt_tokens, label, errors):
  if not isinstance(raw, dict):
    errors.append(f"{label}: raw RKLLM report is missing")
    return None
  if raw.get("schema") != "onpu.rkllm-stock-run.v1":
    errors.append(f"{label}: unsupported RKLLM report schema {raw.get('schema')!r}")
  if (raw.get("complete") is not True or not _is_int(raw.get("exit_code")) or
      raw.get("exit_code") != 0):
    errors.append(f"{label}: RKLLM report is incomplete or has nonzero exit status")
  if raw.get("runner_kind") != outer.get("rkllm_runner"):
    errors.append(f"{label}: RKLLM runner kind differs from soak manifest")
  if raw.get("model") != outer.get("rkllm_model"):
    errors.append(f"{label}: RKLLM model path differs from soak manifest")
  if raw.get("tokens") != outer.get("tokens_file"):
    errors.append(f"{label}: RKLLM token-file path differs from soak manifest")
  if raw.get("new_tokens") != expected_tokens:
    errors.append(f"{label}: RKLLM new_tokens={raw.get('new_tokens')!r}, expected {expected_tokens}")
  if raw.get("input_tokens") != prompt_tokens:
    errors.append(f"{label}: RKLLM input_tokens differs from oNPU prompt length")

  runner_kind = outer.get("rkllm_runner")
  expected_sampling = SAMPLERS.get(runner_kind) if isinstance(runner_kind, str) else None
  if expected_sampling is None:
    errors.append(f"{label}: unsupported RKLLM runner kind {runner_kind!r}")
  elif raw.get("sampling") != expected_sampling:
    errors.append(f"{label}: RKLLM sampling metadata disagrees with the selected runner")
  total_rows = warmups + expected_runs
  expected_protocol = (
    f"one process, {total_rows} runs, first {warmups} warmup, last {expected_runs} measured; "
    f"KV cleared per run; sampling={json.dumps(expected_sampling, sort_keys=True, separators=(',', ':'))}"
  ) if expected_sampling is not None else None
  if raw.get("protocol") != expected_protocol:
    errors.append(f"{label}: RKLLM protocol does not exactly match the structured sampler and run split")

  for key in ("model_sha256", "tokens_sha256", "runner_sha256", "runtime_sha256", "reporter_sha256"):
    if not _is_sha256(raw.get(key)):
      errors.append(f"{label}: RKLLM {key} is missing or not a lowercase SHA-256")
  if not _is_absolute_path(raw.get("reporter")):
    errors.append(f"{label}: RKLLM reporter path is missing or not absolute")
  for key in ("runner", "runtime"):
    if not _is_absolute_path(raw.get(key)):
      errors.append(f"{label}: RKLLM {key} path is missing or not absolute")
  expected_runner_name = ({"official": "rkllm_bench_official", "greedy": "rkllm_bench"}.get(runner_kind)
                          if isinstance(runner_kind, str) else None)
  runner_path = raw.get("runner")
  if expected_runner_name is not None and (
      not isinstance(runner_path, str) or Path(runner_path).name != expected_runner_name):
    errors.append(f"{label}: RKLLM executable path does not match runner kind {runner_kind!r}")
  expected_command = [
    "taskset", "-c", "4-7", raw.get("runner"), raw.get("model"), raw.get("tokens"),
    str(expected_tokens), str(total_rows),
  ]
  if raw.get("command") != expected_command:
    errors.append(f"{label}: RKLLM command does not match the recorded runner, artifacts, and token counts")
  if not _is_int(raw.get("stdout_rows")) or raw.get("stdout_rows") != warmups + expected_runs:
    errors.append(f"{label}: RKLLM stdout_rows disagrees with expected total rows")

  all_rows = raw.get("runs")
  warmup_rows = raw.get("warmups")
  measured_rows = raw.get("measured")
  expected_count = warmups + expected_runs
  for name, rows, expected_length in (("runs", all_rows, expected_count),
                                      ("warmups", warmup_rows, warmups),
                                      ("measured", measured_rows, expected_runs)):
    if not isinstance(rows, list) or len(rows) != expected_length:
      errors.append(f"{label}: RKLLM {name} row count="
                    f"{len(rows) if isinstance(rows, list) else None}, expected {expected_length}")
  if not all(isinstance(rows, list) for rows in (all_rows, warmup_rows, measured_rows)):
    return None
  if (len(all_rows) == expected_count and len(warmup_rows) == warmups and
      len(measured_rows) == expected_runs and all_rows != warmup_rows + measured_rows):
    errors.append(f"{label}: RKLLM runs do not equal warmups followed by measured rows")

  buckets = Counter()
  id_presence = []
  for index, row in enumerate(all_rows):
    row_label = f"{label}: RKLLM run {index + 1}"
    if not isinstance(row, dict):
      errors.append(f"{row_label} is not an object")
      continue
    if not _is_int(row.get("run")) or row.get("run") != index + 1:
      errors.append(f"{row_label} has inconsistent run index")
    if row.get("prefill_tokens") != prompt_tokens:
      errors.append(f"{row_label} prefill_tokens differs from oNPU prompt length")
    if not _is_int(row.get("decode_steps")) or row.get("decode_steps") != expected_tokens - 1:
      errors.append(f"{row_label} decode_steps={row.get('decode_steps')!r}; "
                    f"implied output count must be {expected_tokens}")
    if index >= warmups and "generated_ids" in row:
      ids = row.get("generated_ids")
      if (not isinstance(ids, list) or len(ids) != expected_tokens or
          any(not _is_int(token) or token < 0 for token in ids)):
        errors.append(f"{row_label} generated_ids must contain {expected_tokens} non-negative integer IDs")
      id_presence.append(isinstance(ids, list))
    elif index >= warmups:
      id_presence.append(False)

    clocks = row.get("clocks")
    if not isinstance(clocks, dict):
      errors.append(f"{row_label} clocks are missing")
      continue
    npu = _positive_int(clocks.get("npu_hz"), f"{row_label} NPU clock", errors, allowed=KNOWN_NPU_HZ)
    cpu6 = _positive_int(clocks.get("cpu6_khz"), f"{row_label} CPU6 clock", errors)
    temp = _positive_int(clocks.get("temperature_millidegrees"),
                         f"{row_label} temperature", errors)
    if index >= warmups and npu is not None and cpu6 is not None:
      buckets[_clock_bucket(npu, cpu6)] += 1
    if temp is not None and temp < 10_000:
      errors.append(f"{row_label} temperature is not in millidegrees Celsius")
  if id_presence and any(id_presence) and not all(id_presence):
    errors.append(f"{label}: RKLLM emitted IDs are present for only some measured trials")
  return {"clock_buckets": buckets, "ids_captured": bool(id_presence) and all(id_presence)}


def validate_soak(report):
  """Validate a saved soak report; raise ValueError on any missing/conflicting evidence."""
  errors = []
  if not isinstance(report, dict):
    raise TypeError("soak report must be a JSON object")
  expected_runs = report.get("runs")
  expected_tokens = report.get("tokens")
  if not _is_int(expected_runs) or expected_runs < 1:
    errors.append("soak runs must be a positive integer")
    expected_runs = 0
  if not _is_int(expected_tokens) or expected_tokens < 2:
    errors.append("soak tokens must be an integer >= 2")
    expected_tokens = 0
  if not _is_absolute_path(report.get("tree")):
    errors.append("soak tree path is missing or not absolute")
  if not _is_absolute_path(report.get("soak_runner")):
    errors.append("soak_runner path is missing or not absolute")
  if not _is_sha256(report.get("soak_runner_sha256")):
    errors.append("soak_runner_sha256 is missing or invalid")
  for key in ("checkpoint", "tokens_file", "rkllm_model"):
    if not _is_absolute_path(report.get(key)):
      errors.append(f"{key} path is missing or not absolute")
  token_ids, token_file_sha256 = _load_prompt(report.get("tokens_file"), errors)
  if not _is_sha256(report.get("checkpoint_sha256")):
    errors.append("checkpoint_sha256 is missing or invalid")
  extra_env = report.get("extra_env")
  if (not isinstance(extra_env, list) or
      any(not isinstance(item, str) or "=" not in item or not item.partition("=")[0]
          for item in extra_env)):
    errors.append("extra_env must be a list of KEY=VALUE strings")
  runner_kind = report.get("rkllm_runner")
  if not isinstance(runner_kind, str) or runner_kind not in SAMPLERS:
    errors.append(f"unsupported rkllm_runner {report.get('rkllm_runner')!r}")
  max_gap = report.get("max_temp_gap_c")
  if not _is_int(max_gap) or max_gap < 0:
    errors.append("max_temp_gap_c must be a non-negative integer")
    max_gap = 0

  pairs = report.get("pairs")
  if not isinstance(pairs, list) or not pairs:
    errors.append("pairs must be a non-empty list")
    pairs = []
  accepted = report.get("accepted_pairs")
  if not isinstance(accepted, list) or any(not _is_int(pair_id) for pair_id in accepted):
    errors.append("accepted_pairs must be a list of integer pair IDs")
    accepted = []

  seen_pairs = set()
  expected_accepted = []
  summaries = []
  source_signature = None
  rk_signature = None
  rk_ids_captured = None
  reference_prompt_ids = None
  onpu_sequences = []
  for pair in pairs:
    if not isinstance(pair, dict):
      errors.append("pair entry is not an object")
      continue
    pair_id = pair.get("pair")
    label = f"pair {pair_id!r}"
    if not _is_int(pair_id) or pair_id < 1 or pair_id in seen_pairs:
      errors.append(f"{label}: pair ID must be unique positive integer")
    else:
      seen_pairs.add(pair_id)
    onpu_wrapper, rkllm_wrapper = pair.get("onpu"), pair.get("rkllm")
    if not isinstance(onpu_wrapper, dict) or not isinstance(rkllm_wrapper, dict):
      errors.append(f"{label}: both engine wrappers are required")
      continue
    onpu_raw, rkllm_raw = onpu_wrapper.get("raw"), rkllm_wrapper.get("raw")
    for engine, wrapper in (("oNPU", onpu_wrapper), ("RKLLM", rkllm_wrapper)):
      for key in ("temp_before_c", "temp_after_c"):
        value = wrapper.get(key)
        if not _is_finite_number(value):
          errors.append(f"{label}: {engine} {key} is missing or invalid")

    onpu_start, rkllm_start = onpu_wrapper.get("temp_before_c"), rkllm_wrapper.get("temp_before_c")
    gap = None
    if _is_finite_number(onpu_start) and _is_finite_number(rkllm_start):
      gap = abs(onpu_start - rkllm_start)
      recorded_gap = pair.get("temp_gap_c")
      if not _is_finite_number(recorded_gap) or recorded_gap != gap:
        errors.append(f"{label}: recorded temp_gap_c disagrees with arm start temperatures")
      if gap > max_gap:
        if pair.get("rejected") != "temp_gap":
          errors.append(f"{label}: temperature gap {gap}C exceeds {max_gap}C but is not rejected")
      elif pair.get("rejected") == "temp_gap":
        errors.append(f"{label}: pair is marked temp_gap-rejected despite a {gap}C gap")
      elif pair.get("rejected") is not None:
        errors.append(f"{label}: unsupported rejection reason {pair.get('rejected')!r}")
    if gap is not None and gap <= max_gap and pair.get("rejected") is None:
      expected_accepted.append(pair_id)

    onpu = _validate_onpu(onpu_raw, report, expected_runs, expected_tokens, label, errors)
    prompt_len = len(onpu["prompt_ids"]) if onpu and onpu.get("prompt_ids") is not None else 128
    warmups = onpu_raw.get("warmups", 0) if isinstance(onpu_raw, dict) else 0
    rkllm = _validate_rkllm(rkllm_raw, report, expected_runs, expected_tokens, warmups,
                            prompt_len, label, errors)
    if onpu:
      if onpu.get("prompt_ids") is not None:
        if token_ids is not None and onpu["prompt_ids"] != token_ids:
          errors.append(f"{label}: oNPU input_ids differ from tokens_file")
        if reference_prompt_ids is None:
          reference_prompt_ids = onpu["prompt_ids"]
        elif onpu["prompt_ids"] != reference_prompt_ids:
          errors.append(f"{label}: oNPU prompt IDs differ across pairs")
      if onpu.get("source_hashes") is not None:
        if source_signature is None:
          source_signature = onpu["source_hashes"]
        elif onpu["source_hashes"] != source_signature:
          errors.append(f"{label}: oNPU source hashes differ across pairs")
      onpu_sequences.extend(onpu.get("measured_ids", []))
    if isinstance(rkllm_raw, dict):
      if (token_file_sha256 is not None and
          rkllm_raw.get("tokens_sha256") != token_file_sha256):
        errors.append(f"{label}: RKLLM tokens_sha256 differs from tokens_file")
      signature = tuple(rkllm_raw.get(key) for key in
                        ("model_sha256", "tokens_sha256", "runner", "runner_sha256",
                         "runtime", "runtime_sha256", "reporter", "reporter_sha256", "sampling"))
      if rk_signature is None:
        rk_signature = signature
      elif signature != rk_signature:
        errors.append(f"{label}: RKLLM artifact, runner, runtime, reporter, or sampler changed across pairs")
    if rkllm is not None:
      if rk_ids_captured is None:
        rk_ids_captured = rkllm["ids_captured"]
      elif rkllm["ids_captured"] != rk_ids_captured:
        errors.append(f"{label}: RKLLM emitted-ID capture differs across pairs")

    if onpu and rkllm:
      onpu_buckets, rkllm_buckets = onpu["clock_buckets"], rkllm["clock_buckets"]
      common = {key: min(onpu_buckets[key], rkllm_buckets[key])
                for key in sorted(onpu_buckets.keys() & rkllm_buckets.keys())}
      summaries.append({
        "pair": pair_id,
        "temperature_gap_c": gap,
        "temperature_accepted": gap is not None and gap <= max_gap and pair.get("rejected") is None,
        "onpu_clock_buckets": dict(sorted(onpu_buckets.items())),
        "rkllm_clock_buckets": dict(sorted(rkllm_buckets.items())),
        "shared_clock_buckets": common,
        "clock_distributions_match": onpu_buckets == rkllm_buckets,
        "rkllm_ids_captured": rkllm["ids_captured"],
        "cross_engine_quality": "NOT_ASSESSED",
      })
  if accepted != expected_accepted:
    errors.append(f"accepted_pairs={accepted!r} disagrees with recomputed temperature acceptance "
                  f"{expected_accepted!r}")
  if onpu_sequences and any(ids != onpu_sequences[0] for ids in onpu_sequences[1:]):
    errors.append("oNPU measured generated_ids differ across soak pairs")

  if errors:
    raise ValueError("; ".join(errors))
  return {
    "status": "PASS",
    "scope": "structural evidence only; not performance or quality qualification",
    "temperature_accepted_pairs": expected_accepted,
    "prompt_ids_verified_against_token_file": token_ids is not None and token_file_sha256 is not None,
    "tokens_file_sha256": token_file_sha256,
    "whole_distribution_clock_matched_pairs": [
      item["pair"] for item in summaries
      if item["temperature_accepted"] and item["clock_distributions_match"]
    ],
    "rkllm_emitted_ids_captured": all(item["rkllm_ids_captured"] for item in summaries),
    "cross_engine_quality": "NOT_ASSESSED",
    "pairs": summaries,
  }


def main():
  parser = argparse.ArgumentParser(description=__doc__)
  parser.add_argument("report", type=Path, help="soak.json emitted by run_soak_coldstart.py")
  args = parser.parse_args()
  try:
    summary = validate_soak(json.loads(args.report.read_text()))
  except (OSError, json.JSONDecodeError, TypeError, ValueError) as error:
    raise SystemExit(f"INVALID soak report: {error}")
  print(json.dumps(summary, indent=2))
  return 0


if __name__ == "__main__":
  raise SystemExit(main())
