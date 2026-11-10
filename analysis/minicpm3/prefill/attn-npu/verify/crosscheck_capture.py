#!/usr/bin/env python3
"""Cross-check the two logits-capture mechanisms on the SAME build.

Acceptance step (d) for the native (JIT-path) capture: a native `--logits-out` run and a
JIT=0 eager `capture_logits.py` run of the same build/flags/prompt must produce identical
last-token logits (max|d| == 0) and identical ids. If they match, the native capture is the
protocol of record (no JIT=0 slowdown); if not, this reports the mismatch shape/rows/max|d|
so stream-diag can locate the graph-variant difference.

CPU-only, reads the npz files produced by either capture path:
  native: <prefix>.trial<index>.npz   (stream-diag --logits-out; logits (64,vocab), ids)
  eager:  capture_logits.py --out X.npz (same keys; rows = tokens - 1 + prefill row)

Usage: crosscheck_capture.py native.trial0.npz eager.npz [--json-out report.json]
Exit 0 on exact match, 1 on mismatch.
"""
from __future__ import annotations

import json
import sys

import numpy as np


def load(path: str) -> tuple[np.ndarray, np.ndarray | None]:
    z = np.load(path)
    logits = np.asarray(z["logits"], dtype=np.float32)
    ids = np.asarray(z["ids"]) if "ids" in z.files else None
    return logits, ids


def main(argv: list[str]) -> int:
    if len(argv) < 3:
        print("usage: crosscheck_capture.py <native.npz> <eager.npz> [--json-out report.json]")
        return 2
    native_path, eager_path = argv[1], argv[2]
    json_out = None
    if "--json-out" in argv:
        json_out = argv[argv.index("--json-out") + 1]
    n_logits, n_ids = load(native_path)
    e_logits, e_ids = load(eager_path)
    report: dict = {"native": native_path, "eager": eager_path,
                    "native_shape": list(n_logits.shape), "eager_shape": list(e_logits.shape)}
    if n_logits.shape != e_logits.shape:
        report.update(verdict="FAIL", reason=f"shape mismatch {n_logits.shape} vs {e_logits.shape}")
        print(json.dumps(report, indent=1))
        if json_out:
            open(json_out, "w").write(json.dumps(report, indent=1))
        return 1
    delta = np.abs(n_logits - e_logits)
    per_row_max = delta.max(axis=1)
    row_max = float(per_row_max.max())
    ids_equal = bool(np.array_equal(n_ids, e_ids)) if n_ids is not None and e_ids is not None else None
    bad_rows = [int(i) for i in np.nonzero(per_row_max)[0]]
    report.update({"rows": int(n_logits.shape[0]), "vocab": int(n_logits.shape[1]),
                   "max_abs_delta": row_max,
                   "bit_identical": bool(row_max == 0.0),
                   "mismatched_rows": bad_rows[:16],
                   "mismatched_row_count": len(bad_rows),
                   "ids_identical": ids_equal,
                   "verdict": "PASS" if (row_max == 0.0 and ids_equal is not False) else "FAIL"})
    print(json.dumps(report, indent=1))
    if json_out:
        open(json_out, "w").write(json.dumps(report, indent=1))
    return 0 if report["verdict"] == "PASS" else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
