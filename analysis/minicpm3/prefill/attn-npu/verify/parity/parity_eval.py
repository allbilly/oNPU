#!/usr/bin/env python3
"""Competitor-parity scoring/acceptance for oNPU-fp16 vs local RKLLM W8A8 (task-29 continuation).

Pre-registered protocol: PARITY_PROTOCOL.md. No hardware here; consumes captures/artifacts.

Modes
 score   : given a prompt, one engine's greedy continuation ids, and the FP32 reference
           teacher-forced capture for that continuation, compute the per-token NLL of the
           continuation under the FP32 reference model (+ repeat/structure diagnostics).
 compare : given two score JSONs for the same prompt (oNPU vs RKLLM), compute the paired
           per-token ΔNLL, its mean, a paired-bootstrap 95% CI, and the pre-registered band
           verdict (|mean ΔNLL| <= 0.05 nats and the 95% CI within [-0.05, +0.05]).
           With --pairs a manifest of {name,a,b} entries is processed and aggregated.

Ids input may be: JSON list, benchmark report JSON (last non-warmup trial generated_ids),
RKLLM parity JSON (`ids`), .npy, or whitespace text. Capture: npz with logits (rows, vocab)
and ids (forced continuation ids) from `capture_logits.py --teacher-force`.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import sys
from pathlib import Path

import numpy as np

BAND_NATS = 0.05
N_BOOT = 10000
BOOT_SEED = 20261110


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def load_ids(path: Path) -> list[int]:
    if path.suffix == ".npy":
        return [int(v) for v in np.load(path).reshape(-1)]
    text = path.read_text()
    stripped = text.strip()
    if stripped.startswith("[") or stripped.startswith("{"):
        data = json.loads(stripped)
        if isinstance(data, list):
            return [int(v) for v in data]
        if "trials" in data:  # benchmark report
            trials = [t for t in data["trials"] if not t.get("warmup", False)] or data["trials"]
            return [int(v) for v in trials[-1]["generated_ids"]]
        for key in ("ids", "generated_ids", "token_ids"):
            if key in data:
                return [int(v) for v in data[key]]
        raise SystemExit(f"{path}: no ids found in JSON keys {list(data)}")
    return [int(v) for v in stripped.split()]


def log_softmax(x: np.ndarray) -> np.ndarray:
    m = np.max(x)
    return x - (m + np.log(np.exp(x - m).sum()))


def structure_metrics(ids: np.ndarray) -> dict:
    n = len(ids)
    values, counts = np.unique(ids, return_counts=True)
    max_run, run = 1, 1
    for i in range(1, n):
        run = run + 1 if ids[i] == ids[i - 1] else 1
        max_run = max(max_run, run)
    tail = ids[-64:] if n >= 64 else ids
    best = None
    for p in range(1, 9):
        if len(tail) <= p:
            continue
        mm = int(np.count_nonzero(tail[p:] != tail[:-p]))
        if best is None or mm < best["mismatches"]:
            best = {"period": p, "mismatches": mm, "window": len(tail)}
    return {"tokens": n, "distinct": int(len(values)),
            "max_freq": int(counts.max()), "max_freq_frac": float(counts.max() / n),
            "max_run": int(max_run), "best_small_period": best}


def score(args) -> int:
    ids = np.asarray(load_ids(Path(args.ids)), dtype=np.int64)
    z = np.load(args.capture)
    logits = np.asarray(z["logits"], dtype=np.float64)
    cap_ids = np.asarray(z["ids"]).reshape(-1) if "ids" in z.files and np.asarray(z["ids"]).size else None
    if logits.shape[0] != len(ids):
        print(f"ERROR: capture has {logits.shape[0]} rows but ids has {len(ids)}", file=sys.stderr)
        return 3
    if cap_ids is not None and not np.array_equal(cap_ids, ids):
        print("WARNING: capture forced ids differ from the engine ids; scoring the engine ids anyway",
              file=sys.stderr)
    nll = []
    for k in range(len(ids)):
        ls = log_softmax(logits[k])
        target = int(ids[k])
        if not (0 <= target < ls.shape[0]) or not np.isfinite(logits[k]).all():
            print(f"ERROR: invalid target/finite check at row {k}", file=sys.stderr)
            return 3
        nll.append(float(-ls[target]))
    nll = np.asarray(nll, dtype=np.float64)
    prompt_ids = [int(v) for v in Path(args.prompt).read_text().split()]
    out = {"schema": "onpu.parity-score.v1", "mode": "score", "engine": args.engine,
           "prompt": str(args.prompt), "prompt_sha256": sha(Path(args.prompt)),
           "prompt_tokens": len(prompt_ids),
           "ids_source": str(args.ids), "ids_sha256": sha(Path(args.ids)),
           "capture": str(args.capture), "capture_sha256": sha(Path(args.capture)),
           "n_tokens": int(len(ids)), "ids": [int(v) for v in ids],
           "nll": {"mean": float(nll.mean()), "median": float(np.median(nll)),
                   "min": float(nll.min()), "max": float(nll.max()),
                   "stdev": float(nll.std(ddof=1)) if len(nll) > 1 else 0.0,
                   "perplexity": float(np.exp(nll.mean()))},
           "per_token_nll": [float(v) for v in nll],
           "structure": structure_metrics(ids)}
    Path(args.out).write_text(json.dumps(out, indent=1))
    print(json.dumps({k: out[k] for k in ("engine", "prompt", "n_tokens", "nll")} | {"structure": out["structure"]}, indent=1))
    return 0


def compare_one(a: dict, b: dict, n_boot: int, seed: int, band: float) -> dict:
    da = np.asarray(a["per_token_nll"], dtype=np.float64)
    db = np.asarray(b["per_token_nll"], dtype=np.float64)
    if len(da) != len(db):
        raise SystemExit(f"token count mismatch {len(da)} vs {len(db)}")
    delta = da - db
    rng = np.random.default_rng(seed)
    idx = rng.integers(0, len(delta), size=(n_boot, len(delta)))
    boot = delta[idx].mean(axis=1)
    lo, hi = np.percentile(boot, [2.5, 97.5])
    mean = float(delta.mean())
    finite = bool(np.isfinite(da).all() and np.isfinite(db).all())
    verdict = "PASS" if (finite and abs(mean) <= band and lo >= -band and hi <= band) else "FAIL"
    return {"engine_a": a.get("engine"), "engine_b": b.get("engine"),
            "n_tokens": int(len(delta)), "mean_nll_a": float(da.mean()), "mean_nll_b": float(db.mean()),
            "ppl_a": float(np.exp(da.mean())), "ppl_b": float(np.exp(db.mean())),
            "mean_delta_a_minus_b": mean, "boot_ci95": [float(lo), float(hi)],
            "band_nats": band, "verdict": verdict,
            "structure_a": a.get("structure"), "structure_b": b.get("structure")}


def compare(args) -> int:
    band = args.band
    if args.pairs:
        spec = json.loads(Path(args.pairs).read_text())
        entries = spec if isinstance(spec, list) else spec.get("pairs", [])
        rows, all_deltas = [], []
        for e in entries:
            a = json.loads(Path(e["a"]).read_text()); b = json.loads(Path(e["b"]).read_text())
            r = compare_one(a, b, args.n_boot, args.seed, band); r["name"] = e.get("name")
            all_deltas.extend((np.asarray(a["per_token_nll"]) - np.asarray(b["per_token_nll"])).tolist())
            rows.append(r)
        all_d = np.asarray(all_deltas)
        rng = np.random.default_rng(args.seed)
        boot = all_d[rng.integers(0, len(all_d), size=(args.n_boot, len(all_d)))].mean(axis=1)
        lo, hi = np.percentile(boot, [2.5, 97.5])
        overall = {"mean_delta": float(all_d.mean()), "boot_ci95": [float(lo), float(hi)],
                   "n_tokens": int(len(all_d)),
                   "verdict": "PASS" if (len(rows) > 0 and all(r["verdict"] == "PASS" for r in rows)
                                         and abs(all_d.mean()) <= band and lo >= -band and hi <= band) else "FAIL"}
        out = {"schema": "onpu.parity-report.v1", "mode": "compare", "band_nats": band,
               "n_boot": args.n_boot, "seed": args.seed, "pairs": rows, "overall": overall}
        Path(args.out).write_text(json.dumps(out, indent=1))
        print(json.dumps({"overall": overall,
                          "pairs": [{k: r[k] for k in ("name", "mean_delta_a_minus_b", "boot_ci95", "verdict")} for r in rows]}, indent=1))
        return 0 if overall["verdict"] == "PASS" else 1
    a = json.loads(Path(args.a).read_text()); b = json.loads(Path(args.b).read_text())
    r = compare_one(a, b, args.n_boot, args.seed, band)
    Path(args.out).write_text(json.dumps(r, indent=1))
    print(json.dumps(r, indent=1))
    return 0 if r["verdict"] == "PASS" else 1


def main() -> int:
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="mode", required=True)
    s = sub.add_parser("score")
    s.add_argument("--ids", required=True); s.add_argument("--capture", required=True)
    s.add_argument("--prompt", required=True); s.add_argument("--engine", required=True)
    s.add_argument("--out", required=True)
    c = sub.add_parser("compare")
    c.add_argument("--a", default=None); c.add_argument("--b", default=None)
    c.add_argument("--pairs", default=None, help="JSON list of {name,a,b} score files (aggregate mode)")
    c.add_argument("--out", required=True)
    c.add_argument("--band", type=float, default=BAND_NATS)
    c.add_argument("--n-boot", type=int, default=N_BOOT)
    c.add_argument("--seed", type=int, default=BOOT_SEED)
    args = ap.parse_args()
    return score(args) if args.mode == "score" else compare(args)


if __name__ == "__main__":
    sys.exit(main())
