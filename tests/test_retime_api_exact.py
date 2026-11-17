import copy
import json
import subprocess

import pytest

import scripts.bench.retime_api_exact as retime
from scripts.bench.retime_api_exact import (
  H5_BACKEND,
  H5_LABEL_COUNTS,
  H5_NATIVE_JITS,
  benchmark_payload,
  h5_status_evidence,
  validate_h5_status,
  validate_results,
  validate_timing,
)


def qualified_h5_status():
  native = {
    jit: {
      "native_runs": 1,
      **H5_LABEL_COUNTS[jit],
      "projection_pool_calls": 124,
      "projection_pool_address": 4096,
    }
    for jit in H5_NATIVE_JITS
  }
  return {
    "state": "ready",
    "backend_path": H5_BACKEND,
    "selected_profile": "ROCKCHIP",
    "actual_device": "CPU+ROCKCHIP",
    "context": 512,
    "placement": {"mla_native_execution": native},
  }


def test_retime_benchmark_payload_disables_cache_and_random_prefix():
  assert benchmark_payload("fixed prompt", 64, 3) == {
    "prompt": "fixed prompt", "max_tokens": 64, "repeats": 3,
    "cache_prompt": False, "trial_prefix": False,
  }


def test_exact_uncached_trials_pass_qualification():
  results = [
    {"prompt_tokens": 128, "cached_tokens": 0},
    {"prompt_tokens": 128, "cached_tokens": 0},
    {"prompt_tokens": 128, "cached_tokens": 0},
  ]
  assert validate_results(results, 128) == []


def test_any_prompt_or_cache_mismatch_fails_qualification():
  results = [
    {"prompt_tokens": 127, "cached_tokens": 0},
    {"prompt_tokens": 128, "cached_tokens": 3},
    {"prompt_tokens": 128, "cached_tokens": 0},
  ]
  assert validate_results(results, 128) == [
    "trial 1: prompt_tokens=127, expected 128",
    "trial 2: cached_tokens=3, expected 0",
  ]


def test_empty_benchmark_result_fails_qualification():
  assert validate_results([], 128) == ["benchmark returned no measured results"]


def test_missing_timing_metric_fails_qualification():
  assert validate_timing([{"ttft_ms": 100.0, "decode_tps": 5.0, "prefill_tps": None}]) == [
    "trial 1: missing finite prefill_tps",
  ]


def test_h5_backend_and_warmed_mla_census_pass():
  runtime = qualified_h5_status()

  assert validate_h5_status(runtime) == []
  assert h5_status_evidence(runtime)["mla_native_execution"] == runtime["placement"]["mla_native_execution"]


@pytest.mark.parametrize(("mutate", "message"), [
  (lambda runtime: runtime.update(backend_path="/home/orangepi/tg-decode-all"), "backend_path="),
  (lambda runtime: runtime.update(state="loading"), "runtime state="),
  (lambda runtime: runtime.update(selected_profile="CPU"), "selected_profile="),
  (lambda runtime: runtime.update(actual_device="CPU"), "actual_device="),
  (lambda runtime: runtime.update(context=1024), "context="),
  (lambda runtime: runtime["placement"].pop("mla_native_execution"), "mla_native_execution is missing"),
  (lambda runtime: runtime["placement"]["mla_native_execution"]["prefill_jit"].update(native_runs=0),
   "native_runs=0"),
  (lambda runtime: runtime["placement"]["mla_native_execution"]["prefill_jit"].update(
    **{"CPU:rockchip_cpu_mla_projection": 123}), "CPU:rockchip_cpu_mla_projection=123"),
  (lambda runtime: runtime["placement"]["mla_native_execution"]["rollout_jit"].update(
    projection_pool_calls=123), "projection_pool_calls=123"),
  (lambda runtime: runtime["placement"]["mla_native_execution"]["greedy_prefill_jit"].update(
    projection_pool_address=0), "projection pool address"),
  (lambda runtime: runtime["placement"]["mla_native_execution"].pop("greedy_rollout_jit"),
   "missing one or more"),
])
def test_h5_gate_rejects_backend_or_census_drift(mutate, message):
  runtime = copy.deepcopy(qualified_h5_status())
  mutate(runtime)

  assert any(message in error for error in validate_h5_status(runtime))


def test_h5_gate_rejects_non_object_runtime_status():
  assert validate_h5_status(None) == ["runtime status is not an object"]


def test_h5_gate_failure_writes_diagnostic_before_any_benchmark(monkeypatch, tmp_path):
  checkpoint = tmp_path / "model.gguf"
  checkpoint.write_bytes(b"fixture")
  outdir = tmp_path / "report"
  requests = []

  def fake_request(url, data=None, timeout=1200):
    requests.append(url)
    if url.endswith("/api/models/import"):
      return {"id": "fixture", "architecture": "minicpm3", "quantization": "Q8_0"}
    return {}

  bad_status = qualified_h5_status()
  bad_status["backend_path"] = "/home/orangepi/tg-decode-all"
  monkeypatch.setattr(retime, "req", fake_request)
  monkeypatch.setattr(retime, "wait_ready", lambda _base: bad_status)
  monkeypatch.setattr(retime.sys, "argv", [
    "retime_api_exact.py", str(checkpoint), str(outdir), "--require-h5-minicpm3",
  ])

  assert retime.main() == 1
  assert not any("/api/benchmarks" in url for url in requests)
  [diagnostic] = outdir.glob("qualification-failed-*.json")
  report = json.loads(diagnostic.read_text())
  assert report["h5_gate"]["status"] == "INVALID"
  assert "backend_path=" in report["errors"][0]


def test_h5_gate_evidence_survives_later_calibration_failure(monkeypatch, tmp_path):
  checkpoint = tmp_path / "model.gguf"
  checkpoint.write_bytes(b"fixture")
  prompt_file = tmp_path / "prompt.txt"
  prompt_file.write_text("fixed prompt")
  outdir = tmp_path / "report"
  benchmark_requests = []

  def fake_request(url, data=None, timeout=1200):
    if url.endswith("/api/models/import"):
      return {"id": "fixture", "architecture": "minicpm3", "quantization": "Q8_0"}
    if url.endswith("/api/benchmarks"):
      benchmark_requests.append(url)
      return {"id": "job"}
    return {}

  monkeypatch.setattr(retime, "req", fake_request)
  monkeypatch.setattr(retime, "wait_ready", lambda _base: qualified_h5_status())
  monkeypatch.setattr(retime, "wait_job", lambda *_args: {
    "state": "failed", "error": "fixture failure", "results": [],
  })
  monkeypatch.setattr(retime, "git_source_identity", lambda _path: {
    "path": H5_BACKEND, "commit": "a" * 40, "snapshot_sha256": "b" * 64,
  })
  monkeypatch.setattr(retime.sys, "argv", [
    "retime_api_exact.py", str(checkpoint), str(outdir), "--require-h5-minicpm3",
    "--prompt-file", str(prompt_file),
  ])

  assert retime.main() == 1
  assert benchmark_requests
  [diagnostic] = outdir.glob("qualification-failed-*.json")
  report = json.loads(diagnostic.read_text())
  assert report["h5_gate"]["status"] == "PASS"
  assert report["h5_gate"]["evidence"]["backend_path"] == H5_BACKEND
  assert report["h5_gate"]["backend_source"]["snapshot_sha256"] == "b" * 64
  assert len(report["runner_sha256"]) == 64


def test_git_source_identity_covers_commit_diff_and_untracked_content(monkeypatch, tmp_path):
  untracked = tmp_path / "new_source.py"
  untracked.write_text("first")

  def fake_run(command, **kwargs):
    args = command[3:]
    if args == ["rev-parse", "--show-toplevel"]:
      stdout = str(tmp_path)
    elif args == ["rev-parse", "HEAD"]:
      stdout = "a" * 40
    elif args == ["status", "--porcelain=v1", "-z", "--untracked-files=all"]:
      stdout = b" M tracked.py\0?? new_source.py\0"
    elif args == ["diff", "--binary", "HEAD"]:
      stdout = b"tracked diff"
    elif args == ["ls-files", "--others", "--exclude-standard", "-z"]:
      stdout = b"new_source.py\0"
    else:
      raise AssertionError(f"unexpected git command: {args}")
    return subprocess.CompletedProcess(command, 0, stdout=stdout, stderr="")

  monkeypatch.setattr(retime.subprocess, "run", fake_run)
  first = retime.git_source_identity(tmp_path)
  untracked.write_text("second")
  second = retime.git_source_identity(tmp_path)

  assert first["commit"] == "a" * 40
  assert first["status_entries"] == [" M tracked.py", "?? new_source.py"]
  assert first["tracked_diff_sha256"] == second["tracked_diff_sha256"]
  assert first["untracked_files"][0]["sha256"] != second["untracked_files"][0]["sha256"]
  assert first["snapshot_sha256"] != second["snapshot_sha256"]


def test_success_report_retains_h5_status_and_runner_provenance(monkeypatch, tmp_path):
  checkpoint = tmp_path / "model.gguf"
  checkpoint.write_bytes(b"fixture")
  prompt_file = tmp_path / "prompt.txt"
  prompt_file.write_text("fixed prompt")
  outdir = tmp_path / "report"
  job_ids = []

  def fake_request(url, data=None, timeout=1200):
    if url.endswith("/api/models/import"):
      return {"id": "fixture", "architecture": "minicpm3", "quantization": "Q8_0"}
    if url.endswith("/api/benchmarks"):
      job_id = f"job-{len(job_ids) + 1}"
      job_ids.append(job_id)
      return {"id": job_id}
    return {}

  def fake_wait_job(_base, job_id):
    if job_id == "job-1":
      return {"id": job_id, "state": "complete", "results": [{"prompt_tokens": 128, "cached_tokens": 0}]}
    return {
      "id": job_id,
      "state": "complete",
      "completed": 3,
      "results": [
        {"prompt_tokens": 128, "cached_tokens": 0, "ttft_ms": 100.0 + index,
         "decode_tps": 5.0, "prefill_tps": 1280.0, "completion_tokens": 64,
         "device": "CPU+ROCKCHIP"}
        for index in range(3)
      ],
    }

  monkeypatch.setattr(retime, "req", fake_request)
  monkeypatch.setattr(retime, "wait_ready", lambda _base: qualified_h5_status())
  monkeypatch.setattr(retime, "wait_job", fake_wait_job)
  monkeypatch.setattr(retime, "git_source_identity", lambda _path: {
    "path": H5_BACKEND, "commit": "a" * 40, "snapshot_sha256": "b" * 64,
  })
  monkeypatch.setattr(retime.sys, "argv", [
    "retime_api_exact.py", str(checkpoint), str(outdir), "--require-h5-minicpm3",
    "--prompt-file", str(prompt_file),
  ])

  assert retime.main() == 0
  report = json.loads((outdir / "api_report.json").read_text())
  assert report["provenance"]["h5_gate"]["status"] == "PASS"
  assert report["provenance"]["h5_gate"]["evidence"]["backend_path"] == H5_BACKEND
  assert report["provenance"]["h5_gate"]["backend_source"]["snapshot_sha256"] == "b" * 64
  assert len(report["provenance"]["runner_sha256"]) == 64
