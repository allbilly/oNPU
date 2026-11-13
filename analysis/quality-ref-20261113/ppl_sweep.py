#!/usr/bin/env python3
"""One real perplexity pass per small model. Proves the arch RUNS, not just loads.
Sequential. c=512 --chunks 4 -t 4 --seed 42 on the same on-disk wikitext2 file.
"""
import json, os, re, subprocess, sys

OUT = "/home/orangepi/oNPU/analysis/quality-ref-20261113"
LOGS = os.path.join(OUT, "logs_ppl")
METAS = os.path.join(OUT, "meta_ppl")
B = "/home/orangepi/vlm-bench/baseline-20261021"
BIN = "/home/orangepi/rkllama/ggml-org_llama.cpp/build/bin/llama-perplexity"
DATA = "/home/orangepi/vlm-bench/fix-context-wikitext2-test.txt"
os.makedirs(LOGS, exist_ok=True)
os.makedirs(METAS, exist_ok=True)

MODELS = [
 ("LFM2.5-VL-450M", f"{B}/checkpoints/LFM2.5-VL-450M/LFM2.5-VL-450M-Q8_0.gguf"),
 ("MiniCPM4-0.5B",  f"{B}/checkpoints/MiniCPM4-0.5B/MiniCPM4-0.5B.Q8_0.gguf"),
 ("Qwen2-0.5B",     f"{B}/Qwen2-0.5B-Instruct-Q8_0.gguf"),
 ("Qwen3-0.6B",     "/home/orangepi/oNPU/.data/models/72717a59205944dc-Qwen3-0.6B-Q8_0.gguf"),
 ("Qwen3.5-0.8B",   f"{B}/checkpoints/Qwen3.5-0.8B/Qwen3.5-0.8B-Q8_0.gguf"),
 ("TinyLLAMA-1.1B", f"{B}/tinyllama-1.1b-chat-v1.0.Q8_0.gguf"),
 ("Qwen2.5-1.5B",   f"{B}/qwen2.5-1.5b-instruct-q8_0.gguf"),
 ("RWKV7-1.5B",     f"{B}/checkpoints/RWKV7-1.5B/RWKV7-Goose-World3-1.5B-HF.Q8_0.gguf"),
 ("Spark-X2.5-1.7B",f"{B}/checkpoints/Spark-X2.5-1.7B/Spark-X2.5-1.7B-Q8_0.gguf"),
 ("InternLM2-1.8B", f"{B}/checkpoints/InternLM2-1.8B/internlm2-chat-1_8b.Q8_0.gguf"),
 ("Qwen3-VL-2B",    f"{B}/checkpoints/Qwen3-VL-2B/Qwen3VL-2B-Instruct-Q8_0.gguf"),
 ("Qwen3.5-2B",     f"{B}/checkpoints/Qwen3.5-2B/Qwen3.5-2B-Q8_0.gguf"),
]
ARGS = ["-f", DATA, "-c", "512", "--chunks", "4", "-t", "4", "--seed", "42", "--no-warmup"]

rows = []
for name, gguf in MODELS:
    log = os.path.join(LOGS, f"{name}.log")
    meta = os.path.join(METAS, f"{name}.json")
    print(f"=== {name}", flush=True)
    subprocess.run([sys.executable, os.path.join(OUT, "run_measured.py"), log, meta, BIN, "-m", gguf] + ARGS,
                   check=False)
    rec = json.load(open(meta))
    txt = open(log, "r", errors="replace").read()
    m = re.search(r"Final estimate: PPL = ([0-9.]+) +/- ([0-9.]+)", txt)
    per = re.findall(r"\[(\d+)\]([0-9.]+)", txt)
    row = {"model": name, "gguf": gguf, "exit": rec["exit"],
           "ppl": float(m.group(1)) if m else None,
           "ppl_sd": float(m.group(2)) if m else None,
           "per_chunk": [[int(a), float(b)] for a, b in per],
           "wall_s": rec["wall_s"], "peak_rss_mb": rec["peak_rss_mb"], "log": log}
    rows.append(row)
    print(json.dumps(row), flush=True)
    json.dump(rows, open(os.path.join(OUT, "ppl_sweep.json"), "w"), indent=1)

print("ALL DONE")
