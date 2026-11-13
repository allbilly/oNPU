#!/usr/bin/env python3
"""Read GGUF header metadata only (no tensors, no inference) to get the arch name."""
import sys
sys.path.insert(0, "/home/orangepi/rkllama/ggml-org_llama.cpp/gguf-py")
import gguf, json, os

B = "/home/orangepi/vlm-bench/baseline-20261021"
MODELS = [
 ("Qwen2-0.5B",       f"{B}/Qwen2-0.5B-Instruct-Q8_0.gguf"),
 ("LFM2.5-VL-450M",   f"{B}/checkpoints/LFM2.5-VL-450M/LFM2.5-VL-450M-Q8_0.gguf"),
 ("MiniCPM4-0.5B",    f"{B}/checkpoints/MiniCPM4-0.5B/MiniCPM4-0.5B.Q8_0.gguf"),
 ("Qwen3-0.6B",       "/home/orangepi/oNPU/.data/models/72717a59205944dc-Qwen3-0.6B-Q8_0.gguf"),
 ("Qwen3.5-0.8B",     f"{B}/checkpoints/Qwen3.5-0.8B/Qwen3.5-0.8B-Q8_0.gguf"),
 ("TinyLLAMA-1.1B",   f"{B}/tinyllama-1.1b-chat-v1.0.Q8_0.gguf"),
 ("Qwen2.5-1.5B",     f"{B}/qwen2.5-1.5b-instruct-q8_0.gguf"),
 ("RWKV7-1.5B",       f"{B}/checkpoints/RWKV7-1.5B/RWKV7-Goose-World3-1.5B-HF.Q8_0.gguf"),
 ("Spark-X2.5-1.7B",  f"{B}/checkpoints/Spark-X2.5-1.7B/Spark-X2.5-1.7B-Q8_0.gguf"),
 ("InternLM2-1.8B",   f"{B}/checkpoints/InternLM2-1.8B/internlm2-chat-1_8b.Q8_0.gguf"),
 ("Qwen3-VL-2B",      f"{B}/checkpoints/Qwen3-VL-2B/Qwen3VL-2B-Instruct-Q8_0.gguf"),
 ("Qwen3.5-2B",       f"{B}/checkpoints/Qwen3.5-2B/Qwen3.5-2B-Q8_0.gguf"),
 ("Gemma2-2B",        f"{B}/checkpoints/Gemma2-2B/gemma-2-2b-it-Q8_0.gguf"),
 ("DeepSeekOCR-3B",   f"{B}/checkpoints/DeepSeekOCR-3B(A570M)/DeepSeek-OCR-Q8_0.gguf"),
 ("TeleChat2-3B",     f"{B}/checkpoints/TeleChat2-3B/TeleChat2-3B-f16.gguf"),
 ("Phi3-3.8B",        f"{B}/checkpoints/Phi3-3.8B/Phi-3-mini-4k-instruct-Q8_0.gguf"),
 ("MiniCPM3-4B",      f"{B}/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf"),
 ("Qwen3.5-4B",       f"{B}/checkpoints/Qwen3.5-4B/Qwen3.5-4B-Q8_0.gguf"),
 ("Gemma3n-2B",       f"{B}/checkpoints/Gemma3n-2B/google_gemma-3n-E2B-it-Q8_0.gguf"),
 ("Gemma4-E2B",       f"{B}/checkpoints/Gemma4-E2B/google_gemma-4-E2B-it-Q8_0.gguf"),
 ("ChatGLM3-6B",      f"{B}/checkpoints/ChatGLM3-6B/chatglm3-6b.Q8_0.gguf"),
]

out = []
for name, path in MODELS:
    try:
        r = gguf.GGUFReader(path)
        arch = None
        ftype = None
        nkv = len(r.fields)
        for k in r.fields:
            if k == "general.architecture":
                arch = str(r.fields[k].contents())
            if k == "general.file_type":
                pass
        out.append({"model": name, "path": path,
                    "size_mb": round(os.path.getsize(path)/1e6, 1),
                    "arch": arch, "n_tensors": len(r.tensors), "n_kv": nkv})
        print(f"{name:18s} {arch:14s} tensors={len(r.tensors):4d} size={os.path.getsize(path)/1e6:8.1f}MB")
    except Exception as e:
        out.append({"model": name, "path": path, "arch": None, "error": repr(e)[:200]})
        print(f"{name:18s} ERROR {e!r}"[:200])
json.dump(out, open("/home/orangepi/oNPU/analysis/quality-ref-20261113/gguf_headers.json", "w"), indent=1)
