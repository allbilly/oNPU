"""Align and compare oNPU logits with llama.cpp --save-all-logits output.

The llama.cpp file contains quantized log-probabilities for only the latter half
of each context. This tool intentionally supports one context/chunk so the
oNPU dump and llama capture refer to the same causal window.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import struct
import sys
from pathlib import Path
from typing import Any
from zipfile import BadZipFile

import numpy as np

MAGIC = b"_logits_"


def _sha256(data: bytes) -> str:
  return hashlib.sha256(data).hexdigest()


def _file_sha256(path: Path) -> str:
  digest = hashlib.sha256()
  with path.open("rb") as f:
    for block in iter(lambda: f.read(1024 * 1024), b""):
      digest.update(block)
  return digest.hexdigest()


def _read_kld_header(data: bytes) -> tuple[int, int, int, list[int], int]:
  """Return n_ctx, vocab, chunks, token IDs, and the first serialized row."""
  if len(data) < 20 or data[:8] != MAGIC:
    raise ValueError("not a llama.cpp --save-all-logits file (missing _logits_ header)")
  n_ctx, vocab, chunks = struct.unpack_from("<iii", data, 8)
  if n_ctx < 4 or n_ctx % 2 or vocab <= 0 or chunks <= 0:
    raise ValueError(f"invalid KLD dimensions: n_ctx={n_ctx}, vocab={vocab}, chunks={chunks}")
  token_count = n_ctx * chunks
  token_end = 20 + 4 * token_count
  if len(data) < token_end:
    raise ValueError("truncated KLD token-ID table")
  token_ids = list(struct.unpack_from(f"<{token_count}i", data, 20))
  return n_ctx, vocab, chunks, token_ids, token_end


def export_tokens(kld_path: str | Path, output_path: str | Path) -> dict[str, Any]:
  data = Path(kld_path).read_bytes()
  n_ctx, vocab, chunks, token_ids, _ = _read_kld_header(data)
  if chunks != 1:
    raise ValueError(f"token export requires exactly one chunk; file has {chunks}")
  Path(output_path).write_text(" ".join(str(token) for token in token_ids) + "\n")
  return {"n_ctx": n_ctx, "vocab": vocab, "chunks": chunks, "tokens": len(token_ids),
          "tokens_sha256": _sha256(struct.pack(f"<{len(token_ids)}i", *token_ids))}


def _decode_kld(data: bytes) -> tuple[int, int, int, list[int], np.ndarray]:
  n_ctx, vocab, chunks, token_ids, row_start = _read_kld_header(data)
  if chunks != 1:
    raise ValueError(f"comparison requires exactly one chunk; file has {chunks}")
  rows = n_ctx - 1 - n_ctx // 2
  padded_vocab = 2 * ((vocab + 1) // 2)
  record_bytes = 8 + 2 * padded_vocab
  expected_size = row_start + rows * record_bytes
  if len(data) != expected_size:
    raise ValueError(f"KLD size mismatch: expected {expected_size} bytes, found {len(data)}")

  decoded = np.empty((rows, vocab), dtype=np.float64)
  for row in range(rows):
    offset = row_start + row * record_bytes
    scale, min_log_prob = struct.unpack_from("<ff", data, offset)
    if not math.isfinite(scale) or scale < 0 or not math.isfinite(min_log_prob):
      raise ValueError(f"invalid scale/minimum in KLD row {row}")
    codes = np.frombuffer(data, dtype="<u2", count=vocab, offset=offset + 8)
    decoded[row] = codes.astype(np.float64) * float(scale) + float(min_log_prob)
  return n_ctx, vocab, chunks, token_ids, decoded


def _logsumexp(rows: np.ndarray) -> np.ndarray:
  maxima = np.max(rows, axis=1, keepdims=True)
  return maxima + np.log(np.sum(np.exp(rows - maxima), axis=1, keepdims=True))


def compare_logits(kld_path: str | Path, onpu_capture_path: str | Path) -> dict[str, Any]:
  kld_bytes = Path(kld_path).read_bytes()
  n_ctx, vocab, _, llama_ids, llama_log_probs = _decode_kld(kld_bytes)
  onpu_path = Path(onpu_capture_path)
  try:
    if onpu_path.suffix == ".npz":
      with np.load(onpu_path, allow_pickle=False) as capture:
        onpu: dict[str, Any] = {
          "vocab": int(capture["vocab"]),
          "ntok": int(capture["ntok"]),
          "input_ids": capture["input_ids"].tolist(),
          "tokens_sha256": str(capture["tokens_sha256"].item()),
          "logits": capture["logits"],
        }
    elif onpu_path.suffix == ".json":
      with onpu_path.open() as f:
        onpu = json.load(f)
    else:
      raise ValueError("oNPU dump must be .npz or .json")
  except (BadZipFile, KeyError) as exc:
    raise ValueError(f"invalid oNPU NPZ capture: {exc}") from exc

  if onpu.get("vocab") != vocab:
    raise ValueError(f"vocabulary mismatch: llama={vocab}, oNPU={onpu.get('vocab')}")
  if onpu.get("ntok") != n_ctx:
    raise ValueError(f"context mismatch: llama={n_ctx}, oNPU={onpu.get('ntok')}")
  onpu_ids = onpu.get("input_ids")
  if not isinstance(onpu_ids, list) or any(type(token) is not int for token in onpu_ids):
    raise ValueError("oNPU dump lacks integer input_ids; regenerate it with onpu_logits_dump.py")
  if onpu_ids != llama_ids:
    raise ValueError("input token IDs differ between the llama.cpp and oNPU captures")

  logits = np.asarray(onpu.get("logits"), dtype=np.float64)
  if logits.size != n_ctx * vocab:
    raise ValueError(f"oNPU logit count mismatch: expected {n_ctx * vocab}, found {logits.size}")
  logits = logits.reshape(n_ctx, vocab)
  if not np.isfinite(logits).all():
    raise ValueError("oNPU logits contain NaN or infinity")

  first = n_ctx // 2
  rows = n_ctx - 1 - first
  onpu_window = logits[first:first + rows]
  onpu_log_probs = onpu_window - _logsumexp(onpu_window)
  onpu_centered = onpu_window - np.max(onpu_window, axis=1, keepdims=True)
  llama_centered = llama_log_probs - np.max(llama_log_probs, axis=1, keepdims=True)
  abs_delta = np.abs(onpu_centered - llama_centered)

  log_p = onpu_log_probs - _logsumexp(onpu_log_probs)
  log_q = llama_log_probs - _logsumexp(llama_log_probs)
  p = np.exp(log_p)
  kl_per_row = np.sum(p * (log_p - log_q), axis=1)
  top1_matches = np.argmax(onpu_window, axis=1) == np.argmax(llama_log_probs, axis=1)
  token_hash = _sha256(struct.pack(f"<{len(llama_ids)}i", *llama_ids))

  return {
    "format": "onpu-llama-logits-comparison-v1",
    "llama_kld": str(kld_path),
    "llama_kld_sha256": _sha256(kld_bytes),
    "onpu_capture": str(onpu_path),
    "onpu_capture_sha256": _file_sha256(onpu_path),
    "n_ctx": n_ctx,
    "vocab": vocab,
    "rows_compared": rows,
    "positions": [first, first + rows],
    "input_ids_match": True,
    "input_ids_sha256_le_i32": token_hash,
    "onpu_tokens_sha256": onpu.get("tokens_sha256"),
    "top1_matches": int(np.count_nonzero(top1_matches)),
    "top1_total": rows,
    "top1_agreement": float(np.mean(top1_matches)),
    "centered_logprob_abs_delta_mean": float(np.mean(abs_delta)),
    "centered_logprob_abs_delta_max": float(np.max(abs_delta)),
    "kl_onpu_to_llama_mean_nats": float(np.mean(kl_per_row)),
    "kl_onpu_to_llama_max_nats": float(np.max(kl_per_row)),
    "metric_note": "KL compares normalized oNPU softmax to the decoded, quantized llama log-probabilities.",
  }


def main() -> int:
  parser = argparse.ArgumentParser(description=__doc__)
  sub = parser.add_subparsers(dest="command", required=True)
  export_parser = sub.add_parser("export-tokens", help="extract the exact first context token IDs from KLD")
  export_parser.add_argument("llama_kld")
  export_parser.add_argument("tokens_out")
  compare_parser = sub.add_parser("compare", help="compare aligned oNPU and llama captures")
  compare_parser.add_argument("llama_kld")
  compare_parser.add_argument("onpu_capture", help="oNPU .npz capture (or legacy .json dump)")
  compare_parser.add_argument("--output", help="also write the report as JSON")
  args = parser.parse_args()

  try:
    if args.command == "export-tokens":
      result = export_tokens(args.llama_kld, args.tokens_out)
      result["tokens_out"] = args.tokens_out
    else:
      result = compare_logits(args.llama_kld, args.onpu_capture)
      if args.output:
        Path(args.output).write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps(result, indent=2))
  except (OSError, ValueError, json.JSONDecodeError) as exc:
    print(f"error: {exc}", file=sys.stderr)
    return 2
  return 0


if __name__ == "__main__":
  raise SystemExit(main())
