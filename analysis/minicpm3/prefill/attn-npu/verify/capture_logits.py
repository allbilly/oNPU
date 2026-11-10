#!/usr/bin/env python3
"""Capture per-step greedy logits + generated ids from a MiniCPM3 prefill+decode run.

Hardware run (Lead). This is the reference recording for the FP16 NPU-attention
quality gate: run it twice, once on the current (FP32 exact attention) tree and once
on the FP16-attention build, then compare with `quality_harness.py --logits`.

Mechanism: the tree installs `rockchip_greedy.greedy_argmax` as the greedy head before
argmax (rockchip.py configure). With JIT=0 that call runs eagerly, so patching the
module-level symbol lets us dump the exact logits the greedy decision was made from:
  * prefill call  -> logits (128, vocab) -> keep the LAST row (first generated token)
  * decode calls  -> logits (1, vocab)   -> one row per generated token
Result: logits.npy (steps, vocab) fp32 + ids.npy (steps,) int32 + run.json metadata.
JIT=0 costs extra prefill time (per-op executor instead of the replay); one capture run
is enough, and the numerics are unchanged by JIT/capture mode.

Usage (hardware, single-owner; copy the tree first if the Lead prefers):
  DEV=CPU JIT=1 python3 capture_logits.py --tree /home/orangepi/tg-exp-stream \
      --extra-env ONPU_MLA_FUSED_ATTN=1 ONPU_MLA_HEAD_BLOCK=4 \
      --checkpoint <gguf> --input <tokens> --tokens 64 --out /tmp/ref_fp32.npz
Flags default to the recorded MiniCPM3 recipe; pass --benchmark-flag/--extra-env to
match the build under test. Exit code 0 on success.
"""
from __future__ import annotations

import argparse
import json
import os
import sys
from pathlib import Path

import numpy as np

RECIPE = {
    "ONPU_MLA_CAUSAL_WORK": "1", "ONPU_MLA_FUSED_SOFTMAX": "1", "ONPU_CPU_MLA_PROJECTION_POOL": "1",
    "ONPU_SWIGLU_PREFILL_ROWS": "4", "ONPU_FFN_PACKED_UPLOAD": "1", "ONPU_INT8_NATURAL2304": "1",
    "ONPU_INT8_SDK_PREFILL": "0", "ONPU_NPU_DOMAINS": "3", "ONPU_NPU_DOMAIN_BYTES": "3221225472",
    "ONPU_CPU_TOKEN_INPUTS": "1", "ONPU_ZERO_PAD_VIEWS": "1", "ONPU_REPLAY_BORROW_OUTPUTS": "1",
    "ONPU_REPLAY_BORROW_BATCH": "1", "ONPU_REPLAY_NATIVE_FROM": "1", "ONPU_REPLAY_NATIVE_FROM_LARGE": "1",
    "ONPU_INT8_DECODE_NARROW_CBUF": "0", "ONPU_SWIGLU_K_SPLIT": "0", "ONPU_SHARED_HOST_POOL": "0",
    "DEV": "CPU", "HALF": "1", "CAPTURING": "1", "PARALLEL": "8", "JIT": "0",
}
BENCH_FLAGS = [
    "--device", "CPU", "--precision", "int8", "--prefill", "on", "--decode", "on",
    "--context", "512", "--chunk-size", "128", "--tile-columns", "24384",
    "--defer-weight-realization", "--file-backed-cpu-weights", "--share-projection-weights",
    "--fuse-projections", "--cpu-attention", "--native-replay", "--fused-ffn", "--fused-qkv",
    "--cpu-norm", "--split-down", "--cpu-pool", "--cpu-prefill-pool", "--cpu-fast-softmax",
    "--cache-cleaning", "--wake-helper", "--cpu-mla-weights", "--cpu-mla-attention",
    "--cpu-mla-projections", "--cpu-mla-pack-once", "--cpu-mla-decode-pool",
    "--trim-preparation-cache", "--fused-swiglu-ffn", "--fused-swiglu-decode", "--warmups", "1",
]


def _select_measured_rows(captured: list[np.ndarray], tokens: int) -> list[np.ndarray]:
  """Keep only the measured trial's rows.

  benchmark_inference runs `--warmups` warmup trials before the single measured trial and the
  greedy hook fires for every generate call in every trial, so with the required warmups>=1 the
  raw list holds warmup_rows + measured_rows (in trial order). The measured trial is the last
  one, hence the trailing `tokens` rows. (The earlier version saved the whole list and would
  have produced a (2*tokens, vocab) npz.)
  """
  if tokens <= 0 or not captured: return captured
  return captured[-tokens:] if len(captured) > tokens else captured


def _measured_ids(report: Path) -> np.ndarray | None:
  """Generated ids of the measured (non-warmup) trial, if the report already has trials."""
  if not report.is_file(): return None
  try:
    trials = json.loads(report.read_text()).get("trials", [])
    measured = [t for t in trials if not t.get("warmup", False)]
    pick = (measured or trials or [None])[-1]
    if pick is None or "generated_ids" not in pick: return None
    return np.asarray(pick["generated_ids"], dtype=np.int32)
  except Exception:
    return None


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--tree", required=True)
    ap.add_argument("--checkpoint", required=True)
    ap.add_argument("--input", required=True)
    ap.add_argument("--tokens", type=int, default=64)
    ap.add_argument("--runs", type=int, default=1)
    ap.add_argument("--out", required=True)
    ap.add_argument("--extra-env", action="append", default=[], metavar="K=V")
    ap.add_argument("--benchmark-flag", action="append", default=[],
                  help="extra benchmark CLI flag(s); for flags that take a value use the '=' form, "
                       "e.g. --benchmark-flag=--warmups --benchmark-flag=2 (argparse treats a bare '--opt' "
                       "as option, not value)")
    ap.add_argument("--report", default=None, help="benchmark report path (ids are read from it)")
    args = ap.parse_args()
    tree = Path(args.tree).resolve()
    out = Path(args.out)
    report = Path(args.report) if args.report else out.with_suffix(".report.json")
    for item in RECIPE.items():
        os.environ.setdefault(*item)
    for item in args.extra_env:
        k, _, v = item.partition("=")
        os.environ[k.strip()] = v.strip()
    os.environ["JIT"] = "0"          # eager execution so the greedy hook fires per call
    os.environ["PYTHONPATH"] = str(tree)
    os.environ["PYTHONDONTWRITEBYTECODE"] = "1"
    if not (tree / "extra/rockchip/benchmark_inference.py").is_file():
        print(f"ERROR: {tree} does not look like a benchmark tree", file=sys.stderr)
        return 2
    sys.path.insert(0, str(tree))
    import tinygrad.llm.kernels.rockchip_greedy as rg
    captured: list[np.ndarray] = []
    original = rg.greedy_argmax

    def hook(logits):
        arr = np.array(logits.numpy(), copy=True)
        captured.append(arr[-1].copy() if arr.ndim >= 2 else arr.copy())
        return original(logits)

    rg.greedy_argmax = hook
    # The tree imports the symbol inside configure(); patch any already-imported copies too.
    for mod_name in ("tinygrad.llm.kernels.rockchip", "extra.rockchip.benchmark_inference"):
        try:
            mod = __import__(mod_name, fromlist=["*"])
        except Exception:
            continue
        if hasattr(mod, "greedy_argmax"):
            setattr(mod, "greedy_argmax", hook)
    sys.argv = [sys.argv[0], "--checkpoint", args.checkpoint, "--input", args.input,
                "--tokens", str(args.tokens), "--runs", str(args.runs), "--report", str(report)] + BENCH_FLAGS + args.benchmark_flag
    from extra.rockchip import benchmark_inference as bi
    bi.main()
    if not captured:
        print("ERROR: no greedy logits captured (greedy path not taken or JIT still active)", file=sys.stderr)
        return 2
    rows = _select_measured_rows(captured, args.tokens)
    if len(rows) != args.tokens:
        print(f"WARNING: captured {len(captured)} greedy-logit rows, expected {args.tokens} "
              f"measured rows (warmup rows included?); saving {len(rows)}", file=sys.stderr)
    logits = np.stack(rows, axis=0).astype(np.float32)
    ids = _measured_ids(report)
    np.savez(out, logits=logits, ids=ids if ids is not None else np.zeros(0, dtype=np.int32))
    print(f"captured {len(captured)} raw rows, saved {logits.shape[0]} measured rows of vocab {logits.shape[1]} -> {out}")
    print(f"ids from report: {None if ids is None else ids.tolist()[:8]}...")
    return 0


if __name__ == "__main__":
    sys.exit(main())
