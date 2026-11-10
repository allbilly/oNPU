#!/usr/bin/env python3
"""A1 checker for the v2.1 fix gate: per-stage attention error from the task-27 block dump.

Consumes the dump comparator JSON written by stream-diag's `compare_attn_dump.py` (pure
numpy/json, no ML imports) and applies the pre-registered A1 acceptance from
`FIX_GATE_v2_1_AMENDMENT.md`:

  * blocks 0, 1, 61 sampled (configurable); every sampled block must be `HEALTHY`,
  * per-block attention rel-rms = stages.ctx_npu_vs_ref_ctx.rms_ratio (== cross_block ctx_rms_ratio)
    must be inside the fp16-class band 2e-4 .. 3e-3 for the required blocks, <=1e-2 for all,
  * no per-head / per-row outlier: max per-head/per-row rms_ratio < 1e-2 and no 10x-median outlier,
  * no flags (CONTEXT:/PER-HEAD:/PER-ROW:/SOFTMAX-MASK:/ORIENTATION-LAYOUT:/missing/shape),
  * cross_block rationale must state the fp16-class healthy clause,
  * softmax exactness stages.prob_vs_exact_softmax_of_npu_scores.max_abs <= 1e-3 (reported).

Usage: a1_check.py --dir <DUMP_DIR> [--blocks 0,1,61] [--json-out <DIR>/a1_check.json]
Exit: 0 PASS, 1 FAIL, 2 INCOMPLETE/usage.
Per-head/row entries may be dicts {"head":h,"rms_ratio":v,"max_abs":m} (preferred) or the legacy
positional triples [index, rms_ratio, max_abs]; both are parsed.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

FP16_BAND = (2e-4, 3e-3)
ALL_BLOCK_MAX = 1e-2
PER_HEAD_ROW_MAX = 1e-2
OUTLIER_FACTOR = 10.0
SOFTMAX_MAX_ABS = 1e-3
FLAG_HARD = ("CONTEXT:", "PER-HEAD", "PER-ROW", "SOFTMAX", "MASK", "ORIENTATION", "LAYOUT", "missing", "shape")


def ratio_of(entry):
    if isinstance(entry, dict):
        return float(entry.get("rms_ratio", entry.get("ratio", float("nan"))))
    if isinstance(entry, (list, tuple)) and len(entry) >= 2:
        return float(entry[1])
    return float("nan")


def check_block(b) -> dict:
    stages = b.get("stages", {})
    ctx = stages.get("ctx_npu_vs_ref_ctx", {})
    ratio = float(ctx.get("rms_ratio", float("nan")))
    max_abs = float(ctx.get("max_abs", float("nan")))
    failures = []
    flags = list(b.get("flags", []))
    if flags:
        failures.append(f"block {b.get('block')}: flags {flags}")
    if b.get("verdict") != "HEALTHY":
        failures.append(f"block {b.get('block')}: verdict {b.get('verdict')}")
    if not (0.0 <= ratio < float("inf")):
        failures.append(f"block {b.get('block')}: missing/invalid ctx rms_ratio")
    elif ratio <= 0.0:
        failures.append(f"block {b.get('block')}: ctx rms_ratio == 0 (suspiciously exact: path bypassed?)")
    elif ratio > ALL_BLOCK_MAX:
        failures.append(f"block {b.get('block')}: ctx rms_ratio {ratio:.3e} > {ALL_BLOCK_MAX}")
    per_head = [ratio_of(e) for e in b.get("ctx_per_head", [])]
    per_row = [ratio_of(e) for e in b.get("ctx_per_row", [])]
    for name, vals in (("per-head", per_head), ("per-row", per_row)):
        vals = [v for v in vals if v == v]
        if vals:
            mx = max(vals)
            med = sorted(vals)[len(vals) // 2]
            if mx >= PER_HEAD_ROW_MAX:
                failures.append(f"block {b.get('block')}: {name} max rms_ratio {mx:.3e} >= {PER_HEAD_ROW_MAX}")
            if med > 0 and mx > OUTLIER_FACTOR * med:
                failures.append(f"block {b.get('block')}: {name} 10x-median outlier max={mx:.3e} median={med:.3e}")
    soft = stages.get("prob_vs_exact_softmax_of_npu_scores", {})
    soft_max = float(soft.get("max_abs", float("nan")))
    if not (soft_max == soft_max) or soft_max > SOFTMAX_MAX_ABS:
        failures.append(f"block {b.get('block')}: softmax exactness max_abs {soft_max} > {SOFTMAX_MAX_ABS}")
    per_stage = {k: float(v.get("rms_ratio", float("nan")))
                 for k, v in stages.items() if isinstance(v, dict) and "rms_ratio" in v}
    return {"block": b.get("block"), "verdict": b.get("verdict"), "flags": flags,
            "ctx_rms_ratio": ratio, "ctx_max_abs": max_abs,
            "ctx_per_head_max": max(per_head) if per_head else None,
            "ctx_per_row_max": max(per_row) if per_row else None,
            "softmax_exactness_max_abs": soft_max, "per_stage_rms_ratio": per_stage,
            "failures": failures}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", required=True, help="dump directory containing compare.json")
    ap.add_argument("--compare", default=None, help="compare JSON path (default <dir>/compare.json)")
    ap.add_argument("--blocks", default="0,1,61")
    ap.add_argument("--json-out", default=None)
    args = ap.parse_args()
    d = Path(args.dir)
    cmp_path = Path(args.compare) if args.compare else d / "compare.json"
    if not cmp_path.is_file():
        print(f"INCOMPLETE: {cmp_path} does not exist (run compare_attn_dump.py first)", file=sys.stderr)
        return 2
    report = json.loads(cmp_path.read_text())
    blocks = {int(b.get("block")): b for b in report.get("blocks", [])}
    required = [int(x) for x in args.blocks.split(",") if x.strip() != ""]
    results, failures, missing = [], [], []
    for n in required:
        if n not in blocks:
            missing.append(n); continue
        r = check_block(blocks[n]); results.append(r); failures.extend(r["failures"])
    # generic checks on every reported block (no per-head/row exemption)
    all_reported = [check_block(b) for b in report.get("blocks", [])]
    for r in all_reported:
        if r["block"] in required:
            continue
        if r["ctx_rms_ratio"] > ALL_BLOCK_MAX or r["verdict"] != "HEALTHY" or r["flags"]:
            failures.append(f"block {r['block']}: reported marker {r['verdict']} flags {r['flags']} rms_ratio {r['ctx_rms_ratio']:.3e} > {ALL_BLOCK_MAX}")
    rationale = " ".join(str(x) for x in report.get("cross_block", {}).get("rationale", []))
    if "floor" not in rationale and "fp16-class" not in rationale:
        failures.append("cross_block rationale lacks the fp16-class healthy clause")
    for n in required:
        rr = next((r for r in results if r["block"] == n), None)
        if rr and not (FP16_BAND[0] <= rr["ctx_rms_ratio"] <= FP16_BAND[1]):
            failures.append(f"block {n}: ctx rms_ratio {rr['ctx_rms_ratio']:.3e} outside fp16-class band {FP16_BAND}")
    verdict = "INCOMPLETE" if missing else ("FAIL" if failures else "PASS")
    out = {"verdict": verdict, "compare": str(cmp_path), "required_blocks": required,
           "missing_blocks": missing, "blocks": results, "failures": failures,
           "cross_block_verdict": report.get("cross_block", {}).get("verdict"),
           "contract": {"fp16_band": list(FP16_BAND), "all_block_max": ALL_BLOCK_MAX,
                        "per_head_row_max": PER_HEAD_ROW_MAX, "outlier_factor": OUTLIER_FACTOR,
                        "softmax_max_abs": SOFTMAX_MAX_ABS},
           "note": "A1 is one of A1-A7; acceptance also needs A2/A3/A4/A6/A7 (FIX_GATE_v2_1_AMENDMENT.md)"}
    print(json.dumps({k: v for k, v in out.items() if k != "blocks"}, indent=1))
    for r in results:
        print(f"block {r['block']}: verdict={r['verdict']} ctx_rms_ratio={r['ctx_rms_ratio']:.3e} "
              f"head_max={r['ctx_per_head_max']} row_max={r['ctx_per_row_max']} "
              f"softmax_max={r['softmax_exactness_max_abs']:.3e} failures={len(r['failures'])}")
    if args.json_out: Path(args.json_out).write_text(json.dumps(out, indent=1))
    return 0 if verdict == "PASS" else 1 if verdict == "FAIL" else 2


if __name__ == "__main__":
    sys.exit(main())
