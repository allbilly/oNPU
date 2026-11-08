"""Measure the real per-submission size and elapsed time of oNPU decode.

WHY
---
The claim to test is that oNPU's NPU phase sits 19.32 ms above the 176.98 ms
DRAM floor because it issues 226.1 submissions/token (8.1 per layer) and each
one pays a fixed ~0.0937 ms. That was a MODEL derived from a prior rate fit, not
a measurement of this workload. This instruments the actual submits so the
distribution of (bytes, elapsed) can be read instead of inferred.

HOW
---
`RockchipMatmul.__call__`/`submit` already returns `time.perf_counter()-start`
for the ioctl round trip when `wait=False`, and the descriptor knows m/n/k and
the weight dtype on the instance. Wrapping the class in-process lets every
submission be recorded with its own geometry without touching the runtime under
test: the wrapper only measures and forwards.

The bytes moved per submission are the weight stream that must cross DRAM:
`m*n*k` elements for int8 (1 byte) or fp16 (2 bytes), which is what the decode
GEMV streams. That is the quantity the DRAM roofline applies to.

CAVEAT RECORDED DELIBERATELY
----------------------------
The returned elapsed time is the *ioctl call* duration, which includes queueing
and, with JOB_BLOCK, the wait. It is therefore an upper bound on kernel time and
is not a substitute for the (unreliable) ioctl `hw_elapse_time` field. What it
does establish reliably is **which submissions exist, how large each is, and how
the total submit wall distributes across them** — enough to decide which
submissions are worth merging.

USAGE
    python3 measure_submits.py --tokens 32 [--limit 4000]
"""
from __future__ import annotations

import argparse
import collections
import json
import os
import statistics
import sys
from pathlib import Path

TREE = Path("/home/orangepi/tg-decode-all")
sys.path.insert(0, str(TREE))


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--tokens", type=int, default=32)
    ap.add_argument("--out", default="/tmp/opencode/submits.jsonl")
    args = ap.parse_args()

    # Keep the measured configuration, but do NOT enable the replay profiler:
    # it perturbs NPU timing and this measurement must be as close to normal as
    # possible.
    os.environ.update({
        "ONPU_WIDE_RAW_SWIGLU": "1", "ONPU_NPU_DOMAINS": "3",
        "ONPU_NPU_DOMAIN_BYTES": "3221225472", "ONPU_VECTOR_SIGMOID": "1",
        "ONPU_CPU_DECODE_POOL": "1", "ONPU_HOST_POOL_WFE": "1",
        "ONPU_EXP2_FAST_PATH": "1", "DEV": "CPU", "HALF": "1", "JIT": "1",
        "CAPTURING": "1", "PARALLEL": "0", "DEBUG": "0", "PROFILE": "0",
        "VIZ": "0", "PYTHONDONTWRITEBYTECODE": "1",
    })

    import time as _time
    from tinygrad.runtime import ops_rockchip as R

    records: list[dict] = []
    phase = {"v": "load"}

    # Every matmul variant overrides __call__, so patch each class that defines
    # one rather than the base: patching only RockchipMatmul missed the
    # int8 PC-chain and grouped paths, which is why the first run recorded 3 of
    # the ~11 weight streams a decode step actually issues.
    matmul_classes = [v for k, v in vars(R).items()
                      if isinstance(v, type) and issubclass(v, R.RockchipMatmul)
                      and "__call__" in v.__dict__]
    originals = {c: c.__call__ for c in matmul_classes}

    def patched(self, *a, **kw):
        t0 = _time.perf_counter()
        out = originals[type(self)](self, *a, **kw)
        dt = _time.perf_counter() - t0
        try:
            m, n, k = self.m, self.n, self.k
            int8 = bool(getattr(self, "int8", False))
            elem = 1 if int8 else 2
            # The weight matrix is n x k; m is the activation row count.
            # Counting m*n*k inflated total traffic by the row factor and
            # produced an impossible 912 GB/s.
            wbytes = n * k * elem
            records.append({
                "phase": phase["v"], "m": m, "n": n, "k": k,
                "cores": getattr(self, "cores", 0), "tasks": getattr(self, "tasks", 0),
                "int8": int8, "wmb": round(wbytes / 1e6, 4),
                "ms": round(dt * 1000, 5), "wait": bool(kw.get("wait", False)),
            })
        except Exception:
            pass
        return out

    for _c in matmul_classes:
        _c.__call__ = patched
    try:
        import runpy
        sys.argv = [
            "benchmark_inference",
            "--checkpoint", "/home/orangepi/vlm-bench/baseline-20261021/checkpoints/ChatGLM3-6B/chatglm3-6b.Q8_0.gguf",
            "--input", "/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/chatglm-mapped-weights-v1/chatglm3-6b.tokens",
            "--device", "CPU", "--prefill", "on", "--decode", "on",
            "--context", "512", "--tokens", str(args.tokens),
            "--warmups", "1", "--runs", "2", "--precision", "int8",
            "--tile-columns", "24576", "--chunk-size", "128", "--fuse-projections",
            "--cpu-attention", "--native-replay", "--fused-qkv", "--cpu-norm",
            "--split-down", "--cpu-fast-softmax", "--cache-cleaning", "--wake-helper",
            "--share-projection-weights", "--cpu-q8-embedding", "--cpu-pool",
            "--cpu-prefill-pool", "--fused-ffn", "--defer-weight-realization",
            "--file-backed-cpu-weights", "--fused-swiglu-ffn",
            "--report", "/tmp/opencode/submits_report.json",
        ]
        phase["v"] = "load+prefill"
        runpy.run_module("extra.rockchip.benchmark_inference", run_name="__main__")
    except SystemExit:
        pass
    except BaseException as exc:
        print(f"  run ended: {type(exc).__name__}: {exc}")
    finally:
        for _c, _f in originals.items():
            _c.__call__ = _f

    out = Path(args.out)
    with out.open("w") as f:
        for r in records:
            f.write(json.dumps(r) + "\n")

    withw = [r for r in records if r["wait"]]
    print(f"\n=== patched {len(matmul_classes)} matmul classes: {[c.__name__ for c in matmul_classes]}")
    print(f"\n=== {len(records)} submissions recorded ({len(withw)} with wait=True) -> {out} ===")
    if not withw:
        print("  no wait=True submissions captured; distribution below covers all")
    rows = records
    by_size = collections.Counter(round(r["wmb"], 1) for r in rows)
    print("\n=== size histogram (weight MB per submission) ===")
    print(f"  {'MB':>8} {'count':>7} {'share':>7} {'total MB':>10} {'total ms':>10} {'GB/s':>7}")
    for mb, cnt in sorted(by_size.items()):
        grp = [r for r in rows if round(r["wmb"], 1) == mb]
        tot_mb = sum(r["wmb"] for r in grp)
        tot_ms = sum(r["ms"] for r in grp)
        gbs = tot_mb / tot_ms if tot_ms else 0.0
        print(f"  {mb:8.1f} {cnt:7d} {100*cnt/len(rows):6.1f}% {tot_mb:10.1f} {tot_ms:10.1f} {gbs:7.2f}")
    if not rows:
        print("  no submissions captured")
        return 1
    print("\n=== summary ===")
    print(f"  total weight MB streamed : {sum(r['wmb'] for r in rows):9.1f}")
    print(f"  total submit wall ms     : {sum(r['ms'] for r in rows):9.1f}")
    print(f"  median submit ms         : {statistics.median(r['ms'] for r in rows):9.4f}")
    print(f"  achieved GB/s (all)      : {sum(r['wmb'] for r in rows)/sum(r['ms'] for r in rows):9.2f}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
