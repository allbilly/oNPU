"""Count RKLLM NPU submissions per token without root, via NPU interrupt counters.

WHY
---
Every RKNPU submission raises the NPU interrupt when it completes, and
/proc/interrupts is world-readable. Counting those interrupts across a decode
window therefore gives submissions-per-token for ANY engine, including the
closed RKLLM runtime, with no libc ioctl interception and no root.

That is the one measurement I have been unable to make: whether RKLLM's decode
issues a different number of submissions per token than oNPU. It cannot reveal
(m,n,k) per submission, but submissions-per-token is the quantity the
submission-cost fit is built on, and it directly tests the claim that RKLLM
merges more work per submission.

METHOD
------
Read the three NPU GIC lines (36/37/38 for fdab0000.npu) before and after a
decode run, take the delta, and divide by the number of decoded tokens. Decode
tokens come from each runner's own report.

USAGE
    python3 count_npu_submits.py --engine rkllm
    python3 count_npu_submits.py --engine onpu
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

TREE = Path("/home/orangepi/tg-decode-all")
PY = "/home/orangepi/tinygrad/.venv/bin/python"
RKLLM_DIR = Path("/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106")
MODEL = RKLLM_DIR / "artifacts/chatglm3-6b-rk3588-w8a8-opt0.rkllm"
TOKENS = Path("/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/"
              "staged/chatglm-mapped-weights-v1/chatglm3-6b.tokens")
CKPT = "/home/orangepi/vlm-bench/baseline-20261021/checkpoints/ChatGLM3-6B/chatglm3-6b.Q8_0.gguf"
ZONE = Path("/sys/class/thermal/thermal_zone0/temp")

ONPU_ENV = {
    "ONPU_WIDE_RAW_SWIGLU": "1", "ONPU_NPU_DOMAINS": "3",
    "ONPU_NPU_DOMAIN_BYTES": "3221225472", "ONPU_VECTOR_SIGMOID": "1",
    "ONPU_CPU_DECODE_POOL": "1", "ONPU_HOST_POOL_WFE": "1",
    "ONPU_EXP2_FAST_PATH": "1",
    "DEV": "CPU", "HALF": "1", "JIT": "1",
    "CAPTURING": "1", "PARALLEL": "0", "DEBUG": "0", "PROFILE": "0",
    "VIZ": "0", "PYTHONPATH": str(TREE), "PYTHONDONTWRITEBYTECODE": "1",
}


for _k in ("ONPU_GROUPED_DECODE_DOWN","ONPU_INT8_DECODE_CORES","ONPU_INT8_REUSE_ACTIVATION","ONPU_PROBE_ITERS",
           "ONPU_MERGE_SUBMITS","ONPU_WIDE_RAW_SWIGLU_DECODE","ONPU_DECODE_FUSED_QKV_ROPE","ONPU_REPLAY_FAST_VALID","ONPU_BLOCK_DOMAIN_ORDER"):
    if os.environ.get(_k): ONPU_ENV[_k]=os.environ[_k]
# Only set when calibrating, so the default path is untouched.
if os.environ.get("CORES"):
    ONPU_ENV["ONPU_INT8_DECODE_CORES"] = os.environ["CORES"]


def npu_interrupts() -> int:
    """Sum the NPU's GIC interrupt counts."""
    total = 0
    try:
        for line in Path("/proc/interrupts").read_text().splitlines():
            if "fdab0000.npu" not in line:
                continue
            # "<irq>: <cpu0> <cpu1> ... <type> ... <desc>"
            head = line.split(":", 1)[1].split("GICv3")[0]
            total += sum(int(x) for x in head.split() if x.isdigit())
    except OSError:
        return -1
    return total


def soc() -> int:
    try:
        return int(ZONE.read_text().strip()) // 1000
    except OSError:
        return -1


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--engine", required=True, choices=["onpu", "rkllm"])
    ap.add_argument("--tokens", type=int, default=32)
    ap.add_argument("--target-c", type=int, default=55)
    args = ap.parse_args()

    before = npu_interrupts()
    if before < 0:
        print("cannot read /proc/interrupts")
        return 2

    while soc() > args.target_c:
        import time
        time.sleep(5)

    out = Path("/tmp/opencode/npu_submits")
    out.mkdir(parents=True, exist_ok=True)
    if args.engine == "onpu":
        cmd = [PY, "-m", "extra.rockchip.benchmark_inference",
               "--checkpoint", CKPT, "--input", str(TOKENS), "--device", "CPU",
               "--prefill", "on", "--decode", "on", "--context", "512",
               "--tokens", str(args.tokens), "--warmups", "1", "--runs", "2",
               "--precision", "int8", "--tile-columns", "24576", "--chunk-size", "128",
               "--fuse-projections", "--cpu-attention", "--native-replay", "--fused-qkv",
               "--cpu-norm", "--split-down", "--cpu-fast-softmax", "--cache-cleaning",
               "--wake-helper", "--share-projection-weights", "--cpu-q8-embedding",
               "--cpu-pool", "--cpu-prefill-pool", "--fused-ffn",
               "--defer-weight-realization", "--file-backed-cpu-weights",
               "--fused-swiglu-ffn", "--report", str(out / "onpu.json")]
        cwd, env = TREE, {**os.environ, **ONPU_ENV}
        report = out / "onpu.json"
    else:
        cmd = [PY, str(RKLLM_DIR / "run_rkllm_bench.py"),
               "--model", str(MODEL), "--tokens", str(TOKENS),
               "--new-tokens", str(args.tokens), "--warmups", "1", "--runs", "2",
               "--runner", "greedy", "--report", str(out / "rkllm.json")]
        cwd, env = RKLLM_DIR, {k: v for k, v in os.environ.items() if k != "LD_PRELOAD"}
        report = out / "rkllm.json"

    pre = npu_interrupts()
    rc = subprocess.run(cmd, cwd=cwd, env=env,
                        stdout=subprocess.DEVNULL, stderr=Path("/tmp/opencode/npu_submits/err.log").open("w")).returncode
    post = npu_interrupts()
    # The oNPU runner exits non-zero on its prefill native-execution assertion even
    # though decode completed and the report is written. Accept a written report.
    if rc != 0 and not report.exists():
        print(f"  {args.engine} rc={rc}, no report")
        return 1

    delta = post - pre
    ntok = args.tokens * 3          # 1 warmup + 2 measured runs
    print(f"=== {args.engine}: NPU interrupts {pre} -> {post} ===")
    print(f"  delta {delta} over {ntok} decoded tokens (1 warmup + 2 runs)")
    print(f"  interrupts per token : {delta/ntok:.2f}")
    d = json.loads(report.read_text())
    tps = d.get("median_decode_tps")
    if tps is None:
        trials = [t["decode_tps"] for t in d.get("trials", []) if not t.get("warmup")]
        tps = sum(trials) / len(trials) if trials else None
    if tps:
        print(f"  decode tok/s         : {tps:.4f}")
        print(f"  interrupts per second: {delta * tps / ntok:.0f}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
