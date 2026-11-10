#!/usr/bin/env python3
"""Vendor RKLLM INT8 matmul recipe for MiniCPM3 prefill (decoded from the capture).

Reconstructs, word for word, the register program and PC-chain layout that RKLLM
1.3.1 submits to the RK3588 NPU for the MiniCPM3 prefill matmuls. Derived purely
from the captured `regtask`/`regcmd` BOs (see `analysis/minicpm3/rkllm-regs/DECODE.md`)
and validated against them by `--selftest`.

The vendor recipe is oNPU's SDK A16/C4 family (targets CNA 0x201, PPU 0x801,
DPU 0x1001; word = (target<<48)|(value<<16)|reg) with:

  * the M dimension carried in the width fields (0x1020/0x1084 = (m<<16)|1),
  * a per-task M split inside one submit when m*k exceeds the CBUF bank budget:
    128-token prefill = two 64-row chunks; k=2560 chunks split 50+14, k=6400 chunks
    split 4+20+20+20, k<=768 chunks are a single m=64 task,
  * 20-word incremental patch programs for the later M tasks and a 12-word tail,
  * PC chaining through the 4 tail words (reg 0x101/0x10 = next regcmd address,
    0x101/0x14 = ceildiv(next_words,2)+1) - the same mechanism oNPU uses for
    ONPU_MERGE_SUBMITS.

This file is a *reference implementation* for the reimplementation; it is not wired
into the oNPU tree. Use `--selftest` against the captured BOs to prove equivalence.
"""
from __future__ import annotations

import argparse
import struct
import sys
from pathlib import Path

# oNPU's complete ordered matmul register list (ops_rockchip._MATMUL_REGISTERS).
# Copied here so this reference has no dependency on the tree being edited.
_MATMUL_REGISTERS = (
    (0x201, (0x1040, 0x1104, 0x1100, 0x100c)), (0x1001, (0x4004,)),
    (0x201, (0x100c, 0x1010, 0x1014, 0x1020, 0x1024, 0x1028, 0x102c, 0x1030, 0x1034, 0x1038,
             0x1040, 0x1044, 0x104c, 0x1050, 0x1054, 0x1058, 0x105c, 0x1060, 0x1064, 0x1068,
             0x1070, 0x1074, 0x1078, 0x107c, 0x1080, 0x1084, 0x1088, 0x1100, 0x1104, 0x1110,
             *range(0x1140, 0x1188, 4))),
    (0x801, (0x3010, 0x3014, 0x3018, 0x301c, 0x3030)),
    (0x1001, (0x400c, 0x4010, 0x4014, 0x4020, 0x4024, 0x4030, 0x4034, 0x4038, 0x403c,
              *range(0x4040, 0x408c, 4), *range(0x4090, 0x40b0, 4), 0x40c0, 0x40c4,
              *range(0x4100, 0x4130, 4))),
)
C, O, D = 0x201, 0x801, 0x1001
TARGET_PC, REG_PC_ADDR, REG_PC_COUNT = 0x101, 0x10, 0x14
TARGET_INT0, TARGET_INT1, REG_INT1 = 0x41, 0x81, 0x8


def ceildiv(a: int, b: int) -> int:
  return -(-a // b)


def cmd(target: int, reg: int, value: int = 0) -> int:
  return (target << 48) | ((value & 0xFFFFFFFF) << 16) | reg


def _base_values(m: int, n: int, k: int, lhs: int, rhs: int, dst: int, stride: int) -> dict:
  """oNPU int8_body value table (the non-SDK base recipe) for the same geometry."""
  capacity = 1 << ((131072 // k).bit_length() - 1) if k <= 131072 else 1
  groups = ceildiv(k, 512)
  banks = max(0x1B, 177 - 15 * (groups - 1) - 15 * groups * (ceildiv(m, 64) - 1))
  return {
    (D, 0x4004): 0xE, (C, 0x100c): 1 << 29, (C, 0x1010): 16 * min(m + 1, capacity), (C, 0x1014): 9,
    (C, 0x1020): (1 << 16) | m, (C, 0x1024): ((k - 1) << 16) | k, (C, 0x1028): 1, (C, 0x102c): m,
    (C, 0x1030): k * n, (C, 0x1034): k, (C, 0x1038): 0x1010000 | n, (C, 0x1040): banks,
    (C, 0x1044): ceildiv(k, 64), (C, 0x104c): 11,
    **{(C, r): 1 << 16 for r in (0x1050, 0x1054, 0x1058, 0x105c)},
    (C, 0x1070): lhs, (C, 0x1078): 0xF000F, (C, 0x107c): k // 16, (C, 0x1084): (1 << 16) | m,
    (C, 0x1088): k, (C, 0x1110): rhs,
    (O, 0x3010): 1, (O, 0x3014): (m - 1) << 16, (O, 0x3018): n - 1,
    (D, 0x400c): 0x1E4, (D, 0x4010): 0x80000000, (D, 0x4020): dst, (D, 0x4024): 16,
    (D, 0x4034): m - 1, (D, 0x4038): ((stride // 4 - 1) << 16) | (n // 4 - 1),
    (D, 0x403c): ((stride - 1) << 16) | (n - 1), (D, 0x4040): 0x53, (D, 0x4050): 0x7FC,
    (D, 0x4058): n - 1, (D, 0x405c): (m - 1) << 16, (D, 0x4060): 0x53, (D, 0x4070): 0x383,
    (D, 0x4078): 1, (D, 0x4084): 1, (D, 0x40c0): 0x80,
  }


def vendor_sdk_overrides(m: int, n: int, k: int, chunk: int, split: bool) -> dict:
  """The A16/C4 values the vendor writes for one task of a (possibly split) chunk."""
  banks = ceildiv(m * k, 32768)
  return {
    (C, 0x100c): (1 << 29) if split else 0,
    (C, 0x1010): 0x20,
    (C, 0x1020): (m << 16) | 1,
    (C, 0x1028): m, (C, 0x102c): m,
    (C, 0x1040): ((12 - banks) << 4) | banks,
    (C, 0x1044): m * k // 64,
    (C, 0x107c): chunk if split else m * 4,
    (C, 0x1080): ((chunk - m) & 0xFFFFFFF) if split else ((-3 * m) & 0xFFFFFFF),
    (C, 0x1084): (m << 16) | 1,
    (O, 0x3014): m - 1,
    (D, 0x4024): chunk * 16,
    (D, 0x4030): m - 1,
    (D, 0x4034): 0,
    (D, 0x4038): 0,
    (D, 0x405c): m - 1,
    (D, 0x40c0): chunk * 128,
  }


def vendor_task_words(m: int, n: int, k: int, chunk: int, split: bool,
                      lhs: int, rhs: int, dst: int, stride: int | None = None) -> list[int]:
  """The 108-word register program for one vendor INT8 matmul task."""
  stride = n if stride is None else stride
  base = _base_values(m, n, k, lhs, rhs, dst, stride)
  overrides = vendor_sdk_overrides(m, n, k, chunk, split)
  return [cmd(target, reg, overrides.get((target, reg), base.get((target, reg), 0)))
          for target, registers in _MATMUL_REGISTERS for reg in registers]


def vendor_chain_tail(next_addr: int | None, next_words: int | None) -> list[int]:
  """The 4 tail words after a task's program: PC link + interrupt configuration."""
  addr = (next_addr & 0xFFFFFFF0) if next_addr is not None else 0
  count = (ceildiv(next_words, 2) + 1) if next_words is not None else ceildiv(108, 2) + 1
  return [cmd(TARGET_PC, REG_PC_ADDR, addr), cmd(TARGET_PC, REG_PC_COUNT, count),
          cmd(TARGET_INT0, 0, 0), cmd(TARGET_INT1, REG_INT1, 0xD)]


def incremental_words(full: list[int], previous: list[int]) -> list[int]:
  """The 20/12-word continuation program: only the (target,reg) words that changed.

  The vendor rewrites exactly the command words whose value differs from the previous
  M task's program, in the original program order (validated against the capture).
  """
  prev = {}
  for word in previous:
    prev[((word >> 48) & 0xFFFF, word & 0xFFFF)] = (word >> 16) & 0xFFFFFFFF
  out = []
  for word in full:
    key = ((word >> 48) & 0xFFFF, word & 0xFFFF)
    value = (word >> 16) & 0xFFFFFFFF
    if prev.get(key) != value:
      out.append(word)
  return out


# Continuation programs are FIXED ordered subsets of the full program (the vendor
# whitens the words that cannot change between same-m tasks of a chain): 20 words for
# an intermediate M task, 12 words for the final one. Both keep the full program's
# order and duplicate the 0x1040 prefix word twice, exactly as captured.
_CONTINUATION_KEYS_20 = ("0x1040", "0x1104", "0x1100", "0x100c", "0x4004", "0x1020", "0x1028", "0x102c",
                         "0x1040", "0x1044", "0x1070", "0x1080", "0x1084", "0x1088", "0x1110", "0x3014",
                         "0x4020", "0x4030", "0x4058", "0x405c")
_CONTINUATION_KEYS_12 = ("0x1040", "0x1104", "0x1100", "0x100c", "0x4004", "0x1070", "0x1084", "0x1088",
                         "0x1110", "0x4020", "0x4058", "0x405c")


def continuation_words(full: list[int], final: bool = False) -> list[int]:
  """The fixed patch program for a later same-m task of the chain."""
  wanted = _CONTINUATION_KEYS_12 if final else _CONTINUATION_KEYS_20
  pool = [(f"0x{(word & 0xFFFF):04x}", word) for word in full]
  out = []
  for key in wanted:
    for name, word in pool:
      if name == key:
        out.append(word)
        pool.remove((name, word))
        break
  return out


def vendor_chunk(m: int, n: int, k: int, chunk: int, m_tasks: list[int],
                 lhs: int, rhs: int, dst: int, stride: int | None = None) -> list[list[int]]:
  """One vendor chunk: full programs and continuation programs for its M tasks.

  `m_tasks` are the row counts of the chain (e.g. [50, 14] for k=2560, [4, 20, 20, 20]
  for k=6400). Returns one word list per task including its 4 tail words. The A/dst
  addresses advance by `row_start * 16` (A16 surface, 16 bytes per row). A task whose
  m equals the previous task's m is emitted as a 20-word continuation (12 for the last),
  otherwise as a full 108-word program - the rule observed in the capture.
  """
  split = len(m_tasks) > 1
  fulls, bodies, row = [], [], 0
  for index, rows in enumerate(m_tasks):
    task_lhs = lhs + (row * 16 if split else 0)
    task_dst = dst + (row * 16 if split else 0)
    full = vendor_task_words(rows, n, k, chunk, split, task_lhs, rhs, task_dst, stride)
    repeat = index > 0 and rows == m_tasks[index - 1]
    if not repeat:
      body = full
    else:
      body = continuation_words(full, final=(index == len(m_tasks) - 1))
    fulls.append(full)
    bodies.append(body)
    row += rows
  out = []
  for index, body in enumerate(bodies):
    length = len(body)
    if index + 1 < len(bodies):
      # regcmd IOVAs are allocated by the caller; the generator only needs the count,
      # so the emitted link uses a placeholder that the caller patches.
      tail = vendor_chain_tail(0x10004000 + sum(len(b) for b in bodies[:index]) * 8, len(bodies[index + 1]))
    else:
      tail = vendor_chain_tail(None, None)
    out.append(body + tail)
  return out


def _captured_tasks(root: Path) -> dict:
  """Read the captured regtask/regcmd BOs (domain 0 and 1) for --selftest."""
  bases = {0: 0xFDCae000, 1: 0xFDCce000}
  out = {}
  for domain, (task_name, word_name) in enumerate((("gem1.bin", "gem2.bin"), ("gem5.bin", "gem6.bin"))):
    task_data, word_data = (root / task_name).read_bytes(), (root / word_name).read_bytes()
    tasks = []
    for index in range(len(task_data) // 40):
      fields = struct.unpack_from("<IIIIIIIIQ", task_data, index * 40)
      amount, addr = fields[6], fields[8]
      offset = (addr & 0xFFFFFFFF) - bases[domain]
      words = [struct.unpack_from("<Q", word_data, offset + 8 * j)[0] for j in range(amount + 4)] if amount else []
      tasks.append({"op_idx": fields[1], "amount": amount, "words": words})
    out[domain] = tasks
  return out


def selftest(root: Path) -> int:
  tasks = _captured_tasks(root)
  failures = 0
  # Representative geometries (domain, index, m, n, k, chunk, split), decoded in DECODE.md.
  cases = [
    (0, 65, 50, 256, 2560, 64, True),
    (0, 64, 14, 256, 2560, 64, True),
    (0, 99, 64, 1280, 768, 64, False),
    (0, 539, 4, 832, 6400, 64, True),
    (0, 540, 20, 832, 6400, 64, True),
  ]
  for domain, index, m, n, k, chunk, split in cases:
    words = tasks[domain][index]["words"]
    lhs, rhs, dst = _reg(words, 0x1070), _reg(words, 0x1110), _reg(words, 0x4020)
    got = vendor_task_words(m, n, k, chunk, split, lhs, rhs, dst)
    match = sum(1 for a, b in zip(got, words) if a == b)
    ok = match == len(got)
    print(f"full program gem{domain + 1} idx {index:4d} m={m:3d} n={n:5d} k={k:5d}: {match}/{len(got)} words")
    failures += 0 if ok else 1
    tail = words[len(got):len(got) + 4]
    if len(tail) == 4:
      tail_ok = tail[2] == cmd(TARGET_INT0, 0, 0) and tail[3] == cmd(TARGET_INT1, REG_INT1, 0xD)
      print(f"  tail {' '.join(f'0x{w:016x}' for w in tail)} fixed-part-ok={tail_ok}")
      failures += 0 if tail_ok else 1
  # Continuation patches are fixed ordered projections of the full program.
  for domain, index, final in ((0, 541, False), (0, 542, True)):
    words = tasks[domain][index]["words"]
    m = (_reg(words, 0x1084) >> 16) & 0x7FF
    n, k = _reg(words, 0x4058) + 1, _reg(words, 0x1088)
    lhs, rhs, dst = _reg(words, 0x1070), _reg(words, 0x1110), _reg(words, 0x4020)
    split = bool(_reg(words, 0x100C) & (1 << 29))
    chunk = (m + _reg(words, 0x1080)) if (split and len(words) > 0 and 0x1080 in {w & 0xFFFF for w in words}) else m
    got = continuation_words(vendor_task_words(m, n, k, chunk, split, lhs, rhs, dst), final=final)
    ok = got == words[:len(got)]
    print(f"continuation gem{domain + 1} idx {index} m={m} n={n} k={k}: "
          f"{sum(1 for a, b in zip(got, words) if a == b)}/{len(got)} words {'OK' if ok else 'MISMATCH'}")
    failures += 0 if ok else 1
  # Automatic regeneration of every captured full program / continuation / tail.
  total = ok_full = ok_tail = cont_total = ok_cont = 0
  first_bad: list[str] = []
  for domain, domain_tasks in tasks.items():
    for task in domain_tasks:
      if task["op_idx"] != 0:
        continue
      amount, words = task["amount"], task["words"]
      reg = {word & 0xFFFF: (word >> 16) & 0xFFFFFFFF for word in words[:amount]} if amount else {}
      if amount == 108:
        if 0x1024 not in reg or 0x1044 not in reg:
          continue
        m = (reg.get(0x1020, 0) >> 16) & 0x7FF
        n, k = reg.get(0x1038, 0) & 0xFFFF, reg.get(0x1024, 0) & 0xFFFF
        if not (m and n and k):
          continue
        split = bool(reg.get(0x100C, 0) & (1 << 29))
        chunk = (reg.get(0x40C0, 0) // 128) if split else m
        total += 1
        got = vendor_task_words(m, n, k, chunk, split,
                                reg.get(0x1070, 0), reg.get(0x1110, 0), reg.get(0x4020, 0))
        if got == words[:108]:
          ok_full += 1
        elif len(first_bad) < 4:
          first_bad.append(f"gem{domain + 1} full m={m} n={n} k={k} chunk={chunk} split={split}")
        tail = words[108:112]
        if len(tail) == 4 and tail[2] == cmd(TARGET_INT0, 0, 0) and tail[3] == cmd(TARGET_INT1, REG_INT1, 0xD):
          ok_tail += 1
      elif amount in (12, 20):
        m = (reg.get(0x1084, 0) >> 16) & 0x7FF
        n, k = reg.get(0x4058, 0) + 1, reg.get(0x1088, 0)
        if not (m and n and k):
          continue
        cont_total += 1
        split = bool(reg.get(0x100C, 0) & (1 << 29))
        chunk = (m + reg.get(0x1080, 0)) if (split and 0x1080 in reg) else m
        got = continuation_words(vendor_task_words(m, n, k, chunk, split,
                                                   reg.get(0x1070, 0), reg.get(0x1110, 0), reg.get(0x4020, 0)),
                                 final=(amount == 12))
        if got == words[:amount]:
          ok_cont += 1
        elif len(first_bad) < 8:
          first_bad.append(f"gem{domain + 1} continuation amount={amount} m={m} n={n} k={k}")
  print(f"auto-regeneration over the capture: full programs {ok_full}/{total} exact, "
        f"continuations {ok_cont}/{cont_total} exact, fixed tails {ok_tail}/{total}")
  for bad in first_bad:
    print(f"  first mismatch: {bad}")
  failures += 0 if ok_full == total else 1
  failures += 0 if ok_cont == cont_total else 1
  print(f"\nSELFTEST {'PASS' if failures == 0 else 'FAIL'} ({failures} failures)")
  return 0 if failures == 0 else 1


def _reg(words: list[int], reg: int) -> int:
  for word in words:
    if word & 0xFFFF == reg:
      return (word >> 16) & 0xFFFFFFFF
  return 0


def main() -> int:
  ap = argparse.ArgumentParser()
  ap.add_argument("--selftest", action="store_true", help="validate against the captured bo/ BOs")
  ap.add_argument("--dir", default="/home/orangepi/oNPU/analysis/minicpm3/rkllm-regs/bo")
  ap.add_argument("--m", type=int, default=None, help="emit the word program for (m,n,k)")
  ap.add_argument("--n", type=int, default=None)
  ap.add_argument("--k", type=int, default=None)
  ap.add_argument("--chunk", type=int, default=64)
  ap.add_argument("--split", action="store_true")
  ap.add_argument("--lhs", type=lambda v: int(v, 0), default=0)
  ap.add_argument("--rhs", type=lambda v: int(v, 0), default=0)
  ap.add_argument("--dst", type=lambda v: int(v, 0), default=0)
  args = ap.parse_args()
  if args.selftest:
    return selftest(Path(args.dir))
  if args.m is not None:
    for word in vendor_task_words(args.m, args.n, args.k, args.chunk, args.split, args.lhs, args.rhs, args.dst):
      print(f"0x{word:016x}")
    return 0
  ap.print_help()
  return 2


if __name__ == "__main__":
  sys.exit(main())
