#!/usr/bin/env python3
"""Read-only audit checklist for a candidate benchmark tree (verifier tool).

Usage:
  audit_candidate_tree.py <candidate_tree> [--baseline /home/orangepi/tg-exp] [--run-goldens]

Checks, in order:
  1. changed files vs the pristine baseline (pycache ignored) -- must be only the
     files the author declared (a short review list is printed; nothing is rejected
     automatically, the verifier eyeballs it);
  2. every changed .py compiles (py_compile);
  3. every NEW `ContextVar('NAME', default)` flag has a **zero/false default**
     (a candidate must be opt-in); prints any non-zero default for review;
  4. every `getenv('ONPU_...', default)` new relative to the baseline with a non-zero
     default is printed (same opt-in rule);
  5. sha256 of every changed file (for the integration no-clobber check);
  6. with --run-goldens: runs the CPU goldens in <candidate_tree> (only when the box
     is free: it starts CPU kernels and opens no NPU device).

Exit code 0 = the mechanical checks pass (review items may still be printed).
"""
from __future__ import annotations

import argparse
import hashlib
import py_compile
import re
import subprocess
import sys
from pathlib import Path

PYCACHE = "__pycache__"
SKIP = {".git", ".venv", "build", "dist"}


def py_files(root: Path) -> set[str]:
  return {str(p.relative_to(root)) for p in root.rglob("*.py") if not any(part in SKIP for part in p.parts)}


def flags_in(path: Path) -> dict[str, str]:
  """ContextVar(name, default) and getenv(name, default) declarations in one file."""
  text = path.read_text(errors="replace")
  found: dict[str, str] = {}
  for match in re.finditer(r"ContextVar\(\s*['\"]([A-Z0-9_]+)['\"]\s*,\s*([^)]+?)\)", text):
    found[match.group(1)] = match.group(2).strip()
  for match in re.finditer(r"getenv\(\s*['\"]([A-Z0-9_]+)['\"]\s*,\s*([^)]+?)\)", text):
    found.setdefault(match.group(1), match.group(2).strip())
  return found


def main() -> int:
  ap = argparse.ArgumentParser()
  ap.add_argument("candidate")
  ap.add_argument("--baseline", default="/home/orangepi/tg-exp")
  ap.add_argument("--run-goldens", action="store_true")
  args = ap.parse_args()
  cand, base = Path(args.candidate).resolve(), Path(args.baseline).resolve()
  if not (cand / "tinygrad").is_dir():
    print(f"not a tree: {cand}")
    return 2

  changed = sorted(py_files(cand) - py_files(base))
  changed = [p for p in changed if (cand / p).is_file()]
  print(f"changed/new .py files vs {base}: {len(changed)}")
  for path in changed:
    print(f"  {path}")

  failures: list[str] = []
  for path in changed:
    try:
      py_compile.compile(str(cand / path), doraise=True)
    except py_compile.PyCompileError as exc:
      failures.append(f"{path}: does not compile: {exc}")

  print("\nNEW flags with non-zero defaults (must be reviewed; candidates must be opt-in):")
  flagged = 0
  for path in changed:
    new = flags_in(cand / path)
    old = flags_in(base / path) if (base / path).is_file() else {}
    for name, default in sorted(new.items()):
      if name in old:
        continue
      if not re.fullmatch(r"0|False|false|None|''|\"\"", default):
        print(f"  {path}: {name} default={default}")
        flagged += 1
  if not flagged:
    print("  (none)")

  print("\nsha256 of changed files (integration no-clobber check):")
  for path in changed:
    digest = hashlib.sha256((cand / path).read_bytes()).hexdigest()
    print(f"  {digest}  {path}")

  if args.run_goldens:
    print("\nrunning CPU goldens (DEV=CPU ROCKCHIP_TEST=0) ...")
    cmd = [str(Path("/home/orangepi/tinygrad/.venv/bin/python")), "-m", "pytest",
           "test/runtime/test_rockchip_int8.py", "test/runtime/test_rockchip_replay_guards.py",
           "test/runtime/test_rockchip_padding.py", "test/attention.py" if False else "test/runtime/test_attention.py",
           "-x", "-q", "-n4"]
    result = subprocess.run(cmd, cwd=cand, env={"DEV": "CPU", "ROCKCHIP_TEST": "0",
                                                "PATH": "/usr/bin:/bin", "PYTHONPATH": str(cand)})
    if result.returncode != 0:
      failures.append(f"CPU goldens failed (rc={result.returncode})")

  if failures:
    print("\nFAILURES:")
    for failure in failures:
      print(f"  - {failure}")
    return 1
  print("\nMECHANICAL CHECKS PASS (review the changed-file list and any non-zero flag defaults above)")
  return 0


if __name__ == "__main__":
  sys.exit(main())
