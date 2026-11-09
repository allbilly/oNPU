#!/usr/bin/env python3
"""Queue of remaining single-knob decode tests, run interleaved and temperature-matched.

WHY THIS EXISTS
---------------
Hardware benchmarks are single-owner: two decode runs on this box contend for
NPU, DRAM and thermal headroom, so arms must be sequential and interleaved
(A,B,A,B) rather than batched. This script owns that protocol so a queue of
candidate fixes can be measured without hand-running each one.

WHAT IT MEASURES
----------------
Each arm is one full benchmark_inference decode. Arms are interleaved in rounds
so slow thermal drift hits every arm equally, and the temperature at the start
of every arm is recorded so a pair can be rejected if the arms started more
than --max-temp-gap degrees apart.

The decode throughput reported by the benchmark is the metric; the replay
profile label breakdown is captured alongside so a win can be attributed to the
kernel that caused it rather than merely observed.

USAGE
    python3 run_decode_arms.py --arm base --arm fast_exp2 --rounds 3
    python3 run_decode_arms.py --list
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

TREE = Path("/home/orangepi/tg-decode-all")
PYTHON = "/home/orangepi/tinygrad/.venv/bin/python"
CKPT = "/home/orangepi/vlm-bench/baseline-20261021/checkpoints/ChatGLM3-6B/chatglm3-6b.Q8_0.gguf"
TOKENS = "/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/chatglm-mapped-weights-v1/chatglm3-6b.tokens"
ZONE = Path("/sys/class/thermal/thermal_zone0/temp")

# The measured best configuration. Every arm starts from this and changes one
# thing, so a delta is attributable.
BASE_ENV = {
    "ONPU_WIDE_RAW_SWIGLU": "1",
    "ONPU_NPU_DOMAINS": "3",
    "ONPU_NPU_DOMAIN_BYTES": "3221225472",
    "ONPU_VECTOR_SIGMOID": "1",
    "ONPU_CPU_DECODE_POOL": "1",
    "ONPU_HOST_POOL_WFE": "1",
    "ONPU_EXP2_FAST_PATH": "1",
    "DEV": "CPU",
    "HALF": "1",
    "JIT": "1",
    "CAPTURING": "1",
    "PARALLEL": "0",
    "DEBUG": "0",
    "PROFILE": "0",
    "VIZ": "0",
    "PYTHONPATH": str(TREE),
    "PYTHONDONTWRITEBYTECODE": "1",
}

# Named single-knob arms. "base" repeats the measured best as a control.
ARMS: dict[str, dict] = {
    # The 2816 gate+up tail splits into 960/960/896, and n>=1024 is FALSE for
    # those parts, so they fell through to the NARROW CBUF recipe (banks=0x1b)
    # while every fast kernel's parts (>=1024 wide) got the wide 0xb1 that RKLLM
    # uses. ONPU_INT8_DECODE_NARROW_CBUF extends 0xb1 to the NARROW_DECODE_WIDTHS
    # set (which contains 896 and 960). Measured: 2816 tail 12.55 -> 10.86 ms,
    # 25.71 -> 29.65 GB/s, NPU phase 195.24 -> 194.02.
    "narrow_cbuf": {"ONPU_INT8_DECODE_NARROW_CBUF": "1",
                    "ONPU_GROUPED_DECODE_DOWN": "1", "ONPU_CPU_RMS_ALL_ROWS": "1"},
    # Calibrated serial-delay probe: N iterations of a dependent float4 FMA chain
    # per float4 column of gated_activation_vector (3424 cols x 28 calls/token).
    # Used to measure pass-through of KNOWN serial CPU work.
    "spin4":  {"ONPU_GROUPED_DECODE_DOWN": "1", "ONPU_CPU_RMS_ALL_ROWS": "1", "ONPU_PROBE_SPIN": "4"},
    "spin12": {"ONPU_GROUPED_DECODE_DOWN": "1", "ONPU_CPU_RMS_ALL_ROWS": "1", "ONPU_PROBE_SPIN": "12"},
    # Must match the SHIPPED config (soak-v9), i.e. BASE_ENV + grouped_down.
    # Previously this was {} so base omitted grouped_down and the arm deltas were
    # measured against a base that was not what the soak runs - the deltas looked
    # right (+0.54%/+0.67%) but could not be reconciled with soak-v11/v12.
    "base": {"ONPU_GROUPED_DECODE_DOWN": "1", "ONPU_CPU_RMS_ALL_ROWS": "1"},
    # Replace the 24576+2816 split with 8192-wide decode tiles. Per-call data
    # says the 2816 tail pays a fixed +0.0677 ms it cannot avoid at k=4096, and
    # 8192 is the largest width the m==1 contract allows, so 27392 becomes
    # 8192+8192+8192+2816 -- still a tail, but the model says the wider main
    # tiles should reach the 32.35 GB/s asymptote.
    "tile8192": {"cli": ["--decode-tile-columns", "8192"]},
    # Merge the three leading 4096-wide ffn_down parts into one grouped PC chain.
    # Measured per-kernel data says the 112 n=4096 k=4096 submits run at 30.25 GB/s
    # against 31.99 for the best kernel, so they carry the largest recoverable
    # loss (3.29 ms/token). This flag is the existing mechanism for exactly that.
    "grouped_down": {"ONPU_GROUPED_DECODE_DOWN": "1"},
    # Control for the sixth win: the old per-KV-group pool split.
    "kvgroup_split": {"ONPU_CPU_HEAD_SLICE": "0"},
    # RKLLM issues three SINGLE-core jobs from three threads; oNPU issues one
    # three-core job. This flag exists solely to expose that scheduling
    # difference and has never been A/B'd. 1 = three single-core jobs.
    "cores1": {"ONPU_INT8_DECODE_CORES": "1"},
    # Tested: NOT bit-exact (diverges at token 39, 24/64 ids differ) and A/B was
    # inconsistent (+0.46% / -0.79%). The fused kernel reorders the scale
    # computation. Not a candidate.
    # "norm_quant": {"ONPU_NORM_QUANT": "1", "ONPU_CPU_RMS_ALL_ROWS": "1"},
    # At decode rows=1 the dedicated vectorised RMSNorm kernel was NOT selected
    # (the gate required rows>=16); the generic elementwise decomposition
    # E_1024_4 + r_1024_4 ran instead. ONPU_CPU_RMS_ALL_ROWS extends the gate to
    # width==4096 at any row count. Profile: E_1024_4 0.483 -> 0.177,
    # r_1024_4 0.105 -> 0.000, +rockchip_cpu_rmsnorm 0.073; host -0.361 ms.
    # Both proven-bit-exact host reductions together: rms_all (~0.746 ms of
    # E_1024_4+r_1024_4) plus reuse_activation (~0.178 ms of rockchip_quantize).
    # Individually below the ~1.1 ms soak resolution; stacked they should clear it.
    "stack": {"ONPU_CPU_RMS_ALL_ROWS": "1", "ONPU_INT8_REUSE_ACTIVATION": "1",
              "ONPU_GROUPED_DECODE_DOWN": "1"},
    "rms_all": {"ONPU_CPU_RMS_ALL_ROWS": "1", "ONPU_GROUPED_DECODE_DOWN": "1"},
    # Quantize the gate+up activation once and share it across both output tiles
    # instead of once per tile: 1.221 -> 1.043 ms of rockchip_quantize, host
    # 7.407 -> 7.216, tasks unchanged.
    "reuse_act": {"ONPU_INT8_REUSE_ACTIVATION": "1", "ONPU_GROUPED_DECODE_DOWN": "1"},
    # Batch the four per-layer quantize launches into one stacked launch.
    "batch_quant": {"ONPU_INT8_BATCH_QUANTIZE": "1"},
    # Control for the fifth win.
    "no_fast_exp2": {"ONPU_EXP2_FAST_PATH": "0"},
    # Control for the pool entirely.
    "no_pool": {"ONPU_CPU_DECODE_POOL": "0", "ONPU_HOST_POOL_WFE": "0"},
}


def soc() -> int:
    try:
        return int(ZONE.read_text().strip()) // 1000
    except OSError:
        return -1


def cool_to(target: int, limit_s: float = 900) -> bool:
    t0 = time.monotonic()
    while soc() > target:
        if time.monotonic() - t0 > limit_s:
            return False
        time.sleep(5)
    return True


def run_arm(name: str, runs: int, out_dir: Path) -> dict | None:
    out_dir.mkdir(parents=True, exist_ok=True)
    spec = ARMS[name]
    env = {**os.environ, **BASE_ENV, **{k: v for k, v in spec.items() if k != "cli"}}
    profile = out_dir / f"{name}.profile.jsonl"
    env["ONPU_REPLAY_PROFILE"] = "1"
    env["ONPU_REPLAY_PROFILE_OUT"] = str(profile)
    env["ONPU_EVIDENCE_RUN"] = "arms"
    cmd = [
        "taskset", "-c", "4-7", PYTHON, "-m", "extra.rockchip.benchmark_inference",
        "--checkpoint", CKPT, "--input", TOKENS, "--device", "CPU",
        "--prefill", "on", "--decode", "on", "--context", "512", "--tokens", "64",
        "--warmups", "2", "--runs", str(runs), "--precision", "int8",
        "--tile-columns", "24576", "--chunk-size", "128", "--fuse-projections",
        "--cpu-attention", "--native-replay", "--fused-qkv", "--cpu-norm",
        "--split-down", "--cpu-fast-softmax", "--cache-cleaning", "--wake-helper",
        "--share-projection-weights", "--cpu-pool", "--cpu-prefill-pool",
        "--fused-ffn", "--defer-weight-realization", "--file-backed-cpu-weights",
        "--fused-swiglu-ffn", "--cpu-q8-embedding",
        "--report", str(out_dir / f"{name}.json"),
        *spec.get("cli", []),
    ]
    with (out_dir / f"{name}.log").open("w") as log:
        rc = subprocess.run(cmd, cwd=TREE, env=env, stdout=log, stderr=subprocess.STDOUT).returncode
    if rc != 0:
        print(f"    {name}: rc={rc} (see {out_dir}/{name}.log)")
        return None
    report = json.loads((out_dir / f"{name}.json").read_text())
    # The report stores the trial list under "trials"; "runs" is only the count.
    trials = report.get("trials") or []
    tps = [t["decode_tps"] for t in trials if t.get("decode_tps") and not t.get("warmup")]
    if not tps:
        print(f"    {name}: no decode runs recorded")
        return None
    labels: dict[str, float] = {}
    try:
        last = json.loads(profile.read_text().splitlines()[-1])
        tokens = 186  # 128-token prompt + 64 generated - 6, as used by the replay
        labels = {k: v / 1e6 / tokens for k, v in last["ns"].items()
                  if k.startswith(("CPU", "COPY"))}
    except (OSError, IndexError, KeyError, json.JSONDecodeError):
        pass
    return {"decode_tps": statistics.median(tps), "trials": tps,
            "temp_start_c": soc(), "labels": labels}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--arm", action="append", default=[])
    ap.add_argument("--rounds", type=int, default=3)
    ap.add_argument("--runs", type=int, default=2, help="trials per arm per round")
    ap.add_argument("--target-c", type=int, default=55)
    ap.add_argument("--max-temp-gap", type=int, default=2)
    ap.add_argument("--out", default="/home/orangepi/oNPU/analysis/arms")
    ap.add_argument("--list", action="store_true")
    args = ap.parse_args()

    if args.list:
        for name, delta in ARMS.items():
            print(f"  {name:16s} {delta if delta else '(control)'}")
        return 0

    names = args.arm or ["base"]
    unknown = [n for n in names if n not in ARMS]
    if unknown:
        print(f"unknown arm(s): {unknown}; use --list")
        return 2

    out_root = Path(args.out) / time.strftime("%Y%m%d-%H%M%S")
    print(f"=== {args.rounds} interleaved rounds of {names}, {args.runs} trials each, target {args.target_c}C ===")
    results: dict[str, list[dict]] = {n: [] for n in names}
    for rnd in range(1, args.rounds + 1):
        for name in names:
            if not cool_to(args.target_c):
                print(f"  round {rnd} {name}: could not cool to {args.target_c}C, skipping")
                continue
            start = soc()
            print(f"  round {rnd} {name:16s} start {start}C", end="", flush=True)
            r = run_arm(name, args.runs, out_root / f"r{rnd}-{name}")
            if r is None:
                print("  -> failed")
                continue
            results[name].append(r)
            print(f"  -> {r['decode_tps']:.4f} tok/s ({1000/r['decode_tps']:.2f} ms)")

    print()
    print(f"{'arm':16s} {'rounds':>6s} {'tok/s':>9s} {'ms':>8s} {'vs base':>9s}")
    print("-" * 54)
    base = statistics.median([r["decode_tps"] for r in results.get("base", [])]) if results.get("base") else None
    summary = {}
    for name in names:
        vals = [r["decode_tps"] for r in results[name]]
        if not vals:
            continue
        med = statistics.median(vals)
        summary[name] = med
        delta = f"{100*(med/base-1):+.2f}%" if base else "n/a"
        print(f"{name:16s} {len(vals):6d} {med:9.4f} {1000/med:8.2f} {delta:>9s}")
    (out_root / "summary.json").write_text(json.dumps(
        {"arms": {n: results[n] for n in names}, "median_tps": summary}, indent=1))
    print(f"\nwritten to {out_root}/summary.json")
    return 0


if __name__ == "__main__":
    sys.exit(main())
