#!/usr/bin/env python3
"""Parse captured RKLLM/RKNPU task + regcmd BOs into decodable JSON (CPU-only, offline).

The vendor (RKLLM) launches its MiniCPM3 prefill as `struct rknpu_task` entries in a
`regtask` GEM buffer pointing at per-task register-command words in a `regcmd` GEM
buffer. This tool reads the dumped BOs (`bo-live/` or the deterministic `bo/`) and a
vendor allocation log, and emits:

  * every task: the 40-byte struct fields, the regcmd words decoded as
    (target, register, value), and the geometry decoded from the CNA surface regs;
  * containment: each task's regcmd_addr must fall inside one of the regcmd BOs
    (the vendor stores a 32-bit IOVA sign-extended to 64 bits, not a CPU pointer);
  * a summary: task/op/geometry histograms and the SDK-recipe consistency check.

Word format (verified against oNPU's own generated plans and the TRM):
    word = (target << 48) | (value << 16) | reg        (reg = low 16 bits)
Register semantics used for geometry decode (RK3588 TRM, RKNN CNA block):
    0x1020 cna_data_size0   bits 26:16 datain_width, bits 10:0 datain_height
    0x1024 cna_data_size1   bits 29:16 datain_channel_real, bits 15:0 datain_channel
    0x1028 cna_data_size2   bits 10:0  dataout_width
    0x102c cna_data_size3
    0x1030 cna_weight_size0 = weight_bytes
    0x1034 cna_weight_size1 = weight_bytes_per_kernel
    0x1038 cna_weight_size2: low 16 bits = weight width field of the SDK recipe (n)
    0x1040 cna_cbuf_con0    weight/data bank split (0xb1 = 11 weight banks, 1 data)
    0x1044 cna_cbuf_con1    data_entries = m*k/64 in the SDK A16/C4 recipe
    0x1080, 0x1084, 0x3014, 0x4024, 0x4030/0x4034/0x4038, 0x405c, 0x40c0:
                            M-dependent SDK A16/C4 surface controls
For the SDK recipe family (which the vendor uses here) the M dimension is carried in
the *width* fields: m = data_size0.datain_width = dma_size.width = 0x1028, and is
corroborated by 0x1080 = -3m, 0x1044 = m*k/64, 0x4024 = m*16, 0x4030 = m-1,
0x40c0 = m*128.  The tool reports all of those, plus a `sdk_ok` flag that says
whether the M-dependent formulas are mutually consistent (a guard against decoding
a non-matmul op as a matmul task).

Usage:
  parse_rkllm_regs.py [--dir DIR] [--out tasks.json] [--bo-live] [--verbatim I[,I...]]
                      [--summary/--no-summary] [--all-tasks]

Exit code 0 on success. Read-only: never touches hardware and never writes into DIR.
"""
from __future__ import annotations

import argparse
import collections
import json
import struct
import sys
from pathlib import Path

DEFAULT_DIR = Path("/home/orangepi/oNPU/analysis/minicpm3/rkllm-regs")
TASK_STRUCT = struct.Struct("<IIIIIIIIQ")  # 40 bytes: struct rknpu_task
TASK_FIELDS = ("flags", "op_idx", "enable_mask", "int_mask", "int_clear", "int_status",
               "regcfg_amount", "regcfg_offset", "regcmd_addr")

# Gem roles from the vendor allocation log. The regcmd IOVA base is the DMA addr of the
# regcmd GEM; regtask tasks address words relative to it (sign-extended 32-bit IOVA).
REGCMD_BO = ((0, "gem2.bin"), (1, "gem6.bin"))
REGTASK_BO = ((0, "gem1.bin"), (1, "gem5.bin"))

# CNA register names (RK3588 TRM, RKNN_CNA block) for the JSON/decoder output.
CNA_REGS = {
    0x100c: "cna_data_size0_reserved/feature_surface", 0x1010: "cna_conv_con2", 0x1014: "cna_conv_con3",
    0x1020: "cna_data_size0(width,height)", 0x1024: "cna_data_size1(channel,real_channel)",
    0x1028: "cna_data_size2(dataout_width)", 0x102c: "cna_data_size3", 0x1030: "cna_weight_size0(weight_bytes)",
    0x1034: "cna_weight_size1(bytes_per_kernel)", 0x1038: "cna_weight_size2", 0x1040: "cna_cbuf_con0",
    0x1044: "cna_cbuf_con1(data_entries)", 0x104c: "cna_cvt_con0", 0x1070: "cna_feature_addr",
    0x107c: "cna_fc_data_size*", 0x1080: "cna_fc_con*", 0x1084: "cna_fc_data_size0(dma_width,dma_height)",
    0x1088: "cna_fc_data_size1", 0x1110: "cna_weight_addr",
    0x3014: "operation_enable/dataout(height,width)", 0x4020: "dpu_dst_addr",
    0x4024: "dpu_data_cube_width", 0x4030: "dpu_data_cube_height", 0x4034: "dpu_dst_surf_stride",
    0x4038: "dpu_crop", 0x405c: "dpu_data_cube*", 0x40c0: "dpu_surface*",
}


def load_bo(directory: Path, name: str) -> bytes | None:
    path = directory / name
    return path.read_bytes() if path.is_file() else None


def parse_alloc_log(directory: Path) -> list[dict]:
    """Best-effort parse of capture/vendor-alloc-log.txt for gem -> role/size/domain/dma."""
    path = directory / "capture/vendor-alloc-log.txt"
    if not path.is_file():
        return []
    out, for_log = [], path.read_text(errors="replace")
    for line in for_log.splitlines():
        if "allocated memory" not in line:
            continue
        values = {}
        for part in line.split("allocated memory,", 1)[1].split(","):
            if ":" not in part:
                continue
            key, _, value = part.partition(":")
            values[key.strip()] = value.strip()
        try:
            out.append({"name": values.get("name"), "dma": int(values.get("dma addr", "0"), 16),
                        "obj": int(values.get("obj addr", "0"), 16), "size": int(values.get("size", "0")),
                        "aligned": int(values.get("aligned size", "0")), "domain": int(values.get("iommu domain id", "-1")),
                        "gem": int(values.get("gem name", "-1"))})
        except ValueError:
            continue
    return out


def regcmd_region(directory: Path, alloc: list[dict], domain_hint: int | None = None) -> tuple[dict, list[dict]]:
    """Load the regcmd BOs and their IOVA bases/sizes (from the alloc log, else 0)."""
    regions = {}
    for domain, name in REGCMD_BO:
        data = load_bo(directory, name)
        base = 0
        size = len(data) if data else 0
        for entry in alloc:
            if entry["name"] == "regcmd" and entry["gem"] == int(name[3]):
                base, size, domain = entry["dma"], len(data), entry["domain"]
                break
        if data is not None:
            regions[domain] = {"name": name, "base": base, "data": data, "size": size}
    return regions, []


# The two IOMMU domains have independent IOVA spaces that OVERLAP numerically
# (gem2 covers 0xfdcae000..0xff92bfff, gem6 0xfdcce000..0xff94bfff), so a regcmd
# address alone cannot identify the domain. The task BO does: gem1 -> gem2 (domain 0),
# gem5 -> gem6 (domain 1).
TASK_BO_TO_REGCMD = {"gem1.bin": 0, "gem5.bin": 1}


def load_tasks(directory: Path, alloc: list[dict], regions: dict) -> list[dict]:
    """Parse all task arrays from the captured regtask BOs, resolving regcmd containment."""
    tasks = []
    for domain, name in REGTASK_BO:
        data = load_bo(directory, name)
        if data is None:
            continue
        base32 = None
        for entry in alloc:
            if entry["name"] == "regtask" and entry["gem"] == int(name[3]):
                base32 = entry["dma"]
                break
        for index in range(len(data) // TASK_STRUCT.size):
            fields = dict(zip(TASK_FIELDS, TASK_STRUCT.unpack_from(data, index * TASK_STRUCT.size)))
            if fields["regcfg_amount"] == 0 and fields["regcmd_addr"] == 0:
                continue
            addr = fields["regcmd_addr"] & 0xffffffff  # vendor stores a sign-extended 32-bit IOVA
            target_domain, offset = None, None
            # Prefer the domain implied by the task BO; the IOVA ranges overlap.
            candidates = [TASK_BO_TO_REGCMD[name]] if name in TASK_BO_TO_REGCMD else list(regions)
            for d in candidates:
                region = regions.get(d)
                if region and region["data"] is not None and region["base"] <= addr < region["base"] + region["size"]:
                    target_domain, offset = d, addr - region["base"]
                    break
            if target_domain is None:  # fall back to any domain whose range contains it
                for d, region in regions.items():
                    if region["data"] is not None and region["base"] <= addr < region["base"] + region["size"]:
                        target_domain, offset = d, addr - region["base"]
                        break
            words = []
            if target_domain is not None and offset is not None and fields["regcfg_amount"] > 0:
                words = [decode_word(regions[target_domain]["data"], offset + 8 * i, i)
                         for i in range(fields["regcfg_amount"])]
            task = {"bo": name, "domain_bo": domain, "index": index, **fields,
                    "regcmd_iova": addr, "regcmd_domain": target_domain, "regcmd_offset": offset,
                    "words": words, "geometry": decode_geometry(words)}
            task["contained"] = target_domain is not None and offset is not None
            tasks.append(task)
    return tasks


def decode_word(data: bytes, offset: int, index: int = 0) -> dict:
    if offset + 8 > len(data):
        return {"index": index, "raw": None, "target": None, "reg": None, "value": None}
    word = struct.unpack_from("<Q", data, offset)[0]
    return {"index": index, "raw": word, "target": (word >> 48) & 0xFFFF,
            "reg": word & 0xFFFF, "value": (word >> 16) & 0xFFFFFFFF}


def words_to_regs(words: list[dict]) -> dict[int, tuple[int, int]]:
    regs = {}
    for word in words:
        if word["reg"] is not None:
            regs[word["reg"]] = (word["target"], word["value"])
    return regs


def decode_geometry(words: list[dict]) -> dict:
    """Decode the CNA surface geometry from the captured words.

    Two M conventions are reported: `m_width` (SDK A16/C4 recipe, M in the width
    fields) and `m_height` (classic recipe, M in the height fields). The `sdk_ok`
    flag says which one the M-dependent formulas corroborate.
    """
    regs = words_to_regs(words)
    value = lambda reg, default=0: regs.get(reg, (None, default))[1]

    size0, size1, size2 = value(0x1020), value(0x1024), value(0x1028)
    k = size1 & 0xFFFF
    k_real = (size1 >> 16) & 0x3FFF
    n = value(0x1038) & 0xFFFF
    m_width = (size0 >> 16) & 0x7FF
    m_height = size0 & 0x7FF
    cbuf0, cbuf1 = value(0x1040), value(0x1044)
    per_kernel, weight_bytes = value(0x1034), value(0x1030)
    fc0, dma = value(0x1080), value(0x1084)
    out_cube, dpu_w, dpu_h = value(0x3014), value(0x4024), value(0x4030)
    surf, cube = value(0x40c0), value(0x405c)
    checks = {
        "fc0_is_neg3m": (fc0 & 0xFFFFFFF) == ((-3 * m_width) & 0xFFFFFFF),
        "cbuf1_is_mk_div64": cbuf1 == m_width * k // 64 if m_width and k else False,
        "dpu_w_is_m16": dpu_w == m_width * 16,
        "dpu_h_is_m_minus1": dpu_h == max(m_width - 1, 0),
        "surf_is_m128": surf == m_width * 128,
        "weight_bytes_is_kn": weight_bytes == k * n if k and n else False,
        "bytes_per_kernel_is_k": per_kernel == k,
        "k_real_is_k_minus1": k_real == k - 1,
    }
    sdk_ok = bool(checks["fc0_is_neg3m"] and checks["cbuf1_is_mk_div64"] and checks["dpu_w_is_m16"]
                  and checks["dpu_h_is_m_minus1"] and checks["surf_is_m128"])
    return {"m_width": m_width, "m_height": m_height, "n": n, "k": k, "k_real": k_real,
            "cbuf_con0": cbuf0, "cbuf_con1": cbuf1, "weight_bytes": weight_bytes,
            "bytes_per_kernel": per_kernel, "dma": dma, "fc0": fc0,
            "out_cube": out_cube, "dpu_w": dpu_w, "dpu_h": dpu_h, "surface": surf, "cube": cube,
            "sdk_ok": sdk_ok, "sdk_checks": checks,
            "regs": {f"0x{reg:04x}": {"target": tgt, "value": val} for reg, (tgt, val) in sorted(regs.items())},
            "named": {f"0x{reg:04x}": CNA_REGS[reg] for reg in sorted(regs) if reg in CNA_REGS}}


def summarize(tasks: list[dict]) -> dict:
    contained = [t for t in tasks if t["contained"]]
    matmul = [t for t in contained if t["regcfg_amount"] >= 100]
    geo = collections.Counter()
    for task in matmul:
        g = task["geometry"]
        geo[(g["m_width"], g["n"], g["k"], g["sdk_ok"], task["op_idx"])] += 1
    amounts = collections.Counter(t["regcfg_amount"] for t in contained)
    ops = collections.Counter(t["op_idx"] for t in contained)
    enables = collections.Counter(t["enable_mask"] for t in contained)
    domains = collections.Counter(t["regcmd_domain"] for t in contained)
    sdk_ok = sum(1 for t in matmul if t["geometry"]["sdk_ok"])
    return {
        "tasks_total": len(tasks), "tasks_contained": len(contained),
        "tasks_uncontained": len(tasks) - len(contained),
        "regcfg_amount_hist": dict(sorted(amounts.items())),
        "op_idx_hist": dict(ops), "enable_mask_hist": {hex(k): v for k, v in enables.items()},
        "regcmd_domain_hist": dict(domains),
        "matmul_like_tasks": len(matmul), "matmul_like_sdk_consistent": sdk_ok,
        "geometries": [
            {"m": m, "n": n, "k": k, "sdk_ok": ok, "op_idx": op, "count": count}
            for (m, n, k, ok, op), count in sorted(geo.items(), key=lambda kv: (kv[0][2], kv[0][1], kv[0][0]))],
    }


def _strip_words(tasks: list[dict], keep: bool) -> list[dict]:
    """Drop the bulky per-task word/register maps unless explicitly requested."""
    if keep:
        return tasks
    lean = []
    for task in tasks:
        geometry = dict(task["geometry"])
        geometry.pop("regs", None)
        geometry.pop("named", None)
        lean.append({**{k: v for k, v in task.items() if k not in ("words", "geometry")}, "geometry": geometry})
    return lean


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", default=str(DEFAULT_DIR))
    ap.add_argument("--out", default=None, help="JSON output path (default: <dir>/tasks-decoded.json)")
    ap.add_argument("--bo-live", action="store_true", help="use bo-live/ instead of the deterministic bo/")
    ap.add_argument("--verbatim", default=None, help="comma-separated task indices whose words to print verbatim")
    ap.add_argument("--all-tasks", action="store_true", help="export every task (default: only matmul-like)")
    ap.add_argument("--words", choices=("none", "all"), default="none",
                    help="include the per-task word lists in the JSON (default none: geometry+regs only; "
                         "use --verbatim to print words for specific tasks)")
    ap.add_argument("--no-summary", action="store_true")
    args = ap.parse_args()
    directory = Path(args.dir) / ("bo-live" if args.bo_live else "bo")
    if not (directory / "gem1.bin").is_file() and (Path(args.dir) / "bo-live/gem1.bin").is_file():
        directory = Path(args.dir) / "bo-live"
    if not (directory / "gem1.bin").is_file():
        print(f"ERROR: no capture at {directory} (nor bo-live/); waiting for the deterministic dump", file=sys.stderr)
        return 2
    alloc = parse_alloc_log(Path(args.dir))
    regions, _ = regcmd_region(directory, alloc)
    if not regions:
        print(f"ERROR: no regcmd BOs found in {directory}", file=sys.stderr)
        return 2
    tasks = load_tasks(directory, alloc, regions)
    summary = summarize(tasks)
    out_path = Path(args.out) if args.out else Path(args.dir) / "tasks-decoded.json"
    payload = {"capture_dir": str(directory),
               "word_format": "(target<<48)|(value<<16)|reg",
               "alloc_log": alloc,
               "regcmd_bos": {str(d): {"name": r["name"], "base": hex(r["base"]), "size": r["size"]}
                              for d, r in regions.items()},
               "summary": summary,
               "tasks": _strip_words(tasks if args.all_tasks else [t for t in tasks if t["regcfg_amount"] >= 100],
                                     args.words == "all")}
    out_path.write_text(json.dumps(payload, indent=1))
    print(f"wrote {out_path} ({out_path.stat().st_size} bytes, {len(payload['tasks'])} tasks exported)")
    if not args.no_summary:
        print(json.dumps(summary, indent=1)[:6000])
    if args.verbatim:
        indices = {int(value) for value in args.verbatim.split(",") if value.strip()}
        for task in tasks:
            if task["index"] in indices and task["bo"] == "gem1.bin":
                geo = task["geometry"]
                print(f"\n=== task {task['index']} (gem1.bin): op_idx={task['op_idx']} enable={task['enable_mask']:#x} "
                      f"amount={task['regcfg_amount']} regcmd_domain={task['regcmd_domain']} off={task['regcmd_offset']:#x}")
                print(f"geometry: m={geo['m_width']} n={geo['n']} k={geo['k']} sdk_ok={geo['sdk_ok']} "
                      f"cbuf_con0={geo['cbuf_con0']:#x}")
                for word in task["words"]:
                    print(f"  raw={word['raw']:#018x} target={word['target']:#06x} reg={word['reg']:#06x} "
                          f"value={word['value']:#010x}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
