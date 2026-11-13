#!/usr/bin/env python3
"""Bounded follow-up runs, strictly sequential (one llama-perplexity at a time).

1. Qwen3.5-0.8B, 32 chunks x 512 ctx over the whole wikitext-2 test file
   -> a less noisy canonical-style reference than the 4/8-chunk headline.
2. Spark-X2.5-1.7B on a ROTATED copy of the same corpus (offset 400000 chars).
   Purpose: decide whether its anomalous ~65 perplexity is position/content
   driven (a real property of the file window) or a model/impl defect that
   rises with chunk index regardless of what text is being read.
3. Qwen3.5-2B on the same rotated copy -> the control for what a normal model
   does when the corpus window moves.
"""
import json, os, re, subprocess, sys

OUT = "/home/orangepi/oNPU/analysis/quality-ref-20261113"
BIN = "/home/orangepi/rkllama/ggml-org_llama.cpp/build/bin/llama-perplexity"
FULL = "/home/orangepi/vlm-bench/fix-context-wikitext2-test.txt"
ROT = os.path.join(OUT, "wikitext_offset400k.txt")
B = "/home/orangepi/vlm-bench/baseline-20261021/checkpoints"

JOBS = [
 ("C32_Qwen3.5-0.8B", f"{B}/Qwen3.5-0.8B/Qwen3.5-0.8B-Q8_0.gguf", FULL, ["--chunks", "32"]),
 ("ROT_Spark-X2.5-1.7B", f"{B}/Spark-X2.5-1.7B/Spark-X2.5-1.7B-Q8_0.gguf", ROT, ["--chunks", "4"]),
 ("ROT_Qwen3.5-2B", f"{B}/Qwen3.5-2B/Qwen3.5-2B-Q8_0.gguf", ROT, ["--chunks", "4"]),
]

res = []
for tag, gguf, data, extra in JOBS:
    log = os.path.join(OUT, f"logs_ppl/{tag}.log")
    meta = os.path.join(OUT, f"meta_ppl/{tag}.json")
    print(f"=== {tag}", flush=True)
    subprocess.run([sys.executable, os.path.join(OUT, "run_measured.py"), log, meta, BIN,
                    "-m", gguf, "-f", data, "-c", "512"] + extra + ["-t", "4", "--seed", "42", "--no-warmup"],
                   check=False)
    rec = json.load(open(meta))
    txt = open(log, errors="replace").read()
    m = re.search(r"Final estimate: PPL = ([0-9.]+) \+/- ([0-9.]+)", txt)
    pc = [[int(a), float(b)] for a, b in re.findall(r"\[(\d+)\]([0-9.]+)", txt)]
    r = {"tag": tag, "gguf": gguf, "data": data, "ppl": float(m.group(1)) if m else None,
         "sd": float(m.group(2)) if m else None, "per_chunk": pc,
         "wall_s": rec["wall_s"], "rss_mb": rec["peak_rss_mb"], "log": log}
    res.append(r)
    print(json.dumps(r), flush=True)
    json.dump(res, open(os.path.join(OUT, "followup.json"), "w"), indent=1)

print("FOLLOWUP DONE")
