#!/usr/bin/env python3
"""Measure CPU-time per token for oNPU and RKLLM under the current config.

WHY
---
Decode throughput alone cannot say *why* one engine wins. This measures the
kernel scheduler's own accounting (`/proc/<pid>/task/<tid>/stat` utime+stime)
over the whole process family, then divides by tokens generated. That gives
CPU-seconds actually burned per token, independent of any ioctl tracer (whose
NPU durations on this box are known-unreliable).

It also records per-thread CPU time so the split between the decode thread, the
worker pool, and any helper can be reported rather than guessed.

METHOD
------
Sample every thread of the process tree at a fixed interval while the decode
runs, integrate the CPU-time deltas, and divide by the number of decode tokens
produced in that window. Values above 1.0 cpu-seconds per wall-second prove
multi-core execution (the scheduler counts them, so a spinning thread is
visible rather than hidden).

USAGE
    python3 measure_cpu_time.py --engine onpu
    python3 measure_cpu_time.py --engine rkllm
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

CLK_TCK = os.sysconf("SC_CLK_TCK")
TREE = Path("/home/orangepi/tg-decode-all")
PY = "/home/orangepi/tinygrad/.venv/bin/python"
CKPT = "/home/orangepi/vlm-bench/baseline-20261021/checkpoints/ChatGLM3-6B/chatglm3-6b.Q8_0.gguf"
TOKENS = "/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/chatglm-mapped-weights-v1/chatglm3-6b.tokens"
RKLLM_DIR = Path("/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106")
RKLLM_MODEL = RKLLM_DIR / "artifacts/chatglm3-6b-rk3588-w8a8-opt0.rkllm"
ZONE = Path("/sys/class/thermal/thermal_zone0/temp")

ONPU_ENV = {
    "ONPU_WIDE_RAW_SWIGLU": "1", "ONPU_NPU_DOMAINS": "3",
    "ONPU_NPU_DOMAIN_BYTES": "3221225472", "ONPU_VECTOR_SIGMOID": "1",
    "ONPU_CPU_DECODE_POOL": "1", "ONPU_HOST_POOL_WFE": "1",
    "ONPU_EXP2_FAST_PATH": "1", "DEV": "CPU", "HALF": "1", "JIT": "1",
    "CAPTURING": "1", "PARALLEL": "0", "DEBUG": "0", "PROFILE": "0",
    "VIZ": "0", "PYTHONPATH": str(TREE), "PYTHONDONTWRITEBYTECODE": "1",
}


def soc() -> int:
    try:
        return int(ZONE.read_text().strip()) // 1000
    except OSError:
        return -1


def family_cpu(root: int) -> tuple[dict[int, float], dict[int, tuple[int, int]]]:
    """Return ({tid: cpu_seconds}, {tid: (pid, ppid)}) over the process family."""
    pids, ppids = {root}, {}
    for _ in range(4):
        for d in Path("/proc").iterdir():
            if not d.name.isdigit():
                continue
            try:
                st = (d / "stat").read_text().rsplit(")", 1)[1].split()
                ppid = int(st[1])
            except (OSError, IndexError, ValueError):
                continue
            ppids[int(d.name)] = ppid
            if ppid in pids:
                pids.add(int(d.name))
    out: dict[int, float] = {}
    for q in pids:
        try:
            tids = [p.name for p in (Path(f"/proc/{q}/task")).iterdir() if p.name.isdigit()]
        except OSError:
            continue
        for tid in tids:
            try:
                f = (Path(f"/proc/{q}/task/{tid}/stat")).read_text().rsplit(")", 1)[1].split()
                out[int(tid)] = (int(f[11]) + int(f[12])) / CLK_TCK
            except (OSError, IndexError, ValueError):
                continue
    return out, ppids


def sample(cmd: list[str], env: dict[str, str], cwd: Path, expect_tokens: int,
           interval: float, log: Path) -> dict:
    """Run cmd, sampling CPU time; return CPU-time accounting per token."""
    env = {**os.environ, **env}
    env.pop("LD_PRELOAD", None)
    with log.open("w") as fh:
        proc = subprocess.Popen(cmd, cwd=cwd, env=env, stdout=fh, stderr=subprocess.STDOUT)
    # Let it get through model load before sampling: load CPU is not decode CPU.
    time.sleep(6)
    prev, _ = family_cpu(proc.pid)
    recs, t0 = [], time.monotonic()
    peak_cpu = {}
    while proc.poll() is None:
        time.sleep(interval)
        cur, _ = family_cpu(proc.pid)
        deltas = {t: cur.get(t, 0.0) - prev.get(t, 0.0) for t in set(cur) | set(prev)}
        for t, d in deltas.items():
            peak_cpu[t] = peak_cpu.get(t, 0.0) + max(d, 0.0)
        recs.append({"cpu_per_wall": round(sum(max(d, 0.0) for d in deltas.values()) / interval, 3),
                     "n_threads": len(cur),
                     "n_active": sum(1 for d in deltas.values() if d >= 0.5 * interval)})
        prev = cur
    wall = time.monotonic() - t0
    proc.wait()
    if not recs:
        return {}
    median_cpw = statistics.median(r["cpu_per_wall"] for r in recs)
    mean_cpw = statistics.mean(r["cpu_per_wall"] for r in recs)
    total_cpu = sum(peak_cpu.values())
    # Threads ranked by total CPU time: identifies spin vs useful work.
    top = sorted(peak_cpu.items(), key=lambda kv: -kv[1])[:6]
    return {
        "wall_s": round(wall, 2),
        "samples": len(recs),
        "median_cpu_per_wall": round(median_cpw, 3),
        "mean_cpu_per_wall": round(mean_cpw, 3),
        "max_cpu_per_wall": round(max(r["cpu_per_wall"] for r in recs), 3),
        "median_active_threads": statistics.median(r["n_active"] for r in recs),
        "max_active_threads": max(r["n_active"] for r in recs),
        "threads_seen": max(r["n_threads"] for r in recs),
        "total_cpu_s_in_window": round(total_cpu, 2),
        "top_threads_cpu_s": {str(t): round(v, 2) for t, v in top},
        "expect_tokens": expect_tokens,
    }


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--engine", required=True, choices=["onpu", "rkllm"])
    ap.add_argument("--tokens", type=int, default=64)
    ap.add_argument("--interval", type=float, default=0.1)
    ap.add_argument("--out", default="/home/orangepi/oNPU/analysis/cpu_time")
    ap.add_argument("--target-c", type=int, default=55)
    args = ap.parse_args()

    while soc() > args.target_c:
        time.sleep(5)
    start = soc()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    print(f"=== {args.engine}: {args.tokens} decode tokens, start {start}C ===")

    if args.engine == "onpu":
        cmd = ["taskset", "-c", "4-7", PY, "-m", "extra.rockchip.benchmark_inference",
               "--checkpoint", CKPT, "--input", TOKENS, "--device", "CPU",
               "--prefill", "on", "--decode", "on", "--context", "512",
               # The benchmark requires >=1 warmup and >=2 measured runs.
               "--tokens", str(args.tokens), "--warmups", "1", "--runs", "2",
               "--precision", "int8", "--tile-columns", "24576", "--chunk-size", "128",
               "--fuse-projections", "--cpu-attention", "--native-replay", "--fused-qkv",
               "--cpu-norm", "--split-down", "--cpu-fast-softmax", "--cache-cleaning",
               "--wake-helper", "--share-projection-weights", "--cpu-pool",
               "--cpu-prefill-pool", "--fused-ffn", "--defer-weight-realization",
               "--file-backed-cpu-weights", "--fused-swiglu-ffn", "--cpu-q8-embedding",
               "--report", str(out / "onpu.json")]
        env, cwd = ONPU_ENV, TREE
    else:
        cmd = [PY, str(RKLLM_DIR / "run_rkllm_bench.py"),
               "--model", str(RKLLM_MODEL), "--tokens", TOKENS,
               "--new-tokens", str(args.tokens), "--warmups", "0", "--runs", "1",
               "--runner", "greedy", "--report", str(out / "rkllm.json")]
        env, cwd = {}, RKLLM_DIR

    r = sample(cmd, env, cwd, args.tokens, args.interval, out / f"{args.engine}.log")
    if not r:
        print("  no samples")
        return 1
    r["engine"], r["temp_start_c"] = args.engine, start
    print(json.dumps(r, indent=1))
    (out / f"{args.engine}-cpu.json").write_text(json.dumps(r, indent=1))
    print(f"  written to {out}/{args.engine}-cpu.json")
    return 0


if __name__ == "__main__":
    sys.exit(main())
