#!/usr/bin/env python3
"""Decisive arch-resolution probe using metadata-only GGUFs.

Why not truncate: llama_model_loader builds weights_map and validity-checks every
tensor's byte range BEFORE llama_model_create() resolves the architecture
(src/llama-model-loader.cpp:592-597, src/llama.cpp:325). A head-truncated copy
therefore dies on "tensor data is not within the file bounds" whether or not the
arch is supported -- the earlier truncated-file probe could not distinguish the
two cases and is discarded.

Metadata-only GGUF: zero tensors -> weights_map empty -> arch resolution runs first.
  UNSUPPORTED-ARCH  -> "unknown model architecture: '<name>'"
  ARCH-NAME-KNOWN   -> "error loading model hyperparameters: ..." (arch resolved,
                       resolution reached load_hparams)
Layouts are read from the real checkpoint's own stdout log (general.architecture),
so this tests the exact name that file declares.
"""
import json, os, re, subprocess, sys

sys.path.insert(0, "/home/orangepi/rkllama/ggml-org_llama.cpp/gguf-py")
import gguf

OUT = "/home/orangepi/oNPU/analysis/quality-ref-20261113"
TMPD = os.path.join(OUT, "meta_gguf")
LOGS = os.path.join(OUT, "logs_arch_meta")
BIN = "/home/orangepi/rkllama/ggml-org_llama.cpp/build/bin/llama-perplexity"
os.makedirs(TMPD, exist_ok=True)
os.makedirs(LOGS, exist_ok=True)

# (model, declared arch name)  -- arch names taken from the real files' headers
MODELS = [
 ("Qwen2-0.5B",       "qwen2"),
 ("LFM2.5-VL-450M",   "lfm2"),
 ("MiniCPM4-0.5B",    "minicpm"),
 ("Qwen3-0.6B",       "qwen3"),
 ("Qwen3.5-0.8B",     "qwen35"),
 ("TinyLLAMA-1.1B",   "llama"),
 ("Qwen2.5-1.5B",     "qwen2"),
 ("RWKV7-1.5B",       "rwkv7"),
 ("Spark-X2.5-1.7B",  "spark2_5"),
 ("InternLM2-1.8B",   "internlm2"),
 ("Qwen3-VL-2B",      "qwen3vl"),
 ("Qwen3.5-2B",       "qwen35"),
 ("Gemma2-2B",        "gemma2"),
 ("DeepSeekOCR-3B",   "deepseek2-ocr"),
 ("TeleChat2-3B",     "telechat2"),
 ("Phi3-3.8B",        "phi3"),
 ("MiniCPM3-4B",      "minicpm3"),
 ("Qwen3.5-4B",       "qwen35"),
 ("Gemma3n-2B",       "gemma3n"),
 ("Gemma4-E2B",       "gemma4"),
 ("ChatGLM3-6B",      "chatglm"),
]

rows = []
for name, arch in MODELS:
    part = os.path.join(TMPD, f"{name}.gguf")
    w = gguf.GGUFWriter(part, arch)
    w.add_context_length(512)
    w.add_embedding_length(64)
    w.add_block_count(1)
    w.write_header_to_file()
    w.write_kv_data_to_file()
    w.write_tensors_to_file()
    w.close()

    log = os.path.join(LOGS, f"{name}.log")
    meta = os.path.join(LOGS, f"{name}.json")
    subprocess.run([sys.executable, os.path.join(OUT, "run_measured.py"), log, meta,
                    BIN, "-m", part, "-p", "1", "-n", "1", "-t", "4", "--no-warmup"], check=False)
    rec = json.load(open(meta))
    txt = open(log, errors="replace").read()
    errs = [l.split(" E ", 1)[-1].strip() for l in txt.splitlines() if " E " in l]
    bad = next((e for e in errs if "unknown model architecture" in e), None)
    if bad:
        verdict, evidence = "UNSUPPORTED-ARCH", bad
    else:
        hp = next((e for e in errs if "error loading model hyperparameters" in e), None)
        if hp:
            verdict, evidence = "ARCH-NAME-KNOWN", hp[:160]
        else:
            verdict, evidence = "INCONCLUSIVE", (errs[0][:160] if errs else "no error captured")
    row = {"model": name, "arch": arch, "result": verdict, "evidence": evidence,
           "exit": rec["exit"], "wall_s": rec["wall_s"], "peak_rss_mb": rec["peak_rss_mb"]}
    rows.append(row)
    print(json.dumps(row), flush=True)
    os.remove(part)
    json.dump(rows, open(os.path.join(OUT, "arch_meta.json"), "w"), indent=1)

print("ALL DONE")
