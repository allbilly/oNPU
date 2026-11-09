#!/usr/bin/env python3
"""CPU-only BIT-EXACT emulator for the ChatGLM3-6B INT8 oNPU decode path.

WHY
---
The NPU is single-owner: only one agent may run hardware benchmarks. Every
exactness question ("does this patch still produce the reference ids?") would
otherwise have to wait for a hardware slot. The INT8 path is exact integer
arithmetic (int8 dot products accumulated in int32), so it can be reproduced on
the CPU with the *same* integer results if the NPU primitives are replaced by
exact integer CPU kernels. Everything else in the graph (quantize, dequantize,
attention, RMSNorm, SwiGLU, RoPE, embedding, argmax) already runs as CPU code
in the benchmark tree, so only two primitives need replacing:

  * tinygrad.llm.kernels.rockchip_int8.raw_int8_matmul
  * tinygrad.llm.kernels.rockchip_grouped_int8.raw_matmul

Their packed-weight layouts are decoded in a generated C kernel that does the
int8 x int8 -> int32 dot product over 32x32 tiles. No float is involved in the
matmul, so the result is bit-identical to the NPU's INT32 accumulator for every
value in this model (|sum| <= k*127^2 = 66e6 << 2^31).

This is a VERIFICATION tool. It never touches /dev/rknpu: it does not pass
--native-replay and it does not pass --share-projection-weights, because both
paths call Device['ROCKCHIP'] (the NPU device open is what must be avoided on a
single-owner box). Dropping those two options does not change numerics:
  - native replay replays the identical call sequence, so it must be bit-exact;
  - shared projections concatenate q/k/v (and gate/up) weights and run the same
    per-row activation quantization and int32 dots, so every output element is
    identical. The only difference is that the emulator quantizes q,k,v in three
    separate calls instead of one joint call.

USAGE
    /home/orangepi/tinygrad/.venv/bin/python \
      /home/orangepi/oNPU/scripts/cpu_decode_emulate.py --tokens 8
    # candidate tree:
    ... --tree /home/orangepi/tg-exp-host --tokens 8 \
        --env ONPU_WIDE_RAW_SWIGLU=1 --env ONPU_VECTOR_SIGMOID=1
    # dump the decode-graph call inventory (label->shape) for the label map:
    ... --tokens 8 --dump-graph /tmp/decode_graph.json

Before running: `bash /home/orangepi/oNPU/scripts/hw_quiet_wait.sh` (CPU-heavy).
EXPECTED: generated_ids[:8] == [6181,290,267,1603,5611,2116,1580,906]
"""
from __future__ import annotations

import argparse
import functools
import json
import os
import sys
from pathlib import Path

CKPT = Path("/home/orangepi/vlm-bench/baseline-20261021/checkpoints/ChatGLM3-6B/chatglm3-6b.Q8_0.gguf")
TOKENS = Path("/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/"
              "staged/chatglm-mapped-weights-v1/chatglm3-6b.tokens")

# 64-token reference (handoff section 9). First 8 are the smoke target.
REF = [6181, 290, 267, 1603, 5611, 2116, 1580, 906, 3013, 30994, 918, 2, 353, 30910, 30943, 30940,
       30940, 30969, 1930, 906, 3013, 30994, 1580, 6974, 422, 906, 3013, 30994, 906, 3013, 30994, 293,
       16429, 906, 3013, 30994, 1580, 401, 3351, 291, 267, 1725, 7419, 293, 1725, 2000, 30930, 353, 1930,
       2684, 3621, 5982, 428, 12838, 293, 401, 260, 3191, 2587, 1663, 30930, 445, 30910, 30943]

# Shipped configuration (run_decode_arms.py BASE_ENV + SHIPPED_EXTRA, soak-v13).
SHIPPED_ENV = {
    "ONPU_WIDE_RAW_SWIGLU": "1",
    "ONPU_CPU_GROUP_MAX": "16",
    "ONPU_VECTOR_SIGMOID": "1",
    "ONPU_EXP2_FAST_PATH": "1",
    "ONPU_CPU_DECODE_POOL": "1",
    "ONPU_HOST_POOL_WFE": "1",
    "ONPU_GROUPED_DECODE_DOWN": "1",
    "ONPU_CPU_RMS_ALL_ROWS": "1",
    "ONPU_INT8_REUSE_ACTIVATION": "1",
    "ONPU_INT8_DECODE_NARROW_CBUF": "1",
    "ONPU_NPU_DOMAINS": "3",
    "ONPU_NPU_DOMAIN_BYTES": "3221225472",
    "DEV": "CPU", "HALF": "1", "JIT": "1",
    "CAPTURING": "1", "PARALLEL": "0", "DEBUG": "0", "PROFILE": "0", "VIZ": "0",
    "PYTHONDONTWRITEBYTECODE": "1",
    "ONPU_BENCHMARK_CHECKPOINT_SHA256": "ff3a1fdb079623ce66db88c005d7cc4c03aa0640e01cac5418cdaa2e9271973b",
}

# Same benchmark CLI as run_soak_coldstart.py, except:
#   --native-replay          omitted: needs a real NPU device (a replay of the
#                            same calls must be bit-exact, so this cannot change ids)
#   --share-projection-weights omitted: its prepare path calls Device['ROCKCHIP']
#   --cache-cleaning / --wake-helper omitted: replay/NPU bookkeeping, no numerics
BENCH_FLAGS = [
    "--prefill", "on", "--decode", "on", "--context", "512",
    "--precision", "int8", "--tile-columns", "24576", "--chunk-size", "128",
    "--fuse-projections", "--cpu-attention", "--fused-qkv", "--cpu-norm",
    "--split-down", "--cpu-fast-softmax", "--cpu-pool",
    # --cpu-prefill-pool is deliberately OMITTED: its host-pool dispatch is a
    # prefill-only parallelism switch (bit-exact by design) and one of its kernels
    # traps (SIGILL) in the emulated environment. Prefill runs serial; decode keeps
    # the pool. Numerics are unchanged either way.
    
    "--fused-ffn", "--defer-weight-realization", "--file-backed-cpu-weights",
    "--fused-swiglu-ffn", "--cpu-q8-embedding",
    # The warmup pass uses a 1-token prompt: it costs ~2 min less (no 128-row
    # emulated prefill) and cannot change the measured ids because the measured
    # pass re-runs the full 128-token prefill from an empty KV cache. The measured
    # pass is exactly the real benchmark's.
    "--warmup-tokens", "1",
]


# ---------------------------------------------------------------------------
# exact integer CPU kernels
# ---------------------------------------------------------------------------
_THREAD_DECL = """typedef unsigned long size_t;
typedef unsigned long thread_t;
extern int pthread_create(thread_t*,const void*,void*(*)(void*),void*);
extern int pthread_join(thread_t,void**);"""

# 32x32 int8 tile dot, int32 accumulator. Weight tile layout (from
# rockchip_int8.RockchipInt8Linear.prepare):
#   codes (n,k) -> reshape(n/32,32,k/32,32).permute(0,2,1,3) -> packed[a,c,b,d]
#   packed[a,c,b,d] == codes[a*32+b, c*32+d]
# so element (j,i) of a block lives at  ((jb*kb+ib)*1024 + (j%32)*32 + (i%32)).
_MATMUL_BODY = r"""
static void emul_part(int *out,const signed char *act,const signed char *w,int begin,int end) {
  for(int u=begin;u<end;u++) {
    const int row=u/%(nb)d,jb=u-((u/%(nb)d)*%(nb)d);
    const signed char *a=act+(size_t)row*%(padded)d;
    const signed char *wb=w+(size_t)jb*%(kb)d*1024;
    int acc[32];for(int jj=0;jj<32;jj++)acc[jj]=0;
    for(int ib=0;ib<%(kb)d;ib++) {
      const signed char *ab=a+ib*32;const signed char *blk=wb+ib*1024;
      for(int jj=0;jj<32;jj++) {
        const signed char *wr=blk+jj*32;int s=0;
        for(int ii=0;ii<32;ii++)s+=(int)ab[ii]*(int)wr[ii];
        acc[jj]+=s;
      }
    }
    int *o=out+(size_t)row*%(n)d+jb*32;
    for(int jj=0;jj<32;jj++)o[jj]=acc[jj];
  }
}
"""


def _emul_program(out, payload, weight, rows: int, n: int, k: int, column_offset: int, payload_offset: int):
  """One row/set of int8 matvecs: payload codes (rows x padded) x packed weight."""
  return _emul_program_cached(out, payload, weight, rows, n, k, column_offset, payload_offset)


@functools.cache
def _emul_program_cached(out, payload, weight, rows: int, n: int, k: int, column_offset: int, payload_offset: int):
  from dataclasses import replace
  from tinygrad.llm.kernels.rockchip_cpu import _renderer
  from tinygrad.uop.ops import KernelInfo, Ops, ProgramInfo, UOp

  header = ((rows * 4 + 63) // 64) * 64
  padded = k
  nb, kb = n // 32, k // 32
  assert n % 32 == 0 and k % 32 == 0 and nb >= 1 and kb >= 1
  name = f"rockchip_emul_int8_{rows}_{n}_{k}_{column_offset}_{payload_offset}"
  body = _MATMUL_BODY % {"nb": nb, "kb": kb, "n": n, "padded": padded}
  units = rows * nb
  # CPU_EMUL_SERIAL=1 runs the emulated matmuls single-threaded. The prefill graph
  # makes hundreds of these calls while the tree's own parallel kernels also
  # spawn/join threads; serial removes that interaction (diagnostic, default 0).
  serial = bool(os.getenv("CPU_EMUL_SERIAL"))
  if serial:
    dispatch = f"emul_part(out,act,w,0,{units});"
    decl = ""
  else:
    dispatch = f"""if({units}<64){{emul_part(out,act,w,0,{units});return;}}
  thread_t t[3];int created[3];
  for(int i=0;i<4;i++){{emul_range[i].begin={units}*i/4;emul_range[i].end={units}*(i+1)/4;}}
  for(int i=0;i<3;i++){{
    created[i]=pthread_create(&t[i],(void*)0,emul_worker,&emul_range[i])==0;
    if(!created[i])emul_part(out,act,w,emul_range[i].begin,emul_range[i].end);
  }}
  emul_part(out,act,w,emul_range[3].begin,emul_range[3].end);
  for(int i=0;i<3;i++)if(created[i])pthread_join(t[i],(void**)0);"""
    decl = """typedef struct {int *out;const signed char *act;const signed char *w;} Work;
typedef struct {int begin,end;} Range;
static Work emul_work;static Range emul_range[4];
static void *emul_worker(void *p) {
  Range *r=(Range*)p;emul_part(emul_work.out,emul_work.act,emul_work.w,r->begin,r->end);return (void*)0;
}"""
  source = (_THREAD_DECL if not serial else "typedef unsigned long size_t;") + body + decl + f"""
void {name}(int *out,const unsigned char *payload,const signed char *weight) {{
  const signed char *act=(const signed char*)(payload+{payload_offset}+{header});
  const signed char *w=weight+((size_t){column_offset // 32}*{kb}*1024);
  {("emul_work.out=out;emul_work.act=act;emul_work.w=w;" if not serial else "")}
  {dispatch}
}}"""
  inputs = (out, payload, weight)
  sink = UOp.sink(*inputs, arg=KernelInfo(name))
  renderer = _renderer()
  info = replace(ProgramInfo.from_sink(sink, renderer.target), outs=(0,), ins=(1, 2))
  return UOp(Ops.PROGRAM, arg=info, src=(sink, UOp(Ops.LINEAR, src=inputs), UOp(Ops.SOURCE, arg=source),
                                        UOp(Ops.BINARY, arg=renderer.compiler.compile_cached(source))))


def _make_matmul_patch():
  """Exact replacement for rockchip_int8.raw_int8_matmul."""
  from tinygrad import Tensor, dtypes
  from tinygrad.helpers import round_up

  def raw_int8_matmul(payload, weight, rows: int, columns: int, column_offset: int = 0, *,
                      sdk_prefill: bool = False, cpu_output: bool = True, payload_offset: int | None = None):
    if sdk_prefill:
      raise NotImplementedError("CPU emulator: SDK prefill layout is not emulated (not used by the decode config)")
    k = weight.shape[1] * 32
    n = round_up(columns, 32)
    assert weight.ndim == 4 and weight.shape[2:] == (32, 32), f"unexpected packed weight shape {weight.shape}"
    assert isinstance(rows, int) and isinstance(n, int) and isinstance(k, int)
    out = Tensor.empty(rows * n, device="CPU", dtype=dtypes.int32).custom_kernel(
      payload, weight, fxn=lambda o, a, b: _emul_program(o, a, b, rows, n, k, column_offset, payload_offset or 0))[0]
    if not cpu_output:
      raise NotImplementedError("CPU emulator always materializes int32 output on CPU")
    return out
  return raw_int8_matmul


def _make_packed_matmul_patch(raw_int8_matmul_patch):
  """Exact replacement for rockchip_int8.packed_int8_matmul (quantize+matmul+dequantize)."""
  from tinygrad import Tensor, dtypes

  def packed_int8_matmul(x, weight, scales, columns: int, column_offset: int = 0):
    import tinygrad.llm.kernels.rockchip_int8 as r8
    rows, depth = x.shape
    k = weight.shape[1] * 32
    payload, activation_scales = r8.quantize(x, k)
    out = raw_int8_matmul_patch(payload, weight, rows, columns, column_offset)
    n = ((columns + 31) // 32) * 32
    return Tensor.empty(rows, columns, device="CPU", dtype=dtypes.float).custom_kernel(
      out, activation_scales, scales,
      fxn=lambda o, a, b, c: r8._dequantize(o, a, b, c, rows, columns, n, column_offset, False))[0]
  return packed_int8_matmul


def _emul_grouped_program(out, payload, weight, groups: int, rows: int, n: int, k: int):
  from dataclasses import replace
  from tinygrad.llm.kernels.rockchip_cpu import _renderer
  from tinygrad.uop.ops import KernelInfo, Ops, ProgramInfo, UOp

  return _emul_grouped_program_cached(out, payload, weight, groups, rows, n, k)


@functools.cache
def _emul_grouped_program_cached(out, payload, weight, groups: int, rows: int, n: int, k: int):
  from dataclasses import replace
  from tinygrad.llm.kernels.rockchip_cpu import _renderer
  from tinygrad.uop.ops import KernelInfo, Ops, ProgramInfo, UOp

  header = ((groups * rows * 4 + 63) // 64) * 64
  nb, kb = n // 32, k // 32
  assert n % 32 == 0 and k % 32 == 0
  name = f"rockchip_emul_grouped_int8_{groups}_{rows}_{n}_{k}"
  units = groups * rows * nb
  source = _THREAD_DECL + r"""
static void emul_grouped_part(int *out,const signed char *act,const signed char *w,int begin,int end) {
  for(int u=begin;u<end;u++) {
    const int gr=u/%(nb_per_group)d,jb=u-((u/%(nb_per_group)d)*%(nb_per_group)d);
    const int g=gr/%(rows)d,row=gr-((gr/%(rows)d)*%(rows)d);
    const signed char *a=act+(size_t)gr*%(k)d;
    const signed char *wb=w+(size_t)g*%(nb)d*%(kb)d*1024+(size_t)jb*%(kb)d*1024;
    int acc[32];for(int jj=0;jj<32;jj++)acc[jj]=0;
    for(int ib=0;ib<%(kb)d;ib++) {
      const signed char *ab=a+ib*32;const signed char *blk=wb+ib*1024;
      for(int jj=0;jj<32;jj++) {
        const signed char *wr=blk+jj*32;int s=0;
        for(int ii=0;ii<32;ii++)s+=(int)ab[ii]*(int)wr[ii];
        acc[jj]+=s;
      }
    }
    int *o=out+(size_t)gr*%(n)d+jb*32;
    for(int jj=0;jj<32;jj++)o[jj]=acc[jj];
  }
}
typedef struct {int *out;const signed char *act;const signed char *w;} Work;
typedef struct {int begin,end;} Range;
static Work emul_work;static Range emul_range[4];
static void *emul_worker(void *p) {
  Range *r=(Range*)p;emul_grouped_part(emul_work.out,emul_work.act,emul_work.w,r->begin,r->end);return (void*)0;
}
void %(name)s(int *out,const unsigned char *payload,const signed char *weight) {
  const signed char *act=(const signed char*)(payload+%(header)d);
  emul_work.out=out;emul_work.act=act;emul_work.w=weight;
  thread_t t[3];int created[3];
  for(int i=0;i<4;i++){emul_range[i].begin=%(units)d*i/4;emul_range[i].end=%(units)d*(i+1)/4;}
  for(int i=0;i<3;i++){
    created[i]=pthread_create(&t[i],(void*)0,emul_worker,&emul_range[i])==0;
    if(!created[i])emul_grouped_part(out,act,weight,emul_range[i].begin,emul_range[i].end);
  }
  emul_grouped_part(out,act,weight,emul_range[3].begin,emul_range[3].end);
  for(int i=0;i<3;i++)if(created[i])pthread_join(t[i],(void**)0);
}""" % {"nb": nb, "kb": kb, "n": n, "k": k, "rows": rows, "groups": groups,
         "nb_per_group": rows * nb, "header": header, "units": units, "name": name}
  inputs = (out, payload, weight)
  sink = UOp.sink(*inputs, arg=KernelInfo(name))
  renderer = _renderer()
  info = replace(ProgramInfo.from_sink(sink, renderer.target), outs=(0,), ins=(1, 2))
  return UOp(Ops.PROGRAM, arg=info, src=(sink, UOp(Ops.LINEAR, src=inputs), UOp(Ops.SOURCE, arg=source),
                                        UOp(Ops.BINARY, arg=renderer.compiler.compile_cached(source))))


def _make_grouped_matmul_patch():
  """Exact replacement for rockchip_grouped_int8.raw_matmul (no residual mode)."""
  from tinygrad import Tensor, dtypes
  from tinygrad.helpers import round_up

  def raw_matmul(payload, weight, rows: int, columns: int, cores: int = 3):
    groups, n, k = weight.shape[0], weight.shape[1] * 32, weight.shape[2] * 32
    assert weight.ndim == 5 and weight.shape[-2:] == (32, 32)
    assert round_up(columns, 32) == n, (columns, n)
    out = Tensor.empty(groups * rows * n, device="CPU", dtype=dtypes.int32).custom_kernel(
      payload, weight, fxn=lambda o, a, b: _emul_grouped_program(o, a, b, groups, rows, n, k))[0]
    return out.reshape(groups, rows, n)
  return raw_matmul


def install_patches(tree: Path) -> None:
  sys.path.insert(0, str(tree))
  import tinygrad  # noqa: F401  (ensures the tree's package is the one imported)
  assert Path(tinygrad.__file__).resolve().is_relative_to(tree), \
    f"imported tinygrad from {tinygrad.__file__}, not from {tree}"
  import tinygrad.runtime.ops_rockchip as ops_rockchip
  import tinygrad.llm.kernels.rockchip_int8 as r8
  import tinygrad.llm.kernels.rockchip_grouped_int8 as rg8

  ops_rockchip.int8_weight_device = lambda size: "CPU"
  r8.raw_int8_matmul = _make_matmul_patch()
  r8.packed_int8_matmul = _make_packed_matmul_patch(r8.raw_int8_matmul)
  rg8.raw_matmul = _make_grouped_matmul_patch()

  if os.getenv("CPU_EMUL_TRACE"):
    import tinygrad.runtime.ops_cpu as ops_cpu
    original_call = ops_cpu.CPUProgram.__call__
    def traced_call(self, *args, **kwargs):
      print(f"[kernel] {self.name}", flush=True)
      return original_call(self, *args, **kwargs)
    ops_cpu.CPUProgram.__call__ = traced_call
  return ops_rockchip, r8, rg8


def install_no_npu_device():
  """Return a Device facade that never opens /dev/rknpu from later imports.

  extra.rockchip.benchmark_inference does `from tinygrad import Device` inside
  main() and then `npu = Device['ROCKCHIP']` purely to read submit counters. On
  this single-owner box we must not open the NPU device from a verification
  run, so later imports of `tinygrad.Device` get this proxy.
  """
  import tinygrad

  real = tinygrad.Device

  class _NoNPUDevice:
    def __getitem__(self, key):
      if isinstance(key, str) and key.split(":")[0] == "ROCKCHIP":
        return None
      return real[key]

    def __getattr__(self, name):
      return getattr(real, name)

    def __iter__(self):
      return iter(real)

  tinygrad.Device = _NoNPUDevice()


def selftest(tree: Path) -> int:
  """Unit-check the exact kernels against numpy int32 matmul on random operands."""
  import numpy as np
  import tinygrad.runtime.ops_rockchip as ops_rockchip
  import tinygrad.llm.kernels.rockchip_int8 as r8
  import tinygrad.llm.kernels.rockchip_grouped_int8 as rg8
  from tinygrad import Tensor, dtypes
  from tinygrad.helpers import round_up

  rng = np.random.default_rng(20261109)
  failures = 0

  def check(name, got, want):
    nonlocal failures
    ok = got.shape == want.shape and bool(np.array_equal(got, want))
    print(f"  {name}: {'OK' if ok else 'MISMATCH'} shape={got.shape} maxabs={int(np.abs(want).max()) if want.size else 0}")
    if not ok:
      failures += 1
      if got.shape == want.shape:
        bad = np.argwhere(got != want)[:5]
        print("    first mismatches:", [(tuple(int(x) for x in i), int(got[tuple(i)]), int(want[tuple(i)])) for i in bad])

  for rows, columns, k in ((1, 4608, 4096), (1, 2816, 4096), (1, 4096, 1536), (8, 4096, 4096), (4, 24576, 4096)):
    x = rng.normal(0, .2, (rows, k)).astype(np.float32)
    payload, _scales = r8.quantize(Tensor(x, device="CPU").realize(), k)
    codes = rng.integers(-127, 128, (round_up(columns, 32), k)).astype(np.int8)
    packed = Tensor(codes.reshape(round_up(columns, 32) // 32, 32, k // 32, 32).transpose(0, 2, 1, 3).copy(),
                    device="CPU").realize()
    want = (payload.numpy()[round_up(rows * 4, 64):].view(np.int8).reshape(rows, k).astype(np.int32)
            @ codes.astype(np.int32).T)
    got = r8.raw_int8_matmul(payload, packed, rows, columns).numpy().reshape(rows, round_up(columns, 32))
    check(f"raw_int8_matmul m={rows} n={round_up(columns, 32)} k={k}", got, want)

  groups, rows, columns, k = 3, 1, 4096, 4096
  x = rng.normal(0, .2, (groups, rows, k)).astype(np.float32)
  payload, _ = rg8.quantize(Tensor(x.reshape(groups * rows, k), device="CPU").realize(), k)
  codes = rng.integers(-127, 128, (groups, columns, k)).astype(np.int8)
  packed = Tensor(codes.reshape(groups, columns // 32, 32, k // 32, 32).transpose(0, 1, 3, 2, 4).copy(),
                  device="CPU").realize()
  qa = payload.numpy()[round_up(groups * rows * 4, 64):].view(np.int8).reshape(groups * rows, k).astype(np.int32)
  want = np.stack([qa[g * rows:(g + 1) * rows] @ codes[g].astype(np.int32).T for g in range(groups)]).reshape(groups, rows, columns)
  got = rg8.raw_matmul(payload, packed, rows, columns).numpy()
  check("grouped raw_matmul groups=3 rows=1 n=4096 k=4096", got, want)
  print(f"[selftest] {'PASS' if not failures else 'FAIL'}")
  return 0 if not failures else 1


# ---------------------------------------------------------------------------
# decode-graph inventory dump (labels -> buffer shapes) for the label map
# ---------------------------------------------------------------------------
def dump_graph(jits: dict, path: Path) -> None:
  from tinygrad.engine.realize import get_call_arg_uops
  from tinygrad.uop.ops import Ops

  def label(call) -> str:
    if call.body.op is Ops.PROGRAM:
      return f"{call.device}:{call.body.src[0].arg.function_name}"
    return f"COPY:{call.src[2].device}->{call.src[1].device}"

  def shape_of(uop):
    for attr in ("max_shape", "shape"):
      try:
        value = getattr(uop, attr)
        return [str(x) for x in value]
      except Exception:  # noqa: BLE001 - symbolic shapes fall through
        continue
    return None

  out = {"decode": [], "prefill": []}
  sources: dict[str, str] = {}
  for phase, jit in jits.items():
    captured = getattr(jit, "captured", None)
    if captured is None:
      continue
    calls = captured.linear.src
    for index, call in enumerate(calls):
      entry = {"index": index, "label": label(call)}
      try:
        nodes = get_call_arg_uops(call)
        entry["args"] = [{"dtype": str(n.dtype), "shape": shape_of(n),
                          "numel": [str(x) for x in n.max_numel()] if hasattr(n, "max_numel") else None} for n in nodes]
      except Exception as exc:  # noqa: BLE001
        entry["args_error"] = f"{type(exc).__name__}: {exc}"
      if call.body.op is Ops.PROGRAM and len(call.body.src) > 2 and call.body.src[2].op is Ops.SOURCE:
        name = call.body.src[0].arg.function_name
        sources.setdefault(name, call.body.src[2].arg)
      out.setdefault(phase, []).append(entry)
  out["sources"] = sources
  path.write_text(json.dumps(out, indent=1) + "\n")


def main() -> int:
  ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
  ap.add_argument("--tree", default="/home/orangepi/tg-exp-verify", help="benchmark tree to emulate")
  ap.add_argument("--tokens", type=int, default=8, help="decode tokens to generate (>=2)")
  ap.add_argument("--runs", type=int, default=1, help="measured runs (default 1; more costs time)")
  ap.add_argument("--env", action="append", default=[], metavar="K=V", help="override/add env var")
  ap.add_argument("--flag", action="append", default=[], help="append extra benchmark CLI flag")
  ap.add_argument("--out", default=None, help="report json path (default: temp under /tmp)")
  ap.add_argument("--dump-graph", default=None, help="write decode-graph call inventory json here")
  ap.add_argument("--selftest", action="store_true", help="unit-check the exact int kernels vs numpy and exit")
  ap.add_argument("--dry-print", action="store_true", help="print the benchmark command and exit")
  args = ap.parse_args()

  tree = Path(args.tree).resolve()
  if not (tree / "tinygrad" / "llm" / "kernels" / "rockchip_int8.py").is_file():
    print(f"error: {tree} does not look like a benchmark tree", file=sys.stderr)
    return 2

  out = Path(args.out) if args.out else Path(f"/tmp/cpu_decode_emulate_{os.getpid()}.json")
  bench_argv = [
    "benchmark_inference", "--checkpoint", str(CKPT), "--input", str(TOKENS), "--device", "CPU",
    *BENCH_FLAGS, "--tokens", str(args.tokens), "--warmups", "1", "--runs", str(args.runs),
    "--report", str(out), *args.flag,
  ]
  if args.dry_print:
    print("TREE", tree)
    print("ENV", json.dumps({**SHIPPED_ENV, **{k: v for k, v in (e.split("=", 1) for e in args.env)}}, indent=0))
    print("ARGV", "_".join(bench_argv))
    return 0

  os.environ.update(SHIPPED_ENV)
  for item in args.env:
    if "=" not in item:
      print(f"error: --env {item!r} is not K=V", file=sys.stderr)
      return 2
    key, value = item.split("=", 1)
    os.environ[key] = value
  os.environ["PYTHONPATH"] = str(tree)
  sys.path.insert(0, str(tree))
  os.chdir(tree)

  if args.selftest:
    ops, r8m, rg8m = install_patches(tree)
    return selftest(tree)

  print(f"[emulator] tree={tree} tokens={args.tokens} runs={args.runs} report={out}", flush=True)
  ops_rockchip, r8, rg8 = install_patches(tree)
  install_no_npu_device()
  print("[emulator] patched: int8_weight_device->CPU, raw_int8_matmul->exact int32 CPU, "
        "grouped raw_matmul->exact int32 CPU; NPU device open disabled", flush=True)

  import extra.rockchip.benchmark_inference as bench
  sys.argv = bench_argv
  model, jits = bench.main()

  if args.dump_graph:
    dump_graph(jits, Path(args.dump_graph))
    print(f"[emulator] wrote call inventory -> {args.dump_graph}", flush=True)

  report = json.loads(out.read_text())
  rows = [row for row in report["trials"] if not row.get("warmup")]
  ids = rows[-1]["generated_ids"] if rows else []
  if rows:
    row = rows[-1]
    print(f"[emulator] wall: first_token_ms={row.get('first_token_ms'):.1f} "
          f"prefill_tps={row.get('prefill_tps'):.3f} decode_tps={row.get('decode_tps'):.4f} "
          f"({1000/row['decode_tps']:.2f} ms/token) tokens={len(ids)}", flush=True)
  expected = REF[:args.tokens]
  print("\n[emulator] generated_ids:", ids)
  print("[emulator] reference[:N]:   ", expected)
  ok = ids == expected
  print(f"[emulator] BIT-EXACT vs reference[:{args.tokens}]: {ok}", flush=True)
  if not ok:
    for i, (a, b) in enumerate(zip(ids, expected)):
      if a != b:
        print(f"[emulator] first mismatch at token {i}: got {a} expected {b}", flush=True)
        break
    if len(ids) != len(expected):
      print(f"[emulator] length mismatch: got {len(ids)} expected {len(expected)}", flush=True)
  return 0 if ok else 1


if __name__ == "__main__":
  raise SystemExit(main())
