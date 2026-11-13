#!/usr/bin/env python3
"""THE tabulated protocol: whole on-disk wikitext-2 raw test set, c=512, --chunks 8,
seed 42, 4 threads, greedy. Same protocol as the required single-model reference,
so the table and the headline are directly comparable.

Supersedes the earlier --chunks 4 pass (that pass existed only to pick the shape of
the run and is not cited anywhere).

Strictly sequential: one llama-perplexity process at a time.
"""
import json, os, re, subprocess, sys

OUT = "/home/orangepi/oNPU/analysis/quality-ref-20261113"
BIN = "/home/orangepi/rkllama/ggml-org_llama.cpp/build/bin/llama-perplexity"
DATA = "/home/orangepi/vlm-bench/fix-context-wikitext2-test.txt"
B = "/home/orangepi/vlm-bench/baseline-20261021"

MODELS = [
 ("Qwen2-0.5B",     f"{B}/Qwen2-0.5B-Instruct-Q8_0.gguf"),
 ("LFM2.5-VL-450M", f"{B}/checkpoints/LFM2.5-VL-450M/LFM2.5-VL-450M-Q8_0.gguf"),
 ("MiniCPM4-0.5B",  f"{B}/checkpoints/MiniCPM4-0.5B/MiniCPM4-0.5B.Q8_0.gguf"),
 ("Qwen3-0.6B",     "/home/orangepi/oNPU/.data/models/72717a59205944dc-Qwen3-0.6B-Q8_0.gguf"),
 ("Qwen3.5-0.8B",   f"{B}/checkpoints/Qwen3.5-0.8B/Qwen3.5-0.8B-Q8_0.gguf"),
 ("TinyLLAMA-1.1B", f"{B}/tinyllama-1.1b-chat-v1.0.Q8_0.gguf"),
 ("Qwen2.5-1.5B",   f"{B}/qwen2.5-1.5b-instruct-q8_0.gguf"),
 ("RWKV7-1.5B",     f"{B}/checkpoints/RWKV7-1.5B/RWKV7-Goose-World3-1.5B-HF.Q8_0.gguf"),
 ("Spark-X2.5-1.7B",f"{B}/checkpoints/Spark-X2.5-1.7B/Spark-X2.5-1.7B-Q8_0.gguf"),
 ("InternLM2-1.8B", f"{B}/checkpoints/InternLM2-1.8B/internlm2-chat-1_8b.Q8_0.gguf"),
 ("Qwen3-VL-2B",    f"{B}/checkpoints/Qwen3-VL-2B/Qwen3VL-2B-Instruct-Q8_0.gguf"),
 ("Qwen3.5-2B",     f"{B}/checkpoints/Qwen3.5-2B/Qwen3.5-2B-Q8_0.gguf"),
 ("Gemma2-2B",      f"{B}/checkpoints/Gemma2-2B/gemma-2-2b-it-Q8_0.gguf"),
]
ARGS = ["-f", DATA, "-c", "512", "--chunks", "8", "-t", "4", "--seed", "42", "--no-warmup"]

rows = []
for name, gguf in MODELS:
    log = os.path.join(OUT, f"logs_ppl8/{name}.log")
    meta = os.path.join(OUT, f"meta_ppl8/{name}.json")
    os.makedirs(os.path.dirname(log), exist_ok=True)
    os.makedirs(os.path.dirname(meta), exist_ok=True)
    print(f"=== {name}", flush=True)
    subprocess.run([sys.executable, os.path.join(OUT, "run_measured.py"), log, meta,
                    BIN, "-m", gguf] + ARGS, check=False)
    rec = json.load(open(meta))
    txt = open(log, errors="replace").read()
    m = re.search(r"Final estimate: PPL = ([0-9.]+) \+/- ([0-9.]+)", txt)
    pc = [[int(a), float(b)] for a, b in re.findall(r"\[(\d+)\]([0-9.]+)", txt)]
    row = {"model": name, "gguf": gguf, "arch_dir": os.path.dirname(gguf),
           "ppl": float(m.group(1)) if m else None,
           "sd": float(m.group(2)) if m else None, "per_chunk": pc, "chunks": 8, "ctx": 512,
           "exit": rec["exit"], "wall_s": rec["wall_s"], "peak_rss_mb": rec["peak_rss_mb"],
           "log": log}
    rows.append(row)
    print(json.dumps({k: v for k, v in row.items() if k != "per_chunk"}), flush=True)
    json.dump(rows, open(os.path.join(OUT, "ppl8.json"), "w"), indent=1)

print("PPL8 DONE")
