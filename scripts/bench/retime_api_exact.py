#!/usr/bin/env python3
"""Retime a scoreboard model through the oNPU app API at an EXACT prompt length.

The recorded Nov-4 table is 128 input / 64 output / context 512. The app's benchmark adds a
`Trial <8hex>: ` prefix and the tokenizer decides the rest, so the prompt must be calibrated
rather than assumed. This script:
  1. imports the GGUF, loads it with the ROCKCHIP profile (the app then applies the real
     per-checkpoint recipe from onpu/rockchip_options.py),
  2. binary-searches prompt repetition until the measured `prompt_tokens` equals the target,
  3. runs the published protocol (3 measured repeats, 64 new tokens) and reports medians.

Usage: retime_api_exact.py <gguf> <outdir> [--target 128] [--tokens 64] [--url ...]
"""
import argparse, json, pathlib, statistics, sys, time, urllib.request

SENTENCE = ("The Rockchip RK3588 system on chip combines an ARM Mali GPU with a neural "
            "processing unit, which lets a single board computer run language models locally "
            "without sending any data to a remote server. ")

def req(url, data=None, timeout=1200):
  r = urllib.request.Request(url, data=None if data is None else json.dumps(data).encode(),
                             headers={"content-type":"application/json"},
                             method="POST" if data is not None else "GET")
  with urllib.request.urlopen(r, timeout=timeout) as resp:
    return json.loads(resp.read())

def status(base):
  return json.loads(urllib.request.urlopen(f"{base}/api/status", timeout=30).read())["runtime"]

def wait_ready(base, limit=900):
  t0 = time.time()
  while time.time() - t0 < limit:
    st = status(base)
    if st["state"] == "ready": return st
    if st["state"] in ("error", "idle"):
      raise RuntimeError(f"load failed: {st.get('message')}")
    time.sleep(5)
  raise RuntimeError("load timeout")

def wait_job(base, jid, limit=1800):
  t0 = time.time()
  while time.time() - t0 < limit:
    jobs = json.loads(urllib.request.urlopen(f"{base}/api/benchmarks", timeout=30).read())["jobs"]
    j = next(x for x in jobs if x["id"] == jid)
    if j["state"] != "running": return j
    time.sleep(3)
  raise RuntimeError("benchmark timeout")

def main():
  ap = argparse.ArgumentParser()
  ap.add_argument("gguf"); ap.add_argument("outdir")
  ap.add_argument("--target", type=int, default=128)
  ap.add_argument("--tokens", type=int, default=64)
  ap.add_argument("--repeats", type=int, default=3)
  ap.add_argument("--url", default="http://127.0.0.1:8096")
  ap.add_argument("--ctx", type=int, default=512)
  a = ap.parse_args()
  base = a.url.rstrip("/")
  pathlib.Path(a.outdir).mkdir(parents=True, exist_ok=True)

  m = req(f"{base}/api/models/import", {"path": a.gguf})
  print(f"imported {m['id']} arch={m['architecture']} quant={m['quantization']} params={m.get('parameters')}")
  req(f"{base}/api/models/unload", {})
  req(f"{base}/api/models/{m['id']}/load",
      {"profile":"ROCKCHIP","context":a.ctx,"npu_prefill":"auto","npu_decode":"auto"})
  st = wait_ready(base)
  print(f"ready  device={st.get('actual_device')}  prep={st.get('load_seconds')}s  rss={ (st.get('rss_bytes') or 0)//1e6:.0f}MB")

  # calibrate repetition count -> prompt_tokens
  def measure(rep: int) -> int:
    j = req(f"{base}/api/benchmarks",
            {"prompt": SENTENCE*rep, "max_tokens":2, "repeats":1})
    j = wait_job(base, j["id"])
    if not j.get("results"): raise RuntimeError(f"calibration produced no result: {j.get('error')}")
    return j["results"][0]["prompt_tokens"]

  lo, hi = 1, 8
  while measure(hi) < a.target and hi < 40: hi += 2
  best = None
  while lo <= hi:
    mid = (lo+hi)//2
    n = measure(mid)
    if best is None or abs(n - a.target) < abs(best[1] - a.target): best = (mid, n)
    if n == a.target: break
    if n < a.target: lo = mid + 1
    else: hi = mid - 1
  rep, got = best
  print(f"calibrated: {rep} repetitions -> {got} prompt tokens (target {a.target})")

  job = req(f"{base}/api/benchmarks", {"prompt": SENTENCE*rep, "max_tokens":a.tokens, "repeats":a.repeats})
  j = wait_job(base, job["id"])
  if j["state"] != "complete" or not j.get("results"):
    print(f"FAILED state={j['state']} error={j.get('error')}"); return 1
  ttft = [r["ttft_ms"] for r in j["results"]]
  tps = [r["decode_tps"] for r in j["results"]]
  pf = [r["prefill_tps"] for r in j["results"]]
  pt = [r["prompt_tokens"] for r in j["results"]]
  ct = [r["completion_tokens"] for r in j["results"]]
  print(f"  prompt_tokens {statistics.median(pt):.0f}  completion {statistics.median(ct):.0f}")
  print(f"  TTFT {statistics.median(ttft):.1f} ms   decode {statistics.median(tps):.2f} tok/s   prefill_proxy {statistics.median(pf):.1f} t/s")
  j["calibration"] = {"repetitions": rep, "prompt_tokens": got, "target": a.target}
  open(f"{a.outdir}/api_report.json", "w").write(json.dumps(j, indent=1))
  open(f"{a.outdir}/summary.txt", "w").write(
      f"prompt_tokens={statistics.median(pt):.0f} completion={statistics.median(ct):.0f} "
      f"ttft_ms={statistics.median(ttft):.3f} decode_tps={statistics.median(tps):.3f} "
      f"prefill_proxy={statistics.median(pf):.3f} device={j['results'][0].get('device')}\n")
  return 0

if __name__ == "__main__":
  sys.exit(main())
