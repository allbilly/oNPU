#!/usr/bin/env python3
"""Same-GGUF held-out PPL diagnostic through the model's forward path.

This is the first quality gate: tokenize a held-out text slice with the GGUF
tokenizer, run the model's own `target_forward` (all-position logits), compute
NLL/PPL, and compare with llama.cpp `llama-perplexity` on the same slice.

Scope: base Q8 forward. It does not yet apply the shipping INT8 repack; record
`quality_qualified: false` until that path is covered. Tolerances are supplied
on the command line and recorded before the result is read.

Two reference-fidelity guards, both required for a valid comparison:

* `--unk-placeholder` rewrites literal `<unk>` markers in the slice. The oNPU
  tokenizer treats `<unk>` as a special token (one id 0), while
  `llama-perplexity` calls `common_tokenize(ctx, prompt, true)` whose
  `parse_special` defaults to **false**, so it emits the literal pieces instead.
  On `<unk>`-free text the two tokenizers agree exactly; with `<unk>` present the
  id sequences differ and a PPL comparison is meaningless.
* `--verify-token-ids` tokenizes the same slice with llama.cpp's own vocabulary
  (ctypes, vocab-only load, no weights, no NPU) and refuses to compare unless the
  first `--tokens` ids are identical.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import math
import os
import pathlib
import re
import subprocess
import sys

import numpy as np

TOKENIZER_KEYS = (
    "tokenizer.ggml.model", "tokenizer.ggml.pre", "tokenizer.ggml.tokens",
    "tokenizer.ggml.token_type", "tokenizer.ggml.scores", "tokenizer.ggml.merges",
    "tokenizer.ggml.bos_token_id", "tokenizer.ggml.eos_token_id",
    "tokenizer.ggml.unknown_token_id", "tokenizer.ggml.add_bos_token",
    "tokenizer.ggml.add_eos_token",
)


def sha256(path: pathlib.Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1 << 22), b""):
            digest.update(block)
    return digest.hexdigest()


def tokenizer_sha256(kv: dict) -> str:
    """Canonical hash of the tokenizer-defining GGUF metadata."""
    payload = {key: kv.get(key) for key in TOKENIZER_KEYS if key in kv}
    blob = json.dumps(payload, sort_keys=True, separators=(",", ":"), default=str)
    return hashlib.sha256(blob.encode()).hexdigest()


def load_helper(path: pathlib.Path):
    spec = importlib.util.spec_from_file_location("llama_tokenize_ids", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--tree", type=pathlib.Path, required=True)
    parser.add_argument("--ckpt", type=pathlib.Path, required=True)
    parser.add_argument("--text", type=pathlib.Path, required=True)
    parser.add_argument("--start", type=int, default=600000, help="character offset; negative counts from the end")
    parser.add_argument("--chars", type=int, default=6000)
    parser.add_argument("--tokens", type=int, default=512)
    parser.add_argument("--unk-placeholder", default="x",
                        help="replace literal '<unk>' with this string; empty disables the rewrite")
    parser.add_argument("--out", type=pathlib.Path, required=True)
    parser.add_argument("--llama-perplexity", type=pathlib.Path,
                        default=pathlib.Path("/home/orangepi/rkllama/ggml-org_llama.cpp/build/bin/llama-perplexity"))
    parser.add_argument("--tokenizer-helper", type=pathlib.Path,
                        default=pathlib.Path(__file__).with_name("llama_tokenize_ids.py"))
    parser.add_argument("--verify-token-ids", action="store_true", default=True)
    parser.add_argument("--max-ppl-ratio", type=float, default=1.02)
    parser.add_argument("--max-nll-delta", type=float, default=0.02)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=False)

    os.environ.setdefault("DEV", "CPU")
    sys.path.insert(0, str(args.tree))
    from tinygrad import Tensor
    from tinygrad.llm.cli import SimpleTokenizer
    from tinygrad.llm.gguf import gguf_parse
    from tinygrad.llm.model import Transformer

    text = args.text.read_text()
    start = args.start if args.start >= 0 else max(0, len(text) + args.start)
    raw_slice = text[start:start + args.chars]
    unk_count = raw_slice.count("<unk>")
    slice_text = raw_slice.replace("<unk>", args.unk_placeholder) if args.unk_placeholder else raw_slice
    slice_path = args.out / "text-slice.txt"
    slice_path.write_text(slice_text)

    kv, _ = gguf_parse(str(args.ckpt))
    tokenizer = SimpleTokenizer.from_gguf_kv(kv)
    ids = tokenizer.encode(slice_text)
    if tokenizer.bos_id is not None:
        ids = [tokenizer.bos_id] + ids
    full_ids = list(ids)
    ids = ids[:args.tokens]
    if len(ids) < args.tokens:
        raise SystemExit(f"slice tokenized to {len(ids)} tokens, need {args.tokens}")
    tokens_path = args.out / "tokens.txt"
    tokens_path.write_text(" ".join(str(value) for value in ids))

    # Reference tokenization: llama.cpp's own vocabulary, same slice text.
    helper = load_helper(args.tokenizer_helper)
    lib, ref_model, ref_vocab = helper.load_vocab(str(args.ckpt))
    ref_ids = helper.tokenize(lib, ref_vocab, slice_text)
    # Compare the evaluated prefix only: the oNPU side is truncated to --tokens,
    # the reference keeps the whole slice so llama-perplexity can meet its 2*n_ctx floor.
    prefix = min(len(ids), len(ref_ids))
    first_mismatch = next((i for i in range(prefix) if ids[i] != ref_ids[i]), None)
    token_ids_match = prefix == args.tokens and first_mismatch is None
    if args.verify_token_ids and not token_ids_match:
        raise SystemExit(
            f"token id parity failed: ours={len(ids)} llama={len(ref_ids)} first_mismatch={first_mismatch}; "
            "a PPL comparison on different ids is not valid")
    if len(ref_ids) < 2 * args.tokens:
        raise SystemExit(
            f"llama-perplexity needs >= {2 * args.tokens} tokens for -c {args.tokens}, "
            f"slice has {len(ref_ids)}; widen --chars")

    model, _ = Transformer.from_gguf(str(args.ckpt), max_context=args.tokens)
    tensor = Tensor(ids, dtype="int32").reshape(1, len(ids))
    output = model.target_forward(tensor, 0)
    logits = output.logits.numpy()[0].astype(np.float64)
    # Match llama-perplexity exactly: tools/perplexity/perplexity.cpp sets
    # `first = n_ctx/2` and scores logits[first .. n_ctx-2] against tokens[first+1 .. n_ctx-1].
    # Scoring from position 0 instead adds 256 low-context positions and inflates PPL.
    first = args.tokens // 2
    targets = np.asarray(ids[first + 1:], dtype=np.int64)
    values = logits[first:-1]
    maximum = values.max(-1, keepdims=True)
    logsumexp = maximum[:, 0] + np.log(np.exp(values - maximum).sum(-1))
    nll = logsumexp - values[np.arange(len(targets)), targets]
    onpu_ppl = float(np.exp(nll.mean()))
    onpu_nll = float(nll.mean())
    (args.out / "nll.txt").write_text("\n".join(f"{value:.9f}" for value in nll) + "\n")

    llama = subprocess.run(
        [str(args.llama_perplexity), "-m", str(args.ckpt), "-f", str(slice_path),
         "-c", str(args.tokens), "--chunks", "1", "-t", "4", "--seed", "42", "--no-warmup"],
        capture_output=True, text=True, check=False,
    )
    (args.out / "llama-perplexity.log").write_text(llama.stdout + llama.stderr)
    match = re.search(r"Final estimate: PPL = ([0-9.]+) \+/- ([0-9.]+)", llama.stdout + llama.stderr)
    llama_ppl = float(match.group(1)) if match else None
    llama_sd = float(match.group(2)) if match else None
    ratio = onpu_ppl / llama_ppl if llama_ppl else None
    nll_delta = onpu_nll - math.log(llama_ppl) if llama_ppl else None
    upper_ok = ratio is not None and ratio <= args.max_ppl_ratio
    nll_ok = nll_delta is not None and abs(nll_delta) <= args.max_nll_delta
    symmetric_ok = ratio is not None and abs(ratio - 1.0) <= (args.max_ppl_ratio - 1.0)
    version = subprocess.run([str(args.llama_perplexity), "--version"], capture_output=True, text=True, check=False)
    version_text = (version.stdout + version.stderr).strip().splitlines()
    report = {
        "kind": "held-out-ppl-diagnostic",
        "quality_qualified": False,
        "scope": "base Q8 forward; shipping INT8 repack not yet covered",
        "tolerances_pre_registered": {"max_ppl_ratio": args.max_ppl_ratio,
                                      "max_nll_delta": args.max_nll_delta,
                                      "rule": "one-sided upper PPL ratio (DeepSeekOCR precedent); symmetric also reported"},
        "tree": str(args.tree.resolve()),
        "tree_revision": subprocess.run(["git", "-C", str(args.tree), "rev-parse", "HEAD"],
                                        capture_output=True, text=True, check=False).stdout.strip(),
        "tree_dirty": [line for line in subprocess.run(["git", "-C", str(args.tree), "status", "--porcelain"],
                                                       capture_output=True, text=True, check=False).stdout.splitlines() if line],
        "checkpoint": str(args.ckpt.resolve()),
        "checkpoint_sha256": sha256(args.ckpt),
        "tokenizer_sha256": tokenizer_sha256(kv),
        "tokenizer_class": type(tokenizer).__name__,
        "tokenizer_bos_id": tokenizer.bos_id,
        "text": str(args.text.resolve()),
        "text_sha256": sha256(args.text),
        "slice_start_char": start,
        "slice_chars": args.chars,
        "slice_unk_markers": unk_count,
        "slice_unk_placeholder": args.unk_placeholder,
        "text_slice_sha256": hashlib.sha256(slice_text.encode()).hexdigest(),
        "tokens_path": str(tokens_path),
        "tokens_sha256": hashlib.sha256(tokens_path.read_bytes()).hexdigest(),
        "tokens": len(ids),
        "slice_tokens_full": len(full_ids),
        "llama_slice_tokens": len(ref_ids),
        "first_scored_position": first,
        "scored_positions": len(nll),
        "token_ids_match": token_ids_match,
        "first_token_mismatch": first_mismatch,
        "tokenizer_helper": str(args.tokenizer_helper.resolve()),
        "tokenizer_helper_sha256": sha256(args.tokenizer_helper),
        "llama_perplexity": str(args.llama_perplexity.resolve()),
        "llama_perplexity_sha256": sha256(args.llama_perplexity),
        "llama_perplexity_version": version_text[0] if version_text else None,
        "onpu_ppl": onpu_ppl,
        "onpu_mean_nll": onpu_nll,
        "llama_ppl": llama_ppl,
        "llama_ppl_sd": llama_sd,
        "ppl_ratio": ratio,
        "mean_nll_delta": nll_delta,
        "llama_returncode": llama.returncode,
        "verdict_upper_one_sided": "PASS" if upper_ok and nll_ok and token_ids_match else "FAIL",
        "verdict_symmetric": "PASS" if symmetric_ok and nll_ok and token_ids_match else "FAIL",
        "verdict": "PASS" if upper_ok and nll_ok and token_ids_match else "FAIL",
    }
    (args.out / "report.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({key: report[key] for key in
                      ("tokens", "llama_slice_tokens", "token_ids_match", "onpu_ppl", "llama_ppl",
                       "ppl_ratio", "mean_nll_delta", "verdict")}, indent=1))
    return 0 if report["verdict"] == "PASS" else 1


if __name__ == "__main__":
    sys.exit(main())
