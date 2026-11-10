#!/usr/bin/env python3
"""Decode MiniCPM3 token ids to text for benchmark.md samples.

Run with /usr/bin/python3 (system python has `tokenizers`). Ids source may be a JSON list,
an RKLLM parity JSON (`ids`), a benchmark report (last non-warmup generated_ids), or .npy.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

from tokenizers import Tokenizer

DEFAULT_TOKENIZER = "/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/hf-minicpm3-openbmb-d6b14dda/tokenizer.json"


def load_ids(path: Path) -> list[int]:
    if path.suffix == ".npy":
        import numpy as np
        return [int(v) for v in np.load(path).reshape(-1)]
    text = path.read_text().strip()
    if text.startswith("[") or text.startswith("{"):
        data = json.loads(text)
        if isinstance(data, list):
            return [int(v) for v in data]
        if "trials" in data:
            trials = [t for t in data["trials"] if not t.get("warmup", False)] or data["trials"]
            return [int(v) for v in trials[-1]["generated_ids"]]
        for k in ("ids", "generated_ids", "token_ids"):
            if k in data:
                return [int(v) for v in data[k]]
        raise SystemExit(f"{path}: no ids")
    return [int(v) for v in text.split()]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--ids", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--tokenizer", default=DEFAULT_TOKENIZER)
    args = ap.parse_args()
    ids = load_ids(Path(args.ids))
    tok = Tokenizer.from_file(args.tokenizer)
    text = tok.decode(ids)
    Path(args.out).write_text(text)
    print(text[:400].replace("\n", "\\n"))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
