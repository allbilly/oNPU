"""Capture RKLLM's rknpu submit structs to learn its actual task geometry.

WHY
---
I asserted several times that "RKLLM issues ffn_down as one k=13696 task while
oNPU must issue four k=4096 tasks", and used that to explain why wide-K matters.
That claim was never verified. The existing oNPU capture (int8-decode-cbuf-v2)
only ever contains k in {512,1024,2048,3072,3584,4096} -- it says nothing about
what RKLLM submits for a 13696-deep projection.

METHOD
------
Attach gdb to a child RKLLM process (no root needed: it is our own child) and
break on DRM_IOCTL_RKNPU_SUBMIT, dumping the submit struct fields that encode
geometry. The struct is:

  struct { U32 flags,timeout,start,number,counter; int priority;
           U64 object,regcfg,base,user; U32 mask; int fence;
           U32 subcores[10]; }         (packed)

`number` is the task count in that submit and `mask` the core mask. The task
descriptors themselves live in the task BO; for geometry we need the command
words, which the task PC pointers reference. This script dumps the submit-level
fields first -- enough to answer "how many submits per decode step and how many
tasks each" -- and records the task BO addresses so the command words can be
decoded separately.

USAGE
    python3 capture_rkllm_submits.py --tokens 8 --out /tmp/opencode/rk_submit.jsonl
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

RKLLM_DIR = Path("/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106")
MODEL = RKLLM_DIR / "artifacts/chatglm3-6b-rk3588-w8a8-opt0.rkllm"
TOKENS = Path("/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/"
              "staged/chatglm-mapped-weights-v1/chatglm3-6b.tokens")
# gdb cannot run the venv launcher (a compiled shim loses argv); use the real
# interpreter it wraps.
PY = os.path.realpath("/home/orangepi/tinygrad/.venv/bin/python")

GDB_SCRIPT = r"""
set pagination off
set confirm off
set breakpoint pending on
break ioctl
commands
  silent
  # arm64: x2 = request, x3 = argp
  set $req = (unsigned long)$x2
  set $arg = (unsigned long)$x3
  # RKNPU submit: size in bits 16..30, 'd' (0x64) in bits 8..15
  # DRM_IOCTL_RKNPU_SUBMIT = DRM_IOWR(0x40+0x01, struct rknpu_submit)
  #                         = 0xc0386441  (magic 'd', nr 0x41)
  if ($req == 0xc0386441 || ($req & 0xff) == 0x41 && (($req >> 8) & 0xff) == 0x64)
    printf "SUBMIT flags=%u number=%u mask=%u\n", *(unsigned int*)$arg, *(unsigned int*)($arg+12), *(unsigned int*)($arg+44)
  end
  continue
end
run
"""


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--tokens", type=int, default=8)
    ap.add_argument("--out", default="/tmp/opencode/rk_submit.jsonl")
    ap.add_argument("--timeout", type=int, default=600)
    args = ap.parse_args()

    if not shutil.which("gdb"):
        print("gdb not available")
        return 2
    script = Path("/tmp/opencode/rk_hook.gdb")
    script.write_text(GDB_SCRIPT)

    runner = [
        PY, str(RKLLM_DIR / "run_rkllm_bench.py"),
        "--model", str(MODEL), "--tokens", str(TOKENS),
        "--new-tokens", str(args.tokens), "--warmups", "0", "--runs", "1",
        "--runner", "greedy", "--report", "/tmp/opencode/rk_submit_report.json",
    ]
    # -args must precede -x/-batch so gdb knows the inferior at script time.
    cmd = ["gdb", "-q", "-batch", "--args", *runner, "-x", str(script)]
    env = {**os.environ}
    env.pop("LD_PRELOAD", None)
    print(f"=== capturing RKLLM submits ({args.tokens} tokens) ===")
    t0 = time.time()
    proc = subprocess.run(cmd, cwd=RKLLM_DIR, env=env, capture_output=True,
                          text=True, timeout=args.timeout)
    out = proc.stdout + proc.stderr
    Path("/tmp/opencode/rk_gdb.log").write_text(out)

    subs = []
    for m in re.finditer(r"SUBMIT flags=(\d+) number=(\d+) mask=(\d+)", out):
        subs.append({"flags": int(m.group(1)), "number": int(m.group(2)),
                     "mask": int(m.group(3))})
    print(f"  captured {len(subs)} submits in {time.time()-t0:.0f}s")
    if subs:
        tasks = [s["number"] for s in subs]
        masks = {}
        for s in subs:
            masks[s["mask"]] = masks.get(s["mask"], 0) + 1
        print(f"  tasks per submit : min {min(tasks)} median {sorted(tasks)[len(tasks)//2]} max {max(tasks)}")
        print(f"  core masks       : {masks}")
        print(f"  total tasks      : {sum(tasks)}")
    Path(args.out).write_text("\n".join(json.dumps(s) for s in subs))
    print(f"  written to {args.out}")
    print(f"  raw gdb log: /tmp/opencode/rk_gdb.log")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
