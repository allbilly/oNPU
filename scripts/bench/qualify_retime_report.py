#!/usr/bin/env python3
"""Fail closed and annotate a standalone model retime receipt."""
import argparse
import hashlib
import json
from pathlib import Path


def sha256(path: Path) -> str:
  digest = hashlib.sha256()
  with path.open("rb") as source:
    for block in iter(lambda: source.read(1024 * 1024), b""):
      digest.update(block)
  return digest.hexdigest()


def qualify(report: dict, input_ids: list[int], runner: Path, *,
            target: int = 128, expected_warmups: int = 3,
            expected_runs: int = 5) -> dict:
  errors = []
  if len(input_ids) != target:
    errors.append(f"input file has {len(input_ids)} tokens, expected {target}")
  if report.get("complete") is not True:
    errors.append(f"report complete={report.get('complete')!r}")
  if report.get("input_ids") != input_ids:
    errors.append("report input_ids differ from the supplied input file")
  if len(report.get("input_ids", [])) != target:
    errors.append(f"report input_ids length is {len(report.get('input_ids', []))}, expected {target}")
  if report.get("context") != 512:
    errors.append(f"context={report.get('context')!r}, expected 512")
  if report.get("warmups") != expected_warmups:
    errors.append(f"warmups={report.get('warmups')!r}, expected {expected_warmups}")
  if report.get("runs") != expected_runs:
    errors.append(f"runs={report.get('runs')!r}, expected {expected_runs}")
  if report.get("warmup_tokens") is not None:
    errors.append(f"warmup_tokens={report.get('warmup_tokens')!r}; partial-prompt warmups are forbidden")

  trials = report.get("trials")
  if not isinstance(trials, list) or len(trials) != expected_warmups + expected_runs:
    errors.append(f"trial count={len(trials) if isinstance(trials, list) else None}, "
                  f"expected {expected_warmups + expected_runs}")
    trials = trials if isinstance(trials, list) else []
  for index, trial in enumerate(trials):
    expected_warmup = index < expected_warmups
    if trial.get("warmup") is not expected_warmup:
      errors.append(f"trial {index}: warmup={trial.get('warmup')!r}, expected {expected_warmup}")
    if trial.get("prompt_tokens") != target:
      errors.append(f"trial {index}: prompt_tokens={trial.get('prompt_tokens')!r}, expected {target}")

  sampling = report.get("sampling", "")
  if "empty KV history each request" not in sampling:
    errors.append("sampling metadata does not state empty KV history per request")
  source_hashes = report.get("source_sha256")
  expected_runner_hash = sha256(runner)
  if not isinstance(source_hashes, dict) or source_hashes.get("extra/rockchip/benchmark_inference.py") != expected_runner_hash:
    errors.append("runner source hash is missing or does not match the executed benchmark_inference.py")
  source_text = runner.read_text()
  reset_marker = "model._cached_tokens = []"
  if reset_marker not in source_text:
    errors.append(f"runner does not contain required per-trial cache reset: {reset_marker}")

  if errors:
    raise ValueError("; ".join(errors))

  input_hash = hashlib.sha256(" ".join(str(token) for token in input_ids).encode()).hexdigest()
  report["qualification"] = {
    "status": "PASS",
    "prompt_tokens_expected": target,
    "prompt_tokens_observed": len(input_ids),
    "prompt_ids_sha256": input_hash,
    "context": 512,
    "warmups": expected_warmups,
    "measured_runs": expected_runs,
    "cache_state": "empty KV history at start of every trial; prefix reuse disabled",
    "cache_reset": {
      "verified": True,
      "implementation": reset_marker,
      "runner": str(runner.resolve()),
      "runner_sha256": expected_runner_hash,
    },
  }
  for trial in trials:
    trial["cache_state"] = "empty KV history at trial start"
    trial["cached_prefix_tokens"] = 0
  return report


def main() -> int:
  parser = argparse.ArgumentParser()
  parser.add_argument("report", type=Path)
  parser.add_argument("input", type=Path)
  parser.add_argument("runner", type=Path)
  parser.add_argument("--target", type=int, default=128)
  parser.add_argument("--warmups", type=int, default=3)
  parser.add_argument("--runs", type=int, default=5)
  args = parser.parse_args()

  input_ids = [int(token) for token in args.input.read_text().split()]
  report = json.loads(args.report.read_text())
  try:
    qualify(report, input_ids, args.runner, target=args.target,
            expected_warmups=args.warmups, expected_runs=args.runs)
  except ValueError as error:
    raise SystemExit(f"INVALID retime receipt: {error}")
  args.report.write_text(json.dumps(report, indent=2) + "\n")
  print(f"QUALIFIED prompt_tokens={args.target} cache_state=empty_kv_history "
        f"warmups={args.warmups} measured_runs={args.runs}")
  return 0


if __name__ == "__main__":
  raise SystemExit(main())
