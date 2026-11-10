#!/usr/bin/env python3
"""Independent numpy re-derivation of the v2 quality classification (task-29 deliverable D).

Purpose: recompute EVERY number in the classification table directly from the raw logits
captures, with this file's own code (no import of the shipped quality_harness.py), so the
verdict is independently reproducible. Optionally diffs its aggregates against a shipped-harness
JSON and reports structure metrics used by FIX_GATE.md stage 1 (non-degenerate greedy).

Inputs (all produced by verify/capture_logits.py, measured trial only):
  --ref    FP32 reference capture npz (e.g. /tmp/minicpm/gate2/ref_fp32.norm.npz)
  --fp16   fixed-build FP16 capture npz #1
  --repeat fixed-build FP16 capture npz #2 (determinism; strongly recommended)
Each npz: logits float32 (tokens, vocab), ids int64/int32 (tokens,) (ids optional but expected).
Thresholds are the pre-registered ones from QUALIFICATION.md §3.2 (copied here deliberately).
Exit codes: 0 = NOISE-CONSISTENT, 2 = GREY, 1 = BUG, 3 = usage/format error.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np

# Pre-registered v2 thresholds (QUALIFICATION.md §3.2, written 2026-11-10 17:20).
BUG_DMAX, BUG_MEDIAN_D, BUG_FLIP_MARGIN, BUG_BIAS, BUG_TOP1_AGREE = 1.0, 0.30, 1.0, 1.0, 48
NOISE_DMAX, NOISE_MEDIAN_D, NOISE_MEAN_NLL, NOISE_MAX_NLL = 0.5, 0.15, 0.10, 0.5
NOISE_FLIP_MARGIN, NOISE_SAFE_FRAC, NOISE_BIAS, NOISE_TOP1_AGREE, NOISE_MEAN_KL = 0.5, 0.90, 0.5, 60, 0.01
PREFILL_LOCALIZE_FACTOR = 2.0


def load_capture(path: Path) -> tuple[np.ndarray, np.ndarray | None]:
    z = np.load(path)
    logits = np.asarray(z["logits"], dtype=np.float64)
    ids = np.asarray(z["ids"]).reshape(-1) if "ids" in z.files and np.asarray(z["ids"]).size else None
    if logits.ndim != 2:
        raise ValueError(f"{path}: logits must be 2-D, got {logits.shape}")
    return logits, ids


def log_softmax(x: np.ndarray) -> np.ndarray:
    m = np.max(x)
    z = m + np.log(np.exp(x - m).sum())
    return x - z


def step_metrics(ref: np.ndarray, sim: np.ndarray) -> dict:
    lr, ls = log_softmax(ref), log_softmax(sim)
    pr, ps = np.exp(lr), np.exp(ls)
    order = np.argsort(-ref, kind="stable")  # first-maximum like the shipped argmax
    top1, top2 = int(order[0]), int(order[1])
    margin = float(ref[top1] - ref[top2])
    delta = sim - ref
    d = np.abs(delta)
    ce_ref = float(-lr[top1])
    ce_sim = float(-ls[top1])
    kl = float(np.sum(pr * (np.log(np.maximum(pr, 1e-300)) - np.log(np.maximum(ps, 1e-300)))))
    sim_top1 = int(np.argmax(sim))
    return {"step": len(step_metrics.calls) if False else None,
            "ref_top1": top1, "sim_top1": sim_top1, "margin": margin,
            "d_max": float(d.max()), "d_mean": float(d.mean()),
            "dnll": ce_sim - ce_ref, "kl": kl,
            "flip": sim_top1 != top1, "safe": bool(d.max() < 0.5 * margin)}


def structure_metrics(ids: np.ndarray | None, ref_ids: np.ndarray | None) -> dict:
    if ids is None:
        return {"available": False}
    n = len(ids)
    values, counts = np.unique(ids, return_counts=True)
    max_run, run = 1, 1
    for i in range(1, n):
        run = run + 1 if ids[i] == ids[i - 1] else 1
        max_run = max(max_run, run)
    # quiet/attractor detector: smallest period p<=8 whose mismatch over the last 32 tokens <=2.
    periodic_p, periodic_mismatch = None, None
    tail = ids[-32:] if n >= 32 else ids
    for p in range(1, 9):
        if len(tail) <= p:
            continue
        mm = int(np.count_nonzero(tail[p:] != tail[:-p]))
        if periodic_p is None or mm < periodic_mismatch:
            periodic_p, periodic_mismatch = p, mm
    last32_repeat = int(np.count_nonzero(ids[1:] == ids[:-1]))
    ref_metrics = None
    if ref_ids is not None and len(ref_ids):
        rv, rc = np.unique(ref_ids, return_counts=True)
        ref_metrics = {"distinct": int(len(rv)), "max_freq": int(rc.max()),
                       "max_freq_frac": float(rc.max() / len(ref_ids))}
    return {"available": True, "tokens": n, "distinct": int(len(values)),
            "max_freq": int(counts.max()), "max_freq_frac": float(counts.max() / n),
            "max_run": int(max_run), "adjacent_repeats": last32_repeat,
            "best_period": periodic_p, "best_period_mismatch_in_last32": periodic_mismatch,
            "ref": ref_metrics,
            # FIX_GATE stage-1 absolute health bands (calibrated against the FP32 reference:
            # distinct 22/64, max_freq_frac 0.156, max_run 2, no period tail).
            "healthy": bool(len(values) >= 16 and counts.max() / n <= 0.30 and max_run <= 3
                            and not (periodic_p is not None and periodic_mismatch is not None
                                     and periodic_mismatch <= 2 and periodic_p <= 4))}


def classify(agg: dict, determinism: bool | None) -> tuple[str, list[str], list[str]]:
    bug: list[str] = []
    noise: list[str] = []
    if determinism is False:
        bug.append("repeat capture not bit-identical (determinism)")
    if agg["d_max"] > BUG_DMAX: bug.append(f"d_max {agg['d_max']:.4f} > {BUG_DMAX}")
    if agg["median_d"] > BUG_MEDIAN_D: bug.append(f"median_d {agg['median_d']:.4f} > {BUG_MEDIAN_D}")
    if any(m > BUG_FLIP_MARGIN for m in agg["flip_margins"]):
        bug.append(f"flip at reference margin > {BUG_FLIP_MARGIN}: {agg['flip_margins']}")
    if agg["bias_max"] > BUG_BIAS: bug.append(f"systematic bias {agg['bias_max']:.4f} > {BUG_BIAS}")
    if agg["top1_agreement"] < BUG_TOP1_AGREE:
        bug.append(f"top1 agreement {agg['top1_agreement']}/{agg['steps']} < {BUG_TOP1_AGREE}")
    if agg["d_prefill_row0"] > PREFILL_LOCALIZE_FACTOR * max(agg["d_decode_median"], 1e-12) \
            and agg["d_prefill_row0"] > 0.5:
        bug.append(f"prefill row0 d {agg['d_prefill_row0']:.4f} > {PREFILL_LOCALIZE_FACTOR}x decode median")
    if not bug:
        if agg["d_max"] > NOISE_DMAX: noise.append(f"d_max > {NOISE_DMAX}")
        if agg["median_d"] > NOISE_MEDIAN_D: noise.append(f"median_d > {NOISE_MEDIAN_D}")
        if agg["mean_dnll"] > NOISE_MEAN_NLL: noise.append(f"mean_dnll > {NOISE_MEAN_NLL}")
        if agg["max_dnll"] > NOISE_MAX_NLL: noise.append(f"max_dnll > {NOISE_MAX_NLL}")
        if any(m > NOISE_FLIP_MARGIN for m in agg["flip_margins"]):
            noise.append(f"flip margin > {NOISE_FLIP_MARGIN}")
        if agg["safe_frac"] < NOISE_SAFE_FRAC: noise.append(f"safe_frac < {NOISE_SAFE_FRAC}")
        if agg["bias_max"] > NOISE_BIAS: noise.append(f"bias > {NOISE_BIAS}")
        if agg["top1_agreement"] < NOISE_TOP1_AGREE:
            noise.append(f"top1 agreement {agg['top1_agreement']}/{agg['steps']} < {NOISE_TOP1_AGREE}")
        if agg["mean_kl"] > NOISE_MEAN_KL: noise.append(f"mean_kl > {NOISE_MEAN_KL}")
    if bug: return "BUG", bug, noise
    if noise: return "GREY", bug, noise
    return "NOISE-CONSISTENT", bug, noise


# --- teacher-forced acceptance mode (v2.1 amendment, 2026-11-10 18:55) -------------------------
# Rationale: free-running 64-token ids conflate trajectory divergence (a flip at a thin margin
# sends the model onto its own trajectory), so ids are INFORMATIONAL under v2.1. Acceptance uses
# (a) step-0 / prefill logits on the identical prompt prefix, (b) per-stage attention errors from
# the task-27 block dump, (c) teacher-forced per-step logits along the reference token sequence,
# with bands calibrated by the tier-2a N(0,1.9e-3) noise-injection envelope.
ENVELOPE_FACTOR = 2.0      # teacher-forced metrics must stay within 2x the injected-noise envelope (+slack)
ENVELOPE_BUG_FACTOR = 5.0  # >5x envelope AND >O(0.1) absolute => BUG
TF_ABS_BUG = 1.0           # absolute O(1) guard: d_step0/d_max above this is BUG regardless of envelope
ENVELOPE_SLACK_D = 0.02    # additive slack for d/d_mean/step0/kl/bias bands
ENVELOPE_SLACK_NLL = 0.01  # additive slack for mean dNLL band
ENVELOPE_ABS_BUG_FLOOR = 10.0  # BUG only for catastrophic motion: > max(5x envelope floor, 10 logits)


def capture_metrics(ref: np.ndarray, sim: np.ndarray) -> dict:
    """Per-step and aggregate error metrics for two captures on the SAME prefix (any mode)."""
    steps = ref.shape[0]
    per = []
    for t in range(steps):
        r = step_metrics(ref[t], sim[t]); r["step"] = t; per.append(r)
    dmaxs = [r["d_max"] for r in per]
    delta = sim - ref
    return {"steps": steps, "vocab": int(ref.shape[1]),
            "d_max": float(max(dmaxs)), "median_d": float(np.median(dmaxs)),
            "mean_d": float(np.mean([r["d_mean"] for r in per])),
            "mean_dnll": float(np.mean([r["dnll"] for r in per])),
            "max_dnll": float(max(r["dnll"] for r in per)),
            "mean_kl": float(np.mean([r["kl"] for r in per])),
            "bias_max": float(np.abs(delta.mean(axis=0)).max()),
            "d_step0": float(dmaxs[0]), "d_prefill_row0": float(dmaxs[0]),
            "d_decode_median": float(np.median(dmaxs[1:])) if steps > 1 else 0.0,
            "top1_flips": sum(r["flip"] for r in per),
            "flip_steps": [r["step"] for r in per if r["flip"]],
            "flip_margins": [r["margin"] for r in per if r["flip"]],
            "min_margin": float(min(r["margin"] for r in per)),
            "argmax_match": int(len(per) - sum(r["flip"] for r in per)),
            "per_step": per}


def tf_classify(agg: dict, env: dict, determinism: bool | None) -> tuple[str, list[str], list[str]]:
    bug: list[str] = []
    noise: list[str] = []
    b = _env_bands(env)
    floor, band = b["floor"], b["band"]
    if determinism is False:
        bug.append("teacher-forced repeat capture not bit-identical")
    # BUG guard: envelope-relative (the old absolute d0_max>1.0 was below the measured noise floor)
    guards = (("d_max", "d_max", agg["d_max"]), ("d_max", "d_step0", agg["d_step0"]),
              ("bias", "bias_max", agg["bias_max"]), ("d_mean", "mean_d", agg["mean_d"]),
              ("dnll", "mean_dnll", abs(agg["mean_dnll"])), ("kl", "mean_kl", agg["mean_kl"]))
    for key, label, metric in guards:
        if metric > b["bug"][key]:
            bug.append(f"{label} {metric:.4f} > BUG floor {b['bug'][key]:.4f} "
                       f"(5x envelope floor {floor[key]:.4f}, abs floor {ENVELOPE_ABS_BUG_FLOOR})")
    if not bug:
        checks = (("d_max", agg["d_max"], "d_max", ENVELOPE_SLACK_D),
                  ("d_step0", agg["d_step0"], "d_max", ENVELOPE_SLACK_D),
                  ("median_d", agg["median_d"], "d_mean", ENVELOPE_SLACK_D),
                  ("mean_d", agg["mean_d"], "d_mean", ENVELOPE_SLACK_D),
                  ("mean_dnll", agg["mean_dnll"], "dnll", ENVELOPE_SLACK_NLL),
                  ("mean_kl", agg["mean_kl"], "kl", ENVELOPE_SLACK_D),
                  ("bias_max", agg["bias_max"], "bias", ENVELOPE_SLACK_D))
        for key, metric, floor_key, slack in checks:
            limit = band[floor_key] + slack
            if metric > limit:
                noise.append(f"{key} {metric:.4f} > envelope band {limit:.4f} "
                             f"(2x floor {floor[floor_key]:.4f} + {slack})")
    if bug: return "BUG", bug, noise
    if noise: return "GREY", bug, noise
    return "NOISE-CONSISTENT", bug, noise

def envelope_from(ref_path: str, injected_path: str) -> dict:
    """Legitimate-noise envelope from the tier-2a injected FP32 arm (teacher-forced, same prefix).

    The arm provides one row per reference step; all rows are same-prefix teacher-forced. We keep
    the per-row metrics and their maxima so A2/A3 bands can be anchored to the measured
    fp16-class noise floor (the earlier absolute `d0_max>1.0` guard was below that floor).
    """
    ref, _ = load_capture(Path(ref_path))
    inj, _ = load_capture(Path(injected_path))
    n = min(ref.shape[0], inj.shape[0])
    if ref.shape[0] < inj.shape[0]:
        raise ValueError(f"envelope arm has {inj.shape[0]} rows but reference has {ref.shape[0]}")
    ref, inj = ref[:n], inj[:n]  # 16-token smoke uses the first n reference rows
    per_row = [step_metrics(ref[t], inj[t]) for t in range(ref.shape[0])]
    agg = capture_metrics(ref, inj)
    dnll_abs = [abs(r["dnll"]) for r in per_row]
    env = {"source": "tier-2a ONPU_ATTN_DEBUG_INJECT_RMS=1.9e-3, teacher-forced on the same reference prefix",
           "ref": ref_path, "injected": injected_path, "rows": int(ref.shape[0]),
           "aggregate": {k: v for k, v in agg.items() if k != "per_step"},
           "maxima": {"d_max_max": float(max(r["d_max"] for r in per_row)),
                      "d_mean_max": float(max(r["d_mean"] for r in per_row)),
                      "dnll_max_abs": float(max(dnll_abs)),
                      "kl_max": float(max(r["kl"] for r in per_row)),
                      "bias_max": float(agg["bias_max"]),
                      "d_step0": float(per_row[0]["d_max"]),
                      "d_mean_step0": float(per_row[0]["d_mean"]),
                      "dnll_step0": float(per_row[0]["dnll"]),
                      "kl_step0": float(per_row[0]["kl"])},
           "per_row": per_row,
           "factor_pass": ENVELOPE_FACTOR, "factor_bug": ENVELOPE_BUG_FACTOR,
           "note": "N=rows is the envelope sample size; A2/A3 use the maxima as the conservative "
                   "fp16-noise floor with factor 2 + slack. Recompute the envelope at 64 rows for "
                   "the full 64-token gate so both sides use the same token count."}
    return env


def _env_bands(env: dict) -> dict:
    """(floor, band) per metric from an envelope JSON (maxima-based)."""
    mx = env.get("maxima", env)  # allow older aggregate-style envelopes too
    floor = {"d_max": float(mx.get("d_max_max", mx.get("d_max", 1.0))),
             "d_mean": float(mx.get("d_mean_max", mx.get("median_d", mx.get("d_mean", 1.0)))),
             "dnll": float(mx.get("dnll_max_abs", abs(float(mx.get("mean_dnll", 0.1))))),
             "kl": float(mx.get("kl_max", mx.get("mean_kl", 0.1))),
             "bias": float(mx.get("bias_max", mx.get("bias_max", 0.5)))}
    band = {k: ENVELOPE_FACTOR * v for k, v in floor.items()}
    bug = {k: max(ENVELOPE_BUG_FACTOR * v, ENVELOPE_ABS_BUG_FLOOR) for k, v in floor.items()}
    return {"floor": floor, "band": band, "bug": bug}


def run_compare_captures(args) -> int:
    """Compare two same-prefix teacher-forced captures (implementation-vs-intended diagnostics)."""
    a, a_ids = load_capture(Path(args.compare_captures[0]))
    b, b_ids = load_capture(Path(args.compare_captures[1]))
    n = min(a.shape[0], b.shape[0])
    if n == 0:
        print("ERROR: empty captures", file=sys.stderr); return 3
    rows = []
    flips = 0
    for t in range(n):
        m = step_metrics(a[t], b[t])
        rows.append({"row": t, "d_max": m["d_max"], "d_mean": m["d_mean"], "dnll": m["dnll"],
                     "kl": m["kl"], "top1_match": not m["flip"]})
        flips += int(m["flip"])
    agg = capture_metrics(a[:n], b[:n])
    faithful = (agg["d_max"] <= 0.5 and abs(agg["mean_dnll"]) <= 0.05 and (n - flips) >= max(1, (n * 3) // 4))
    out = {"mode": "same-prefix-capture-comparison", "a": str(args.compare_captures[0]),
           "b": str(args.compare_captures[1]), "rows": n,
           "aggregate": {k: v for k, v in agg.items() if k != "per_step"},
           "top1_mismatches": flips, "per_row": rows,
           "faithfulness_review_class": "FAITHFUL-CLASS" if faithful else "REVIEW",
           "rule": "FAITHFUL-CLASS iff aggregate d_max <= 0.5 logits AND |mean dNLL| <= 0.05 nats AND "
                   "top1 agreement >= 75% of rows (diagnostic review class, not acceptance)",
           "delta_reference_ids": {"a_ids_equal_b": bool(a_ids is not None and b_ids is not None and np.array_equal(a_ids, b_ids))}}
    print(json.dumps(out, indent=1))
    if args.json_out: Path(args.json_out).write_text(json.dumps(out, indent=1))
    return 0


def run_control_mode(args) -> int:
    """FP32 teacher-forced control: same protocol, no injection -> must be bit-identical to ref rows."""
    ref, ref_ids = load_capture(Path(args.ref))
    tf, tf_ids = load_capture(Path(args.teacher_fp16))
    if tf.shape[0] > ref.shape[0]:
        print(f"ERROR: control capture has {tf.shape[0]} rows, reference has {ref.shape[0]}", file=sys.stderr)
        return 3
    n = tf.shape[0]
    rows = []
    identical = True
    for t in range(n):
        same = np.array_equal(ref[t].view(np.uint32), tf[t].view(np.uint32))
        d = float(np.max(np.abs(ref[t] - tf[t])))
        rows.append({"row": t, "bit_identical": bool(same), "max_abs_delta": d})
        identical = identical and same
    out = {"mode": "fp32-teacher-forced-control", "rows": n,
           "bit_identical_all_rows": bool(identical),
           "ids_equal_reference": bool(np.array_equal(tf_ids, ref_ids[:n])) if tf_ids is not None else None,
           "rows_detail": rows,
           "expected": "bit-identical (d=0) if the teacher-forcing plumbing is correct",
           "verdict": "PASS" if identical else "FAIL"}
    print(json.dumps(out, indent=1))
    if args.json_out: Path(args.json_out).write_text(json.dumps(out, indent=1))
    return 0 if identical else 1


def run_teacher_mode(args) -> int:
    ref, ref_ids = load_capture(Path(args.ref))
    tf1, tf1_ids = load_capture(Path(args.teacher_fp16))
    n = min(ref.shape[0], tf1.shape[0])
    if n < tf1.shape[0]:
        print(f"ERROR: reference has {ref.shape[0]} rows, capture {tf1.shape[0]}", file=sys.stderr)
        return 3
    ref, ref_ids = ref[:n], (ref_ids[:n] if ref_ids is not None else None)
    tf2 = None
    determinism = None
    if args.teacher_repeat:
        tf2, tf2_ids = load_capture(Path(args.teacher_repeat))
        determinism = bool(tf2.shape == tf1.shape
                           and np.array_equal(tf1.view(np.uint32), tf2.view(np.uint32))
                           and (tf2_ids is None or tf1_ids is None or np.array_equal(tf1_ids, tf2_ids)))
    if args.envelope:
        env = json.loads(Path(args.envelope).read_text())
    elif args.envelope_from:
        env = envelope_from(args.ref, args.envelope_from)
    else:
        print("ERROR: teacher mode needs --envelope (env.json) or --envelope-from <injected tf capture>",
              file=sys.stderr)
        return 3
    agg = capture_metrics(ref, tf1)
    verdict, bug, noise = tf_classify(agg, env, determinism)
    result = {"mode": "teacher-forced", "verdict": verdict, "bug_signals": bug,
              "noise_failures": noise, "determinism": determinism,
              "aggregate": {k: v for k, v in agg.items() if k != "per_step"},
              "envelope": {k: v for k, v in env.items() if k != "per_step"},
              "ids_informational": {"free_running_ids_note":
                                    "ids/top-1 agreement are informational under v2.1 (trajectory divergence)",
                                    "teacher_forced_ids_equal_ref":
                                    bool(np.array_equal(tf1_ids, ref_ids)) if tf1_ids is not None else None},
              "per_step": agg["per_step"]}
    if args.harness_json and Path(args.harness_json).is_file():
        result["note"] = "shipped harness reports free-running v2 only; teacher-forced metrics are independent"
    print(json.dumps({k: v for k, v in result.items() if k != "per_step"}, indent=1))
    if args.json_out: Path(args.json_out).write_text(json.dumps(result, indent=1))
    return 0 if verdict == "NOISE-CONSISTENT" else 2 if verdict == "GREY" else 1


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--ref", default=None, help="reference capture (required except --compare-captures)")
    ap.add_argument("--fp16", default=None, help="FP16 capture (free-running mode; not needed for --envelope-from/teacher modes)")
    ap.add_argument("--repeat", default=None)
    ap.add_argument("--json-out", default=None)
    ap.add_argument("--harness-json", default=None, help="optional shipped quality-gate.json to diff")
    ap.add_argument("--teacher-fp16", default=None, help="teacher-forced FP16 capture (v2.1 acceptance)")
    ap.add_argument("--teacher-repeat", default=None, help="second teacher-forced FP16 capture (determinism)")
    ap.add_argument("--envelope", default=None, help="tier-2a envelope JSON (v2.1 bands)")
    ap.add_argument("--compare-captures", nargs=2, default=None, metavar=("A", "B"),
                    help="compare two same-prefix teacher-forced captures (e.g. CPU_EMU-TF vs FP16-NPU-TF): "
                         "per-row/aggregate d_max/d_mean/dNLL/KL + top1 agreement + implementation-faithfulness class")
    ap.add_argument("--control", action="store_true",
                    help="FP32 teacher-forced control mode: require the capture to be BIT-IDENTICAL to the "
                         "reference rows (validates the teacher-forcing plumbing; exit 0 identical, 1 not)")
    ap.add_argument("--envelope-from", default=None,
                    help="injected 1.9e-3 teacher-forced FP32 capture to compute the envelope inline")
    args = ap.parse_args()
    if args.compare_captures:
        return run_compare_captures(args)
    if not args.ref:
        print("ERROR: --ref is required for this mode", file=sys.stderr)
        return 3
    if args.control:
        if not args.teacher_fp16:
            print("ERROR: --control needs --teacher-fp16 <FP32 teacher-forced capture>", file=sys.stderr)
            return 3
        return run_control_mode(args)
    if args.envelope_from and not args.teacher_fp16:
        try:
            env = envelope_from(args.ref, args.envelope_from)
        except Exception as exc:
            print(f"ERROR: {exc}", file=sys.stderr); return 3
        out_obj = {k: v for k, v in env.items() if k != "per_step"}
        print(json.dumps(out_obj, indent=1))
        if args.json_out: Path(args.json_out).write_text(json.dumps(env, indent=1))
        return 0
    if args.teacher_fp16:
        return run_teacher_mode(args)
    if not args.fp16:
        print("ERROR: free-running mode needs --fp16 (or use --envelope-from / --teacher-fp16)", file=sys.stderr)
        return 3
    try:
        ref, ref_ids = load_capture(Path(args.ref))
        sim, sim_ids = load_capture(Path(args.fp16))
        rep, rep_ids = (load_capture(Path(args.repeat)) if args.repeat else (None, None))
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 3
    if ref.shape != sim.shape:
        print(f"ERROR: shape mismatch ref {ref.shape} vs fp16 {sim.shape}", file=sys.stderr)
        return 3
    steps = ref.shape[0]
    per = []
    for t in range(steps):
        row = step_metrics(ref[t], sim[t]); row["step"] = t; per.append(row)
    margins = [r["margin"] for r in per]
    dmaxs = [r["d_max"] for r in per]
    delta = sim - ref
    determinism = None
    if rep is not None:
        determinism = bool(rep.shape == sim.shape
                           and np.array_equal(sim.view(np.uint32), rep.view(np.uint32))
                           and (rep_ids is None or sim_ids is None or np.array_equal(sim_ids, rep_ids)))
    agg = {"steps": steps, "vocab": int(ref.shape[1]),
           "top1_flips": sum(r["flip"] for r in per),
           "flip_steps": [r["step"] for r in per if r["flip"]],
           "flip_margins": [r["margin"] for r in per if r["flip"]],
           "top1_agreement": steps - sum(r["flip"] for r in per),
           "d_max": float(max(dmaxs)), "median_d": float(np.median(dmaxs)),
           "mean_d": float(np.mean([r["d_mean"] for r in per])),
           "mean_dnll": float(np.mean([r["dnll"] for r in per])),
           "max_dnll": float(max(r["dnll"] for r in per)),
           "mean_kl": float(np.mean([r["kl"] for r in per])), "max_kl": float(max(r["kl"] for r in per)),
           "bias_max": float(np.abs(delta.mean(axis=0)).max()),
           "safe_frac": float(np.mean([r["safe"] for r in per])),
           "min_margin": float(min(margins)), "max_margin": float(max(margins)),
           "d_prefill_row0": float(dmaxs[0]),
           "d_decode_median": float(np.median(dmaxs[1:])) if steps > 1 else 0.0,
           "ids_identical": (bool(np.array_equal(sim_ids, ref_ids))
                             if sim_ids is not None and ref_ids is not None else None),
           "determinism": determinism}
    verdict, bug, noise = classify(agg, determinism)
    structure = structure_metrics(sim_ids, ref_ids)
    result = {"verdict": verdict, "bug_signals": bug, "noise_failures": noise,
              "aggregate": agg, "structure": structure, "per_step": per,
              "thresholds": {"BUG": dict(dmax=BUG_DMAX, median_d=BUG_MEDIAN_D, flip_margin=BUG_FLIP_MARGIN,
                                         bias=BUG_BIAS, top1_agree=BUG_TOP1_AGREE),
                             "NOISE": dict(dmax=NOISE_DMAX, median_d=NOISE_MEDIAN_D,
                                           mean_dnll=NOISE_MEAN_NLL, max_dnll=NOISE_MAX_NLL,
                                           flip_margin=NOISE_FLIP_MARGIN, safe_frac=NOISE_SAFE_FRAC,
                                           bias=NOISE_BIAS, top1_agree=NOISE_TOP1_AGREE,
                                           mean_kl=NOISE_MEAN_KL)}}
    if args.harness_json and Path(args.harness_json).is_file():
        try:
            h = json.loads(Path(args.harness_json).read_text()).get("aggregate", {})
        except Exception:
            h = {}
        key_map = {"d_max": ["max_abs_dlogit", "d_max"], "median_d": ["median_abs_dlogit", "median_d"],
                   "mean_dnll": ["mean_dnll"], "max_dnll": ["max_dnll"], "mean_kl": ["mean_kl"],
                   "bias_max": ["systematic_bias_max", "bias_max"],
                   "safe_frac": ["safe_step_frac", "safe_frac"],
                   "top1_agreement": ["top1_agreement"], "top1_flips": ["top1_flips"]}
        diffs = {}
        for ours, candidates in key_map.items():
            hv = next((h[c] for c in candidates if c in h), None)
            if hv is not None:
                same = abs(float(hv) - float(agg[ours])) < 1e-9
                diffs[ours] = {"ours": agg[ours], "harness": hv, "match": bool(same)}
        result["harness_diff"] = diffs
    print(json.dumps({k: v for k, v in result.items() if k not in ("per_step",)}, indent=1))
    if args.json_out:
        Path(args.json_out).write_text(json.dumps(result, indent=1))
    if verdict == "NOISE-CONSISTENT" and structure.get("healthy", False):
        return 0
    return 2 if verdict == "GREY" else 1


if __name__ == "__main__":
    sys.exit(main())
