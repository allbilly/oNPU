#!/usr/bin/env python3
"""Pre-register the competitor-parity prompt set (task-29 continuation, 2026-11-10 19:20).

Run WITH /usr/bin/python3 (system python has `tokenizers`; the tinygrad venv does not):
  /usr/bin/python3 make_parity_prompts.py

Prompt set (all 128 tokens = the FP16 NPU prefill lever's qualified single-chunk geometry):
  p0_reference   the recorded MiniCPM3 reference prompt (sha 045dee77...)
  h1,h2,h3       the pre-registered held-out prompts (from verify/heldout/)
  r1,r2          realistic natural-text prompts: first 128 tokens of two disjoint spans of
                 /home/orangepi/vlm-bench/fix-context-wikitext2-test.txt (wikitext), tokenized
                 with the MiniCPM3 HF tokenizer.json from hf-minicpm3-openbmb-d6b14dda/.
Plus long-context INFORMATIONAL prompts (NOT part of the acceptance band, see PARITY_PROTOCOL.md):
  l1,l2          384-token prompts from the same two spans; scoring them needs the chunk-aware
                 teacher-forced scorer (deferred), because only the first 128-token chunk is the
                 FP16 NPU path and the rest falls back to the exact CPU attention.
Outputs: prompts/*.tokens + parity_prompts.json (source/tokenizer hashes + per-prompt sha256).
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path

from tokenizers import Tokenizer

ROOT = Path(__file__).resolve().parent.parent
PAR = Path(__file__).resolve().parent
PROMPTS = PAR / "prompts"
WIKITEXT = Path("/home/orangepi/vlm-bench/fix-context-wikitext2-test.txt")
TOKENIZER_JSON = Path("/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/"
                      "hf-minicpm3-openbmb-d6b14dda/tokenizer.json")
REF_PROMPT = Path("/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/"
                  "staged/w8a8-missing-domains-v1/minicpm3-4b.tokens")
HELDOUT = ROOT / "heldout"


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write_ids(path: Path, ids: list[int]) -> str:
    path.write_text(" ".join(str(i) for i in ids) + "\n")
    return sha(path)


def main() -> int:
    PROMPTS.mkdir(parents=True, exist_ok=True)
    tok = Tokenizer.from_file(str(TOKENIZER_JSON))
    raw = WIKITEXT.read_text(encoding="utf-8", errors="ignore")
    # two disjoint views of real text (different sections of the wikitext corpus)
    spans = {"r1": raw[0:8000], "r2": raw[20000:28000]}
    manifest = {"schema": "onpu.parity-prompts.v1", "purpose": "competitor-parity prompt set",
                "tokenizer_json": str(TOKENIZER_JSON), "tokenizer_sha256": sha(TOKENIZER_JSON),
                "wikitext": str(WIKITEXT), "wikitext_sha256": sha(WIKITEXT),
                "reference_prompt_source": str(REF_PROMPT), "reference_prompt_sha256": sha(REF_PROMPT),
                "note": "all primary prompts are exactly 128 tokens (single prefill chunk = the FP16 lever geometry); "
                        "generation length 128 tokens (long generation); l1/l2 are informational long-context "
                        "prompts whose scoring needs the deferred chunk-aware teacher-forced scorer",
                "primary": [], "informational": []}
    p0 = PROMPTS / "p0_reference.tokens"
    p0.write_text(REF_PROMPT.read_text())
    manifest["primary"].append({"name": "p0_reference", "path": str(p0), "sha256": sha(p0), "tokens": 128,
                                "kind": "benchmark reference prompt"})
    for name in ("h1_rotate64", "h2_reverse", "h3_shuffle_20261110"):
        src = HELDOUT / f"{name}.tokens"; dst = PROMPTS / f"{name}.tokens"
        dst.write_text(src.read_text())
        manifest["primary"].append({"name": name, "path": str(dst), "sha256": sha(dst), "tokens": 128,
                                    "kind": "pre-registered held-out prompt (derived)"})
    for name, text in spans.items():
        ids128 = [int(v) for v in tok.encode(text).ids][:128]
        if len(ids128) != 128:
            raise SystemExit(f"{name}: tokenizer produced {len(ids128)} tokens")
        p = PROMPTS / f"{name}_wikitext.tokens"
        manifest["primary"].append({"name": f"{name}_wikitext", "path": str(p),
                                    "sha256": write_ids(p, ids128), "tokens": 128,
                                    "kind": f"realistic natural text (wikitext span {name})"})
        ids384 = [int(v) for v in tok.encode(text).ids][:384]
        pL = PROMPTS / f"{name}_wikitext_384.tokens"
        manifest["informational"].append({"name": f"{name}_wikitext_384", "path": str(pL),
                                          "sha256": write_ids(pL, ids384), "tokens": 384,
                                          "kind": "long-context informational (NOT acceptance; needs multi-chunk scorer)",
                                          "blocked_on": "chunk-aware teacher-forced scorer (deferred)"})
    (PAR / "parity_prompts.json").write_text(json.dumps(manifest, indent=1))
    print(f"wrote {len(manifest['primary'])} primary + {len(manifest['informational'])} informational prompts")
    for e in manifest["primary"] + manifest["informational"]:
        print(f"  {e['name']:24s} tokens={e['tokens']:3d} sha256={e['sha256'][:16]}...")
    print(f"manifest: {PAR/'parity_prompts.json'} sha256 {sha(PAR/'parity_prompts.json')}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
