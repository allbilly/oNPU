#!/usr/bin/env python3
"""Normalize a capture npz made by the pre-cd25527 capture_logits.py (warmup rows included).

The in-flight reference arm was started with the previous capture_logits.py (sha 0d48850d...),
which with the required benchmark `--warmups 1` saved BOTH the warmup trial and the measured
trial: logits shape (2*tokens, vocab) and `ids` from trials[0] (the warmup trial). The fixed
script (sha a87ef7d9...) keeps only the measured trial. For an already-finished capture this
script performs the equivalent normalization WITHOUT rerunning hardware:

  * requires rows == 2*tokens and the two halves to be BIT-IDENTICAL (same build/prompt/kernels;
    if they differ, do NOT normalize - rerun the arm with a87ef7d9..., rc 2);
  * writes logits = last `tokens` rows, ids = the measured (non-warmup) trial's ids from the
    benchmark report if available, else keeps the npz ids if their length matches;
  * prints the sha256 of the input and normalized npz for the capture log.

Usage: normalize_capture.py --npz ref_fp32.npz --report ref.report.json [--tokens 64] [--out ref_fp32.norm.npz]
Exit: 0 normalized, 2 halves differ (rerun needed), 1 usage/format error.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import sys
from pathlib import Path

import numpy as np


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def measured_ids(report: Path, tokens: int) -> np.ndarray | None:
    if not report.is_file():
        return None
    try:
        trials = json.loads(report.read_text()).get("trials", [])
    except Exception:
        return None
    measured = [t for t in trials if not t.get("warmup", False)] or trials
    for trial in reversed(measured):
        ids = np.asarray(trial.get("generated_ids", []), dtype=np.int32)
        if ids.size == tokens:
            return ids
    return None


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--npz", required=True)
    ap.add_argument("--report", required=True)
    ap.add_argument("--tokens", type=int, default=64)
    ap.add_argument("--out", default=None)
    args = ap.parse_args()
    src = Path(args.npz)
    out = Path(args.out) if args.out else src.with_name(src.stem + ".normalized.npz")
    if not src.is_file():
        print(f"ERROR: {src} does not exist", file=sys.stderr)
        return 1
    z = np.load(src)
    logits = np.asarray(z["logits"], dtype=np.float32)
    ids = np.asarray(z["ids"]) if "ids" in z.files else None
    if logits.ndim != 2:
        print(f"ERROR: logits has shape {logits.shape}; expected (rows, vocab)", file=sys.stderr)
        return 1
    if logits.shape[0] == args.tokens:
        print(f"already normalized ({logits.shape[0]} rows == tokens); nothing to do")
        print(f"input sha256 {sha256(src)}")
        return 0
    if logits.shape[0] != 2 * args.tokens:
        print(f"ERROR: expected {args.tokens} or {2*args.tokens} rows, got {logits.shape[0]}",
              file=sys.stderr)
        return 1
    warm, meas = logits[: args.tokens], logits[args.tokens:]
    if warm.view(np.uint32).tobytes() != meas.view(np.uint32).tobytes():
        diff = int(np.count_nonzero(warm.view(np.uint32) != meas.view(np.uint32)))
        maxd = float(np.max(np.abs(warm - meas)))
        print(f"FAIL: warmup and measured halves differ ({diff} elements, max|d| {maxd}); "
              "do NOT normalize - rerun the arm with capture_logits.py a87ef7d9...", file=sys.stderr)
        return 2
    new_ids = measured_ids(Path(args.report), args.tokens)
    if new_ids is None:
        new_ids = ids if ids is not None and ids.size == args.tokens else np.zeros(0, dtype=np.int32)
    np.savez(out, logits=meas.copy(), ids=np.asarray(new_ids, dtype=np.int64))
    print(f"input  sha256 {sha256(src)}  shape {logits.shape}")
    print(f"normalized sha256 {sha256(out)}  shape ({args.tokens}, {logits.shape[1]}) -> {out}")
    print(f"halves bit-identical; ids from measured trial: {new_ids[:8].tolist()}...")
    return 0


if __name__ == "__main__":
    sys.exit(main())
