#!/usr/bin/env python3
"""Canonical full-file perplexity: whole wikitext-2 raw test set, c=512, no --chunks.
This is what the llama.cpp convention uses (245 chunks at n_ctx=512)."""
import json, os, re, subprocess, sys

OUT = "/home/orangepi/oNPU/analysis/quality-ref-20261113"
BIN = "/home/orangepi/rkllama/ggml-org_llama.cpp/build/bin/llama-perplexity"
DATA = "/home/orangepi/vlm-bench/fix-context-wikitext2-test.txt"

JOBS = [
 ("Qwen3.5-0.8B", "/home/orangepi/vlm-bench/baseline-20261021/checkpoints/Qwen3.5-0.8B/Qwen3.5-0.8B-Q8_0.gguf"),
]

for name, gguf in JOBS:
    log = os.path.join(OUT, f"logs_ppl/FULL_{name}.log")
    meta = os.path.join(OUT, f"meta_ppl/FULL_{name}.json")
    subprocess.run([sys.executable, os.path.join(OUT, "run_measured.py"), log, meta, BIN,
                    "-m", gguf, "-f", DATA, "-c", "512", "-t", "4", "--seed", "42", "--no-warmup"], check=False)
    rec = json.load(open(meta))
    txt = open(log, errors="replace").read()
    m = re.search(r"Final estimate: PPL = ([0-9.]+) \+/- ([0-9.]+)", txt)
    m2 = re.search(r"calculating perplexity over (\d+) chunks", txt)
    out = {"model": name, "gguf": gguf, "chunks": int(m2.group(1)) if m2 else None,
           "ppl": float(m.group(1)) if m else None,
           "ppl_sd": float(m.group(2)) if m else None,
           "wall_s": rec["wall_s"], "peak_rss_mb": rec["peak_rss_mb"], "log": log}
    print(json.dumps(out))
    json.dump(out, open(os.path.join(OUT, "ppl_full.json"), "w"), indent=1)
print("FULL DONE")
