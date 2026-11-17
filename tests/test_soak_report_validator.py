import copy
import hashlib
import importlib.util
import json
from pathlib import Path

import pytest

MODULE_PATH = Path(__file__).parents[1] / "scripts/bench/validate_soak_report.py"
SPEC = importlib.util.spec_from_file_location("validate_soak_report", MODULE_PATH)
VALIDATOR = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
SPEC.loader.exec_module(VALIDATOR)


def digest(char):
  return hashlib.sha256(char.encode()).hexdigest()


def make_report(tmp_path, *, rkllm_ids=False, onpu_npu=1_000_000_000, rkllm_npu=1_000_000_000,
                gap=0, runner_kind="official"):
  runs, warmups, tokens = 3, 2, 4
  prompt = list(range(128))
  token_bytes = (" ".join(str(token) for token in prompt) + "\n").encode()
  tokens_file = tmp_path / "prompt.tokens"
  tokens_file.write_bytes(token_bytes)
  token_sha256 = hashlib.sha256(token_bytes).hexdigest()
  source_hashes = {"extra/rockchip/benchmark_inference.py": digest("onpu")}
  onpu_trials = [
    {
      "index": index,
      "warmup": index < warmups,
      "prompt_tokens": len(prompt),
      "generated_ids": [7, 8, 9, 10],
      "clocks_before": {VALIDATOR.ONPU_NPU: str(onpu_npu), VALIDATOR.ONPU_CPU6: "2256000"},
      "clocks_after": {VALIDATOR.ONPU_NPU: str(onpu_npu), VALIDATOR.ONPU_CPU6: "2256000"},
    }
    for index in range(warmups + runs)
  ]
  onpu_raw = {
    "complete": True, "runs": runs, "warmups": warmups, "context": 512,
    "checkpoint": "/models/model.gguf", "checkpoint_sha256": digest("checkpoint"),
    "input_ids": prompt,
    "sampling": "temperature=0; raw IDs; no template; EOS ignored; empty KV history each request",
    "source_sha256": source_hashes, "trials": onpu_trials,
  }
  sampler = copy.deepcopy(VALIDATOR.SAMPLERS[runner_kind])
  protocol_sampler = json.dumps(sampler, sort_keys=True, separators=(",", ":"))
  runner_path = f"/bin/{'rkllm_bench_official' if runner_kind == 'official' else 'rkllm_bench'}"
  total_rows = warmups + runs

  def rk_row(run):
    row = {
      "run": run, "prefill_tokens": len(prompt), "decode_steps": tokens - 1,
      "clocks": {"npu_hz": rkllm_npu, "cpu6_khz": 2256000, "temperature_millidegrees": 55000},
    }
    if rkllm_ids:
      row["generated_ids"] = [11, 12, 13, 14]
    return row

  rk_rows = [rk_row(i) for i in range(1, warmups + runs + 1)]
  rkllm_raw = {
    "schema": "onpu.rkllm-stock-run.v1", "complete": True, "exit_code": 0,
    "runner_kind": runner_kind, "model": "/models/model.rkllm", "tokens": str(tokens_file),
    "new_tokens": tokens, "input_tokens": len(prompt),
    "sampling": sampler,
    "protocol": f"one process, {total_rows} runs, first {warmups} warmup, last {runs} measured; "
                f"KV cleared per run; sampling={protocol_sampler}",
    "model_sha256": digest("rk model"), "tokens_sha256": token_sha256,
    "runner_sha256": digest("runner"), "runtime_sha256": digest("runtime"),
    "runner": runner_path, "runtime": "/lib/librkllmrt.so",
    "reporter": "/bench/run_rkllm_bench.py", "reporter_sha256": digest("reporter"),
    "stdout_rows": total_rows,
    "command": ["taskset", "-c", "4-7", runner_path, "/models/model.rkllm",
                str(tokens_file), str(tokens), str(total_rows)],
    "runs": rk_rows, "warmups": rk_rows[:warmups], "measured": rk_rows[warmups:],
  }
  onpu_start, rkllm_start = 55, 55 + gap
  return {
    "runs": runs, "tokens": tokens, "tree": "/tree", "extra_env": [],
    "soak_runner": "/bench/run_soak_coldstart.py", "soak_runner_sha256": digest("soak runner"),
    "checkpoint": "/models/model.gguf", "checkpoint_sha256": digest("checkpoint"),
    "tokens_file": str(tokens_file), "rkllm_model": "/models/model.rkllm",
    "rkllm_runner": runner_kind, "max_temp_gap_c": 2, "accepted_pairs": [1],
    "pairs": [{
      "pair": 1, "temp_gap_c": gap,
      "onpu": {"temp_before_c": onpu_start, "temp_after_c": 75, "raw": onpu_raw},
      "rkllm": {"temp_before_c": rkllm_start, "temp_after_c": 76, "raw": rkllm_raw},
    }],
  }


def test_valid_report_checks_clocks_and_marks_quality_unknown(tmp_path):
  summary = VALIDATOR.validate_soak(make_report(tmp_path))

  assert summary["status"] == "PASS"
  assert summary["temperature_accepted_pairs"] == [1]
  assert summary["whole_distribution_clock_matched_pairs"] == [1]
  assert summary["rkllm_emitted_ids_captured"] is False
  assert summary["cross_engine_quality"] == "NOT_ASSESSED"
  assert summary["prompt_ids_verified_against_token_file"] is True


def test_greedy_runner_sampler_is_validated_separately(tmp_path):
  summary = VALIDATOR.validate_soak(make_report(tmp_path, runner_kind="greedy"))

  assert summary["status"] == "PASS"


def test_validates_multiple_pairs_against_one_prompt_and_source_epoch(tmp_path):
  report = make_report(tmp_path)
  second_pair = copy.deepcopy(report["pairs"][0])
  second_pair["pair"] = 2
  report["pairs"].append(second_pair)
  report["accepted_pairs"] = [1, 2]

  summary = VALIDATOR.validate_soak(report)

  assert summary["temperature_accepted_pairs"] == [1, 2]
  assert summary["whole_distribution_clock_matched_pairs"] == [1, 2]


@pytest.mark.parametrize(
  "mutate, message",
  [
    (lambda report: report["pairs"][0]["onpu"]["raw"]["trials"][2].pop("generated_ids"),
     "generated_ids must contain"),
    (lambda report: report["pairs"][0]["rkllm"]["raw"]["measured"][0].update(decode_steps=2),
     "implied output count"),
    (lambda report: report["pairs"][0]["onpu"]["raw"]["trials"][2]["clocks_after"].pop(VALIDATOR.ONPU_NPU),
     "NPU clock"),
    (lambda report: report["pairs"][0]["onpu"]["raw"]["source_sha256"].update(
      {"tinygrad/llm/model.py": "not-a-hash"}), "not a lowercase SHA-256"),
    (lambda report: report["pairs"][0]["rkllm"]["raw"]["sampling"].update(temperature=0.0),
     "sampling metadata disagrees"),
    (lambda report: report["pairs"][0]["rkllm"]["raw"].update(runner="/bin/rkllm_bench"),
     "executable path does not match"),
    (lambda report: report.update(rkllm_runner=[]), "unsupported rkllm_runner"),
    (lambda report: report["pairs"][0].update(pair=[]), "pair ID must be unique positive integer"),
    (lambda report: report["pairs"][0]["onpu"]["raw"].update(
      sampling=report["pairs"][0]["onpu"]["raw"]["sampling"] + "; temperature=1"),
     "oNPU sampling metadata"),
    (lambda report: report["accepted_pairs"].clear(), "disagrees with recomputed temperature"),
    (lambda report: report["pairs"][0]["rkllm"]["raw"].update(protocol=report["pairs"][0]["rkllm"]["raw"]
      ["protocol"].replace('"temperature":0.8', '"temperature":0.0')),
      "does not exactly match the structured sampler"),
  ],
)
def test_rejects_missing_or_conflicting_evidence(tmp_path, mutate, message):
  report = make_report(tmp_path)
  mutate(report)

  with pytest.raises(ValueError, match=message):
    VALIDATOR.validate_soak(report)


def test_clock_bucket_mismatch_is_reported_without_claiming_aggregate_comparability(tmp_path):
  report = make_report(tmp_path, onpu_npu=800_000_000, rkllm_npu=1_000_000_000)

  summary = VALIDATOR.validate_soak(report)

  assert summary["status"] == "PASS"
  assert summary["whole_distribution_clock_matched_pairs"] == []
  assert summary["pairs"][0]["shared_clock_buckets"] == {}


def test_temperature_gap_must_match_arm_temperatures_and_gate(tmp_path):
  report = make_report(tmp_path, gap=3)
  report["max_temp_gap_c"] = 2
  report["accepted_pairs"] = []
  report["pairs"][0]["rejected"] = "temp_gap"

  summary = VALIDATOR.validate_soak(report)

  assert summary["temperature_accepted_pairs"] == []


def test_temperature_gap_field_must_match_start_temperatures(tmp_path):
  report = make_report(tmp_path)
  report["pairs"][0]["temp_gap_c"] = 1

  with pytest.raises(ValueError, match="temp_gap_c disagrees"):
    VALIDATOR.validate_soak(report)


def test_captured_rkllm_ids_are_count_checked_but_not_called_quality_parity(tmp_path):
  report = make_report(tmp_path, rkllm_ids=True)
  summary = VALIDATOR.validate_soak(report)

  assert summary["rkllm_emitted_ids_captured"] is True
  assert summary["cross_engine_quality"] == "NOT_ASSESSED"

  report["pairs"][0]["rkllm"]["raw"]["measured"][0]["generated_ids"].pop()
  with pytest.raises(ValueError, match="generated_ids must contain"):
    VALIDATOR.validate_soak(report)


def test_rejects_changed_prompt_file_even_when_embedded_ids_are_unchanged(tmp_path):
  report = make_report(tmp_path)
  token_file = Path(report["tokens_file"])
  token_file.write_text(" ".join(str(token) for token in range(1, 129)) + "\n")

  with pytest.raises(ValueError, match="input_ids differ from tokens_file"):
    VALIDATOR.validate_soak(report)
