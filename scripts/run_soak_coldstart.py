#!/usr/bin/env python3
"""Soak-controlled cold-start protocol: give each engine the SAME starting state.

PROBLEM this solves
-------------------
Trials run in sequence, so later trials are hotter and slower. An n=3 cohort
samples only the coolest trials and overstates throughput by ~7.7%. That is why
every historical RKLLM reference (n=3) read ~5.04 tok/s while a 20-trial pool
reads 4.7790. Two engines measured hours apart, or for different durations, are
therefore not comparable -- the gap (~5%) is comparable to the bias.

METHOD
------
For each measurement:
  1. Cool to TARGET_C (soak to a fixed starting temperature), with NPU idle.
  2. Confirm clocks are pinned.
  3. Run the engine's FIRST N measured trials only.
  4. Record temperature and per-trial throughput.

Because both engines start from the same temperature and contribute the same
number of trials, the comparison is like-for-like, and the reference it produces
is reproducible rather than dependent on session history.

SAFETY: refuses to run if a benchmark is active; single-owner via a lockfile.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import statistics
import subprocess
import sys
import time
from pathlib import Path

ZONE = Path("/sys/class/thermal/thermal_zone0/temp")
NPU_MIN = Path("/sys/class/devfreq/fdab0000.npu/min_freq")
CPU6 = Path("/sys/devices/system/cpu/cpufreq/policy6/scaling_cur_freq")

ROOT = Path("/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106")
TREE = Path("/home/orangepi/tg-decode-all")
CKPT = Path("/home/orangepi/vlm-bench/baseline-20261021/checkpoints/ChatGLM3-6B/chatglm3-6b.Q8_0.gguf")
TOKENS = Path("/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/"
              "staged/chatglm-mapped-weights-v1/chatglm3-6b.tokens")
RKMODEL = ROOT / "artifacts/chatglm3-6b-rk3588-w8a8-opt0.rkllm"

# ------------------------------------------------------------------ recipes --
# A recipe pins everything model-specific: checkpoint + sha256, tokenised prompt,
# RKLLM artifact/runner, the per-model oNPU CLI flags and the recorded env. The
# protocol numbers (context/tokens/warmups/runs/target) stay on the command line so
# both engines always get identical measurement settings.
MINI_ROOT = Path("/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023")
MINICPM3_CKPT = Path("/home/orangepi/vlm-bench/baseline-20261021/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf")
MINICPM3_TOKENS = MINI_ROOT / "staged/w8a8-missing-domains-v1/minicpm3-4b.tokens"
MINICPM3_RKMODEL = ROOT / "artifacts/MiniCPM3-4B_RK3588_w8a8.rkllm"

RECIPES: dict[str, dict] = {
    # The shipped ChatGLM3 stack (soak-v13..v18). Do not change: soak-v18 is the
    # recorded reference for this recipe.
    "chatglm3": {
        "checkpoint": CKPT,
        "checkpoint_sha256": "ff3a1fdb079623ce66db88c005d7cc4c03aa0640e01cac5418cdaa2e9271973b",
        "tokens": TOKENS,
        "rkllm": RKMODEL,
        "rkllm_runner": "greedy",
        "tile_columns": "24576",
        "onpu_args": [
            "--fuse-projections", "--cpu-attention", "--native-replay", "--fused-qkv", "--cpu-norm",
            "--split-down", "--cpu-fast-softmax", "--cache-cleaning", "--wake-helper",
            "--share-projection-weights", "--cpu-pool", "--cpu-prefill-pool",
            "--fused-ffn", "--defer-weight-realization", "--file-backed-cpu-weights",
            "--fused-swiglu-ffn", "--cpu-q8-embedding",
        ],
        "onpu_env": {
            "ONPU_WIDE_RAW_SWIGLU": "1", "ONPU_NPU_DOMAINS": "3", "ONPU_NPU_DOMAIN_BYTES": "3221225472",
            "ONPU_VECTOR_SIGMOID": "1", "ONPU_CPU_DECODE_POOL": "1", "ONPU_HOST_POOL_WFE": "1",
            "ONPU_EXP2_FAST_PATH": "1", "ONPU_GROUPED_DECODE_DOWN": "1", "ONPU_CPU_RMS_ALL_ROWS": "1",
            "ONPU_INT8_DECODE_NARROW_CBUF": "1", "ONPU_MERGE_SUBMITS": "2",
            "ONPU_WIDE_RAW_SWIGLU_DECODE": "1", "ONPU_DECODE_FUSED_QKV_ROPE": "1",
            "ONPU_REPLAY_FAST_VALID": "1", "ONPU_BLOCK_DOMAIN_ORDER": "1",
            "ONPU_INT8_REUSE_ACTIVATION": "1",
        },
    },
    # MiniCPM3-4B: the recorded best recipe (clean 2407.2 ms / 5.3807 tok/s cohort
    # measured on /home/orangepi/tinygrad; the q-split default pooled cohort read
    # 2300.4 ms / 5.3089). The session-2/3 model-agnostic levers (merge submits,
    # block-major domain order, fast replay valid) are on by default and are expected
    # to transfer; override any with --env NAME=0 for a baseline arm.
    "minicpm3": {
        "checkpoint": MINICPM3_CKPT,
        "checkpoint_sha256": "a7741eca9cf158d51c7a55da432b0609382b16fe9134aa7e1308f09784f56215",
        "tokens": MINICPM3_TOKENS,
        "rkllm": MINICPM3_RKMODEL,
        "rkllm_runner": "official",  # recorded MiniCPM3 RKLLM reference: 5.785 tok/s / 1461.6 ms TTFT
        "tile_columns": "24384",
        "onpu_args": [
            "--fuse-projections", "--cpu-attention", "--native-replay", "--fused-qkv", "--cpu-norm",
            "--split-down", "--cpu-fast-softmax", "--cache-cleaning", "--wake-helper",
            "--share-projection-weights", "--cpu-pool", "--cpu-prefill-pool",
            "--fused-ffn", "--defer-weight-realization", "--file-backed-cpu-weights",
            "--fused-swiglu-ffn", "--fused-swiglu-decode", "--trim-preparation-cache",
            "--cpu-mla-weights", "--cpu-mla-attention", "--cpu-mla-projections", "--cpu-mla-pack-once",
            "--cpu-mla-decode-pool",
        ],
        "onpu_env": {
            # recorded MiniCPM3 recipe (run_onpu_minicpm_only.sh)
            "ONPU_MLA_CAUSAL_WORK": "1", "ONPU_MLA_FUSED_SOFTMAX": "1", "ONPU_CPU_MLA_PROJECTION_POOL": "1",
            "ONPU_SWIGLU_PREFILL_ROWS": "4", "ONPU_FFN_PACKED_UPLOAD": "1",
            "ONPU_INT8_NATURAL2304": "1", "ONPU_INT8_SDK_PREFILL": "0",
            "ONPU_NPU_DOMAINS": "3", "ONPU_NPU_DOMAIN_BYTES": "3221225472",
            "ONPU_CPU_TOKEN_INPUTS": "1", "ONPU_ZERO_PAD_VIEWS": "1",
            "ONPU_REPLAY_BORROW_OUTPUTS": "1", "ONPU_REPLAY_BORROW_BATCH": "1",
            "ONPU_REPLAY_NATIVE_FROM": "1", "ONPU_REPLAY_NATIVE_FROM_LARGE": "1",
            "ONPU_INT8_DECODE_NARROW_CBUF": "0", "ONPU_SWIGLU_K_SPLIT": "0", "ONPU_SHARED_HOST_POOL": "0",
            # model-agnostic session-2/3 levers, expected to transfer (override with --env NAME=0)
            "ONPU_MERGE_SUBMITS": "2", "ONPU_REPLAY_FAST_VALID": "1", "ONPU_BLOCK_DOMAIN_ORDER": "1",
            # session-4 MiniCPM3 stack (soak-minicpm3-hb-v1 decode win + validated prefill levers)
            "ONPU_MLA_HEAD_BLOCK": "4", "ONPU_MLA_PROJ_BLOCKED": "1", "ONPU_MLA_QK_SOFTMAX": "1",
            "ONPU_MLA_FUSED_ATTN": "1", "ONPU_MLA_FUSED_QUERY": "1",
            "ONPU_CPU_RMS_ALL_WIDTHS": "1", "ONPU_HOST_REALIZE_NORM_WEIGHTS": "1",
            "ONPU_NORM_QUANT_DECODE": "1", "ONPU_FFN_GROUP_POOL_ALL": "1", "ONPU_FFN_DOWN_MERGE": "1",
            "ONPU_CPU_RMS_ALL_ROWS": "1", "ONPU_CPU_DECODE_POOL": "1", "ONPU_HOST_POOL_WFE": "1",
        },
    },
}


def temp_c() -> int:
    return int(ZONE.read_text().strip()) // 1000


def say(msg: str) -> None:
    print(f"[{time.strftime('%H:%M:%S')}] {msg}", flush=True)


def benchmark_active() -> bool:
    """Scan every process's cmdline directly.

    pgrep -x is unreliable here: the venv interpreter's comm is `python`, and a
    match on the wrong name silently lets this script run concurrently with a
    live benchmark, corrupting both. Enumerate /proc instead.
    """
    me = os.getpid()
    for entry in Path("/proc").iterdir():
        if not entry.name.isdigit():
            continue
        pid = int(entry.name)
        if pid == me:
            continue
        try:
            cmd = (entry / "cmdline").read_bytes().replace(b"\0", b" ").decode(errors="replace")
        except OSError:
            continue
        # Match on the EXECUTED MODULE, not on substrings of the whole
        # cmdline: a shell wrapper or editor whose arguments merely mention
        # "benchmark_inference" would otherwise register as a live benchmark
        # (this exact false positive aborted the run twice).
        argv = cmd.split()
        if "-m" in argv:
            i = argv.index("-m")
            if i + 1 < len(argv) and argv[i + 1] == "extra.rockchip.benchmark_inference":
                return True
        for a in argv[:3]:
            if a.endswith("run_rkllm_bench.py"):
                return True
    return False


def clocks_pinned() -> bool:
    # min_freq, not cur_freq: the rknpu driver lowers cur_freq to 800 MHz under
    # thermal load regardless of the pin, and that costs only ~0.5%. Aborting on
    # it discarded a completed measurement (pair 2 of this run).
    return (NPU_MIN.read_text().strip() == "1000000000"
            and CPU6.read_text().strip() in ("2256000", "2208000"))


def cool_to(target: int, timeout_s: int = 1800) -> bool:
    t0 = time.time()
    while time.time() - t0 < timeout_s:
        t = temp_c()
        if t <= target:
            say(f"  cooled to {t}C (target {target}C)")
            return True
        time.sleep(10)
    say(f"  COOL TIMEOUT at {temp_c()}C (target {target}C)")
    return False


def onpu_command(out: Path, runs: int, tokens: int, tree: Path, recipe: dict) -> list[str]:
    """The exact oNPU benchmark command for a recipe (also printed by --dry-run)."""
    return [
        "taskset", "-c", "4-7", "/home/orangepi/tinygrad/.venv/bin/python",
        "-m", "extra.rockchip.benchmark_inference",
        "--checkpoint", str(recipe["checkpoint"]), "--input", str(recipe["tokens"]), "--device", "CPU",
        "--prefill", "on", "--decode", "on", "--context", "512", "--tokens", str(tokens),
        "--warmups", "2", "--runs", str(runs), "--precision", "int8",
        "--tile-columns", recipe["tile_columns"], "--chunk-size", "128",
        *recipe["onpu_args"],
        "--report", str(out / "backend.json"),
    ]


def onpu_env(tree: Path, recipe: dict, extra_env: dict[str,str] | None = None) -> dict[str,str]:
    """The exact oNPU benchmark environment for a recipe (also printed by --dry-run)."""
    return {**os.environ,
            "ONPU_BENCHMARK_CHECKPOINT_SHA256": recipe["checkpoint_sha256"],
            "ONPU_EVIDENCE_RUN": "soak", "DEV": "CPU", "HALF": "1", "JIT": "1",
            "CAPTURING": "1", "PARALLEL": "0", "DEBUG": "0", "PROFILE": "0",
            "VIZ": "0", "PYTHONPATH": str(tree), "PYTHONDONTWRITEBYTECODE": "1",
            **recipe["onpu_env"],
            **(extra_env or {})}


def run_onpu(out: Path, runs: int, tokens: int = 64, tree: Path | None = None,
             extra_env: dict[str,str] | None = None, recipe: dict | None = None) -> dict | None:
    recipe = recipe or RECIPES["chatglm3"]
    out.mkdir(parents=True, exist_ok=True)
    tree = tree or TREE
    cmd = onpu_command(out, runs, tokens, tree, recipe)
    env = onpu_env(tree, recipe, extra_env)
    with (out / "backend.log").open("w") as log:
        rc = subprocess.run(cmd, cwd=tree, env=env, stdout=log, stderr=subprocess.STDOUT).returncode
    if rc != 0:
        say(f"  onpu rc={rc} (see {out}/backend.log)")
        return None
    d = json.loads((out / "backend.json").read_text())
    trials = [x for x in d.get("trials", []) if not x.get("warmup")]
    return {"trial_tps": [x["decode_tps"] for x in trials], "raw": d}


def rkllm_command(out: Path, runs: int, tokens: int, recipe: dict) -> list[str]:
    """The exact RKLLM command for a recipe (also printed by --dry-run)."""
    return ["/home/orangepi/tinygrad/.venv/bin/python", str(ROOT / "run_rkllm_bench.py"),
            "--model", str(recipe["rkllm"]), "--tokens", str(recipe["tokens"]),
            "--new-tokens", str(tokens), "--warmups", "2", "--runs", str(runs),
            "--runner", recipe["rkllm_runner"],
            "--report", str(out / f"rkllm-{recipe['rkllm_runner']}.json")]


def run_rkllm(out: Path, runs: int, tokens: int = 64, recipe: dict | None = None) -> dict | None:
    recipe = recipe or RECIPES["chatglm3"]
    out.mkdir(parents=True, exist_ok=True)
    cmd = rkllm_command(out, runs, tokens, recipe)
    env = {k: v for k, v in os.environ.items() if k != "LD_PRELOAD"}
    with (out / "run.log").open("w") as log:
        rc = subprocess.run(cmd, cwd=ROOT, env=env, stdout=log, stderr=subprocess.STDOUT).returncode
    if rc != 0:
        say(f"  rkllm rc={rc} (see {out}/run.log)")
        return None
    d = json.loads((out / f"rkllm-{recipe['rkllm_runner']}.json").read_text())
    rows = [x for x in (d.get("measured") or d.get("runs") or []) if not x.get("warmup")]
    return {"trial_tps": [x["decode_tps"] for x in rows], "raw": d}


def prewarm(target: int, timeout_s: int = 420) -> bool:
    """Heat the SoC to the target before pair 1.

    cool_to() returns as soon as the temperature is <= target, so a box sitting at
    ambient (e.g. 49C) would start pair 1 below target and the pair would be
    rejected on a >2C start gap (soak-v17 pair 1). Raising the box to the target
    first removes that failure mode: every arm then starts at the target.
    """
    if temp_c() >= target - 1:
        say(f"  prewarm: already at {temp_c()}C (target {target}C)")
        return True
    t0 = time.time()
    while time.time() - t0 < timeout_s:
        # 20 s of pure integer spin on the benchmark cores: heats the SoC without
        # touching the NPU, the checkpoint or the tinygrad cache.
        subprocess.run(["taskset", "-c", "4-7", "/home/orangepi/tinygrad/.venv/bin/python", "-c",
                        "import time\nt=time.time()\nwhile time.time()-t<20: pass"], check=False)
        say(f"  prewarm: {temp_c()}C / {target}C")
        if temp_c() >= target - 1:
            return True
    say(f"  prewarm: timed out at {temp_c()}C (target {target}C)")
    return False


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--target-c", type=int, default=55,
                    help="cool to this temperature before every measurement")
    ap.add_argument("--runs", type=int, default=5, help="measured trials per measurement")
    ap.add_argument("--tokens", type=int, default=64,
                    help="output tokens per request; 64 is oNPU's best case, 256 is realistic")
    ap.add_argument("--pairs", type=int, default=3)
    ap.add_argument("--max-temp-gap", type=int, default=2,
                    help="reject a pair whose arms started more than this many degrees apart")
    ap.add_argument("--out", default=str(ROOT / "runs/soak-coldstart-20261108-v1"))
    ap.add_argument("--env", action="append", default=[], metavar="K=V",
                    help="extra env for the oNPU arm (repeatable; candidate flags)")
    ap.add_argument("--tree", default=str(TREE),
                    help="benchmark tree to run the oNPU arm from (default: official)")
    ap.add_argument("--recipe", choices=sorted(RECIPES), default="chatglm3",
                    help="model recipe: chatglm3 (shipped stack) or minicpm3")
    ap.add_argument("--prewarm", action="store_true",
                    help="heat the box to --target-c before pair 1 (avoids the soak-v17 "
                         "pair-1 start-gap rejection)")
    ap.add_argument("--dry-run", action="store_true",
                    help="print the exact oNPU/RKLLM commands + env for the recipe, run nothing")
    ap.add_argument("--force", action="store_true",
                    help="overwrite an existing soak.json in --out (refused by default)")
    args = ap.parse_args()
    recipe = RECIPES[args.recipe]
    out_root = Path(args.out)
    if args.dry_run:
        print(f"recipe: {args.recipe}")
        print("oNPU command:")
        print("  " + " ".join(onpu_command(out_root, args.runs, args.tokens, Path(args.tree), recipe)))
        print("oNPU env (recipe + protocol; parent env inherited):")
        for key in sorted(recipe["onpu_env"]):
            print(f"  {key}={recipe['onpu_env'][key]}")
        print("  ONPU_BENCHMARK_CHECKPOINT_SHA256=" + recipe["checkpoint_sha256"])
        print("RKLLM command:")
        print("  " + " ".join(rkllm_command(out_root, args.runs, args.tokens, recipe)))
        return 0
    out_root.mkdir(parents=True, exist_ok=True)
    # Refuse to clobber a completed run: --out defaults to a directory that
    # already holds a real cohort, so a forgotten --out would destroy evidence.
    if (out_root / "soak.json").exists() and not args.force:
        say(f"ABORT: {out_root/'soak.json'} exists; pass a new --out or --force")
        return 2

    if benchmark_active():
        say("ABORT: another benchmark is running")
        return 2
    lock = out_root / ".lock"
    try:
        fd = os.open(lock, os.O_CREAT | os.O_EXCL | os.O_WRONLY)
        os.write(fd, str(os.getpid()).encode())
        os.close(fd)
    except FileExistsError:
        say("ABORT: soak run already active (remove .lock if stale)")
        return 2
    # Always drop the lock, including on the abort paths and on Ctrl-C. Every
    # completed run before this left its .lock behind, so a re-used --out would
    # abort on a lock whose owner had long exited.
    import atexit
    atexit.register(lambda: lock.unlink(missing_ok=True))

    say(f"=== soak cold-start: {args.pairs} pairs, {args.runs} trials each, "
        f"target {args.target_c}C ===")

    soak_runner = Path(__file__).resolve()
    results = {"recipe": args.recipe, "target_c": args.target_c, "runs": args.runs,
               "tree": str(Path(args.tree).resolve()), "tokens": args.tokens, "extra_env": args.env,
               "checkpoint": str(recipe["checkpoint"]), "checkpoint_sha256": recipe["checkpoint_sha256"],
               "tokens_file": str(recipe["tokens"]), "rkllm_model": str(recipe["rkllm"]),
               "rkllm_runner": recipe["rkllm_runner"], "soak_runner": str(soak_runner),
               "soak_runner_sha256": hashlib.sha256(soak_runner.read_bytes()).hexdigest(), "pairs": []}
    if args.prewarm:
        if not prewarm(args.target_c):
            say("ABORT: could not prewarm to target")
            return 2
    for i in range(1, args.pairs + 1):
        pair = {"pair": i}
        for engine, fn in (("onpu", run_onpu), ("rkllm", run_rkllm)):
            if benchmark_active():
                say("ABORT: benchmark appeared mid-run")
                break
            # Retry briefly: the driver transiently reports CPU6 at 2208000
            # while settling, which aborted two completed pairs in this run.
            ok=False
            for _ in range(6):
                if clocks_pinned(): ok=True; break
                time.sleep(5)
            if not ok:
                say("ABORT: clocks lost their pin (sustained)")
                break
            if not cool_to(args.target_c):
                say("  skipping measurement (could not cool)")
                pair[engine] = None
                continue
            t_before = temp_c()
            say(f"  {engine} start ({t_before}C)")
            extra_env = {}
            for item in args.env:
                k, _, v = item.partition("=")
                if k: extra_env[k.strip()] = v.strip()
            r = fn(out_root / f"p{i}-{engine}", args.runs, args.tokens, args.tree, extra_env, recipe) if engine=="onpu" \
                else fn(out_root / f"p{i}-{engine}", args.runs, args.tokens, recipe)
            if r:
                r["temp_before_c"] = t_before
                r["temp_after_c"] = temp_c()
                say(f"  {engine} done ({temp_c()}C) median "
                    f"{statistics.median(r['trial_tps']):.4f}")
            pair[engine] = r
        results["pairs"].append(pair)

    (out_root / "soak.json").write_text(json.dumps(results, indent=1))
    say(f"=== written to {out_root/'soak.json'} ===")

    ratios = []
    rejected = []
    print()
    print(f"{'pair':6s} {'oNPU':>9s} {'RKLLM':>9s} {'ratio':>8s} {'gap%':>7s} {'dT':>5s}")
    print("-" * 50)
    for p in results["pairs"]:
        o, k = p.get("onpu"), p.get("rkllm")
        if not o or not k:
            print(f"{p['pair']:<6d} {'incomplete':>40s}")
            continue
        om = statistics.median(o["trial_tps"])
        km = statistics.median(k["trial_tps"])
        dt = abs(o.get("temp_before_c", 0) - k.get("temp_before_c", 0))
        p["temp_gap_c"] = dt
        if dt > args.max_temp_gap:
            # Enforce the documented rejection rule instead of merely accepting
            # the flag: arms that started far apart are not temperature-matched.
            p["rejected"] = "temp_gap"
            rejected.append(p["pair"])
            print(f"{p['pair']:<6d} {om:9.4f} {km:9.4f} {om/km:8.4f} {100*(om/km-1):+7.2f} {dt:5d}"
                  f"  REJECTED (>{args.max_temp_gap}C)")
            continue
        ratios.append(om / km)
        print(f"{p['pair']:<6d} {om:9.4f} {km:9.4f} {om/km:8.4f} {100*(om/km-1):+7.2f} {dt:5d}")
    if rejected:
        print(f"  {len(rejected)} pair(s) rejected on temperature gap: {rejected}")
    # Re-write now that temp_gap_c/rejected are recorded, so the artifact carries
    # the same acceptance decision that was printed.
    results["max_temp_gap_c"] = args.max_temp_gap
    results["accepted_pairs"] = [p["pair"] for p in results["pairs"] if not p.get("rejected")
                                 and p.get("onpu") and p.get("rkllm")]
    (out_root / "soak.json").write_text(json.dumps(results, indent=1))
    if ratios:
        print()
        print(f"  paired median ratio {statistics.median(ratios):.4f} "
              f"= oNPU {100*(statistics.median(ratios)-1):+.2f}% vs RKLLM")
        if len(ratios) > 1:
            print(f"  spread {min(ratios):.4f}..{max(ratios):.4f} "
                  f"(sd {statistics.stdev(ratios):.4f})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
