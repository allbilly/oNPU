import hashlib
import importlib.util
from pathlib import Path

import pytest


MODULE_PATH = Path(__file__).parents[1] / "scripts/bench/qualify_retime_report.py"
SPEC = importlib.util.spec_from_file_location("qualify_retime_report", MODULE_PATH)
QUALIFIER = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
SPEC.loader.exec_module(QUALIFIER)


def make_report(input_ids, runner):
    runner_hash = hashlib.sha256(runner.read_bytes()).hexdigest()
    return {
        "complete": True,
        "context": 512,
        "input_ids": input_ids,
        "warmups": 3,
        "runs": 5,
        "warmup_tokens": None,
        "sampling": "temperature=0; empty KV history each request",
        "source_sha256": {"extra/rockchip/benchmark_inference.py": runner_hash},
        "trials": [
            {"index": i, "warmup": i < 3, "prompt_tokens": len(input_ids)}
            for i in range(8)
        ],
    }


def test_qualify_marks_exact_uncached_trials(tmp_path):
    input_ids = list(range(128))
    runner = tmp_path / "benchmark_inference.py"
    runner.write_text("model._cached_tokens = []\n")
    report = make_report(input_ids, runner)

    qualified = QUALIFIER.qualify(report, input_ids, runner)

    assert qualified["qualification"]["status"] == "PASS"
    assert qualified["qualification"]["cache_state"].startswith("empty KV history")
    assert all(trial["cached_prefix_tokens"] == 0 for trial in qualified["trials"])


@pytest.mark.parametrize(
    "mutate, message",
    [
        (lambda report: report.update(input_ids=list(range(127))), "report input_ids differ"),
        (lambda report: report["trials"][3].update(prompt_tokens=127), "trial 3"),
        (lambda report: report.update(warmup_tokens=64), "partial-prompt warmups"),
        (lambda report: report.update(sampling="cache reused"), "empty KV history"),
    ],
)
def test_qualify_rejects_invalid_prompt_or_cache_state(tmp_path, mutate, message):
    input_ids = list(range(128))
    runner = tmp_path / "benchmark_inference.py"
    runner.write_text("model._cached_tokens = []\n")
    report = make_report(input_ids, runner)
    mutate(report)

    with pytest.raises(ValueError, match=message):
        QUALIFIER.qualify(report, input_ids, runner)


def test_qualify_rejects_wrong_input_file_length(tmp_path):
    input_ids = list(range(128))
    runner = tmp_path / "benchmark_inference.py"
    runner.write_text("model._cached_tokens = []\n")
    report = make_report(input_ids[:127], runner)

    with pytest.raises(ValueError, match="input file has 127 tokens"):
        QUALIFIER.qualify(report, input_ids[:127], runner)
