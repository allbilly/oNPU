import json
import struct
from pathlib import Path

import numpy as np
import pytest

from scripts.bench.compare_quality_logits import compare_logits, export_tokens


def _kld_bytes(logits: np.ndarray, tokens: list[int]) -> bytes:
    n_ctx, vocab = logits.shape
    first = n_ctx // 2
    count = n_ctx - 1 - first
    out = bytearray(b"_logits_")
    out.extend(struct.pack("<iii", n_ctx, vocab, 1))
    out.extend(struct.pack(f"<{n_ctx}i", *tokens))
    for row in logits[first:first + count]:
        maximum = np.float32(np.max(row))
        minimum = np.float32(max(np.min(row), float(maximum) - 16.0))
        shifted = np.asarray(row - maximum, dtype=np.float32)
        log_sum_exp = np.float32(np.log(np.sum(np.exp(shifted, dtype=np.float32), dtype=np.float64)))
        min_log_prob = np.float32(minimum - maximum - log_sum_exp)
        scale = np.float32((maximum - minimum) / np.float32(65535.0))
        if scale:
            codes = np.where(row > minimum, np.floor((row - minimum) / scale + 0.5), 0).astype("<u2")
        else:
            codes = np.zeros(vocab, dtype="<u2")
        out.extend(struct.pack("<ff", float(scale), float(min_log_prob)))
        out.extend(codes.tobytes())
        if vocab % 2:
            out.extend(b"\0\0")
    return bytes(out)


def _write_inputs(tmp_path: Path):
    rng = np.random.default_rng(7)
    logits = rng.normal(size=(6, 5)).astype(np.float32)
    tokens = [101, 102, 103, 104, 105, 106]
    kld = tmp_path / "capture.kld"
    kld.write_bytes(_kld_bytes(logits, tokens))
    onpu = tmp_path / "onpu.json"
    onpu.write_text(json.dumps({
        "vocab": 5, "ntok": 6, "input_ids": tokens, "tokens_sha256": "test",
        "logits": logits.reshape(-1).tolist(),
    }))
    return logits, tokens, kld, onpu


def test_compare_decodes_odd_vocab_and_only_aligned_tail(tmp_path):
    _, _, kld, onpu = _write_inputs(tmp_path)
    report = compare_logits(kld, onpu)

    assert report["input_ids_match"] is True
    assert report["rows_compared"] == 2
    assert report["positions"] == [3, 5]
    assert report["top1_total"] == 2
    assert report["centered_logprob_abs_delta_max"] < 0.001


def test_npz_capture_has_same_comparison_metrics_as_json(tmp_path):
    logits, tokens, kld, onpu_json = _write_inputs(tmp_path)
    onpu_npz = tmp_path / "onpu.npz"
    np.savez(onpu_npz, vocab=5, ntok=6, input_ids=np.asarray(tokens, dtype=np.int32),
             tokens_sha256="test", logits=logits.reshape(-1))

    json_report = compare_logits(kld, onpu_json)
    npz_report = compare_logits(kld, onpu_npz)

    assert npz_report["top1_matches"] == json_report["top1_matches"]
    assert npz_report["centered_logprob_abs_delta_mean"] == json_report["centered_logprob_abs_delta_mean"]


def test_token_mismatch_fails_closed(tmp_path):
    _, _, kld, onpu = _write_inputs(tmp_path)
    data = json.loads(onpu.read_text())
    data["input_ids"][0] += 1
    onpu.write_text(json.dumps(data))

    with pytest.raises(ValueError, match="input token IDs differ"):
        compare_logits(kld, onpu)


def test_export_tokens_round_trips_exact_kld_ids(tmp_path):
    _, tokens, kld, _ = _write_inputs(tmp_path)
    output = tmp_path / "window.tokens"

    result = export_tokens(kld, output)

    assert output.read_text().split() == [str(token) for token in tokens]
    assert result["tokens"] == len(tokens)


def test_truncated_or_trailing_kld_data_is_rejected(tmp_path):
    _, _, kld, onpu = _write_inputs(tmp_path)
    kld.write_bytes(kld.read_bytes() + b"\0")

    with pytest.raises(ValueError, match="KLD size mismatch"):
        compare_logits(kld, onpu)
