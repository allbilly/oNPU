#!/usr/bin/env python3
"""Does Spark-X2.5-1.7B's high perplexity come from context starvation (hybrid
sliding-window of 512) rather than a broken model? Re-run at c=2048 with the same
4-pass budget, and run Qwen3.5-2B at c=2048 as the protocol control.
"""
import json, os, re, subprocess, sys

OUT = "/home/orangepi/oNPU/analysis/quality-ref-20261113"
BIN = "/home/orangepi/rkllama/ggml-org_llama.cpp/build/bin/llama-perplexity"
DATA = "/home/orangepi/vlm-bench/fix-context-wikitext2-test.txt"
B = "/home/orangepi/vlm-bench/baseline-20261021/checkpoints"

JOBS = [
 ("C2048_Spark-X2.5-1.7B", f"{B}/Spark-X2.5-1.7B/Spark-X2.5-1.7B-Q8_0.gguf"),
 ("C2048_Qwen3.5-2B",      f"{B}/Qwen3.5-2B/Qwen3.5-2B-Q8_0.gguf"),
]
res = []
for tag, gguf in JOBS:
    log = os.path.join(OUT, f"logs_ppl/{tag}.log")
    meta = os.path.join(OUT, f"meta_ppl/{tag}.json")
    print(f"=== {tag}", flush=True)
    subprocess.run([sys.executable, os.path.join(OUT, "run_measured.py"), log, meta, BIN,
                    "-m", gguf, "-f", DATA, "-c", "2048", "--chunks", "4", "-t", "4",
                    "--seed", "42", "--no-warmup"], check=False)
    rec = json.load(open(meta))
    txt = open(log, errors="replace").read()
    m = re.search(r"Final estimate: PPL = ([0-9.]+) \+/- ([0-9.]+)", txt)
    pc = [[int(a), float(b)] for a, b in re.findall(r"\[(\d+)\]([0-9.]+)", txt)]
    r = {"tag": tag, "ppl": float(m.group(1)) if m else None,
         "sd": float(m.group(2)) if m else None, "per_chunk": pc,
         "wall_s": rec["wall_s"], "rss_mb": rec["peak_rss_mb"], "log": log}
    res.append(r)
    print(json.dumps(r), flush=True)
    json.dump(res, open(os.path.join(OUT, "ctx2048.json"), "w"), indent=1)
print("CTX DONE")
