#!/usr/bin/env python3
"""Sequential architecture probe for llama.cpp on CPU only.

Method: llama-perplexity loads the model, then tokenizes a 2-token prompt and
bails ("you need at least 1024 tokens"). Whether it reaches that tokenize stage
proves the model graph was constructed. Errors before it give the verdict.

Each model runs in a fresh child interpreter (run_measured.py) so
RUSAGE_CHILDREN reflects only that one process -> exact per-run peak RSS.
One model at a time. No concurrency.
"""
import json, os, re, subprocess, sys, time

OUT = "/home/orangepi/oNPU/analysis/quality-ref-20261113"
LOGS = os.path.join(OUT, "logs")
METAS = os.path.join(OUT, "meta")
B = "/home/orangepi/vlm-bench/baseline-20261021"
BIN = "/home/orangepi/rkllama/ggml-org_llama.cpp/build/bin/llama-perplexity"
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

ARGS = ["-p", "1", "-n", "1", "-t", "4", "--no-warmup"]

def mem_avail_mb():
    with open("/proc/meminfo") as f:
        for line in f:
            if line.startswith("MemAvailable:"):
                return int(line.split()[1]) // 1024
    return -1

def classify(txt, exit_code):
    """Verdict from the log text."""
    reached = "tokenizing the input" in txt
    if reached:
        return "LOADS", "reached perplexity stage (tokenizer built on loaded model)"
    # error lines
    errs = [l.split(" E ", 1)[-1].strip() for l in txt.splitlines() if " E " in l]
    for l in errs:
        low = l.lower()
        if "unsupported" in low or "unknown model architecture" in low or "unknown architecture" in low:
            return "UNSUPPORTED-ARCH", l
    if exit_code == 0 and errs:
        return "OTHER-ERROR", errs[0]
    if exit_code == 0:
        return "OTHER-ERROR", "exited 0 without reaching perplexity stage"
    return "OTHER-ERROR", (errs[0] if errs else f"exit code {exit_code}, no error line captured")

rows = []
for name, gguf in MODELS:
    log = os.path.join(LOGS, f"{name}.log")
    meta = os.path.join(METAS, f"{name}.json")
    before = mem_avail_mb()
    print(f"=== {name}  avail_before={before}MB", flush=True)
    subprocess.run([sys.executable, os.path.join(OUT, "run_measured.py"), log, meta, BIN, "-m", gguf] + ARGS,
                   check=False)
    rec = json.load(open(meta))
    txt = open(log, "r", errors="replace").read()
    archs = re.findall(r"general\.architecture str\s+= (\S+)", txt)
    result, evidence = classify(txt, rec["exit"])
    row = {"model": name, "gguf": gguf,
           "size_mb": round(os.path.getsize(gguf) / 1e6, 1),
           "arch": archs[0] if archs else None,
           "result": result, "evidence": evidence,
           "exit": rec["exit"], "wall_s": rec["wall_s"],
           "peak_rss_mb": rec["peak_rss_mb"],
           "avail_before_mb": before, "avail_after_mb": mem_avail_mb(),
           "log": log}
    rows.append(row)
    print(json.dumps(row), flush=True)
    json.dump(rows, open(os.path.join(OUT, "arch_probe.json"), "w"), indent=1)

print("ALL DONE")
