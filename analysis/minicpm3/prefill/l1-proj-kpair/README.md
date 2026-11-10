# MLA projection 2-k-step inner loop (`ONPU_MLA_PROJ_KPAIR`) — tree change, measured

Candidate **(B) MLA projection kernel**. Tree `/home/orangepi/tg-exp-h3` (= `tg-exp-h1` +
this change). Default **OFF**; CPU-only analysis, no NPU/benchmark command was run.

## 1. Roofline: the shipped projection is at ~37 % of the A76 FMLA ceiling, not 85 %

Production shapes (heads 40, capacity/rows 128, query depth 64→columns 256, value
depth 256→columns 64). Each call is **83.886 MMAC**. At 2.00 FMLA.4s/cycle per A76 core
and 4 workers at 2.256 GHz the 4-core roofline is **1.162 ms/call = 144.1 ms/124 calls**.

Measured by driving the tree's own `rockchip_mla_cpu.c` through a 4-worker pool that
models `AttentionPool` (`drive_kernel_ab.c`, `taskset -c 4-7`, min-of-13, two interleaved
repeats, load 0.9–1.8):

| kernel | query ms/call | value ms/call | % of 2.00-FMLA roofline |
|---|---:|---:|---:|
| shipped 4x4 (`project_part`) | 3.176 | 3.131 | **36.6 / 37.1 %** |
| shipped blocked 8x8 (`ONPU_MLA_PROJ_BLOCKED`) | 2.054 | 2.032 | 56.6 / 57.2 % |
| **`project_part_kpair` (this change)** | **1.860** | **1.818** | **62.5 / 63.9 %** |

Production label for comparison: 260.36 ms/124 = 2.10 ms/call = **55.3 %** of roofline
(RFPOOL-A), 267.05 ms = 54.0 % (FFNFOLD-A), 272.62 ms = 52.9 % (FFNFOLD-B). So the task's
"below ~85 % ⇒ find the slots" test fires, and the missing slots are **load slots**, not
arithmetic:

- per k in the blocked inner loop: 2 `ldr d` + 2 `fcvtl` (weights) + 8 `ldr s` (gate
  broadcasts) + 16 `fmla v.4s,v.4s,v.s[i]` + up to 8 `cmp/b.lt` row guards
  ⇒ **12 loads per 16 FMLA**. Both FP pipes can retire one 4-lane FMLA per cycle, so 16
  FMLA is 8 cycles of FMLA work that needs ≥12 load slots: LSU:FP ratio is the wall.
  The broadcast itself is already free (`fmla ..., v25.s[0]`, no `dup`), so the earlier
  "`dup`/`fcvtl` pressure" hypothesis in `attn3-b/README.md` §3 is only half right —
  `fcvtl` is 2/16 and off the FP-add pipes.

## 2. The change

`project_part_kpair` keeps the same 8-row × 2-column-vector tile and the same 16
accumulators, but consumes **two consecutive k steps per inner iteration**:

- one FP16 weight vector load feeds two accumulators (2 `fmla` per 1 `ldr d`+`fcvtl`);
- the two gate broadcasts come from a single 8-byte load (`MLA2 xs`) instead of two
  `ldr s`.

Per 2-k iteration: 4 `ldr d` + 4 `fcvtl` + 8 `ldr d` (x) + 32 FMLA ⇒ **16 loads per
32 FMLA** vs 24 per 32 ⇒ −33 % load slots for the same FMA count. That is why it wins.

### Why it is bit-exact

Every output element still executes `acc = acc + x[k]*w[k]` in **strict ascending k**
with the same fp32 expression, the same operand order and the same fp16→fp32 `fcvtl`
conversion. The pair split only interleaves updates to **independent** accumulators:
`A = (A + b0*c0) + b1*d0` is exactly the k, k+1 sequence of the old loop, and LLVM may
not reassociate FP adds without fast-math (`-O2 -mcpu=native -fno-math-errno`, no
`-ffast-math`), which the emitted `.s` confirms. Fallbacks: `tiling==2` degrades to
`blocked` when `columns%8`, and to `1` when `depth%2`, so no shape can overrun.

Verified three independent ways:

1. **Object-code identity with the flag off.** Compiling a wrapper that calls
   `mla_project(...,38)` through `tg-exp-h1`'s and `tg-exp-h3`'s `.c` with both at
   `blocked` gives a **byte-identical object** (`md5 8f8ea80c...` when built from the
   same basename; `strip -s` objects identical mod 4 too). `.text` sections compare
   equal; the only ELF difference is the `FILE` symbol. So with the flag off the tree
   behaves byte-identically to `tg-exp-h1`, including the emitted kernel source.
2. **uint32 equality through the real tinygrad custom-kernel path, cross-tree.**
   `h1 shipped 4x4`, `h1 blocked`, `h3 flags-off`, `h3 blocked`, `h3 blocked+kpair` at
   (40 heads, key 256×64, value 64×256, rows 128) all produce
   `q_sha256=63bd54bc…de57c1`, `v_sha256=007c6fac…15c0bf6` — identical.
3. **New CPU test** `test/models/test_cpu_mla_projections.py::
   test_cpu_mla_projection_kpair_tiling_is_bitwise_identical` — uint32 equality for
   query and value over rows ∈ {1, 7, 128} × blocked ∈ {0,1} × 3 geometries including a
   68-column shape that exercises the fallback; plus
   `..._kpair_is_off_by_default_and_rowmajor_composes` (default is 0, and it composes
   with `ONPU_MLA_VALUE_ROWMAJOR`).

## 3. Expected saving (mechanism arithmetic)

Pair timings, 124 calls (62 query + 62 value), same window, interleaved:

```
blocked 124 calls = 253.4 ms      kpair 124 calls = 228.0 ms
delta = -25.3 ms (-10.0 %) on the kernel itself; -8.5 % per call
```

The production label carries ~0.05 ms/call of pool-dispatch overhead over the harness
(2.10 vs 2.05), so scaling the production label by the measured ratio:

| production label (its own arm) | now | with KPAIR | saving |
|---|---:|---:|---:|
| RFPOOL-A 260.36 ms | 2.100 ms/call | ~234.3 | **−26.0 ms** |
| FFNFOLD-A 267.05 ms | 2.154 ms/call | ~240.3 | **−26.7 ms** |
| FFNFOLD-B 272.62 ms | 2.199 ms/call | ~245.4 | **−27.3 ms** |

Conservative floor **−20 ms TTFT** (if production's in-situ overhead eats some of the
gain); central estimate **−25…−27 ms**. Decode shape (rows==1, capacity==1) is
unchanged: 0.050 ms/call both ways, because `ONPU_MLA_CPU_FP16` (when set) takes the
fp16 path and `capacity==1` is 6.1 ms/124 which is dispatch-bound.

## 4. A/B for the Lead (hardware)

Base env exactly as given:

```
ONPU_INT8_ROW_FOLD=1 ONPU_MLA_VALUE_ROWMAJOR=1 ONPU_MLA_ATTN_ROWS=2 \
ONPU_PREFILL_QUANT_SHARE=1 ONPU_PREFILL_RESIDUAL_FUSE=1
```

- control: that env (KPAIR unset ⇒ 0).
- candidate: same env + **`ONPU_MLA_PROJ_KPAIR=1`**.

`ONPU_MLA_PROJ_BLOCKED` is *not* in the base env string but `run_soak_coldstart.py`
does set it. KPAIR is tiling **selector 2** and takes precedence, so it is a strict
superset: KPAIR alone beats the shipped 4x4 by −41 %, and beats blocked by −8.5 %.
Either arm ordering gives a valid comparison; if you want the cleanest one-variable
A/B, run `PROJ_BLOCKED=1` in both arms and add only KPAIR in the candidate.

Gates: `generated_ids` 64/64 identical to the reference and across arms; the projection
label should read ~2.00→1.82 ms/call in a profiled arm; NPU submits and placement
unchanged (this is pure host code).

## 5. Files

- `patch-vs-tg-exp-h1.diff` — the three-file diff (`rockchip_mla_cpu.c`,
  `rockchip_mla_cpu.py`, `test/models/test_cpu_mla_projections.py`).
- `drive_kernel_ab.c` / `drive_kernel_ab_4shape.c` — the pool-modelled harness that
  compiles **each tree's own** `rockchip_mla_cpu.c` verbatim and times
  shipped/blocked/kpair. Build:
  `clang -O2 -mcpu=native -ffixed-x18 -fno-math-errno -fno-ident -DMLA_FP16=0
   [-DHAS_KPAIR=1] -o drive drive_*.c -lpthread`, then `taskset -c 4-7 ./drive 2 13`.
- sha256 (h1 → h3):
  - `rockchip_mla_cpu.c`  `d583ffbd…c193706` → `4c84ad22…3248b15`
  - `rockchip_mla_cpu.py` `0d523aa4…ce330338` → `b492c22b…473d63acc`
  - `test_cpu_mla_projections.py` `1e1f64be…1af6d6bf` → `35a31336…1812eec3`

## 6. Test evidence (CPU only)

```
DEV=CPU ROCKCHIP_TEST=0 PYTHONPATH=. python -m pytest \
  test/runtime/test_rockchip_prefill_residual_fuse.py test/runtime/test_rockchip_prefill_quant_share.py \
  test/models/test_rockchip_int8_row_fold.py test/models/test_cpu_mla_value_rowmajor.py \
  test/models/test_cpu_mla_attn_rows.py -x -q -n2
  -> 50 passed
```

Plus `test/models/test_cpu_mla_projections.py test_cpu_mla_attention.py
test_cpu_mla_benchmark.py` → **76 passed, 1 skipped** (the skip is the explicit
`ROCKCHIP_TEST==1` NPU test). `ruff check` clean on both changed Python files; `mypy`
reports the same 30 pre-existing errors as `tg-exp-h1` (none new).

Pre-existing, NOT caused by this change: `test_cpu_mla_decode_pool.py` has 4 failures
(`_project_source_address` regex expects the pre-`blocked` call signature) in **both**
`tg-exp-h1` and `tg-exp-h3`, identical failure sets. It is stale relative to
`ONPU_MLA_PROJ_BLOCKED`, which added the selector argument before this change.
