---
name: onpu-rkllm-performance
description: Optimize and qualify oNPU/tinygrad inference on RK3588 against RKLLM, using phase profiling, ARM64 CPU register and ISA analysis, NPU command capture, and controlled benchmarks. Use for slow prefill/decode, backend placement, or RKLLM performance investigations; not for unrelated SBC tuning.
---

# Make oNPU faster than RKLLM

Produce a measured improvement in complete inference requests at comparable output quality. A register match, faster matrix kernel, successful model load, or single best timing is an intermediate result, not completion. Never manufacture a win or promise that every model must beat RKLLM.

**Current local status (2026-11-11): 2 of 3 tracked models are qualified in every
phase.** LFM2.5-VL wins both phases; ChatGLM3-6B wins both (decode soak-v18
5.1212 vs 5.0630 tok/s, +1.15%, decisive lever block-major weight placement
111 -> 4 IOMMU switches/token). MiniCPM3-4B **decode wins** (soak-minicpm3-hb-v1
6.0195 vs 5.8260 tok/s, +3.89%, lever head-blocked MLA qk/pv kernels). **The only
remaining phase is MiniCPM3 prefill**, which a fresh pre-registered paired cohort
(soak-v5, 2026-11-11) measures at **+50.2 ms behind** (oNPU 1477.5 vs local RKLLM
1427.3 ms, ratio 0.9661, median pair delta +54.7, sign **0/7**, bootstrap CI
[+36.1,+61.0]) — **two cohorts now agree at 16/16 pairs favouring RKLLM**, so this
is a real ~3.5 % gap, not drift. The older "−22 % / 1486.3 ms NPU-floor" framing was
**corrected** (that budget came from a non-native 32-second profile; the native NPU
phase is ~462 ms and the prefill is host-bound). Note the apparatus error it
implies: never compare a fresh oNPU number against a recorded rival figure from a
different cohort — the rival's own median moved +16.5 ms between cohorts here. See `~/oNPU/progress.md`, `~/oNPU/benchmark.md` and the local evidence map
before proposing work; do not re-litigate the qualified models.

Preserve the product objective: OpenCL GPU first, optional NPU when it improves prefill or decode, and concurrent residency of a GPU model and a different small NPU model. Pick the fastest qualified placement for the model and workload; do not force all operations onto the NPU.

## Start with the requested deliverable

- For an assessment, inspect evidence and explain applicability. Do not interpret a linked tuning article as permission to install its boot script.
- For an optimization task, select a concrete model/phase/workload, change the measured bottleneck, and carry it through numerical, unprofiled performance, and serving checks.
- For a dump request, produce bounded, attributable CPU/NPU evidence and its interpretation. Do not silently turn observation into register patching.
- For a skill/documentation request, write and validate the artifact. Do not launch models or change board settings merely to demonstrate the instructions.

Honor existing authorization. Do not repeatedly ask for already-authorized, reversible work. Do not infer authorization for voltage changes, overclocking, boot/firmware edits, driver swaps, or unrelated service disruption. When a new action genuinely requires a decision, make the exact proposed change and rollback reviewable first; continue independent work while waiting. Silence is not approval.

## Read the relevant procedure

| Need | Reference |
|---|---|
| Benchmark contract, quality, API/context tests, reporting | [Measurement and qualification](references/measurement.md) |
| **Two-table phase decomposition (CPU vs rival, NPU vs rival), filling unknowns by measurement, and bluff-free win forecasts** | **[Phase tables and forecasts](references/phase-tables-and-forecasts.md)** |
| Phase profiling, CPU registers, disassembly, generated kernels | [CPU profiling and ISA](references/cpu-isa.md) |
| Agent-friendly VIZ CLI, full decode profiling, llama.cpp build/test and CPU kernel comparison | [Agent profiler and llama.cpp](references/agent-profiler-llama.md) |
| NPU ioctl/GEM/task/register capture, relocation, replay | [NPU capture and replay](references/npu-registers.md) |
| Governors, IRQs, cpuidle, memory bandwidth, driver compatibility | [Board tuning](references/host-tuning.md) |
| Gemma4 shared workers, DeepSeek NPU experts, exact-token quality references and resumed evidence | [Gemma4 and DeepSeek qualification](references/gemma4-deepseek.md) |
| Current local paths, known experiments and failure lessons | [Local evidence map](references/local-evidence.md) |
| ChatGLM decode **qualified win** (2026-11-10), the six levers incl. IOMMU-domain placement, and the remaining MiniCPM3 target | [Local evidence map, November 10](references/local-evidence.md) |

Read measurement first for performance work. Read the CPU or NPU procedure only when that evidence can decide the next change. The local evidence map is a dated starting point, not an assertion about current files or settings.

Resolve `scripts/` and `references/` relative to this skill's installed directory, not the current repository directory. Run backend commands from the target tinygrad checkout using its Python environment.

Reusable measurement scripts shipped with this skill:

| Script | Purpose |
|---|---|
| `scripts/inventory.py` | Read-only board/service inventory |
| `scripts/run_soak_coldstart.py` | Cooled, interleaved, paired oNPU-vs-RKLLM soak; writes per-trial clocks and `generated_ids` |
| `scripts/run_decode_arms.py` | Interleaved temperature-matched single-knob arm runner |
| `scripts/measure_cpu_time.py` | Tracer-free CPU-time-per-token accounting for either engine |
| `scripts/cpu_snapshot.py`, `scripts/decode_npu_words.py` | CPU register snapshot; NPU command decode |

## Define what a win means

Record model/checkpoint hashes, tokenizer, prompt IDs, input/output counts, allocated context, cache state, sampling, backend placement, numerical precision by operation, runtime/source revisions, CPU affinity, clocks/governors, and quality criterion before timing. Use the current official RKLLM table as the published target; a new RKLLM export is not a prerequisite for comparing against its published numbers.

Distinguish:

1. **Published-reference comparison:** oNPU measurements versus official numbers, with configuration differences disclosed.
2. **Matched local comparison:** both engines measured on the same board, workload and operating conditions.
3. **Qualified serving result:** the selected recipe actually works through oNPU, including the required context and cache behavior.

For the historical Qwen3-0.6B case, the published 128-input/64-output target was 199.09 ms TTFT (642.93 input-tokens/TTFT per second), and 32.91 decode tok/s. Recheck the source before using those numbers. Do not generalize a context-512 text test to model-maximum context, VLM image processing, or all models.

## Establish the board and service state before guessing

Run the read-only inventory helper:

```sh
python3 scripts/inventory.py --tinygrad ~/tinygrad --onpu ~/oNPU --npu ~/npu
```

Read applicable repository instructions, `~/oNPU/plan.md`, `benchmark.md`, result JSON, and `~/tinygrad/tinygrad/viz/README.md`. Identify existing processes and device ownership. A Python script importing a device can open hardware even when its filename says “CPU”; inspect it before execution.

Before another marginal kernel experiment, compare operating conditions against the published reference. The October 29 Qwen3 fixed-stock cohort reached 856.18 prefill-proxy tok/s versus the published 642.93, using the existing numerical recipe; see the dated local evidence and host-tuning procedure. This is workload-specific evidence, not a universal speedup.

Check actual CPU governors before proposing scheduler hints. Verify effective IRQ affinities, not just allowed masks. Record CPU/NPU/GPU/DDR frequency ranges and thermal conditions. Reported devfreq frequency is not always a physical clock measurement.

Use one hardware owner. Reuse the established local lease/restore runner after reviewing its current API and process cleanup. Preserve model options, selected model, settings and any authorized resident GPU session. Finish restoration and fresh API replies before calling a hardware batch complete. Debugger runs, device probes and NPU tests must not overlap model benchmarks.

For optimization work, use the [agent profiling and llama.cpp procedure](references/agent-profiler-llama.md): inspect tinygrad VIZ through its CLI, verify native execution, and profile decode as well as prefill. When llama.cpp is requested or its CPU kernels can address the measured bottleneck, verify the actual binary build, test-run it, and record separately labeled prefill/decode references before proposing a kernel port.

## Require explicit RKLLM investigation status

When the task is to make oNPU faster than RKLLM, record these separately for each target model in the active plan and benchmark notes:

| Evidence | Required status and attribution |
|---|---|
| Local RKLLM execution | Not run / attempted and failed / completed; exact model, runtime, request and uninstrumented result |
| RKLLM CPU analysis | Not captured / reused evidence / fresh capture; phase samples, hot-function register/operand snapshots and bounded ISA disassembly |
| RKLLM NPU analysis | Not captured / reused evidence / fresh capture; GEM/task mappings, ordered command-register words and decoded geometry/layout |
| Comparison with oNPU | Specific observed difference, corresponding oNPU operation, proposed change and measured outcome |

Do not equate a published benchmark, an RKNN matmul SDK experiment, reading `~/npu` tools, or a tinygrad profile with running or capturing RKLLM. Reused evidence must identify its original model/runtime and explain its applicability. Disassembly alone is not a live CPU register capture; NPU command dumps are not live MMIO register reads.

If the user asks to run/dump RKLLM, carry out that investigation explicitly. If a substantial unexplained gap persists after initial profiling or repeated component experiments fail to close it, make a targeted RKLLM investigation the next diagnostic step before another broad tuning sweep:

1. Inventory local `.rkllm` models, runners, runtime libraries and audited capture scripts in `~/npu` and existing evidence. Use a matching local model where available. If absent, state that limitation; an existing representative model may answer a specific kernel question but cannot establish matched-model parity. Do not silently start a large export/download merely to fill an evidence column.
2. Run an owned RKLLM child uninstrumented to establish the available workload and phase boundaries. Keep it serialized with other CPU/GPU/NPU benchmarks and preserve the existing serving-state restoration contract.
3. Follow [CPU profiling and ISA](references/cpu-isa.md) to locate hot CPU work, then capture bounded GPR/SIMD/operand evidence and actual runtime kernel instructions. Follow [NPU capture and replay](references/npu-registers.md) to capture the corresponding ordered commands, task/BO mappings and layouts. Audit scripts before use; `~/npu/ops_rknn/ioctl.gdb` contains mutation logic and is not an observational baseline script.
4. Compare equivalent operations and record what the captures explain: precision, packing, CPU activation/attention work, CBUF/data reuse, task count, transfers or synchronization. Select the next implementation from that evidence. Register similarity alone does not prove end-to-end parity.

An unavailable model, failed capture or missing permission must remain explicit, with useful independent work continuing. Do not invent captured evidence or repeatedly defer a requested capture while presenting more unrelated microbenchmarks. Instrumented runs never supply headline speed numbers.

## Diagnose from total request time toward kernels

1. Establish an uninstrumented baseline, with actual NPU submissions and native execution verified where requested.
2. Capture a separate phase profile: prefill, decode, image encoder/connector if relevant; then CPU helpers, NPU submit/wait, packing, copies/cache maintenance, and Python/dispatch overhead.
3. Choose the largest actionable cost. Use an Amdahl estimate: removing 20% from a stage occupying 10% of latency can save only about 2% overall. Kernel times that overlap cannot simply be added.
4. Consult existing SDK captures. Capture again only for a specific missing shape, command boundary, CPU operand interpretation, or state transition.
5. Write a hypothesis with a predicted saving and a falsification test. Example: “Reuse the existing four host workers to remove repeated pthread creation, with unchanged row partitions and exact outputs.”
6. **Tag every candidate and let the tag decide the total.** `MEASURED` and `COUNTED` (arithmetic from
   captured emitted C: bytes/passes/instructions/calls removed) count; `HYPOTHESIS` and `WITHDRAWN`
   count **0**. A row of the form “phase X is at 33 % of its floor, so reaching 70 % saves Y ms” is
   `WITHDRAWN` — dividing a floor by a target efficiency re-describes the problem, it does not solve
   it. Present it as a diagnosis line marked 0, and say that no instruction has been identified to
   delete. Also check the load/issue budget before proposing register work: loads-per-FMA against
   2 loads/cycle vs 2 FMLA/cycle decides whether loads are the wall at all.
7. **Answer “where is the gap?” with two tables, not one.** Host time for both engines in TABLE 1, and
   device time for both engines in TABLE 2; never merge them, because a device win then hides a host
   loss. Fill every unknown by measurement or mark it `UNKNOWN`, reconcile the label sum against the
   clean wall (~1–2 %), and mark rows that are zero on one engine (`on CPU` / `absorbed to device`)
   rather than leaving them blank — those cross-engine asymmetries usually *are* the explanation.
   Full procedure: [Phase tables and forecasts](references/phase-tables-and-forecasts.md).

Mapping matrix multiplication to `Ops.WMMA` covers only part of inference. It does not automatically optimize quantization, Q/K normalization, RoPE, attention/softmax, KV traffic, FFN activation packing, output-head work, layout conversions, cache coherency, submission granularity, or CPU scheduling. Prefill GEMM and decode GEMV also have different bottlenecks.

### Decode parity: the deficit is usually host work, and it compounds with context

Decode streams weights, so the NPU phase is pinned near the DRAM ceiling and is rarely the lever. Measure both sides before choosing:

- **Compare the NPU phase against the whole token on the rival engine.** On this board ChatGLM3-6B INT8 decode streams 5.98 GB at ~30.5 GB/s, i.e. ~196 ms of NPU phase, while RKLLM's *entire* 198 ms token runs at the same ~30.1 GB/s. When those are that close, the streaming rate is not the deficit and no amount of NPU tiling will close it — every millisecond of gap is host work sitting serially on the critical path.
- **Check whether the rival overlaps CPU behind its NPU.** Sample `/proc/<pid>/task/<tid>/stat` utime+stime across the whole process family (`scripts/measure_cpu_time.py`) to get cpu-seconds per wall-second and CPU-seconds per token. On ChatGLM oNPU used 1.30 cores/wall against RKLLM's 0.60, i.e. oNPU overlapped *more*, so "the rival hides its host work with threads" was false. The real difference was **2.4× the CPU-time volume per token** (0.289 vs 0.121 cpu-s). Do not assume the rival wins by overlap; measure it.
- **A blocking NPU submit can be paying an IOMMU domain switch.** The rknpu driver detaches and re-attaches the IOMMU domain on every blocking submit whose `iommu_domain_id` differs from the previous submit's (`rknpu_iommu_domain_get_and_switch` -> `iommu_detach_device` + `iommu_attach_device`, smmu TLB work, plus a `pr_info` line), synchronously inside the next submit because the blocking path leaves the domain refcount at 0. On ChatGLM3 the two-pass weight prepare put a layer's four submits in alternating weight domains — the recorded execution order was `[0,1,0,0,1,1]` per layer = **111 switches/token** — and preparing each block's standalone linears right after its joints (block-major cursor) collapsed it to **4 switches/token**, NPU phase 192.37 -> 189.94 ms, i.e. the +1.15% win. Detect it by counting domain changes in the recorded label list (`ROCKCHIP:` / `ROCKCHIP:1:` / `ROCKCHIP:2:` in execution order) or by `dmesg | grep -c "switch iommu domain"`; `dmesg`'s ring buffer being entirely full of those lines is the tell. A domain probe of real prepared plans gives the per-switch cost (22–70 us measured). Packed bytes are identical — only which domain a tensor lives in changes.
- **The per-submit fixed cost is per ioctl, not per task.** On this board one ioctl with three one-per-core tasks costs ~34.6 us of fixed overhead (driver job setup, core commit, IRQ wakeup, cleanup) regardless of task count, so merging two adjacent independent submits into one ioctl saves 23–36 us each — and every count reduction is worth ~34 us/token. ChatGLM3's `gate+up`+tail, `down`+tail and lm_head shards merged 171 -> 113 submits (~1.5–2 ms), by patching the earlier plan's per-core terminating command tail into a PC jump to the later plan's body and copying descriptors core-major into one task array. Count ioctls, not tasks, before optimizing host code.
- **Measure at more than one output length.** Host attention re-dots the KV window every token, so its cost grows with context while weight streaming does not. ChatGLM measured 4.8513 vs 5.0430 tok/s at 64 outputs (−3.80%) but 4.4993 vs 4.9450 at 256 outputs (**−9.01%**). A short-context benchmark is the most favourable case for the CPU-attention engine; parity proven there will not hold. Fix the output length in the contract and report the trend.
- **Decompose a null result by label, never by total.** A knob that moves decode by <1% can save milliseconds in one kernel while losing them elsewhere. `ONPU_CPU_DECODE_POOL` measured +0.45% on total and had been discarded as noise; per-label profiling showed it saved 1.68 ms on attention and cost 3.48 ms on unrelated kernels because idle pool workers were *spinning* and stealing memory bandwidth. Adding the wait-not-spin flag kept the 1.68 ms and removed all collateral. **A spinning idle worker is not free** — it looks like concurrency but is pure bandwidth theft.
- **Never accept the ioctl tracer as NPU timing.** Its decode windows summed to 15.3% of a wall that physically streams 5.98 GB in ~198 ms. `hw_elapse_time_ns` cannot time a GEMM (median 0.593 ms against a 1.071 ms floor for one 8192-wide part). Submit counts are faithful; durations are not.

## Implement the smallest useful change

Prefer a shape/layout capability with a tested predicate over one-off code named after every LLM. Model-specific exceptions should be tied to an actual architectural requirement or exact qualified checkpoint.

Typical candidates, selected by evidence:

- Retain packed weights and prepared command buffers; avoid per-token repacking and recompilation.
- Share equivalent packed projections; combine QKV or gate/up when complete requests improve.
- Reuse CPU workers and balance expensive versus cheap work, retaining arithmetic order.
- Remove provably redundant padding, copies and layout conversions. Include token-input construction and JIT input preparation in the profile; small host inputs can trigger expensive graph realization. Preserve the single-token decode and cached-prefix contracts (see the CPU token-input case in the local evidence map).
- Optimize activation, normalization, attention and sampling kernels, checking the exact rounding contract.
- Batch independent transfers/submissions where dependency and lifetime analysis permits it. The fixed NPU submit cost is per ioctl (~34.6 us on this board), so merging adjacent independent submits is one of the highest-yield structural changes (ChatGLM3: 171 -> 113 submits, ~1.5–2 ms) and equally valuable on any model whose decode chain has CPU work between submits.
- Tune NPU geometry, CBUF allocation and register fields only after raw numerical qualification.
- Change GPU/CPU/NPU placement using transfer and synchronization costs, not isolated TOPS.

For native borrowing/cache maintenance, prove ownership, lifetime, alignment, cache cleanliness and blocking device completion. Check future readers, partial overwrites, overlapping views, redirected CPU writes, dynamic weights and buffer rebinding. The absence of an error is not proof of coherency.

### Read the emitted host kernel before changing flags

The single highest-yield technique on this board: dump the generated C from the JIT cache and read it. On ChatGLM the table is `compile_clang_obj_arm64_native_24` in `~/.cache/tinygrad/cache.db`; look up a profiled label like `E_3424_4` and read the body.

What to look for, in the order it paid off:

- **Scalar-per-lane work that should be `float4`.** An elementwise kernel that loops four lanes explicitly with a separate `alu` chain per lane is the signature; the generated sigmoid did exactly that, with three NaN/Inf select chains repeated per lane. Replacing it with a vectorisable helper took that FFN activation from 4.661 ms/token to 2.061 (net +1.20%), and the same defect in the Q8 embedding dequant took 2.696 → 0.005 ms. **Two of the five decode wins were this one pattern.**
- **Redundant IEEE predicate chains.** Generated code often repeats `nan`/`±inf` checks per lane in a single long dependency chain. A range-guarded fast path that falls back to the checked body is bit-exact — but **test the fallback range**, not just typical inputs, because the guard only engages outside a threshold. (+0.47%, `ONPU_EXP2_FAST_PATH`.)
- **Shapes re-read more times than necessary.** A grouped-query attention loop that re-read each KV row once per query head instead of once per KV head cost 16× the KV traffic. The gate capped `heads//kv_heads` at 8 and ChatGLM needs 16, so the fused path never ran; raising the cap was +2.43%. The same pattern won MiniCPM3-4B decode: its CPU MLA qk/pv kernels re-read the shared packed-K block / latent-cache row once per head (40 heads = 40× traffic). A head-blocked variant that loads the shared operand once for four heads (16 accumulators for qk, 8 for pv, each output keeping its ascending-c/key order so it stays bit-exact) cut pv 8.07 -> 4.11 ms/token and qk 8.09 -> 7.46, flipping the model from parity to a +3.89% decode win. Look for "shared operand reloaded inside a per-head loop" in any CPU dot kernel.
- **A flag can be plumbed in and still never run — check the whole conjunction, and treat a dead fast path as free money.** The batched pack path needed **four** simultaneous flags (`ONPU_SWIGLU_BATCHED_PACK`, `ONPU_SWIGLU_CHANNEL_SCRATCH`, `ONPU_EXP2_FAST_PATH`, `ONPU_EXP2_SCALE_BITS`); the shipped env set only two, so `batched_pack` was False in **every benchmark ever run**. Rendering the source both ways proved it without compiling (27,681 B / 0 `exp2_batch4` calls → 29,877 B / 5 calls), the ABBA then measured **−5.91 ms** (sign 2/2) with the label itself moving 76.30/76.65 → 71.55/72.27, and byte-equality was proven separately (**623,616-byte payload byte-identical, scales identical**). So: (a) always diff the *emitted source*, not just the flag's presence, and (b) grep for implemented-but-unreachable fast paths — they cost nothing to enable.
- **Compute an achieved rate before optimising any copy-shaped kernel.** The `E_*`/`r_toks` elementwise and layout kernels here total **102.94 ms**, but the biggest already run at **24–28 GB/s = 102–117 % of the measured single-thread copy ceiling (23.9 GB/s)** ⇒ **memory-bound and irreducible by kernel tuning**. Only eliminating the movement helps, and check the folds were actually tried (here they measured 0 ms). Measure the ceiling with **disjoint** chunks per thread: a multi-thread test where every thread memcpy's the *same* buffers measures contention, and its rate *falls* with more threads — that is the tell, not a scaling result.
- **A per-worker scratch buffer the size of an L1 invites a wrong diagnosis.** A kernel declaring `float batch_values[4][4096]` (64 KB, exactly one A76 L1D per worker) looks cache-bound, but it streamed raw at only **4.0 GB/s against a 23.9 GB/s ceiling** — it was **issue-bound** on ~40 vector ops/element (`exp2` + a true `fdiv`), and a two-pass rewrite that removed the scratch would have *added* a 0.208 ms re-read for no instruction saving. Check the achieved streaming rate first; if it is far under the ceiling, the working set is not the problem.
- **Follow the dispatch, do not assume it.** A flag can be a no-op because the code path it guards is never entered. Trace which `enabled()`/`__call__` actually runs — three separate gates held ChatGLM's decode on a scalar path, and a "fused" class was constructed yet never called. Confirm the targeted kernel's label actually changes before believing a measurement.

### Threads: a spinning idle worker is worse than no worker

Moving work onto parked workers only helps if the idle ones wait without burning memory bandwidth. On a 4-core cluster with a 2-way split, two workers had empty ranges and spun in `idle_wait`, costing 3.48 ms/token of bandwidth contention against the 1.68 ms saved. Prefer `wfe`/event wait over `yield` spinning for any pool that can be partially idle, and verify by comparing **every** other label between arms, not the total.

Two traps make this easy to get wrong:

- **A wait-mode flag is not a tuning nicety, it can be load-bearing.** On this board `ONPU_CPU_DECODE_POOL=1` alone moves decode by +0.45% (noise) and had been rejected once as useless; it only works with `ONPU_HOST_POOL_WFE=1` alongside it. When a worker-pool flag shows noise, check the wait policy before discarding the flag.
- **Check the split's integer arithmetic.** `kv_heads*g/4` produces empty ranges whenever `kv_heads < workers`, silently capping parallelism at `kv_heads` while the remaining workers spin. For ChatGLM (`kv_heads=2`, 4 workers) only 2 workers did any work, so attention could not go below 2× single-core no matter how the rest was tuned. Also do not "fix" this by unpinning the calling thread: removing the CPU4 pin made decode **worse** (4.7317 → 4.2759, CPU+COPY 12.6 → 28.4 ms) because that pin is part of what keeps the host kernels predictable.

Keep failed or negligible prototypes out of production. Preserve concise experiment evidence so the same losing idea is not repeated without a new premise. Do not create code archives as a substitute for porting requested useful changes.

## Verify in increasing scope

1. CPU tests or an independent numerical oracle: adversarial values, boundary shapes and dynamic metadata.
2. One serialized NPU primitive/transition test if commands or coherency changed. Exercise changed inputs and repeated mixed INT8/FP16 sequences.
3. Full-model regression: identical token IDs/full logits for arithmetic-preserving changes; a predeclared independent quality test for arithmetic-changing changes.
4. Repeated **unprofiled** paired performance measurements. Retain all trials, including losses.
5. The actual oNPU worker/API, selected recipe, cached/uncached and streaming behavior, and required context. A benchmark-only flag is not a deployed serving improvement.

Follow repository checks. In the local tinygrad checkout, CPU tests use `DEV=CPU ROCKCHIP_TEST=0` and `pytest -n12`; run `python -m mypy tinygrad/` and `python -m ruff check .`. Hardware cases must still serialize: select a single hardware case per invocation or use a shared device lock/grouping mechanism. Do not let `-n12` run independent NPU tests concurrently. Do not run CPU test suites or compilation workloads during performance measurements.

### Paired, cooled, clock-bucketed measurement — the only protocol that resolved these wins

Unpaired decode runs on this board spread −10.5% to −4.7% from thermal drift alone, which is larger than most candidate wins. A usable protocol:

1. **Cool to a fixed temperature before every arm** (55 °C on this board) and record it. Do not compare an arm that started hot against one that started cool; a 57 °C vs 65 °C pairing inverted a real −29% kernel win into an apparent regression.
2. **Interleave arms** (A,B,A,B) rather than running all A then all B, so slow thermal drift hits every arm equally.
3. **Use the within-pair ratio as the statistic**, not absolute tok/s across pairs. Pairs share a thermal start and a clock ladder, so the ratio cancels environmental excursions. Absolute medians still get reported alongside.
4. **Bucket by clock, never reject on it.** The NPU drops to 800 MHz under sustained load regardless of `min_freq` pinning, and there is no NPU cooling device to prevent it. Cost is under 1%, so compare trials within the same clock bucket instead of discarding the run. Check `min_freq` (the pin) rather than `cur_freq` when deciding whether a run is valid.
5. **Require the win to reproduce, and check the ranges.** Prefer two interleaved rounds with non-overlapping arm values over one large batch. A step that moves the total by under 1% needs the tightened spread to be believable.
6. **Pre-warm the box before a cold-start soak.** Cool the board, then run one short warm-up benchmark so every arm starts at the target temperature. If the first arm starts below target while its paired arm starts at it, the start-gap gate (|dT| > 2 °C) rejects the pair — soak-v17 pair 1 was lost this way (49 °C vs 54 °C) even though it read +1.43%. Keep the box completely quiet: the checkpoint is file-backed and the benchmark holds ~14 GB RSS, so any teammate compile/test (also writing the ~13 GB tinygrad cache.db), tree copy or other memory-heavy job evicts checkpoint pages and the generator stalls in D-state for minutes.
7. **Prove exactness end-to-end, not just per kernel.** Per-kernel `max|diff| = 0.000e+00` is necessary but weak; also require identical `generated_ids` across all trials once the full config is assembled. That is what catches an interaction between individually-exact changes.

An unprofiled run and a profiled run answer different questions: use the unprofiled one for the headline number (profiling adds overhead) and the profiled labels only to attribute the delta to a kernel. Never report a profiled duration as the result.

## Keep the investigation short and cumulative

- Reuse a working runner and fixtures. Parameterize a new hypothesis; do not build a new framework for each flag.
- Run CPU-only startup/cleanup checks before an expensive model batch. `--help` does not exercise model configuration or cleanup. Validate a representative successful report too; rejecting an empty report does not test acceptance of good results.
- Batch independent offline inspection and use lighter agents for inventories, table updates and focused tests when delegation is authorized. Keep measurement design, register semantics, coherency and final conclusions with the agent responsible for the task.
- Hash the sources actually executed and keep a unique result directory. Never silently overwrite a measured cohort or repin its evidence after editing source.
- A diagnostic export failure should be recorded separately from completed timings/numerical tests. A real inference failure must remain a failed run.
- If scoring completed but cleanup failed, preserve the failure and independently verify saved numerical artifacts. Do not rewrite `complete:false` to true. Confirm serving restoration separately.
- Before another hardware batch, state the unresolved question, predicted end-to-end saving, cheapest discriminating test, and acceptance/rejection criterion. Reuse completed evidence when only report metadata failed. A broad register dump is useful only if it answers a missing execution question.
- Reject a losing hypothesis once the evidence answers it. Further work needs a new premise, not more agents or repeated broad dumps.

## Report and update the repository

Update `~/oNPU/benchmark.md`, its machine-readable results, and the active plan with the actual measured cohort. Report TTFT, prefill tok/s, decode tok/s, quality scope and remaining limitations. Bold better measured values only under a clearly explained comparison; do not imply a certified win when the margin is smaller than observed variation.

Completion means the requested workload is faster under the declared comparison and the intended serving path is qualified. Otherwise state the improvement, the unmet criterion, and the concrete next experiment or external dependency. Do not mark an all-model objective complete because one model improved: after the ChatGLM3-6B decode win the remaining tracked target is MiniCPM3-4B (both phases); LFM2.5-VL and ChatGLM3 prefill are closed.
