#!/usr/bin/env python3
"""Lead-owned quick hardware probe: one decode run + passive NPU clock/load sampling.

WHY
---
Every candidate change needs (a) a throughput number, (b) a bit-exactness check and
(c) an explanation when it does not move. This wrapper runs the SAME benchmark
invocation as run_soak_coldstart.py (so numbers are comparable to the soaked
reference) but with fewer trials, a fresh --out per call, and a passive sampler of
the NPU devfreq load/frequency so we can see whether a run held 1 GHz.

USAGE
    python3 scripts/probe_decode.py --engine onpu --tokens 32 --runs 2
    python3 scripts/probe_decode.py --engine rkllm --tokens 32 --runs 2
    python3 scripts/probe_decode.py --tree /home/orangepi/tg-exp --env ONPU_X=1

The script takes the single-owner hardware lock (/home/orangepi/oNPU/.hw-lock)
while a benchmark runs. It refuses to start if another benchmark process is live.
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import threading
import time
from pathlib import Path

ROOT = Path("/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106")
DEFAULT_TREE = Path("/home/orangepi/tg-decode-all")
CKPT = "/home/orangepi/vlm-bench/baseline-20261021/checkpoints/ChatGLM3-6B/chatglm3-6b.Q8_0.gguf"
TOKENS = ("/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/"
          "staged/chatglm-mapped-weights-v1/chatglm3-6b.tokens")
RKMODEL = ROOT / "artifacts/chatglm3-6b-rk3588-w8a8-opt0.rkllm"
ZONE = Path("/sys/class/thermal/thermal_zone0/temp")
LOAD = Path("/sys/class/devfreq/fdab0000.npu/load")
LOCK = Path("/home/orangepi/oNPU/.hw-lock")
PYTHON = "/home/orangepi/tinygrad/.venv/bin/python"

REF_IDS_64 = [6181,290,267,1603,5611,2116,1580,906,3013,30994,918,2,353,30910,30943,30940,
              30940,30969,1930,906,3013,30994,1580,6974,422,906,3013,30994,906,3013,30994,293,
              16429,906,3013,30994,1580,401,3351,291,267,1725,7419,293,1725,2000,30930,353,1930,
              2684,3621,5982,428,12838,293,401,260,3191,2587,1663,30930,445,30910,30943]

# Exactly the shipped configuration from run_soak_coldstart.run_onpu (soak-v13).
SHIPPED_ENV = {
    "ONPU_WIDE_RAW_SWIGLU": "1", "ONPU_NPU_DOMAINS": "3",
    "ONPU_NPU_DOMAIN_BYTES": "3221225472", "ONPU_VECTOR_SIGMOID": "1",
    "ONPU_CPU_DECODE_POOL": "1", "ONPU_HOST_POOL_WFE": "1", "ONPU_EXP2_FAST_PATH": "1",
    "ONPU_GROUPED_DECODE_DOWN": "1", "ONPU_CPU_RMS_ALL_ROWS": "1",
    "ONPU_INT8_REUSE_ACTIVATION": "1", "ONPU_INT8_DECODE_NARROW_CBUF": "1",
    "ONPU_BENCHMARK_CHECKPOINT_SHA256":
        "ff3a1fdb079623ce66db88c005d7cc4c03aa0640e01cac5418cdaa2e9271973b",
    "ONPU_EVIDENCE_RUN": "probe",
    "DEV": "CPU", "HALF": "1", "JIT": "1",
    "CAPTURING": "1", "PARALLEL": "0", "DEBUG": "0", "PROFILE": "0",
    "VIZ": "0", "PYTHONDONTWRITEBYTECODE": "1",
}


def now() -> str: return time.strftime("%H:%M:%S")


def say(msg: str) -> None: print(f"[{now()}] {msg}", flush=True)


def temp_c() -> int:
    try: return int(ZONE.read_text().strip()) // 1000
    except OSError: return -1


def bench_active() -> list[str]:
    """Return cmdlines of live benchmark_inference / rkllm_bench processes."""
    hits = []
    for p in Path("/proc").iterdir():
        if not p.name.isdigit() or int(p.name) == os.getpid():
            continue
        try: cmd = (p / "cmdline").read_bytes().replace(b"\x00", b" ").decode()
        except OSError: continue
        if "benchmark_inference" in cmd or "run_rkllm_bench.py" in cmd or "rkllm_bench" in cmd:
            hits.append(f"{p.name}: {cmd[:160]}")
    return hits


def read_load() -> tuple[int, int] | None:
    try: text = LOAD.read_text().strip()
    except OSError: return None
    body = text.split("@")[0]
    vals = []
    for part in body.replace(",", " ").split():
        try: vals.append(int(float(part.rstrip("%"))))
        except ValueError: pass
    freq = 0
    if "@" in text:
        try: freq = int(text.split("@")[1].replace("Hz", "").strip())
        except ValueError: pass
    return (max(vals) if vals else 0), freq


class Sampler(threading.Thread):
    """Passive sampler of NPU load and cur_freq while a benchmark runs."""
    def __init__(self, interval: float = 0.02):
        super().__init__(daemon=True)
        self.interval = interval
        self.samples: list[tuple[float, int, int]] = []
        self.stop = threading.Event()

    def run(self) -> None:
        t0 = time.monotonic()
        while not self.stop.is_set():
            r = read_load()
            self.samples.append((time.monotonic() - t0, *(r if r else (0, 0))))
            self.stop.wait(self.interval)

    def summary(self) -> dict:
        if not self.samples: return {}
        by_freq: dict[int, int] = {}
        for _, _, f in self.samples: by_freq[f] = by_freq.get(f, 0) + 1
        n = len(self.samples)
        loads = [l for _, l, _ in self.samples]
        return {"samples": n,
                "freq_share": {str(k): round(v / n, 4) for k, v in sorted(by_freq.items())},
                "load_mean": round(sum(loads) / n, 1),
                "load_nonzero_share": round(sum(1 for l in loads if l > 0) / n, 4),
                "load_max": max(loads)}


def cool_to(target: int, timeout_s: int = 1800) -> None:
    t0 = time.time()
    while time.time() - t0 < timeout_s:
        t = temp_c()
        if t <= target:
            say(f"cooled to {t}C (target {target}C)"); return
        time.sleep(10)
    say(f"WARN: cool timeout at {temp_c()}C")


def onpu_bench(out: Path, tree: Path, tokens: int, warmups: int, runs: int, extra: list[str]) -> dict:
    out.mkdir(parents=True, exist_ok=True)
    cmd = [
        "taskset", "-c", "4-7", PYTHON,
        "-m", "extra.rockchip.benchmark_inference",
        "--checkpoint", CKPT, "--input", TOKENS, "--device", "CPU",
        "--prefill", "on", "--decode", "on", "--context", "512", "--tokens", str(tokens),
        "--warmups", str(warmups), "--runs", str(runs), "--precision", "int8",
        "--tile-columns", "24576", "--chunk-size", "128", "--fuse-projections",
        "--cpu-attention", "--native-replay", "--fused-qkv", "--cpu-norm",
        "--split-down", "--cpu-fast-softmax", "--cache-cleaning", "--wake-helper",
        "--share-projection-weights", "--cpu-pool", "--cpu-prefill-pool",
        "--fused-ffn", "--defer-weight-realization", "--file-backed-cpu-weights",
        "--fused-swiglu-ffn", "--cpu-q8-embedding",
        "--report", str(out / "backend.json"), *extra,
    ]
    env = {**os.environ, **SHIPPED_ENV, "PYTHONPATH": str(tree)}
    with (out / "backend.log").open("w") as log:
        rc = subprocess.run(cmd, cwd=tree, env=env, stdout=log, stderr=subprocess.STDOUT).returncode
    # benchmark_inference saves its report in a finally block, so partial results
    # survive a late assertion (e.g. the native-replay prefill sanity assert).
    report = out / "backend.json"
    if report.exists():
        d = json.loads(report.read_text())
        if rc != 0: d["probe_rc"] = rc
        return d
    if rc != 0:
        say(f"onpu rc={rc} (see {out}/backend.log)"); return {"error": rc}
    return json.loads(report.read_text())


def rkllm_bench(out: Path, tokens: int, warmups: int, runs: int) -> dict:
    out.mkdir(parents=True, exist_ok=True)
    cmd = [PYTHON, str(ROOT / "run_rkllm_bench.py"), "--model", str(RKMODEL),
           "--tokens", TOKENS, "--new-tokens", str(tokens), "--warmups", str(warmups),
           "--runs", str(runs), "--runner", "greedy", "--report", str(out / "rkllm-greedy.json")]
    env = {k: v for k, v in os.environ.items() if k != "LD_PRELOAD"}
    with (out / "run.log").open("w") as log:
        rc = subprocess.run(cmd, cwd=ROOT, env=env, stdout=log, stderr=subprocess.STDOUT).returncode
    if rc != 0:
        say(f"rkllm rc={rc} (see {out}/run.log)"); return {"error": rc}
    return json.loads((out / "rkllm-greedy.json").read_text())


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--engine", choices=["onpu", "rkllm"], default="onpu")
    ap.add_argument("--tree", default=str(DEFAULT_TREE))
    ap.add_argument("--tokens", type=int, default=32)
    ap.add_argument("--warmups", type=int, default=1)
    ap.add_argument("--runs", type=int, default=2)
    ap.add_argument("--target-c", type=int, default=55, help="-1 = do not cool")
    ap.add_argument("--out", default=None)
    ap.add_argument("--env", action="append", default=[], metavar="K=V",
                    help="extra/override env (repeatable)")
    ap.add_argument("--profile", action="store_true", help="enable ONPU_REPLAY_PROFILE=1")
    ap.add_argument("--sampler", type=int, default=1, help="1 = sample NPU load/freq")
    args = ap.parse_args()

    tree = Path(args.tree).resolve()
    if not (tree / "tinygrad" / "__init__.py").exists():
        print(f"not a tinygrad tree: {tree}"); return 2
    out = Path(args.out) if args.out else Path(
        f"/home/orangepi/oNPU/analysis/probes/{time.strftime('%Y%m%d-%H%M%S')}-{args.engine}")
    extra: list[str] = []
    env_over = {}
    if args.profile:
        env_over["ONPU_REPLAY_PROFILE"] = "1"
    for item in args.env:
        k, _, v = item.partition("=")
        k = k.strip()
        if not k: continue
        if k.startswith("--"):
            extra.append(k); extra.append(v)
        elif k == "ONPU_CLI":
            extra.extend(v.split())
        else:
            env_over[k] = v
    # apply env overrides to the shipped dict for this process tree
    SHIPPED_ENV.update({k: v for k, v in env_over.items() if k.startswith("ONPU_")})
    # non-ONPU env vars need to reach the subprocess directly; stash on os.environ
    for k, v in env_over.items():
        if not k.startswith("ONPU_"): os.environ[k] = v

    if (live := bench_active()):
        print("ABORT: benchmark already live:"); [print(" ", x) for x in live]; return 2
    try:
        LOCK.write_text(str(os.getpid()))
    except OSError:
        pass
    sampler = None
    try:
        if args.target_c >= 0:
            cool_to(args.target_c)
        t_before = temp_c()
        say(f"{args.engine} start ({t_before}C) tree={tree}")
        if args.sampler:
            sampler = Sampler(); sampler.start()
        t0 = time.time()
        if args.engine == "onpu":
            d = onpu_bench(out, tree, args.tokens, args.warmups, args.runs, extra)
        else:
            d = rkllm_bench(out, args.tokens, args.warmups, args.runs)
        elapsed = time.time() - t0
        if sampler: sampler.stop.set(); sampler.join(timeout=2)
    finally:
        LOCK.unlink(missing_ok=True)

    stats = sampler.summary() if sampler else {}
    print(f"\n=== {args.engine} result (wall {elapsed:.1f}s, {temp_c()}C) out={out} ===")
    if "error" in d:
        print("ERROR", d); return 1
    res = {"engine": args.engine, "tree": str(tree), "tokens": args.tokens, "out": str(out),
           "sampler": stats, "env_over": env_over, "extra_cli": extra}
    if args.engine == "onpu":
        trials = [t for t in d["trials"] if not t.get("warmup")]
        tps = [t["decode_tps"] for t in trials]
        print("trial tok/s:", " ".join(f"{x:.4f}" for x in tps))
        print(f"median tok/s: {sorted(tps)[len(tps)//2]:.4f}  ms/token: {1000/sorted(tps)[len(tps)//2]:.3f}")
        ids = trials[-1].get("generated_ids") or []
        n = min(len(ids), len(REF_IDS_64))
        exact = ids[:n] == REF_IDS_64[:n] if n else None
        print(f"generated_ids ({len(ids)}): {ids[:16]}{' ...' if len(ids)>16 else ''}")
        print(f"ids match reference prefix: {exact}")
        print("fused_swiglu_ffn_blocks:", d.get("placement", {}).get("fused_swiglu_ffn_blocks"))
        print("submits/token:", [round(t.get("decode_submits", 0) / max(1, t.get("decode_steps", args.tokens-1)), 2)
                                 if t.get("decode_submits") else None for t in trials][:3])
        print("clocks before/after:", trials[-1].get("clocks_before", {}).get("/sys/class/devfreq/fdab0000.npu/cur_freq"),
              trials[-1].get("clocks_after", {}).get("/sys/class/devfreq/fdab0000.npu/cur_freq"))
        res.update({"trial_tps": tps, "ids_match": exact, "ids": ids,
                    "fused_blocks": d.get("placement", {}).get("fused_swiglu_ffn_blocks"),
                    "decode_submits": [t.get("decode_submits") for t in trials]})
    else:
        rows = [x for x in (d.get("measured") or d.get("runs") or []) if not x.get("warmup")]
        tps = [x["decode_tps"] for x in rows]
        print("trial tok/s:", " ".join(f"{x:.4f}" for x in tps))
        if tps:
            print(f"median tok/s: {sorted(tps)[len(tps)//2]:.4f}  ms/token: {1000/sorted(tps)[len(tps)//2]:.3f}")
        res.update({"trial_tps": tps, "npu_hz_measured": d.get("npu_hz_measured")})
    print("\nNPU sampler:", json.dumps(stats))
    (out / "probe.json").write_text(json.dumps(res, indent=1))
    print(f"probe.json written: {out/'probe.json'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
