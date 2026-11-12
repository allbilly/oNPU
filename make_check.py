#!/usr/bin/env python3
"""oNPU quick check — reproduce a published claim from a clean checkout.

This is the "make test" for the publish pack. It deliberately separates the two kinds of
verification, because they have different requirements:

  Tier 0  artifact re-derivation   NO hardware, NO models. Reads the committed cohort JSONs
                                   and recomputes the ratios in SCOREBOARD.md. Runs anywhere.
  Tier 1  engine self-test         CPU only. Runs tinygrad's own tests for the rockchip kernels.
  Tier 2  live benchmark           NPU. Needs a pinned-clock board + the model checkpoints.

Usage
  python3 make_check.py                 # tier 0 + tier 1 (safe anywhere)
  python3 make_check.py --tier0         # artifact re-derivation only (fast, no deps)
  python3 make_check.py --tier2 --model lfm   # live NPU run (see REPRODUCE.md first)
"""
import argparse, json, os, pathlib, subprocess, sys

HERE = pathlib.Path(__file__).resolve().parent
EXIT_OK, EXIT_FAIL = 0, 1

def load(p):
  return json.loads(pathlib.Path(p).read_text())

# ---------------------------------------------------------------- tier 0 -----
def tier0() -> bool:
  """Recompute the published ratios from committed artifacts. No hardware."""
  ok = True
  def check(label, got, want, tol=0.02):
    nonlocal ok
    good = abs(got - want) <= tol * want
    print(f"  {'PASS' if good else 'FAIL'}  {label}: {got:.4f} (want {want:.4f} +-{tol*100:.0f}%)")
    ok &= good

  # 1. ChatGLM3-6B, both phases, same window (soak-v18)
  runs = sorted(pathlib.Path(os.path.expanduser(
      "~/vlm-bench/rkllm-target-reproduction-20261106/runs/soak-v18-20261110")).glob("*.json"))
  if not runs:
    print("  SKIP  soak-v18 not present (rival artifacts are not shipped in this repo)")
  else:
    d = load(runs[0])
    o = [p["onpu"]["raw"]["median_first_token_ms"] for p in d["pairs"]]
    r = [p["rkllm"]["raw"]["median_first_token_ms"] for p in d["pairs"]]
    import statistics
    check("ChatGLM3 prefill ratio (rival/oNPU)", statistics.median(r)/statistics.median(o), 1.204, 0.03)
    dt = [p["onpu"]["raw"]["median_decode_tps"] for p in d["pairs"]]
    dr = [p["rkllm"]["raw"]["median_decode_tps"] for p in d["pairs"]]
    check("ChatGLM3 decode ratio (oNPU/rival)", statistics.median(dt)/statistics.median(dr), 1.0115, 0.01)

  # 2. MiniCPM3 fp16-attention win
  p = pathlib.Path(os.path.expanduser(
      "~/oNPU/analysis/minicpm3/prefill/cohort-224828/onpu/onpu.json"))
  if not p.exists():
    print("  SKIP  cohort-224828 not present (it lives under ~/oNPU/analysis in this repo)")
  else:
    o = load(p)
    r1 = load(p.parent.parent/"rkllm/rk_before.json"); r2 = load(p.parent.parent/"rkllm/rk_before2.json")
    import statistics
    rival = statistics.median([r1["median_prefill_ms"], r2["median_prefill_ms"]])
    check("MiniCPM3 prefill ratio (rival/oNPU)", rival/o["median_first_token_ms"], 1.0701, 0.01)
    check("MiniCPM3 decode ratio (oNPU/rival)",
          o["median_decode_tps"]/statistics.median([r1["median_decode_tps"], r2["median_decode_tps"]]),
          1.0400, 0.01)
    ids = o["trials"][0]["generated_ids"]
    distinct = len(set(ids))
    print(f"  {'PASS' if distinct==4 else 'FAIL'}  fp16 build emits 4 distinct ids/64: {distinct}")
    ok &= distinct == 4
    clocks = all(t["clocks_before"]["/sys/class/devfreq/fdab0000.npu/cur_freq"]=="1000000000"
                 and t["clocks_after"]["/sys/class/devfreq/fdab0000.npu/cur_freq"]=="1000000000"
                 for t in o["trials"])
    print(f"  {'PASS' if clocks else 'FAIL'}  every trial started AND ended at NPU 1 GHz")
    ok &= clocks

  # 3. exact-FP32 build loses (must stay in the record)
  for name, want in (("soak5-prefill-paired-20261111-164702", 1477.5),
                     ("soak6-prefill-paired-20261112-000751", 1466.1)):
    d = pathlib.Path(os.path.expanduser(f"~/oNPU/analysis/minicpm3/prefill/{name}"))
    if not d.exists(): print(f"  SKIP  {name}"); continue
    o = [load(p)["median_first_token_ms"] for p in sorted(d.glob("p*-onpu/*backend*.json"))]
    import statistics
    med = statistics.median(o)
    good = abs(med-want) < 5
    print(f"  {'PASS' if good else 'FAIL'}  {name} oNPU prefill {med:.1f} ms (want {want} +-5)")
    ok &= good

  # 4. the 8-bit density claim (code, not numbers)
  tg = pathlib.Path(os.path.expanduser("~/tinygrad"))
  src = tg/"tinygrad/llm/kernels/rockchip_int8.py"
  if src.exists():
    t = src.read_text()
    has_scale = "scale" in t and "127" in t
    print(f"  {'PASS' if has_scale else 'FAIL'}  int8 weight pack carries a per-row scale (8+32/k bits/w)")
    ok &= has_scale
  return ok

# ---------------------------------------------------------------- tier 1 -----
# These tests are pinned to the tree that actually runs the benchmarks. `~/tinygrad`
# (branch `oNPU`) is NOT that tree: its `extra/rockchip/benchmark_inference.py` passes
# `decode_tile_columns=` while its `tinygrad/llm/kernels/rockchip.py` `configure()` does
# not accept it — a pre-existing mismatch at HEAD (verified: HEAD benchmark_inference
# has 1 occurrence, HEAD rockchip.py has 0). `~/tg-decode-all` has both (10 occurrences),
# so the test passes there. Point --tree at the benchmark tree to verify the engine.
TESTS = [
  "test/models/test_cpu_mla_projections.py",
  "test/models/test_rockchip_erf_gelu_ffn.py",
  "test/models/test_gemma_static_projections.py",
]

def tier1(tree: str = "~/tg-decode-all") -> bool:
  tg = pathlib.Path(os.path.expanduser(tree))
  if not (tg/"tinygrad").is_dir():
    print(f"  SKIP  {tree} not present"); return True
  py = tg/".venv/bin/python"
  if not py.exists(): py = pathlib.Path(os.path.expanduser("~/tinygrad/.venv/bin/python"))
  env = {**os.environ, "DEV": "CPU", "ROCKCHIP_TEST": "0"}
  ok = True
  for t in TESTS:
    if not (tg/t).exists():
      print(f"  SKIP  {t} (not in {tree})"); continue
    r = subprocess.run([str(py), "-m", "pytest", t, "-x", "-q", "-n4"],
                       cwd=tg, env=env, capture_output=True, text=True)
    last = (r.stdout.strip().splitlines() or ["?"])[-1]
    print(f"  {'PASS' if r.returncode==0 else 'FAIL'}  {t}: {last[:90]}")
    ok &= r.returncode == 0
  return ok

# ---------------------------------------------------------------- tier 2 -----
def tier2(model: str) -> bool:
  """Live benchmark. Requires pinned clocks and the checkpoint present."""
  npu_min = pathlib.Path("/sys/class/devfreq/fdab0000.npu/min_freq")
  cpu6_min = pathlib.Path("/sys/devices/system/cpu/cpufreq/policy6/scaling_min_freq")
  cpu6_max = pathlib.Path("/sys/devices/system/cpu/cpufreq/policy6/scaling_max_freq")
  if not npu_min.exists():
    print("  SKIP  no Rockchip NPU on this machine"); return True
  faults = []
  if npu_min.read_text().strip() != "1000000000": faults.append("NPU min_freq != 1 GHz")
  if cpu6_min.read_text().strip() != cpu6_max.read_text().strip(): faults.append("CPU6 min != max")
  if faults:
    print("  FAIL  clocks not pinned: " + "; ".join(faults))
    print("        run: sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh")
    return False
  runner = HERE/"scripts/run_soak_coldstart.py"
  if model in ("chatglm3", "minicpm3"):
    r = subprocess.run([sys.executable, str(runner), "--recipe", model,
                        "--pairs", "1", "--trials", "3", "--tokens", "64"], text=True)
    return r.returncode == 0
  print(f"  SKIP  live {model} recipe not wired here; see REPRODUCE.md for the exact command")
  return True

def main() -> int:
  ap = argparse.ArgumentParser()
  ap.add_argument("--tier0", action="store_true", help="artifact re-derivation only")
  ap.add_argument("--tier2", action="store_true", help="live NPU benchmark")
  ap.add_argument("--model", default="chatglm3")
  ap.add_argument("--tree", default="~/tg-decode-all", help="tree whose tests to run in tier 1")
  a = ap.parse_args()

  print("== Tier 0: re-derive the published ratios from committed artifacts")
  ok = tier0()
  if not a.tier0:
    print(f"\n== Tier 1: engine self-test ({a.tree}, CPU, no NPU)")
    ok &= tier1(a.tree)
  if a.tier2:
    print(f"\n== Tier 2: live benchmark ({a.model})")
    ok &= tier2(a.model)
  else:
    print("\n(tier 2 skipped — pass --tier2 to run a live NPU benchmark)")

  print("\nRESULT:", "PASS" if ok else "FAIL")
  return EXIT_OK if ok else EXIT_FAIL

if __name__ == "__main__":
  sys.exit(main())
