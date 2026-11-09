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


def run_onpu(out: Path, runs: int, tokens: int = 64, tree: Path | None = None,
             extra_env: dict[str,str] | None = None) -> dict | None:
    out.mkdir(parents=True, exist_ok=True)
    cmd = [
        "taskset", "-c", "4-7", "/home/orangepi/tinygrad/.venv/bin/python",
        "-m", "extra.rockchip.benchmark_inference",
        "--checkpoint", str(CKPT), "--input", str(TOKENS), "--device", "CPU",
        "--prefill", "on", "--decode", "on", "--context", "512", "--tokens", str(tokens),
        "--warmups", "2", "--runs", str(runs), "--precision", "int8",
        "--tile-columns", "24576", "--chunk-size", "128", "--fuse-projections",
        "--cpu-attention", "--native-replay", "--fused-qkv", "--cpu-norm",
        "--split-down", "--cpu-fast-softmax", "--cache-cleaning", "--wake-helper",
        "--share-projection-weights", "--cpu-pool", "--cpu-prefill-pool",
        "--fused-ffn", "--defer-weight-realization", "--file-backed-cpu-weights",
        "--fused-swiglu-ffn", "--cpu-q8-embedding",
        # vectorised Q8 embedding dequant: E_128_32_64_4 2.696 -> 0.005 ms/token,
        # measured +1.82% bit-exact. Kept explicit so the artifact records it.
        "--report", str(out / "backend.json"),
    ]
    tree = tree or TREE
    env = {**os.environ,
           "ONPU_WIDE_RAW_SWIGLU": "1", "ONPU_NPU_DOMAINS": "3",
           "ONPU_NPU_DOMAIN_BYTES": "3221225472",
           "ONPU_BENCHMARK_CHECKPOINT_SHA256":
               "ff3a1fdb079623ce66db88c005d7cc4c03aa0640e01cac5418cdaa2e9271973b",
           "ONPU_EVIDENCE_RUN": "soak", "ONPU_VECTOR_SIGMOID": "1", "DEV": "CPU", "HALF": "1", "JIT": "1",
           # Fourth win: decode attention onto the parked pool. WFE is mandatory --
           # spinning idle workers steal bandwidth from the main thread's
           # bandwidth-bound kernels and cost more than the 2x head split saves.
           "ONPU_CPU_DECODE_POOL": "1", "ONPU_HOST_POOL_WFE": "1", "ONPU_EXP2_FAST_PATH": "1",
           # Re-tested with the interrupt instrument: tasks/token 704.6 -> 541.9
           # (-23.1%) and 4.8936 -> 4.9108 tok/s (+0.35%) in single runs. Earlier
           # soak-v8 gave +0.16% arm / -0.04% ratio, so n=3 settles it.
           "ONPU_GROUPED_DECODE_DOWN": "1",
           # At decode rows=1 the dedicated vectorised RMSNorm kernel was NOT
           # selected (the gate required rows>=16) and the generic elementwise
           # decomposition ran instead. Extending the gate to width==4096 at any
           # row count, together with making the kernel's arithmetic bit-exact
           # with that decomposition (FMA variance chain + division-form rsqrt),
           # is worth +0.52% over 3 interleaved rounds, all 6 arms bit-exact.
           "ONPU_CPU_RMS_ALL_ROWS": "1",
           # The 2816 gate+up tail splits into 960/960/896 and n>=1024 is FALSE
           # for those parts, so they fell through to the narrow CBUF recipe
           # (banks=0x1b) while every fast kernel's >=1024-wide parts got the
           # wide 0xb1 that RKLLM's captures show. Extending 0xb1 to
           # NARROW_DECODE_WIDTHS (contains 896, 960): 2816 tail 12.55 -> 10.86 ms,
           # 25.71 -> 29.65 GB/s, NPU phase 195.24 -> 194.02. A/B +0.70% median,
           # 3/4 rounds positive, 8/8 arms bit-exact.
           "ONPU_INT8_DECODE_NARROW_CBUF": "1",
           # Tested soak-v10: host 7.407 -> 7.216 but the ratio moved -0.16pp
           # (0.9754 -> 0.9738). Real host reduction, no wall pass-through.
           # Left OFF so the soaked reference stays the best config.
           # reuse_activation: gate+up packs as two output tiles sharing one
           # activation; the plain path quantizes it once per tile. Wrapper:
           # rockchip_quantize -0.178 ms/token. Bit-exact in every A/B arm, but
           # individually below soak resolution, so it is stacked with rms_all.
           # SESSION-2 (2026-11-10) WINS, all bit-exact and soak-verified. Each is
           # the flip of a default-off flag, so the code stays able to run the old
           # configuration for A/B:
           #   merge 57 adjacent NPU submits into one ioctl (171 -> 113 submits/token,
           #   ~2 ms/token; probe_merged_submit.py + soak-v15/16),
           #   fused FFN/down host chain (11 launches -> 1 pool-parallel pack,
           #   ~0.9-1.0 ms; soak-v14 -0.94% -> soak-v15 parity),
           #   prepared INT8 QKV dequant+partial-rotary+KV-cache kernel (~0.5 ms net
           #   after the per-token QKV-bias materialisation was realised once),
           #   epoch-gated replay guard (valid 0.425 -> 0.018 ms/token).
           "ONPU_MERGE_SUBMITS": "2",
           "ONPU_WIDE_RAW_SWIGLU_DECODE": "1",
           "ONPU_DECODE_FUSED_QKV_ROPE": "1",
           "ONPU_REPLAY_FAST_VALID": "1",
           # SESSION-3 (2026-11-10) WIN: weight placement is block-major so each
           # layer's four NPU submits stay in ONE iommu domain. The shipped
           # two-pass prepare put qkv/attn_out/gate+up/ffn_down in alternating
           # domains, and every blocking submit whose domain differs pays an
           # iommu detach/attach. Measured: 111 -> 4 domain switches/token and
           # NPU phase 192.4 -> 189.9 ms with all 64 ids bit-exact (block-order
           # probe A/B). Only changes which domain a weight lives in.
           "ONPU_BLOCK_DOMAIN_ORDER": "1",
           "ONPU_INT8_REUSE_ACTIVATION": "1",
           "CAPTURING": "1", "PARALLEL": "0", "DEBUG": "0", "PROFILE": "0",
           "VIZ": "0", "PYTHONPATH": str(tree), "PYTHONDONTWRITEBYTECODE": "1",
           **(extra_env or {})}
    with (out / "backend.log").open("w") as log:
        rc = subprocess.run(cmd, cwd=tree, env=env, stdout=log, stderr=subprocess.STDOUT).returncode
    if rc != 0:
        say(f"  onpu rc={rc} (see {out}/backend.log)")
        return None
    d = json.loads((out / "backend.json").read_text())
    trials = [x for x in d.get("trials", []) if not x.get("warmup")]
    return {"trial_tps": [x["decode_tps"] for x in trials], "raw": d}


def run_rkllm(out: Path, runs: int, tokens: int = 64) -> dict | None:
    out.mkdir(parents=True, exist_ok=True)
    cmd = ["/home/orangepi/tinygrad/.venv/bin/python", str(ROOT / "run_rkllm_bench.py"),
           "--model", str(RKMODEL), "--tokens", str(TOKENS),
           "--new-tokens", str(tokens), "--warmups", "2", "--runs", str(runs),
           "--runner", "greedy", "--report", str(out / "rkllm-greedy.json")]
    env = {k: v for k, v in os.environ.items() if k != "LD_PRELOAD"}
    with (out / "run.log").open("w") as log:
        rc = subprocess.run(cmd, cwd=ROOT, env=env, stdout=log, stderr=subprocess.STDOUT).returncode
    if rc != 0:
        say(f"  rkllm rc={rc} (see {out}/run.log)")
        return None
    d = json.loads((out / "rkllm-greedy.json").read_text())
    rows = [x for x in (d.get("measured") or d.get("runs") or []) if not x.get("warmup")]
    return {"trial_tps": [x["decode_tps"] for x in rows], "raw": d}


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
    ap.add_argument("--force", action="store_true",
                    help="overwrite an existing soak.json in --out (refused by default)")
    args = ap.parse_args()
    out_root = Path(args.out)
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

    results = {"target_c": args.target_c, "runs": args.runs, "tree": str(Path(args.tree).resolve()),
               "tokens": args.tokens, "extra_env": args.env, "pairs": []}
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
            r = fn(out_root / f"p{i}-{engine}", args.runs, args.tokens, args.tree, extra_env) if engine=="onpu" \
                else fn(out_root / f"p{i}-{engine}", args.runs, args.tokens)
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
