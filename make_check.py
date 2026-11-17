#!/usr/bin/env python3
"""oNPU quick check — reproduce a published claim from a clean checkout.

This is the "make test" for the publish pack. It deliberately separates the two kinds of
verification, because they have different requirements:

  Tier 0  artifact re-derivation   NO hardware, NO models. Reads the bundled cohort JSONs
                                   and recomputes the ratios in SCOREBOARD.md. Runs anywhere.
  Tier 1  engine self-test         CPU only. Runs tinygrad's own tests for the rockchip kernels.
  Tier 2  live benchmark           NPU. Needs a pinned-clock board + the model checkpoints.

Usage
  python3 make_check.py                 # tier 0 + tier 1 (safe anywhere)
  python3 make_check.py --tier0         # artifact re-derivation only (fast, no deps)
  python3 make_check.py --tier2 --model lfm   # live NPU run (see REPRODUCE.md first)
"""
import argparse, json, os, pathlib, re, subprocess, sys

HERE = pathlib.Path(__file__).resolve().parent
EXIT_OK, EXIT_FAIL = 0, 1

def load(p):
  return json.loads(pathlib.Path(p).read_text())

def local_scoreboard_ratios(markdown: str, model: str) -> tuple[float, float] | None:
  """Read the displayed local prefill/decode ratios for a model from SCOREBOARD.md."""
  sections = markdown.split("## 3. Local-level scoreboard", 1)
  if len(sections) != 2: return None
  section = sections[1].split("\n## ", 1)[0]
  for line in section.splitlines():
    fields = [field.strip() for field in line.strip().strip("|").split("|")]
    if len(fields) < 6 or fields[0].strip("* ") != model: continue
    values = []
    for field in fields[3:5]:
      match = re.search(r"\d+(?:\.\d+)?", field)
      if match is None: return None
      values.append(float(match.group()))
    return values[0], values[1]
  return None

def local_scoreboard_decode_ratio(markdown: str, model: str) -> float | None:
  """Read a decode-only local ratio from the Level-2 scoreboard."""
  sections = markdown.split("## 3. Local-level scoreboard", 1)
  if len(sections) != 2: return None
  section = sections[1].split("\n## ", 1)[0]
  for line in section.splitlines():
    fields = [field.strip() for field in line.strip().strip("|").split("|")]
    if len(fields) < 5 or fields[0].strip("* ") != model: continue
    match = re.search(r"\d+(?:\.\d+)?", fields[4])
    return float(match.group()) if match is not None else None
  return None

# ---------------------------------------------------------------- tier 0 -----
def tier0(root: pathlib.Path = HERE) -> bool:
  """Recompute the bundled publish claims. Missing or malformed evidence is a failure."""
  import math, statistics
  root = pathlib.Path(root)
  ok = True

  def check(label, got, want, tol=0.02):
    nonlocal ok
    good = isinstance(got, (int, float)) and math.isfinite(got) and abs(got - want) <= tol * want
    print(f"  {'PASS' if good else 'FAIL'}  {label}: {got!r} (want {want:.4f} +-{tol*100:.1f}%)")
    ok &= good

  def required_json(path, label):
    nonlocal ok
    if not path.is_file():
      print(f"  FAIL  missing required artifact: {label} ({path})")
      ok = False
      return None
    try:
      return load(path)
    except (OSError, json.JSONDecodeError) as exc:
      print(f"  FAIL  invalid required artifact: {label} ({exc})")
      ok = False
      return None

  def required_text(path, label):
    nonlocal ok
    if not path.is_file():
      print(f"  FAIL  missing required document: {label} ({path})")
      ok = False
      return None
    try:
      return path.read_text()
    except OSError as exc:
      print(f"  FAIL  unreadable required document: {label} ({exc})")
      ok = False
      return None

  scoreboard = required_text(root/"analysis/scoreboard-20261113/SCOREBOARD.md", "SCOREBOARD.md")
  def check_scoreboard_ratio(model, prefill, decode):
    nonlocal ok
    ratios = local_scoreboard_ratios(scoreboard, model) if scoreboard is not None else None
    if ratios is None:
      print(f"  FAIL  missing or malformed local ratio row in SCOREBOARD.md: {model}")
      ok = False
      return
    check(f"{model} SCOREBOARD local prefill ratio matches receipt", prefill, ratios[0], 0.001)
    check(f"{model} SCOREBOARD local decode ratio matches receipt", decode, ratios[1], 0.001)

  # 1. ChatGLM3-6B, both phases, same window (bundled soak-v18 receipt)
  chatglm_path = root/"analysis/scoreboard-20261113/receipts/soak-v18-chatglm3.json"
  d = required_json(chatglm_path, "ChatGLM3 soak-v18")
  if d is not None:
    pairs = d.get("pairs", [])
    if len(pairs) != 3:
      print(f"  FAIL  ChatGLM3 soak-v18 expected 3 pairs, got {len(pairs)}")
      ok = False
    elif all("onpu" in p and "rkllm" in p for p in pairs):
      o = [p["onpu"]["raw"]["median_first_token_ms"] for p in pairs]
      r = [p["rkllm"]["raw"]["median_first_token_ms"] for p in pairs]
      chatglm_prefill_ratio = statistics.median(r)/statistics.median(o)
      check("ChatGLM3 prefill ratio (local rival/oNPU)", chatglm_prefill_ratio, 1.2034, 0.001)
      dt = [p["onpu"]["raw"]["median_decode_tps"] for p in pairs]
      dr = [p["rkllm"]["raw"]["median_decode_tps"] for p in pairs]
      chatglm_decode_ratio = statistics.median(dt)/statistics.median(dr)
      check("ChatGLM3 decode ratio (oNPU/local rival)", chatglm_decode_ratio, 1.0115, 0.001)
      check_scoreboard_ratio("ChatGLM3-6B", chatglm_prefill_ratio, chatglm_decode_ratio)
    else:
      print("  FAIL  ChatGLM3 soak-v18 is missing an engine result")
      ok = False

  # 2. MiniCPM3 fp16-attention comparison; pool all 10 rival trials, not the median of two medians.
  p = root/"analysis/minicpm3/prefill/cohort-224828/onpu/onpu.json"
  o = required_json(p, "MiniCPM3 cohort-224828 oNPU")
  rk_paths = [p.parent.parent/"rkllm/rk_before.json", p.parent.parent/"rkllm/rk_before2.json"]
  rivals = [required_json(path, f"MiniCPM3 rival {path.name}") for path in rk_paths]
  if o is not None and all(r is not None for r in rivals):
    rival_prefill = [t["prefill_ms"] for r in rivals for t in r.get("measured", [])]
    rival_decode = [t["decode_tps"] for r in rivals for t in r.get("measured", [])]
    if len(rival_prefill) != 10 or len(rival_decode) != 10:
      print(f"  FAIL  MiniCPM3 expected 10 rival trials, got {len(rival_prefill)} prefill/{len(rival_decode)} decode")
      ok = False
    else:
      minicpm_prefill_ratio = statistics.median(rival_prefill)/o["median_first_token_ms"]
      minicpm_decode_ratio = o["median_decode_tps"]/statistics.median(rival_decode)
      check("MiniCPM3 prefill ratio (pooled rival trials/oNPU)", minicpm_prefill_ratio, 1.0701, 0.001)
      check("MiniCPM3 decode ratio (oNPU/pooled rival trials)", minicpm_decode_ratio, 1.0400, 0.001)
      check_scoreboard_ratio("MiniCPM3-4B", minicpm_prefill_ratio, minicpm_decode_ratio)
    trials = o.get("trials", [])
    distinct_counts = [len(set(t.get("generated_ids", []))) for t in trials]
    ids_ok = len(trials) == 8 and all(count == 4 for count in distinct_counts)
    print(f"  {'PASS' if ids_ok else 'FAIL'}  fp16 build emits 4 distinct ids/64 in all 8 trials: {distinct_counts}")
    ok &= ids_ok
    try:
      clocks = all(t["clocks_before"]["/sys/class/devfreq/fdab0000.npu/cur_freq"] == "1000000000"
                   and t["clocks_after"]["/sys/class/devfreq/fdab0000.npu/cur_freq"] == "1000000000"
                   for t in trials)
    except (KeyError, TypeError):
      clocks = False
      print(f"  {'PASS' if clocks else 'FAIL'}  every trial started AND ended at NPU 1 GHz")
      ok &= clocks

  # 3. MiniCPM3 shipped exact-build decode win (same-window paired cohort).
  hb_path = root/"analysis/session3/minicpm3-hb-soak/soak.json"
  hb = required_json(hb_path, "MiniCPM3 shipped decode soak-minicpm3-hb-v1")
  if hb is not None:
    pairs = hb.get("pairs", [])
    if len(pairs) != 3 or hb.get("accepted_pairs") != [1, 2, 3]:
      print(f"  FAIL  MiniCPM3 shipped decode expected 3 accepted pairs, got {hb.get('accepted_pairs')!r}")
      ok = False
    else:
      try:
        onpu = [p["onpu"]["raw"]["median_decode_tps"] for p in pairs]
        rival = [p["rkllm"]["raw"]["median_decode_tps"] for p in pairs]
        pair_ratios = [o/r for o, r in zip(onpu, rival)]
        paired_ratio = statistics.median(pair_ratios)
        ratio_of_medians = statistics.median(onpu)/statistics.median(rival)
        check("MiniCPM3 shipped exact decode paired-median ratio", paired_ratio, 1.0389, 0.001)
        check("MiniCPM3 shipped exact decode ratio of medians", ratio_of_medians, 1.0332, 0.001)
        all_pairs_ahead = all(o > r for o, r in zip(onpu, rival))
        print(f"  {'PASS' if all_pairs_ahead else 'FAIL'}  MiniCPM3 shipped decode wins all 3 accepted pairs")
        ok &= all_pairs_ahead
        row_ratio = local_scoreboard_decode_ratio(scoreboard, "MiniCPM3-4B exact shipped decode") if scoreboard is not None else None
        if row_ratio is None:
          print("  FAIL  missing MiniCPM3 exact shipped decode ratio row in SCOREBOARD.md")
          ok = False
        else:
          check("MiniCPM3 exact shipped decode SCOREBOARD ratio matches receipt", paired_ratio, row_ratio, 0.001)
        ref_path = root/"analysis/minicpm3/recorded_reference.json"
        ref = required_json(ref_path, "MiniCPM3 recorded decode reference")
        reference_ids = ref.get("reference_ids") if ref is not None else None
        measured = [t for p in pairs for t in p["onpu"]["raw"]["trials"] if not t.get("warmup")]
        ids_match = (isinstance(reference_ids, list) and len(reference_ids) == 64 and len(measured) == 9
                     and all(t.get("generated_ids") == reference_ids for t in measured))
        print(f"  {'PASS' if ids_match else 'FAIL'}  all 9 shipped decode trials match the 64-token recorded reference")
        ok &= ids_match
        submits_match = len(measured) == 9 and all(t.get("decode_submits") == 19656 for t in measured)
        print(f"  {'PASS' if submits_match else 'FAIL'}  all 9 trials record 19,656 submits for 63 decode steps (312/step)")
        ok &= submits_match
      except (KeyError, TypeError, ZeroDivisionError) as exc:
        print(f"  FAIL  invalid MiniCPM3 shipped decode receipt: {exc}")
        ok = False

  # 4. exact-FP32 build loses (both source cohorts are required)
  for name, want in (("soak5-prefill-paired-20261111-164702", 1477.5),
                     ("soak6-prefill-paired-20261112-000751", 1466.1)):
    directory = root/"analysis/minicpm3/prefill"/name
    files = sorted(directory.glob("p*-onpu/*backend*.json"))
    if not files:
      print(f"  FAIL  missing required artifacts for {name} ({directory})")
      ok = False
      continue
    try:
      values = [load(path)["median_first_token_ms"] for path in files]
      med = statistics.median(values)
      good = abs(med-want) < 5
      print(f"  {'PASS' if good else 'FAIL'}  {name} oNPU prefill {med:.1f} ms (want {want} +-5)")
      ok &= good
    except (OSError, KeyError, TypeError, json.JSONDecodeError) as exc:
      print(f"  FAIL  invalid artifacts for {name}: {exc}")
      ok = False

  # 5. bundled tinygrad kernel snapshot proves the per-row scale construction.
  src = root/"patches/tg-decode-all-20261110-session4/tinygrad/llm/kernels/rockchip_int8.py"
  if not src.is_file():
    print(f"  FAIL  missing required source snapshot: {src}")
    ok = False
  else:
    source = src.read_text()
    has_scale = "scales[row]=scale_out[row]" in source and "largest/127.0f" in source
    print(f"  {'PASS' if has_scale else 'FAIL'}  int8 quantization computes per-row scale (8+32/k bits/w)")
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
    print(f"  FAIL  required tinygrad tree not present: {tree}")
    return False
  py = tg/".venv/bin/python"
  if not py.exists(): py = pathlib.Path(os.path.expanduser("~/tinygrad/.venv/bin/python"))
  if not py.is_file():
    print(f"  FAIL  required test interpreter not present: {py}")
    return False
  missing = [t for t in TESTS if not (tg/t).is_file()]
  for t in missing:
    print(f"  FAIL  required Tier 1 test missing: {tg/t}")
  if missing:
    return False
  env = {**os.environ, "DEV": "CPU", "ROCKCHIP_TEST": "0"}
  ok = True
  for t in TESTS:
    r = subprocess.run([str(py), "-m", "pytest", t, "-x", "-q", "-n12"],
                       cwd=tg, env=env, capture_output=True, text=True)
    last = ((r.stdout + "\n" + r.stderr).strip().splitlines() or ["?"])[-1]
    print(f"  {'PASS' if r.returncode==0 else 'FAIL'}  {t}: {last[:90]}")
    ok &= r.returncode == 0
  return ok

# ---------------------------------------------------------------- tier 2 -----
def clock_faults(sys_root: pathlib.Path = pathlib.Path("/sys")) -> tuple[bool, list[str]]:
  """Return whether an NPU exists and any preflight clock/gov faults."""
  sys_root = pathlib.Path(sys_root)
  devfreq = {
    "NPU": sys_root/"class/devfreq/fdab0000.npu",
    "DDR": sys_root/"class/devfreq/dmc",
    "GPU": sys_root/"class/devfreq/fb000000.gpu",
  }
  if not devfreq["NPU"].is_dir():
    return False, ["no Rockchip NPU on this machine"]
  faults = []
  for label, path, expected in (("NPU", devfreq["NPU"], "1000000000"),
                                ("DDR", devfreq["DDR"], "2112000000"),
                                ("GPU", devfreq["GPU"], "1000000000")):
    if not path.is_dir():
      faults.append(f"{label} devfreq domain is missing")
      continue
    for field in ("min_freq", "max_freq"):
      try:
        value = (path/field).read_text().strip()
      except OSError:
        value = None
      if value != expected:
        faults.append(f"{label} {field}={value!r}, expected {expected}")
  for policy in ("policy0", "policy4", "policy6"):
    path = sys_root/"devices/system/cpu/cpufreq"/policy
    try:
      governor = (path/"scaling_governor").read_text().strip()
      current = (path/"scaling_cur_freq").read_text().strip()
      maximum = (path/"scaling_max_freq").read_text().strip()
      hardware_max = (path/"cpuinfo_max_freq").read_text().strip()
      if governor != "performance":
        faults.append(f"{policy} governor={governor!r}, expected 'performance'")
      if maximum != hardware_max:
        faults.append(f"{policy} scaling_max_freq={maximum}, hardware max={hardware_max}")
      if current != maximum:
        faults.append(f"{policy} current={current}, max={maximum}")
    except OSError as exc:
      faults.append(f"{policy} clock state unreadable: {exc}")
  for core in range(8):
    path = sys_root/f"devices/system/cpu/cpu{core}/cpuidle/state1/disable"
    try:
      disabled = path.read_text().strip()
    except OSError:
      disabled = None
    if disabled != "1":
      faults.append(f"cpu{core} cpuidle state1 disable={disabled!r}, expected '1'")
  return True, faults

def tier2(model: str) -> bool:
  """Live benchmark. Requires pinned clocks and the checkpoint present."""
  has_npu, faults = clock_faults()
  if not has_npu:
    print("  FAIL  " + faults[0])
    return False
  if faults:
    print("  FAIL  clocks not pinned: " + "; ".join(faults))
    print(f"        run: sudo {HERE/'scripts/prepare_clocks_rk3588.sh'}")
    return False
  runner = HERE/"scripts/run_soak_coldstart.py"
  if model in ("chatglm3", "minicpm3"):
    if not runner.is_file():
      print(f"  FAIL  live benchmark runner missing: {runner}")
      return False
    r = subprocess.run([sys.executable, str(runner), "--recipe", model,
                        "--pairs", "1", "--trials", "3", "--tokens", "64"], text=True)
    return r.returncode == 0
  print(f"  FAIL  live {model} recipe not wired here; use REPRODUCE.md to run a supported recipe")
  return False

def main() -> int:
  ap = argparse.ArgumentParser()
  ap.add_argument("--tier0", action="store_true", help="artifact re-derivation only")
  ap.add_argument("--tier2", action="store_true", help="live NPU benchmark")
  ap.add_argument("--model", default="chatglm3")
  ap.add_argument("--tree", default="~/tg-decode-all", help="tree whose tests to run in tier 1")
  a = ap.parse_args()

  print("== Tier 0: re-derive selected ratios from bundled artifacts and check the scorecard")
  ok = tier0()
  if not a.tier0:
    print(f"\n== Tier 1: engine self-test ({a.tree}, CPU, no NPU)")
    ok &= tier1(a.tree)
  if a.tier2:
    if ok:
      print(f"\n== Tier 2: live benchmark ({a.model})")
      ok &= tier2(a.model)
    else:
      print(f"\nFAIL  Tier 2 ({a.model}) not started because an earlier verification tier failed")
  else:
    print("\n(tier 2 skipped — pass --tier2 to run a live NPU benchmark)")

  print("\nRESULT:", "PASS" if ok else "FAIL")
  return EXIT_OK if ok else EXIT_FAIL

if __name__ == "__main__":
  sys.exit(main())
