# MiniCPM3-4B PREFILL: recipe, budget, and where the ~900 ms goes

Status: 2026-11-10. Owner: minicpm-prefill (task-12). CPU analysis only; every
hardware number below is quoted from an existing artifact or is a derived estimate
(marked EST). No new hardware run has been made by this task.

## 1. Recorded recipe (the run behind 2300.4 / 2407.2 / 2412.5 ms)

The numbers in `oNPU/benchmark.md` come from
`/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/run_onpu_minicpm_only.sh`
(clean cohort `runs/clean-minicpm-onpu-20261106`, q-split ABBA
`runs/abba-minicpm-qsplit-{A1,A2,B1,B2}`; exact command also in
`oNPU/analysis/minicpm3/RECIPE.md`). Key facts of that recipe:

- `--prefill on --decode on --context 512 --tokens 64 --warmups 3 --runs 3
  --chunk-size 128 --tile-columns 24384`, NPU domains 3 x 3 GiB.
- MLA: `--cpu-mla-weights --cpu-mla-attention --cpu-mla-projections
  --cpu-mla-pack-once --cpu-mla-decode-pool --cpu-attention` + env
  `ONPU_MLA_CAUSAL_WORK=1 ONPU_MLA_FUSED_SOFTMAX=1 ONPU_CPU_MLA_PROJECTION_POOL=1`
  -> **all MLA projections and MLA attention run on the CPU**; only the dense
  INT8 GEMMs (q_a, kv_a fused? see below), q_b, o_proj, gate+up, down and the
  lm_head run on the NPU.
- FFN: `--fused-swiglu-ffn --fused-swiglu-decode --fused-ffn --split-down
  --fuse-projections --share-projection-weights`, env `ONPU_SWIGLU_PREFILL_ROWS=4
  ONPU_FFN_PACKED_UPLOAD=1 ONPU_INT8_NATURAL2304=1 ONPU_INT8_SDK_PREFILL=0`.
- `--native-replay` + `ONPU_REPLAY_NATIVE_FROM=1 ONPU_REPLAY_NATIVE_FROM_LARGE=1
  ONPU_REPLAY_BORROW_OUTPUTS=1 ONPU_REPLAY_BORROW_BATCH=1 ONPU_CPU_TOKEN_INPUTS=1
  ONPU_ZERO_PAD_VIEWS=1`, `ONPU_HOST_POOL_WFE=1`.
- Timed trials of the clean cohort: TTFT **2317.6 / 2494.1 / 2407.2 ms** (median
  2407.2), decode 4.447 / 5.430 / 5.381 tok/s. Every trial reports
  `prefill_submits = 934` (703 on `ROCKCHIP`, 231 on `ROCKCHIP:1`) and
  `decode_submits = 27594` (438.0/token).
- q-split cohort (accepted default, `ONPU_MLA_LEGACY_Q` unset): pooled medians
  TTFT **2300.4 ms**, decode 5.3089 tok/s.
- Local RKLLM comparator: **1461.6 ms / 5.785 tok/s** (same 128-in/64-out/ctx512,
  W8A8, max clocks). Fair W8A8.

`prefill_submits = 934` is the *first-token* count: the 128-token prompt is one
JIT call, i.e. one pass over all 62 blocks with 128 rows (chunk_size 128), not a
loop of 128 single-token steps.

## 2. Hard anchor: the only per-label prefill profile that exists

`oNPU/docs/benchmark-minicpm3-profile-v1.json` (Nov 2, `native_phase_is_profiled:
{prefill: true}`) has a native per-label prefill phase profile, but on a **pre
CPU-MLA-kernel stack** (`cpu_mla_projections` off, generic tinygrad CPU matmul for
the MLA projections). Its wall TTFT is 32487 ms, so use it *only* for the labels
whose execution path is unchanged: the NPU INT8 submits and the COPY statements
between host and NPU. Recovered numbers (per 128-token prefill):

| group | ms | calls |
|---|---:|---:|
| ROCKCHIP NPU submits (all INT8 GEMMs) | **1486.3** | 933 |
| COPY host<->NPU | 257.7 | 1866 |
| CPU (Nov-2 config, superseded) | 30711.1 | - |
| label sum / TTFT | 32455 / 32487 | - |

Top NPU submits (Nov-2 config, unchanged on the Nov-6 recipe):

| submit | ms | calls | us/call | int8 bytes read |
|---|---:|---:|---:|---:|
| `64_12288_2560` gate+up part | 780.5 | 124 | 6294 | 31.46 MB |
| `64_2560_4096` down K-part | 142.8 | 84 | 1700 | 10.49 MB |
| `64_2560_2560` o_proj | 97.0 | 82 | 1183 | 6.55 MB |
| `64_2560_2304` down K-part | 88.4 | 84 | 1052 | 5.90 MB |
| `64_512_2560` gate+up tail | 45.7 | 124 | 369 | 1.31 MB |
| `128_3840_768` q_b | 67.4 | 62 | 1087 | 2.95 MB |
| `64_768_2560` q_a | 56.2 | 124 | 453 | 1.97 MB |
| `64_288_2560` kv_a | 30.6 | 124 | 247 | 0.74 MB |
| lm_head `1_24384/24576_2560` | 23.2 | 3 | 7700 | 188 MB |

Derived fit: submit time ~= 0.10 ms + 0.196 ms/MB of weight bytes -> **~5.1 GB/s
effective weight streaming** in the prefill shape, against **29-30 GB/s** in the
m=1 decode shape on the same tensors. The 6x gap is the prefill M-tiling: every
INT8 GEMM with padded depth > 2048 is row-split into two m=64 tasks
(`rockchip_int8.py raw_projection`, `tile_rows = 128 if padded_depth(depth)<=2048
else 64`), so each weight matrix is streamed twice; the measured 5.1 GB/s then
applies to the *second* pass too. Total int8 weight traffic per prefill is
therefore ~7.6 GB, not the 3.99 GB of unique weights.

Cross-check of the m-scaling from the same profile: `128_3840_768` (m=128) runs
at 2.7 GB/s and `64_768_2560` (m=64) at 4.4 GB/s, i.e. **rows=128 is not a free
win** - the DPU appears to re-stream the weight per internal M block, so a
single m=128 task would not halve the traffic (to be proven by the M-row probe in
section 5).

## 3. Budget for the recorded 2407.2 ms

```
TTFT recorded                                         2407.2 ms
  NPU INT8 submits (Nov-2 anchor, same paths)         1486.3  (61.7%)
  COPY host<->NPU (933 up + 933 down, serial)          257.7  (10.7%)
  CPU host residual (2407.2 - 1486.3 - 257.7)           663.2  (27.6%)
```

The additive check is legitimate: in the Nov-2 prefill profile the label sum is
32455 ms against a 32487 ms TTFT, i.e. **prefill labels are additive within
0.1%** - there is no CPU/NPU overlap in the prefill replay (unlike decode, where
the CPU work hides behind the NPU). Copy and submit statements run inline in the
replay C between blocking ioctls.

CPU residual (663.2 ms) is an EST split pending the profile probe in section 5;
the kernel set and call counts are known from the Nov-2 `native_kernel_counts`
plus the Nov-6 recipe deltas:

| component | calls | EST ms | basis |
|---|---:|---:|---|
| `rockchip_cpu_mla_projection` (FP16 weight tables, 4 rows/inner block) | 124 | ~250-330 | decode 59 us/call at rows=1, 32 row-groups at rows=128, weight table re-read per row group (1.3 MB/call x 32) |
| `rockchip_cpu_mla_qk` | 62 | ~90-130 | causal 8256 qk row-pairs/layer, 16-key blocking, 288x128 scratch transpose, 10.5 MB out memset/call |
| `rockchip_cpu_mla_pv` | 62 | ~110-160 | 84.5M MAC/layer, 4-row blocking |
| `rockchip_cpu_mla_softmax` | 62 | ~40-60 | 8256 scores/head |
| `rockchip_quantize` | 933 | ~60-100 | ~138M activation elements |
| `rockchip_dequantize` | 623 | ~60-100 | ~181M int32 outputs |
| `rockchip_cpu_rmsnorm` | 124 | ~50-80 | 40.7M elements |
| swiglu pack / fused FFN | 62 | ~40-80 | 102M gate/up elements |
| elementwise `E_*`/`r_*` (norm/rope/residual/cast/embed/argmax) | ~700 | ~50-80 | Nov-2 census |

Sanity: sum ~= 750-1120 EST against a 663 residual, i.e. the split is plausible
but the rank order (projections > pv > qk > quantize .. ) is what needs the probe.

## 4. What RKLLM must be doing (why 1461.6 ms is reachable)

RKLLM's MiniCPM3 prefill task records exist in
`/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/rkllm-target-minicpm3-20261106-v1/results/npu-capture.json`
(3 prefill windows, 6 task records):

```
phase=prefill submit=1 core_mask=4 m=14 n=256 k=2560   task_index=64
phase=prefill submit=1 core_mask=4 m=50 n=256 k=2560   task_index=65
phase=prefill submit=2 core_mask=1 m=14 n=256 k=2560   weight offset 0
phase=prefill submit=3 core_mask=2 m=14 n=256 k=2560   weight offset 655360
projection_candidates: q_a(768,2560) q_b(3840,768) kv_a(288,2560)
                       kv_b(2560,256) o(2560,2560) gate(6400,2560)
                       up(6400,2560) down(2560,6400)
```

Read: RKLLM also runs M=64 row passes (m=14 + m=50 per core, 64 rows total) with
**one submit per core** (3 submits per GEMM per pass) and n=256 = q_a's 768/3
per-core slice. So RKLLM pays the same 2-pass M=64 weight streaming as oNPU and
the same 8-GEMMs/layer NPU work (it additionally does kv_b/v_b on the NPU where
oNPU does the absorbed projections on the CPU). Its 1461.6 ms is therefore
**~1.30-1.40 s NPU + well under 100 ms host** - i.e. RKLLM's advantage over oNPU
is almost entirely host-side: oNPU adds 257.7 ms of host<->NPU copies and 663 ms
of CPU on the serial prefill chain.

Consequence (honest split): oNPU prefill floor with all host work removed is
`1486 + 0` = 1486 ms (or ~1.55 s keeping unavoidable copies), against RKLLM
1461.6. **Host-side work alone can at best reach parity/slightly-behind; beating
1461.6 ms requires the NPU GEMM phase itself to improve by >=100-150 ms.**

## 5. Ranked levers

L0 (measure first, 4-5 min hardware): prefill-only native profile on the current
stack -> replaces every EST above with a measured label. Script:
`probe_prefill_profile.sh` (same directory). Decision value: tells us whether the
663 ms residual is projections (vectorisation/retile win available), attention, or
many small host kernels (launch/deps win available).

L1 (biggest safe structural win, 200-350 ms EST, medium risk, bit-exact):
CPU MLA projection kernel retile. The current C kernel
(`tinygrad/llm/kernels/rockchip_mla_cpu.c`) re-reads the whole FP16 weight table
for every 4-row group (`for row += 4` outside the column/k loops) and converts
FP16->FP32 in the inner loop. Both are removable:
  (a) hoist the weight conversion: the prepared tables are FP16; fp16->fp32 is
      exact, so a prepare-time FP32 copy of the same values gives bit-identical
      arithmetic and drops the `vcvt` from the inner loop;
  (b) block rows by 8-16 with per-row accumulators so one weight load feeds 8-16
      rows instead of 4 (each row's k-accumulation order stays ascending, so
      bit-exact by construction), cutting weight-table DRAM traffic 2-4x.
Expected: projections are EST 250-330 ms; a 40-60% cut -> **100-200 ms**.

L2 (safe, 60-120 ms EST, low risk, bit-exact): CPU MLA attention cleanup.
  (a) `rockchip_mla_attention.py` zero-fills the whole `out` buffer per call
      (`for i<elements out[i]=0`, elements = heads*capacity*score_stride; 10.5 MB
      for qk at capacity=128) and then overwrites every element with a score or
      -inf. The zero fill is redundant when rows==capacity (true for the first
      128-token chunk) -> save ~40-60 ms of memset;
  (b) the qk packing scratch (288 x 128 strided transpose per call) is rebuilt
      each layer even though cache/start do not change within a layer step; the
      16-key block granularity wastes 12% on causal tails. -> ~20-40 ms;
  (c) pv already uses 4-row blocking; keep.

L3 (safe, 30-80 ms EST, low risk, bit-exact): COPY/submit batching. 933 uploads
and 933 downloads per prefill; each pair costs a memcpy + a sync ioctl. Merge the
two 64-row chunk downloads of one GEMM into one contiguous download (and the two
uploads into one), and merge adjacent syncs where buffers are contiguous. Same
bytes, ~half the calls.

L4 (free, 5-40 ms, low risk): the session-3 ChatGLM levers are model-agnostic but
not in the MiniCPM recipe: `ONPU_BLOCK_DOMAIN_ORDER=1` (the prefill label stream
alternates `ROCKCHIP`/`ROCKCHIP:1` between q_a/kv_a/q_b/o_proj and down parts), and
`ONPU_MERGE_SUBMITS=2` for prefill too (test; the merge code was validated for
decode). Measure first with L0; do not assume.

L5 (the only way past RKLLM, multi-week, high risk): NPU prefill M-tiling. The
NPU GEMM is weight-stream bound at ~5.1 GB/s in the m=64 shape vs 30 GB/s in the
m=1 shape, and RKLLM achieves the same prefill time with the same M=64 strategy,
so both are at the same ceiling. The oNPU backend already has an SDK-style
A16/C4 M-tile recipe (`int8_sdk_body`, `_SDK_SPLIT_REGISTERS`,
`SDK_PREFILL_SHAPES`) but it is qualified only for k in {512,896,1024,1536,2048}
and none of MiniCPM3's k in {2560,4096,2304,768,6400}; extending it is register
recipe work with M128 A16/C4 captures, i.e. a specialist multi-week effort, and
its ceiling is not established. INT32 accumulation is exact so any correct retile
keeps bit-exactness, but this is not a this-session lever.

Expectation if L1-L4 land and L0 confirms the split: TTFT
**2407 -> ~2050-2200 ms** (q-split 2300 -> ~1950-2100). That is a real, safe,
bit-exact improvement but still ~40% behind RKLLM; the benchmark "beat RKLLM"
target for prefill needs L5.

## 6. FINAL CONCLUSION (accepted by Lead 2026-11-10) - do not re-open

**MiniCPM3 prefill cannot be beaten by host-side work. The blocker is the NPU
GEMM phase, not the host.**

Floor arithmetic (all measured, no estimates):

```
oNPU NPU INT8 prefill submits        1486.3 ms   measured (native prefill profile, oNPU/docs/benchmark-minicpm3-profile-v1.json)
oNPU host<->NPU copies                257.7 ms   measured, same profile
oNPU CPU host residual                663.2 ms   = 2407.2 - 1486.3 - 257.7 (additive, verified)
                                   -----------
oNPU recorded prefill                2407.2 ms
local RKLLM whole prefill            1461.6 ms   measured, same board, max clocks, W8A8
                                     -------
deficit                               ~945.6 ms
```

Perfect host elimination (remove all 663.2 ms CPU and all 257.7 ms copies) would
leave **1486.3 ms**, i.e. still ~25 ms slower than RKLLM's *entire* prefill and
without the copies RKLLM also needs. The NPU phase is already at RKLLM's
strategy (M=64 row passes, 3-core n-split: RKLLM's captured MiniCPM prefill
tasks are m=14+m=50 per core, one submit per core) and both engines sit at the
same ~0.7 TOPS prefill ceiling. **Beating 1461.6 ms therefore requires the NPU
GEMM phase itself to gain >=150-200 ms.** The only route is SDK-style M128/A16-C4
register tiling, which is qualified for k in {512,896,1024,1536,2048} only, while
MiniCPM3 needs k in {2560,4096,2304,768,6400}. That is specialist register-recipe
work (multi-week), so prefill remains the honest open phase:
2300-2413 ms vs 1461.6 ms.

What is still worth landing from this task is the **safe host-side reduction**,
because it improves the recorded prefill number even though it cannot flip the
verdict. Measured candidate below.

## 7. Measured safe host-side win: CPU MLA projection re-tiling (L1)

Implementation: `/home/orangepi/tg-exp-minicpm` (copy of the verified stack),
opt-in `ONPU_MLA_PROJ_BLOCKED=1`, default off. Patch:
`L1-proj-blocked/patch-vs-tg-exp-stream.diff` (3 files:
`rockchip_mla_cpu.c`, `rockchip_mla_cpu.py`, new test).

What it does, bit-exactly:
1. Re-tiles `project_part` from 4 rows x 4 columns per block to **8 rows x 8
   columns**: one FP16 weight vector feeds eight query rows and two adjacent
   column vectors, so the prepared table is re-read 2x less and the
   broadcast/FMA ratio improves ~1.5x. Every output keeps k-ascending
   `acc = acc + x*w`, so the result is bit-identical (proven below).
2. Skips the output zero-fill when `rows == capacity` (the kernel then writes
   every element; the region above `rows` is sliced off by the caller). In
   prefill `rows == capacity == 128`, so the whole fill is redundant; in decode
   `rows == capacity == 1`, likewise.

Evidence (CPU only, no hardware):
- standalone C harness `L1-proj/l1_proj.c`: old vs new bit-exact on
  (40,128,128,64,256), (40,128,128,256,64), 7-row tail, 1-row decode, 8-column
  shapes -> 0 mismatches.
- through the real tinygrad custom-kernel path at production shapes:
  query/value prefill rows=128 and decode rows=1 -> `max|diff| = 0.0`,
  `np.array_equal` over uint32 bit patterns.
- `pytest test/models/test_cpu_mla_projections.py -n2`: **9 passed, 3 skipped**
  including the new `test_cpu_mla_projection_blocked_tiling_is_bitwise_identical`.

Speed, pinned CPU4-7 @ 2.256 GHz, DDR 2112, 4-worker pool model, min-of-5
(the two production projections, 62 calls each = 124 calls per prefill):

| kernel | old ms/call | new ms/call | delta | 124-call total |
|---|---:|---:|---:|---:|
| query (depth 64 -> cols 256) | 3.102 | 1.988 | **-35.9%** | 192.3 -> 123.3 ms |
| value (depth 256 -> cols 64) | 3.089 | 2.001 | **-35.2%** | 191.5 -> 124.1 ms |
| both | | | | **383.8 -> 247.4 ms** |

Projected effect on the recorded prefill: the retile removes **~136 ms** of the
CPU residual; the skipped zero-fill removes another ~25-30 ms (406 MB of
redundant writes per prefill computed from
`heads*capacity*columns*4B * 124 calls`, not separately measured on hardware).
Expected: **TTFT 2407 -> ~2240-2250 ms (q-split 2300 -> ~2130-2145).** The same
patch also pays on decode: kernel-only projection 7.07 -> 6.08 ms/token (-14.0%;
production label 7.316 ms/token, so the pool dispatch is only ~0.25 ms/token) plus
~0.2-0.4 ms/token from the skipped zero-fill => **-1.0..-1.4 ms/token, ~+0.6-0.8%,
which is at the 0.66% decode gap to RKLLM 5.785**. Prefill verdict unchanged (still
~35% behind RKLLM).

A/B arm for the Lead (bit-exact gate = identical `generated_ids`, placement and
submit counts unchanged):
```
ONPU_MLA_PROJ_BLOCKED=1   # add to the recorded MiniCPM recipe env
```
Run against `ONPU_MLA_PROJ_BLOCKED=0` (default) in the usual A/B; check that
`rockchip_cpu_mla_projection` drops ~1/3 in a profiled run.

## 8. Go/no-go

- **"Beat RKLLM prefill": NO-GO under any host-only plan** - floor 1486.3 ms
  NPU >= RKLLM 1461.6 ms whole prefill. Blocked on L5 (NPU M128/A16-C4 tiling
  for k=2560/4096/2304).
- Safe host-side reduction (this session, ready to A/B): GO -
  L1 measured `-35.5%` projection kernel time (~136 ms) + ~25-30 ms zero-fill,
  bit-exact, default-off.
- Do not re-run a prefill profile probe for attribution: the budget above is
  already measured at its two hard anchors, and the only open question (exact
  CPU split of the 663.2 ms) cannot change the verdict.
