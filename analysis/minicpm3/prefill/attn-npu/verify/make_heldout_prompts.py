#!/usr/bin/env python3
"""Pre-register the three 128-token held-out prompts for the v2 quality gate (task-29 deliverable A).

Only ONE MiniCPM3-tokenised prompt exists in the benchmark staging area (the qualified
reference, 128 tokens). To keep held-out prompts reproducible and independent of any tuning,
they are defined as deterministic transformations of the reference token file:
  h1_rotate64   : tokens[64:] + tokens[:64]
  h2_reverse    : tokens[::-1]
  h3_shuffle    : numpy PCG64(seed=20261110) permutation of the 128 tokens
All outputs keep the same 128-token length required by the single-chunk FP16 prefill plan and
all ids stay inside the MiniCPM3 vocabulary. The manifest records source sha256, transform rule
and output sha256, so both arms are provably given identical files. Run once; the files and the
manifest are committed and must not be regenerated (sha256s are the pre-registration).

Usage: make_heldout_prompts.py [--source TOKENS] [--out verify/heldout]
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

import numpy as np

DEFAULT_SOURCE = Path("/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/"
                      "staged/w8a8-missing-domains-v1/minicpm3-4b.tokens")
MINICPM3_VOCAB = 73448


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write_tokens(path: Path, ids: list[int]) -> str:
    path.write_text(" ".join(str(i) for i in ids) + "\n")
    return sha256(path)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--source", default=str(DEFAULT_SOURCE))
    ap.add_argument("--out", default=str(Path(__file__).with_name("heldout")))
    args = ap.parse_args()
    src = Path(args.source)
    ids = [int(x) for x in src.read_text().split()]
    if len(ids) != 128:
        raise SystemExit(f"source prompt must be 128 tokens, got {len(ids)}")
    if max(ids) >= MINICPM3_VOCAB:
        raise SystemExit(f"source token id {max(ids)} outside MiniCPM3 vocab")
    out = Path(args.out); out.mkdir(parents=True, exist_ok=True)
    prompts = {
        "h1_rotate64": ids[64:] + ids[:64],
        "h2_reverse": ids[::-1],
        "h3_shuffle_20261110": [int(v) for v in np.random.default_rng(20261110).permutation(np.asarray(ids))],
    }
    manifest = {"source": str(src), "source_sha256": sha256(src), "tokens": len(ids),
                "purpose": "pre-registered held-out prompts for v2 gate Q3 (3x128 tokens)",
                "prompts": []}
    for name, toks in prompts.items():
        path = out / f"{name}.tokens"
        manifest["prompts"].append({"name": name, "path": str(path), "sha256": write_tokens(path, toks),
                                    "token_ids_sha256": hashlib.sha256(
                                        json.dumps(toks, separators=(",", ":")).encode()).hexdigest()})
        print(f"{name}: {path} sha256 {manifest['prompts'][-1]['sha256']}")
    (out / "heldout.json").write_text(json.dumps(manifest, indent=1))
    print(f"manifest: {out/'heldout.json'} sha256 {sha256(out/'heldout.json')}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
