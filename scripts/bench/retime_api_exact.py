#!/usr/bin/env python3
"""Retiming harness that fails closed unless every prompt is exact and uncached.

Usage: retime_api_exact.py <gguf> <outdir> [--target 128] [--tokens 64] [--url ...]
"""
import argparse
import hashlib
import json
import math
import os
import pathlib
import statistics
import subprocess
import sys
import time
import urllib.request
from datetime import datetime, timezone

SENTENCE = ("The Rockchip RK3588 system on chip combines an ARM Mali GPU with a neural "
            "processing unit, which lets a single board computer run language models locally "
            "without sending any data to a remote server. ")
FILLERS = (" x", " the", " a", " token", " 1", " .")
H5_BACKEND = "/home/orangepi/tg-minicpm3-candidate"
H5_NATIVE_JITS = ("greedy_prefill_jit", "greedy_rollout_jit", "prefill_jit", "rollout_jit")
H5_LABEL_COUNTS = {
  "greedy_prefill_jit": {
    "CPU:rockchip_int8_swiglu_pack": 62,
    "CPU:rockchip_cpu_mla_projection": 124,
    "CPU:rockchip_cpu_mla_fused_attn": 62,
    "CPU:rockchip_mla_query_head_entry": 62,
    "CPU:rockchip_cpu_mla_softmax": 0,
    "CPU:rockchip_cpu_mla_qk": 0,
    "CPU:rockchip_cpu_mla_pv": 0,
  },
  "prefill_jit": {
    "CPU:rockchip_int8_swiglu_pack": 62,
    "CPU:rockchip_cpu_mla_projection": 124,
    "CPU:rockchip_cpu_mla_fused_attn": 62,
    "CPU:rockchip_mla_query_head_entry": 62,
    "CPU:rockchip_cpu_mla_softmax": 0,
    "CPU:rockchip_cpu_mla_qk": 0,
    "CPU:rockchip_cpu_mla_pv": 0,
  },
  "greedy_rollout_jit": {
    "CPU:rockchip_int8_swiglu_pack": 62,
    "CPU:rockchip_cpu_mla_projection": 124,
    "CPU:rockchip_cpu_mla_softmax": 62,
    "CPU:rockchip_cpu_mla_qk": 62,
    "CPU:rockchip_cpu_mla_pv": 62,
    "CPU:rockchip_cpu_mla_fused_attn": 0,
  },
  "rollout_jit": {
    "CPU:rockchip_int8_swiglu_pack": 62,
    "CPU:rockchip_cpu_mla_projection": 124,
    "CPU:rockchip_cpu_mla_softmax": 62,
    "CPU:rockchip_cpu_mla_qk": 62,
    "CPU:rockchip_cpu_mla_pv": 62,
    "CPU:rockchip_cpu_mla_fused_attn": 0,
  },
}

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
    time.sleep(0.25)
  raise RuntimeError("benchmark timeout")

def benchmark_payload(prompt, max_tokens, repeats):
  return {"prompt":prompt, "max_tokens":max_tokens, "repeats":repeats,
          "cache_prompt":False, "trial_prefix":False}

def validate_results(results, target):
  errors = []
  if not results:
    return ["benchmark returned no measured results"]
  for index, result in enumerate(results, 1):
    if result.get("prompt_tokens") != target:
      errors.append(f"trial {index}: prompt_tokens={result.get('prompt_tokens')!r}, expected {target}")
    if result.get("cached_tokens") != 0:
      errors.append(f"trial {index}: cached_tokens={result.get('cached_tokens')!r}, expected 0")
  return errors

def validate_timing(results):
  errors = []
  for index, result in enumerate(results, 1):
    for field in ("ttft_ms", "decode_tps", "prefill_tps"):
      value = result.get(field)
      if not isinstance(value, (int, float)) or not math.isfinite(value):
        errors.append(f"trial {index}: missing finite {field}")
  return errors

def h5_status_evidence(runtime):
  placement = runtime.get("placement") if isinstance(runtime, dict) else None
  native = placement.get("mla_native_execution") if isinstance(placement, dict) else None
  return {
    key: runtime.get(key) for key in
    ("state", "backend_path", "selected_profile", "actual_device", "context")
  } | {"mla_native_execution": native}

def validate_h5_status(runtime, expected_backend=H5_BACKEND):
  errors = []
  if not isinstance(runtime, dict):
    return ["runtime status is not an object"]
  if runtime.get("state") != "ready":
    errors.append(f"runtime state={runtime.get('state')!r}, expected 'ready'")
  if runtime.get("backend_path") != expected_backend:
    errors.append(f"backend_path={runtime.get('backend_path')!r}, expected {expected_backend!r}")
  if runtime.get("selected_profile") != "ROCKCHIP":
    errors.append(f"selected_profile={runtime.get('selected_profile')!r}, expected 'ROCKCHIP'")
  device = runtime.get("actual_device")
  if not isinstance(device, str) or "ROCKCHIP" not in device:
    errors.append(f"actual_device={device!r} does not prove ROCKCHIP placement")
  if type(runtime.get("context")) is not int or runtime["context"] != 512:
    errors.append(f"context={runtime.get('context')!r}, expected 512")

  evidence = h5_status_evidence(runtime)
  native = evidence["mla_native_execution"]
  if not isinstance(native, dict):
    errors.append("placement.mla_native_execution is missing or not an object")
    return errors
  if not set(H5_NATIVE_JITS).issubset(native):
    errors.append("placement.mla_native_execution is missing one or more of the four warmed JIT captures")
  for jit in H5_NATIVE_JITS:
    capture = native.get(jit)
    if not isinstance(capture, dict):
      errors.append(f"{jit}: warmed native capture is missing")
      continue
    native_runs = capture.get("native_runs")
    if type(native_runs) is not int or native_runs < 1:
      errors.append(f"{jit}: native_runs={native_runs!r}, expected a positive integer")
    for label, expected in H5_LABEL_COUNTS.get(jit, {}).items():
      actual = capture.get(label)
      if type(actual) is not int or actual != expected:
        errors.append(f"{jit}: {label}={actual!r}, expected {expected}")
    if type(capture.get("projection_pool_calls")) is not int or capture["projection_pool_calls"] != 124:
      errors.append(f"{jit}: projection_pool_calls={capture.get('projection_pool_calls')!r}, expected 124")
    address = capture.get("projection_pool_address")
    if type(address) is not int or address <= 0:
      errors.append(f"{jit}: selected projection pool address is missing or invalid")
  return errors

def git_source_identity(path):
  repo = pathlib.Path(path).resolve()

  def git(*args, binary=False):
    result = subprocess.run(
      ["git", "-C", str(repo), *args], check=True, capture_output=True,
      text=not binary, timeout=30,
    )
    return result.stdout

  root = pathlib.Path(git("rev-parse", "--show-toplevel").strip()).resolve()
  if root != repo:
    raise ValueError(f"backend path {repo} is not the Git root {root}")
  commit = git("rev-parse", "HEAD").strip()
  status_entries = [
    os.fsdecode(entry) for entry in git(
      "status", "--porcelain=v1", "-z", "--untracked-files=all", binary=True,
    ).split(b"\0") if entry
  ]
  tracked_diff = git("diff", "--binary", "HEAD", binary=True)
  untracked_files = []
  for relative in git("ls-files", "--others", "--exclude-standard", "-z", binary=True).split(b"\0"):
    if not relative:
      continue
    relpath = os.fsdecode(relative)
    source = repo / relpath
    if source.is_symlink():
      content = os.fsencode(os.readlink(source))
      kind = "symlink"
    elif source.is_file():
      content = source.read_bytes()
      kind = "file"
    else:
      raise ValueError(f"cannot fingerprint untracked backend path {relpath!r}")
    untracked_files.append({
      "path": relpath, "kind": kind, "bytes": len(content),
      "sha256": hashlib.sha256(content).hexdigest(),
    })

  identity = {
    "path": str(repo),
    "commit": commit,
    "status_entries": status_entries,
    "tracked_diff_bytes": len(tracked_diff),
    "tracked_diff_sha256": hashlib.sha256(tracked_diff).hexdigest(),
    "untracked_files": untracked_files,
  }
  identity["snapshot_sha256"] = hashlib.sha256(
    json.dumps(identity, sort_keys=True, separators=(",", ":")).encode()
  ).hexdigest()
  return identity

def sha256_file(path):
  digest = hashlib.sha256()
  with pathlib.Path(path).open("rb") as f:
    for block in iter(lambda: f.read(1024 * 1024), b""):
      digest.update(block)
  return digest.hexdigest()

def save_invalid(outdir, report):
  stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S.%fZ")  # noqa: UP017 - Python 3.10 compatible
  path = pathlib.Path(outdir) / f"qualification-failed-{stamp}.json"
  path.write_text(json.dumps(report, indent=2) + "\n")
  print(f"INVALID diagnostic report: {path}")

def main():
  ap = argparse.ArgumentParser()
  ap.add_argument("gguf"); ap.add_argument("outdir")
  ap.add_argument("--target", type=int, default=128)
  ap.add_argument("--tokens", type=int, default=64)
  ap.add_argument("--repeats", type=int, default=3)
  ap.add_argument("--url", default="http://127.0.0.1:8096")
  ap.add_argument("--ctx", type=int, default=512)
  ap.add_argument("--prompt-file", help="optional stable prompt fixture; must tokenize to --target")
  ap.add_argument("--require-h5-minicpm3", action="store_true",
                  help="require the planned H5 backend and warmed MLA census before timing")
  a = ap.parse_args()
  base = a.url.rstrip("/")
  outdir = pathlib.Path(a.outdir)
  outdir.mkdir(parents=True, exist_ok=True)
  report_path, summary_path = outdir/"api_report.json", outdir/"summary.txt"
  if report_path.exists() or summary_path.exists():
    raise SystemExit(f"refusing to overwrite existing success artifacts in {outdir}; choose a new output directory")
  if a.target < 1 or a.tokens < 1 or a.repeats < 1:
    raise SystemExit("target, tokens, and repeats must be positive")

  checkpoint_sha256 = sha256_file(a.gguf)
  runner_path = pathlib.Path(__file__).resolve()
  runner_sha256 = sha256_file(runner_path)
  m = req(f"{base}/api/models/import", {"path": a.gguf})
  print(f"imported {m['id']} arch={m['architecture']} quant={m['quantization']} params={m.get('parameters')}")
  req(f"{base}/api/models/unload", {})
  req(f"{base}/api/models/{m['id']}/load",
      {"profile":"ROCKCHIP","context":a.ctx,"npu_prefill":"auto","npu_decode":"auto"})
  st = wait_ready(base)
  print(f"ready  device={st.get('actual_device')}  prep={st.get('load_seconds')}s  rss={ (st.get('rss_bytes') or 0)//1e6:.0f}MB")
  h5_gate = None
  if a.require_h5_minicpm3:
    h5_evidence = h5_status_evidence(st)
    h5_errors = validate_h5_status(st)
    backend_source = None
    if not h5_errors:
      try:
        backend_source = git_source_identity(st["backend_path"])
      except (OSError, ValueError, subprocess.SubprocessError) as exc:
        h5_errors.append(f"backend source snapshot could not be fingerprinted: {exc}")
    h5_gate = {
      "status": "PASS" if not h5_errors else "INVALID",
      "evidence": h5_evidence,
      "backend_source": backend_source,
    }
    if h5_errors:
      save_invalid(outdir, {
        "state": "invalid", "errors": h5_errors, "h5_gate": h5_gate,
        "gguf_path": str(pathlib.Path(a.gguf).resolve()), "gguf_sha256": checkpoint_sha256,
        "runner_path": str(runner_path), "runner_sha256": runner_sha256,
      })
      print("FAILED H5 backend/census gate: " + "; ".join(h5_errors))
      return 1

  calibration = []
  def measure(prompt):
    response = req(f"{base}/api/benchmarks", benchmark_payload(prompt, 2, 1))
    job = wait_job(base, response["id"])
    results = job.get("results", [])
    calibration.append({"prompt":prompt, "prompt_sha256":hashlib.sha256(prompt.encode()).hexdigest(),
                        "state":job.get("state"), "error":job.get("error"), "results":results})
    if job.get("state") != "complete" or not results:
      raise RuntimeError(f"calibration failed: state={job.get('state')} error={job.get('error')}")
    if results[0].get("cached_tokens") != 0:
      raise RuntimeError(f"calibration unexpectedly reused {results[0].get('cached_tokens')} cached tokens")
    return results[0]["prompt_tokens"]

  prompt = None
  try:
    if a.prompt_file:
      candidate = pathlib.Path(a.prompt_file).read_text()
      if measure(candidate) == a.target:
        prompt = candidate
    else:
      previous_prompt, previous_tokens = None, 0
      for rep in range(1, 41):
        candidate = SENTENCE * rep
        got = measure(candidate)
        if got == a.target:
          prompt = candidate
          break
        if got > a.target:
          break
        previous_prompt, previous_tokens = candidate, got
      if prompt is None and previous_prompt is not None:
        tail_budget = max(a.target - previous_tokens + 8, 1)
        for filler in FILLERS:
          for count in range(1, tail_budget + 1):
            candidate = previous_prompt + filler * count
            got = measure(candidate)
            if got == a.target:
              prompt = candidate
              break
            if got > a.target:
              break
          if prompt is not None:
            break
  except (RuntimeError, KeyError, ValueError) as exc:
    save_invalid(outdir, {"state":"invalid", "reason":str(exc), "target_prompt_tokens":a.target,
                          "cache_prompt":False, "trial_prefix":False, "calibration":calibration,
                          "runner_path":str(runner_path), "runner_sha256":runner_sha256,
                          "h5_gate":h5_gate})
    print(f"FAILED calibration: {exc}")
    return 1

  if prompt is None:
    save_invalid(outdir, {"state":"invalid", "reason":"no candidate reached the exact prompt target",
                          "target_prompt_tokens":a.target, "cache_prompt":False,
                          "trial_prefix":False, "calibration":calibration,
                          "runner_path":str(runner_path), "runner_sha256":runner_sha256,
                          "h5_gate":h5_gate})
    print(f"FAILED: no stable prompt candidate reached exactly {a.target} tokens; no timing summary written")
    return 1

  prompt_sha256 = hashlib.sha256(prompt.encode()).hexdigest()
  print(f"calibrated stable prompt: {len(prompt)} chars, sha256={prompt_sha256}, {a.target} tokens")
  response = req(f"{base}/api/benchmarks", benchmark_payload(prompt, a.tokens, a.repeats))
  job = wait_job(base, response["id"])
  errors = []
  if job.get("state") != "complete":
    errors.append(f"job state={job.get('state')!r}, error={job.get('error')!r}")
  results = job.get("results", [])
  if job.get("completed") != a.repeats or len(results) != a.repeats:
    errors.append(f"completed={job.get('completed')}, results={len(results)}, expected {a.repeats}")
  errors.extend(validate_results(results, a.target))
  errors.extend(validate_timing(results))
  if errors:
    save_invalid(outdir, {"state":"invalid", "errors":errors, "job":job,
                          "target_prompt_tokens":a.target, "requested_max_tokens":a.tokens,
                          "prompt":prompt, "prompt_sha256":prompt_sha256,
                          "cache_prompt":False, "trial_prefix":False, "calibration":calibration,
                          "runner_path":str(runner_path), "runner_sha256":runner_sha256,
                          "h5_gate":h5_gate})
    print("FAILED qualification: " + "; ".join(errors))
    print("No success report or summary written.")
    return 1

  ttft = [r["ttft_ms"] for r in results]
  tps = [r["decode_tps"] for r in results]
  pf = [r["prefill_tps"] for r in results]
  pt = [r["prompt_tokens"] for r in results]
  cached = [r["cached_tokens"] for r in results]
  ct = [r["completion_tokens"] for r in results]
  job["provenance"] = {"gguf_path":str(pathlib.Path(a.gguf).resolve()),
                       "gguf_sha256":checkpoint_sha256, "prompt":prompt,
                       "runner_path":str(runner_path), "runner_sha256":runner_sha256,
                       "prompt_sha256":prompt_sha256, "target_prompt_tokens":a.target,
                       "requested_max_tokens":a.tokens, "actual_completion_tokens":ct,
                       "cache_prompt":False, "trial_prefix":False,
                       "calibration":calibration,
                       "h5_gate":h5_gate,
                       "qualification":"all trials prompt_tokens==target and cached_tokens==0"}
  print(f"  prompt_tokens={pt} cached_tokens={cached} completion_tokens={ct}")
  print(f"  TTFT {statistics.median(ttft):.1f} ms   decode {statistics.median(tps):.2f} tok/s   prefill_proxy {statistics.median(pf):.1f} t/s")
  report_path.write_text(json.dumps(job, indent=2) + "\n")
  summary_path.write_text(
      f"target_prompt_tokens={a.target} prompt_tokens={pt} cached_tokens={cached} "
      f"requested_max_tokens={a.tokens} actual_completion_tokens={ct} "
      f"ttft_ms={statistics.median(ttft):.3f} decode_tps={statistics.median(tps):.3f} "
      f"prefill_proxy={statistics.median(pf):.3f} device={results[0].get('device')} "
      f"prompt_sha256={prompt_sha256} gguf_sha256={checkpoint_sha256}\n")
  return 0

if __name__ == "__main__":
  sys.exit(main())
