#!/usr/bin/env python3
"""Tokenization parity: how many tokens does the SAME corpus become per model?

Cross-model perplexity is only comparable when the tokenizers agree (llama.cpp's
own README says so). The `--ppl-stride` path logs "have N tokens" before it computes
anything, so this is a cheap way to record the per-tokenizer token count.
"""
import json, os, re, subprocess, sys

OUT = "/home/orangepi/oNPU/analysis/quality-ref-20261113"
BIN = "/home/orangepi/rkllama/ggml-org_llama.cpp/build/bin/llama-perplexity"
DATA = "/home/orangepi/vlm-bench/fix-context-wikitext2-test.txt"
sw = json.load(open(os.path.join(OUT, "ppl_sweep.json")))

rows = []
for s in sw:
    tag = s["model"]
    log = os.path.join(OUT, f"logs_tok/{tag}.log")
    os.makedirs(os.path.dirname(log), exist_ok=True)
    subprocess.run([sys.executable, os.path.join(OUT, "run_measured.py"), log,
                    os.path.join(OUT, f"logs_tok/{tag}.json"), BIN,
                    "-m", s["gguf"], "-f", DATA, "-c", "512", "--ppl-stride", "512",
                    "--chunks", "1", "-t", "4", "--no-warmup"], check=False)
    txt = open(log, errors="replace").read()
    m = re.search(r"have (\d+) tokens", txt)
    # kill cost: this path also computes 1 chunk; that is accepted (cheap)
    rows.append({"model": tag, "tokens": int(m.group(1)) if m else None})
    print(rows[-1], flush=True)

json.dump(rows, open(os.path.join(OUT, "token_counts.json"), "w"), indent=1)
print("TOKENS DONE")
