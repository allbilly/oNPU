# Phase decomposition tables, measured fills, and bluff-free forecasts

This reference exists because a forecast can look rigorous while being worthless. The failure mode is
**deriving a number from a roofline and presenting it as a path**: `floor / 0.85` is arithmetic, not an
optimization, and no one has an instruction to delete that makes it real. The method below was forced
by repeated correction and is now the required way to answer "where is the gap, and what would close
it?".

## The deliverable: two tables, one per engine phase

When asked where a model loses to the rival, produce **two separate tables**, not one merged table:

- **TABLE 1 — CPU/host time**, oNPU and RKLLM side by side in the same table.
- **TABLE 2 — NPU time**, oNPU and RKLLM side by side in the same table.

Keep host and device in *separate* tables with the competitor in each. Mixing them in one table lets a
device win hide a host loss (and vice versa), which is exactly how a "we are 1.7× faster" claim gets
made about a phase that does not decide the result.

### HARD RULE: no empty cells — measure the rival at the resolution its evidence supports

A blank or `UNKNOWN` cell in a comparison table is a defect. The user's instruction is explicit: **measure
oNPU vs RKLLM and fill in every cell.** Two things make that possible without inventing anything:

1. **State the rival's measured phase total in every row it cannot be split into.** If the rival's
   evidence does not carry per-kernel labels for the host phase, then the cell holds its *measured host
   total* and the note column says **why** it cannot be finer. This is a measurement, not a gap.
2. **Resolve the rival as far as its own trace genuinely goes — and name the resolution.** For RKLLM,
   the ioctl trace carries only `dom / core_mask / task_number / hw_ns / t0_ns / t1_ns`. There is **no
   kernel name in it**, so a per-kernel rival host breakdown is unobtainable; but per-`(dom,task_number)`
   **device** classes *are* obtainable and sum exactly to the measured burst (here 183.3 + 146.5 + 14.9
   + 34.3 = **379.0 ms**, matching the independently measured wall−host).

So the discipline is: **fill every cell with either (a) a measurement at the row's resolution, (b) the
rival's measured phase total, plus a note giving the reason it cannot be finer, or (c) a count/id that
means "not per-call". Never a blank, and never an invented number to avoid one.**

The `—` in a *count* column is legitimate (it means "this row is not counted in calls"), and must be
distinguished from an empty *data* cell. Verify before publishing: count `| |` occurrences in the table
source; the correct number is **zero**.

### Table structure that forces attribution

| row | oNPU ms | RKLLM ms | delta | source of each number |
|---|---:|---:|---:|---|
| attention (fused qk+softmax+pv) | 455.99 | — | | oNPU label `rockchip_cpu_mla_fused_attn`; RKLLM: absorbed into device CNA rows |
| projection | 196.46 | | | oNPU label; RKLLM: on device |
| activation pack | 71.55 | | | oNPU label |
| quantize | 46.58 | | | oNPU label |
| elementwise/layout (`E_*`, `r_toks`) | 102.94 | | | oNPU labels |
| dequantize + residual fold | 46.24 | | | oNPU labels |
| rmsnorm | 15.96 | | | oNPU label |
| **CPU subtotal** | **949.61** | | | sum of `CPU:*` labels |
| copies | 37.15 | | | `COPY:*` labels |
| **total** | **1450.64** | **?** | | reconcile against the clean wall: 1460.82/1465.38 measured, i.e. **0.9 %** inside the labels |

Rules for filling the table:

1. **Every cell is either a measured label, a measured trace derivation, or explicitly `UNKNOWN`.**
   Never leave a cell as an unexplained blank, and never fill it with an inference presented as a
   measurement.
2. **Reconcile the table against the clean wall.** `sum(labels) + copies` should land within ~1–2 % of
   the uninstrumented TTFT; if it does not, the attribution is wrong and the table must not be used.
3. **Fill the rival cell by measuring at the row's resolution, or by stating its measured phase total
   with the reason it cannot be finer.** Never leave it blank and never interpolate. Before publishing,
   `grep -c '| |'` on the table source must return **0**.
3. **Rows that are zero on one engine are the point of the table.** oNPU doing attention on the CPU
   while the rival does it on the NPU *is* the finding — mark the row `absorbed to device` / `on CPU`
   rather than leaving it empty, because that is what explains the wall difference.
4. **Label semantics are not element counts.** An `E_<a>_<b>_<c>_4` label is the *product of non-DEVICE
   loop ranges after vectorization folds into the last range* (see `tinygrad/codegen/opt/postrange.py`),
   i.e. an iteration shape. Decode it before reasoning about it; do not assume `E_128_640_4` means
   128×640×4 elements without checking how the loops actually collapse.

### Filling unknowns: measure, or mark the row unmeasured

The user's rule is blunt: **fill in all the unknown and measure the inferred.** Concretely:

- If a competitor row is blank, the acceptable fills are (a) a measured trace derivation, (b) a
  measured experiment, or (c) `UNKNOWN — would need X`. An estimate from the rival's published TOPS,
  a roofline, or "should be about the same" is **not** an acceptable fill.
- Deriving the competitor's CPU time from an ioctl trace must state the definition. Example that
  worked: `gap = t0(i+1) − t1(i)` on the same `core_mask` stream gives the host interval between
  consecutive submits — that is a *measured* acquisition, not an estimate, and it must be labelled
  with its formula.
- Verify the arithmetic independently of the tool that produced it. Comparable figures quoted from
  different cohorts (oNPU from today, rival from a recorded run last week) are **not a comparison**;
  the rival's own level drifted +16.5 ms between two cohorts on this board.

### Table 2: device time, and the question "should we move more work to the NPU?"

| | oNPU | RKLLM | note |
|---|---:|---:|---|
| device total | 466.3 | 777.5 | oNPU 1.67× faster on its own device phase |
| per-class submits | | | rival's classes sum to its wall once divided by the parallel core count |

Two conclusions this table repeatedly produces, both counter-intuitive:

- **A large device win does not imply an overall win.** Being 1.67× faster on the NPU phase coexists
  with losing the request, because the host phase is the critical path.
- **Idle device time is not transferable.** Measure the serialization: if `sum(labels) ≈ wall`, the
  phases are serial and the device is idle for `wall − device`. Before proposing migration, check
  whether overlap is even possible: `CONFIG_ROCKCHIP_RKNPU_FENCE` unset means no fence to poll, and
  `RKNPU_JOB_NONBLOCK` sets `RKNPU_JOB_ASYNC` but the driver never fills `args->task_counter` in that
  branch and exposes no completion-query ioctl ⇒ **no asynchronous submission on this kernel**.
- **Integer vs float decides whether migration can be exact.** INT8×INT8→INT32 accumulation is exact
  and order-independent — that is *why* the existing NPU matmuls are bit-exact under any tiling, and
  why porting the vendor's tiling recipe cannot change their result. Everything left on the CPU is
  float accumulation with a fixed bit order; NPU FP16 CNA accumulates in a different order and
  precision, so **float work cannot migrate and stay bit-exact**. Say this explicitly instead of
  proposing the migration again.

### Using the rival's captured registers

Answer the "should we use the dumped vendor registers?" question with the device table, not with
enthusiasm. If oNPU already wins its own device phase, porting the rival's register recipe has **no
upside there** — and if the op is INT32-accumulating, its tiling recipe cannot change the result at
all. The registers' durable value is: (a) proving what the rival *trades* (e.g. device attention in
exchange for host time), and (b) providing the implementation reference for any option the numerics
rule out but the forecast needs. State that role explicitly.

## The forecast: mechanism-backed or it counts zero

Every forecast row gets exactly one of these tags, and the tag decides whether it enters the total:

| tag | meaning | counts? |
|---|---|---|
| `MEASURED` | hardware A/B or pre-registered soak | yes |
| `COUNTED` | arithmetic from captured emitted C: bytes removed, passes removed, instructions removed, calls removed | yes, with the arithmetic shown |
| `HYPOTHESIS` | a plausible cause with no instruction count | **no — 0 in the total** |
| `WITHDRAWN` | was a fraction of a roofline | **no — 0** |

A row that says "phase X runs at 33 % of its floor, so reaching 70 % saves Y" is **WITHDRAWN**, not a
path. Divide a floor by a target efficiency and you have re-described the problem, not solved it.
Include the row only as a *diagnosis* line, marked `0`, with the note that no instruction has been
identified to delete.

### What a legitimate candidate looks like

One or more of these must be true, and it must be said which:

- **An instruction is deleted.** From the emitted C/asm: a redundant predicate chain, a clamp that
  provably cannot bind, a guard hoisted from per-lane to per-batch, an addressing ternary that is
  piecewise-affine over compile-time breakpoints.
- **A pass is deleted.** From counting passes over a buffer in the generated source.
- **A call or submit is deleted**, with the per-call fixed cost measured.
- **A load is deleted** by improving register reuse — and *only* if the asm census shows loads are the
  limit. Compute loads-per-FMA and issue-slot share first: `12 loads / 32 FMA = 0.38`, which against
  A76's 2 loads/cycle and 2 FMLA/cycle is ~38 % of the issue budget ⇒ **loads are not the wall**, and
  any "reduce loads" proposal is already refuted.
- **A buffer is deleted** — but check the cache level first. A per-row `float values[6400]` (25 KB) or
  `float batch_values[4][4096]` (64 KB) may live in L1 and cost almost no DRAM; and if the kernel
  streams at 4 GB/s against a 23.9 GB/s measured ceiling, it is **issue-bound, not cache-bound**, and
  removing its scratch would be a loss.

### The measured-floor check that closes rows permanently

Before proposing to speed up a copy-shaped kernel, compute its achieved rate and compare with a
measured copy ceiling on the same board (single-thread `memcpy`: **23.9 GB/s** here).

- `E_40_128_64_4`: 10.49 MB in 0.431 ms = **24.3 GB/s** = 102 % of ceiling ⇒ **memory-bound,
  irreducible**.
- `E_128_640_4`: 2.62 MB in 0.094 ms = **28.0 GB/s** ⇒ *above* the ceiling, which means it is
  **L2-resident**, not DRAM-bound — still **irreducible**, for a better reason.

Report these as a **memory floor** in the table so nobody re-chases them.

**Measure the ceiling properly, and note what it implies.** With **disjoint** chunks per thread on
this box: 1 thread **23.6 GB/s**, 2 **26.0**, 3 **25.2**, 4 **24.2** — **flat**, because a single A76
thread already saturates DRAM. Two consequences:
- a multi-thread test where every thread copies the *same* buffers measures contention, and its rate
  *falls* with more threads — that is the tell, not a scaling result;
- a kernel running at a *few* GB/s against a ~24 GB/s ceiling is **issue-bound, not memory-bound**,
  while one at ≥100 % is memory-bound/L2-resident and closed. Check which before proposing a fix:
  the same kernel can read as issue-bound in a single-thread micro-bench and memory-bound in
  production where its worker pool shares the same ceiling.

### The arithmetic of the gap, stated plainly

Close the forecast with:

```
deficit                        +54.7 ms
sum of COUNTED/MEASURED rows   −X
remaining                      +Y  (or −Z if it becomes a win)
```

If the honest sum does not reach a win, **say so**. Do not add a withdrawn row back in to make the
total close. The valuable output in that case is the statement "the bit-exact path is bounded at
+Y ms behind" plus the one or two experiments that could change it, not another fractional path.

## Before choosing a statistical rule, check whether the COMPARATOR is bimodal

A cohort can be formally INCONCLUSIVE for a reason that has nothing to do with the engine under test.
On this board RKLLM's **prefill** phase has two modes: normal **1399.8 ms** (n=5, sd **3.2**) and slow
**1559.5 ms** (n=2), while its **decode** is flat at 5.80-5.90 tok/s in *every* arm. The slow arms
started **cooler** than the normal ones and the single-owner gate passed, so it is intrinsic rival
behaviour, not environment.

**Within one process the rival is stable**: 7 measured trials gave median 1467.6 with sd **4.0 ms**
(0.28 % CV). A soak that runs **`RUNS=1` per arm in fresh processes** samples *between-process* variance,
which is what makes a 3.5 % effect unresolvable while the engine under test is stable to 0.3 %.

Mandatory before fixing a rule:

1. **Run >= 5 measured trials in one process per arm** and use the arm's internal median. One trial per
   fresh process measures process-start variance, not the engine.
2. **Split the comparator by phase** before quoting a spread - one engine's decode can be rock-stable
   while its prefill is bimodal, and a single TTFT sd hides exactly that.
3. **Pre-declare which mode you compare against, and pick the stronger one.** Using the rival's bad mode
   flatters your engine and will be caught. Here the honest claim is `1466.1 vs 1399.8 = +66.3 ms behind`,
   not the +55.8 an all-arms median produced.

## The stale-document rule

A benchmark document that quotes a superseded number is worse than one that admits a gap. When the
cohort changes, update the row **and** record why the old number is void:

- Never compare the current engine's fresh number against the rival's number from a different cohort.
  On this board the rival's own median moved **+16.5 ms** between two cohorts.
- Mark superseded figures explicitly as superseded with the reason (e.g. a genuine −206 ms of progress
  since they were recorded), and do not delete them silently: the trajectory is evidence.
- Keep the verdict table anchored to the **pre-registered cohort** (pairs, sign test, bootstrap CI),
  not to the best single arm ever seen. A win needs the pre-declared rule, not the best trial.

## A single-shape, single-thread micro-bench is NOT a proxy for a pooled memory-bound kernel

This produced the single worst forecast error of the campaign: a **−22.5 ms** claim that survived two
rounds before two cheap measurements killed it.

The failure chain, step by step, because each step looked reasonable:

1. From the emitted C: `rockchip_quantize` reads its fp32 input twice (pass A for the per-row max, pass B
   to quantize). Two passes are inherent *to that structure*.
2. A micro-bench of the shipped vector ops gave pass A = **62.8 %** of the kernel, at 128×2560 and at
   every depth from 288 to 12288. That is real — **for a single thread**.
3. The trace gave 538.2 MB of activation input traffic, and `2 × 538.2 MB / 24 GB/s = 45.0 ms` matched
   the measured **45.2 ms** to 0.4 %. That "exact" match felt conclusive.
4. Conclusion published: dropping pass A saves one DRAM read ⇒ **−22.5 ms**.

What was wrong: **the two numbers agreeing did not mean the traffic was read twice from DRAM.** The
agreement came from a coincidence of a pooled memory-bound kernel and a single-thread issue-bound
kernel landing on similar totals.

The two measurements that refute it — both cheap, both should have been done first:

- **Chunk the rows.** If pass B were re-reading from DRAM, processing 2 rows at a time (20 KB, fits L1)
  would beat processing 64 (640 KB, does not). Result: **0.1697 vs 0.1703 ms — flat to 0.7 %.** Pass B
  was already an L2 hit: a 640 KB row block fits the A76 cluster's ~2 MB L2.
- **Compare the production per-call cost against the floor.** 45.2 ms / 1132 calls = **0.0399 ms**, and
  one read of a 64×2560 block at 24.2 GB/s = **0.0271 ms** ⇒ the kernel is only **1.46×** above the
  one-read floor, i.e. already near memory-bound. Pass A is issue work the pool hides behind memory
  latency, not redundant traffic.

**Rules that follow, and they are mandatory before any future "drop a pass" claim:**

1. **Never infer DRAM traffic from a time match.** Measure the working set: if a single call's data fits
   L2, an intra-call second pass is **not** DRAM traffic regardless of what the byte total says.
2. **Run the chunk-size sweep before claiming a cache effect.** It costs one compile and settles
   L1/L2/DRAM residency directly. Flat results mean the reuse already happens.
3. **State whether the micro-bench is single-threaded and whether production is pooled.** A kernel can
   be issue-bound at 6× its floor on one thread and 1.46× on a 4-worker pool sharing one DRAM ceiling.
   These are different kernels for forecasting purposes.
4. **Bound a pass-removal by the measured gap to the floor, not by the pass's share of the kernel.**
   Here the honest bound was `(0.0399 − 0.0271)/0.0399 = 32 %` of 45.2 ms ≈ −14 ms *at most*, and
   really **0 to −14 ms, unmeasured**.

## Anti-patterns that produced real corrections

Each of these was a published claim that had to be retracted. Check for them before writing a row.

1. **Wrong-kernel analysis.** Verify the profiled label maps to the kernel you are reading. The
   profile said `rockchip_int8_swiglu_pack`; the source being analysed was `rockchip_int8_ffn_pack`,
   which appeared **zero times** in the profile. Three rounds of accounting were void. Cheap check:
   grep the label in the profile, then grep the kernel name in the sources, then confirm the same
   string in the *captured* emitted source.
2. **Cache-level blindness.** Calling an L1-resident scratch buffer "47 % of DRAM traffic".
3. **Knob is a no-op because the path never runs.** A flag can be plumbed into a function and still
   never change the generated code, because an upstream conjunction is false. Always prove the
   mechanism is **live** before timing it: capture the emitted source on both sides and diff it, and
   assert a distinctive symbol appears only on the ON side (e.g. 0 → 5 `rockchip_exp2_batch4` calls).
   This one is also an *opportunity*: a fully implemented fast path gated on a flag the shipped env
   never sets is free money. Check the conjunction.
4. **Flag changes that silently disable another lever.** `ONPU_SWIGLU_PACK_STATIC_LAYOUT=1` measured
   **+218…230 ms** because it changed the pack output layout so the residual fold's registration
   check failed and the fused kernel silently disappeared (`dequantize_residual_add` 32.15 → 0.00 ms,
   unfused `E_28toks` 11.59 → 36.48). Diff the **label set** between arms, not just the total.
5. **ABBA order ≠ immunity.** Run both orders. A first-arm penalty and a real regression look
   identical in one direction; only the reverse-order arm separates them.
6. **Derived efficiency presented as a plan.** The single most-corrected error in this project.
