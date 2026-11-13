#!/usr/bin/env python3
"""Retime one scoreboard model using the APP's own per-model profile.

The point: `onpu/rockchip_options.py` already encodes the measured, per-checkpoint recipe
(env + flags) that produced the recorded Nov-4 numbers. A retime that invents its own env
measures a different configuration, which is not a retime. So this reads the real profile
for that checkpoint sha256, then drives `extra.rockchip.benchmark_inference` with exactly
that env and those flags.

Usage:  python3 retime_with_profile.py <model_key> [outdir] [--dry-run]

Gates (refuse to start, exit 3): NPU not 1 GHz, DDR not pinned, CPU4/6 not `performance`,
temp > 60 C, or `~/oNPU/.hw-lock` present.
"""
import argparse, hashlib, json, os, pathlib, statistics, subprocess, sys, time

O = pathlib.Path(os.path.expanduser("~/oNPU"))
CK = pathlib.Path(os.path.expanduser("~/vlm-bench/baseline-20261021"))
TREE = pathlib.Path(os.environ.get("TREE", "/home/orangepi/tg-decode-all"))
PY = pathlib.Path(os.path.expanduser("~/tinygrad/.venv/bin/python"))
sys.path.insert(0, str(O))
from onpu.rockchip_options import text_execution_profile  # noqa: E402

MODELS = {
 # key: (checkpoint, tokenised prompt, extra CLI flags needed by the script)
 "qwen2-0.5b":   (CK/"Qwen2-0.5B-Instruct-Q8_0.gguf", CK/"qwen2-0.5b.tokens", []),
 "minicpm4-0.5b":(CK/"checkpoints/MiniCPM4-0.5B/MiniCPM4-0.5B.Q8_0.gguf", CK/"minicpm4-0.5b.tokens", []),
 "tinyllama-1.1b":(CK/"tinyllama-1.1b-chat-v1.0.Q8_0.gguf", CK/"tinyllama-1.1b.tokens", []),
 "qwen2.5-1.5b": (CK/"qwen2.5-1.5b-instruct-q8_0.gguf", CK/"qwen2.5-1.5b.tokens", []),
 "rwkv7":        (CK/"checkpoints/RWKV7-1.5B/RWKV7-Goose-World3-1.5B-HF.Q8_0.gguf", CK/"rwkv7-1.5b.tokens",
                  ["--cpu-recurrent-scan","--cpu-rwkv-weights"]),
 "internlm2":    (CK/"checkpoints/InternLM2-1.8B/internlm2-chat-1_8b.Q8_0.gguf", CK/"internlm2-1.8b.tokens", []),
 "gemma2":       (CK/"checkpoints/Gemma2-2B/gemma-2-2b-it-Q8_0.gguf", CK/"gemma2-2b-normfix.tokens", []),
 "gemma3n":      (CK/"checkpoints/Gemma3n-2B/google_gemma-3n-E2B-it-Q8_0.gguf", CK/"gemma3n-e2b.tokens", ["--cpu-gelu"]),
 "telechat2":    (CK/"checkpoints/TeleChat2-3B/TeleChat2-3B-f16.gguf", CK/"telechat2-3b.tokens", []),
 "phi3":         (CK/"checkpoints/Phi3-3.8B/Phi-3-mini-4k-instruct-Q8_0.gguf", CK/"phi3-3.8b.tokens",
                  ["--cpu-gelu","--trim-preparation-cache","--cpu-q8-embedding"]),
 "qwen3vl":      (CK/"checkpoints/Qwen3-VL-2B/Qwen3VL-2B-Instruct-Q8_0.gguf", CK/"qwen3vl-2b.tokens", []),
 "deepseek-ocr": (CK/"checkpoints/DeepSeekOCR-3B(A570M)/DeepSeek-OCR-Q8_0.gguf", CK/"deepseek-ocr-3b.tokens", ["--cpu-erf-gelu"]),
 "qwen35-0.8b":  (CK/"checkpoints/Qwen3.5-0.8B/Qwen3.5-0.8B-Q8_0.gguf", CK/"qwen35-0.8b.tokens", []),
 "qwen35-2b":    (CK/"checkpoints/Qwen3.5-2B/Qwen3.5-2B-Q8_0.gguf", CK/"qwen35-2b.tokens", []),
 "qwen35-4b":    (CK/"checkpoints/Qwen3.5-4B/Qwen3.5-4B-Q8_0.gguf", CK/"qwen35-4b.tokens", []),
 "gemma4":       (CK/"checkpoints/Gemma4-E2B/google_gemma-4-E2B-it-Q8_0.gguf", CK/"gemma4-e2b.tokens",
                  ["--cpu-gelu","--cpu-erf-gelu"]),
 "lfm25vl":      (CK/"checkpoints/LFM2.5-VL-450M/LFM2.5-VL-450M-Q8_0.gguf", CK/"lfm25vl-450m.tokens",
                  ["--scalar-decode-loop","--cpu-q8-embedding"]),
 "spark25":      (CK/"checkpoints/Spark-X2.5-1.7B/Spark-X2.5-1.7B-Q8_0.gguf", CK/"spark25-1.7b.tokens", []),
 "minicpm3":     (CK/"checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf", CK/"minicpm3-4b.tokens",
                  ["--cpu-mla-weights","--cpu-mla-attention","--cpu-mla-projections","--cpu-mla-pack-once","--cpu-mla-decode-pool"]),
 "chatglm3":     (CK/"checkpoints/ChatGLM3-6B/chatglm3-6b.Q8_0.gguf", CK/"chatglm3-6b.tokens", []),
}
BASE_FLAGS = ["--device","CPU","--precision","int8","--prefill","on","--decode","on",
              "--context","512","--tokens","64","--warmups","3","--runs","5",
              "--chunk-size","128","--fuse-projections","--cpu-attention","--native-replay",
              "--fused-qkv","--cpu-norm","--split-down","--cpu-fast-softmax","--cache-cleaning",
              "--wake-helper","--cpu-pool","--cpu-prefill-pool","--fused-ffn",
              "--defer-weight-realization","--file-backed-cpu-weights","--fused-swiglu-ffn"]

def gate() -> list[str]:
  bad = []
  for p, want in (("/sys/class/devfreq/fdab0000.npu/cur_freq","1000000000"),
                  ("/sys/class/devfreq/dmc/cur_freq","2112000000")):
    if pathlib.Path(p).read_text().strip() != want: bad.append(f"{p} != {want}")
  for c in ("policy4","policy6"):
    f = pathlib.Path(f"/sys/devices/system/cpu/cpufreq/{c}/scaling_governor")
    if f.read_text().strip() != "performance": bad.append(f"{c} governor != performance")
  t = int(pathlib.Path("/sys/class/thermal/thermal_zone0/temp").read_text())//1000
  if t > 60: bad.append(f"temp {t}C > 60C")
  if (O/".hw-lock").exists(): bad.append("hw-lock present")
  return bad

def sha256(p: pathlib.Path) -> str:
  h = hashlib.sha256()
  with p.open("rb") as f:
    while b := f.read(1<<22): h.update(b)
  return h.hexdigest()

def main() -> int:
  ap = argparse.ArgumentParser()
  ap.add_argument("key"); ap.add_argument("outdir", nargs="?"); ap.add_argument("--dry-run", action="store_true")
  a = ap.parse_args()
  if a.key not in MODELS:
    print(f"unknown key. known: {', '.join(sorted(MODELS))}"); return 2
  ck, tok, extra = MODELS[a.key]
  out = pathlib.Path(a.outdir or (O/"analysis/retime-20261113"/a.key)); out.mkdir(parents=True, exist_ok=True)
  for f in (ck, tok):
    if not f.exists(): print(f"MISSING {f}"); return 2
  cks = sha256(ck)
  prof = text_execution_profile(cks, 512, "ROCKCHIP", "on", decode="on")
  if not prof:
    print(f"NO PROFILE for {a.key} (sha {cks[:12]}) — the app layer has no recorded recipe for this checkpoint.")
    print("Refusing to invent one: a made-up env measures a different configuration, not a retime.")
    return 4
  bad = gate()
  if bad and not a.dry_run:
    print("GATE FAIL: " + "; ".join(bad)); return 3
  env = {**os.environ, **{str(k): str(v) for k,v in prof.get("environment",{}).items()},
         "ONPU_BENCHMARK_CHECKPOINT_SHA256": cks,
         "DEV":"CPU","HALF":"1","JIT":"1","CAPTURING":"1","PARALLEL":"0","PYTHONPATH":str(TREE)}
  cmd = ["taskset","-c","4-7",str(PY),"-m","extra.rockchip.benchmark_inference",
         "--checkpoint",str(ck),"--input",str(tok),*BASE_FLAGS,
         "--tile-columns",str(prof.get("tile_columns",24576)),
         *extra,"--report",str(out/"report.json")]
  if prof.get("share_projection_weights"): cmd.append("--share-projection-weights")
  if prof.get("scalar_decode_loop"): cmd.append("--scalar-decode-loop")
  if prof.get("cpu_q8_embedding"): cmd.append("--cpu-q8-embedding")
  print(f"== {a.key}  profile={prof.get('prefill_profile')}  env={len(prof.get('environment',{}))} vars  "
        f"tile={prof.get('tile_columns')}")
  print(f"   gate: {'FAIL '+'; '.join(bad) if bad else 'OK'}   temp {int(pathlib.Path('/sys/class/thermal/thermal_zone0/temp').read_text())//1000}C")
  if a.dry_run:
    print("   would run: " + " ".join(cmd[:8]) + " …"); return 0
  t0 = time.perf_counter()
  r = subprocess.run(cmd, cwd=TREE, env=env, capture_output=True, text=True)
  (out/"run.log").write_text(r.stdout + r.stderr)
  dur = time.perf_counter()-t0
  if r.returncode != 0:
    print(f"   FAILED exit={r.returncode} after {dur:.0f}s — see {out/'run.log'}"); return 1
  d = json.loads((out/"report.json").read_text())
  trials = [t for t in d.get("trials", []) if not t.get("warmup")]
  print(f"   prefill {d['median_first_token_ms']:.1f} ms   decode {d['median_decode_tps']:.3f} tok/s   "
        f"complete={d.get('complete')}  {dur:.0f}s")
  if trials:
    ids = trials[0].get("generated_ids") or []
    print(f"   ids: len={len(ids)} distinct={len(set(ids))}")
  return 0

if __name__ == "__main__":
  sys.exit(main())
