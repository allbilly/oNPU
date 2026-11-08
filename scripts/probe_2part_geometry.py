"""Instrument the 2-part wide-K ffn_down port to find the submit that times out.

WHY
---
`rockchip_gelu_ffn.py:12-13` does `from ...rockchip_int8 import raw_int8_matmul`,
so the call site at line 598 resolves the name from **rockchip_gelu_ffn's own
module globals**. Patching `rockchip_int8.raw_int8_matmul` therefore does nothing
(that was the mistake in the previous attempt). This patches the attribute the
call site actually resolves.

WHAT IT LOGS
------------
For every down-part matmul: rows, columns, k (from the packed weight shape),
the packed weight shape, and the payload length. That is exactly the tuple
needed to compare against the isolated probes already measured exact
(k=8192/n=4096 and k=5632/n=4096).

USAGE
    ONPU_INT8_SPLIT_STEP=8192 ONPU_INT8_WIDEK_MAX=11264 \
      python3 probe_2part_geometry.py --tokens 2
"""
from __future__ import annotations

import argparse
import json
import os
import sys
from pathlib import Path

TREE = Path("/home/orangepi/tg-decode-all")
sys.path.insert(0, str(TREE))


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--tokens", type=int, default=2)
    ap.add_argument("--split-step", default="8192")
    ap.add_argument("--widek-max", default="11264")
    ap.add_argument("--out", default="/tmp/opencode/widek_geometry.jsonl")
    args = ap.parse_args()

    os.environ.update({
        "ONPU_INT8_SPLIT_STEP": args.split_step,
        "ONPU_INT8_WIDEK_MAX": args.widek_max,
        "ONPU_NPU_DOMAINS": "3", "ONPU_NPU_DOMAIN_BYTES": "3221225472",
        "ONPU_WIDE_RAW_SWIGLU": "1", "ONPU_CPU_GROUP_MAX": "16",
        "ONPU_VECTOR_SIGMOID": "1", "ONPU_CPU_DECODE_POOL": "1",
        "ONPU_HOST_POOL_WFE": "1", "ONPU_EXP2_FAST_PATH": "1",
        "DEV": "CPU", "HALF": "1", "JIT": "1", "CAPTURING": "1",
        "PARALLEL": "0", "DEBUG": "0", "PROFILE": "0", "VIZ": "0",
        "PYTHONPATH": str(TREE), "PYTHONDONTWRITEBYTECODE": "1",
    })

    import numpy as np

    # Import the module first, THEN replace the attribute its call site resolves.
    from tinygrad.llm.kernels import rockchip_gelu_ffn as G
    real = G.raw_int8_matmul
    records: list[dict] = []
    state = {"fail": None}

    def spy(payload, weight, rows, columns, *a, **kw):
        try:
            shape = tuple(int(s) for s in weight.shape)
            k = shape[1] * 32 if len(shape) >= 2 else None
            rec = {"rows": int(rows), "columns": int(columns), "k": k,
                   "weight_shape": shape, "payload_len": int(payload.numel()),
                   "payload_offset": kw.get("payload_offset", 0)}
            records.append(rec)
        except Exception:
            pass
        try:
            return real(payload, weight, rows, columns, *a, **kw)
        except Exception as exc:
            if state["fail"] is None:
                state["fail"] = {"error": f"{type(exc).__name__}: {exc}",
                                 "last": records[-1] if records else None}
            raise

    G.raw_int8_matmul = spy
    print(f"=== probing split_step={args.split_step} widek_max={args.widek_max} ===")
    print(f"  patched rockchip_gelu_ffn.raw_int8_matmul (the name line 598 resolves)")

    code = 0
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
            "--report", "/tmp/opencode/widek_report.json",
        ]
        runpy.run_module("extra.rockchip.benchmark_inference", run_name="__main__")
    except SystemExit:
        pass
    except BaseException as exc:
        print(f"  run ended: {type(exc).__name__}: {exc}")
        code = 1
    finally:
        G.raw_int8_matmul = real

    out = Path(args.out)
    out.write_text("\n".join(json.dumps(r) for r in records))
    print(f"\n=== {len(records)} down-part matmuls captured -> {out} ===")
    if not records:
        print("  none captured")
        return code
    uniq = {}
    for r in records:
        key = (r["rows"], r["columns"], r["k"], r["weight_shape"], r["payload_len"])
        uniq[key] = uniq.get(key, 0) + 1
    print(f"\n  {'rows':>5} {'cols':>6} {'k':>7} {'weight_shape':>18} {'payload':>9} {'count':>6}")
    print("  " + "-" * 60)
    for (rows, cols, k, ws, pl), n in sorted(uniq.items(), key=lambda kv: -kv[1]):
        print(f"  {rows:5d} {cols:6d} {str(k):>7} {str(ws):>18} {pl:9d} {n:6d}")
    if state["fail"]:
        print(f"\n  FIRST FAILURE: {state['fail']['error']}")
        print(f"  last geometry: {state['fail']['last']}")
    return code


if __name__ == "__main__":
    raise SystemExit(main())
