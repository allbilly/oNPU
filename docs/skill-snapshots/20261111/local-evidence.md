# Local evidence map and dated lessons

Checked during skill creation on October 29, 2026. Expand `~` for the actual user; recheck existence, contents, branch/status and manifests. Historical launchers are often pinned to old source hashes or hardcoded outputs and must not simply be rerun against a changed checkout.

## Main locations

| Path | Purpose |
|---|---|
| `~/tinygrad` | Numerical/runtime backend; read applicable AGENTS instructions |
| `~/oNPU` | App, worker, benchmark.md, plan.md, machine-readable result records |
| `~/npu` | Register descriptions, older GDB scripts, small SDK/register experiments |
| `~/rk3588/experimental/rknn` | GEM-aware observational capture and register parsing tools |
| `~/rk3588-npu-gpu` | Mainline driver/clock/IRQ tuning reference; different stack from vendor rknpu |
| `~/vlm-bench/baseline-20261021/main-task-20261023` | Historical measurement/capture root, called `M` below |
| `~/tinygrad/.venv/bin/python` | Local backend Python used for these experiments |

`M` is shorthand in this document, not an environment variable automatically set by the skill.

## November 11 (session 5): MiniCPM3 prefill — the measured cohort, and the table method

**The current state is +50.2 ms behind, not −13 %.** soak-v5 was pre-registered
(`~/oNPU/analysis/minicpm3/prefill/PREFILL_SOAK5_PREREGISTRATION.md`, committed `788719f`)
before its first arm: 7 ABBA pairs, 55 °C start gate, per-arm single-owner gate
(`owner=0 load=0.35–1.96`), ids 64/64 on every oNPU arm. Result: oNPU **1477.5 ms**
median vs local RKLLM **1427.3 ms** ⇒ delta **+50.2 ms**, median pair delta **+54.7**,
ratio **0.9661**, sign **0/7** (exact binomial p=0.0156), bootstrap 95 % CI
**[+36.1,+61.0] ⇒ LOSE**. soak-v4 read 0/9, so **16/16 pairs favour RKLLM**.

**Why the old −13 % must not be used:** it compared oNPU 1683.9/1685.1 ms against a
*recorded* RKLLM 1461.6 from a different cohort. On this board the rival's own median
moved **+16.5 ms** between cohorts, so a cross-cohort ratio is not a comparison. The
trajectory is real progress (2407 → 1850 → 1799 → 1706 → 1684 → **1477.5 ms**, i.e.
−206 ms), and the honest statement is the paired one.

**Phase tables** (full method in [phase tables and forecasts](phase-tables-and-forecasts.md)):
TABLE 1 host time with both engines, TABLE 2 device time with both engines, never merged.
Measured host budget (`analysis/minicpm3/prefill/arms/A3-BATCHED/profile.jsonl`, prefill line):
attention 455.99, projection 196.46, pack 71.55, quantize 46.58, `E_*`/`r_toks` 102.94,
dequantize+residual 46.24, rmsnorm 15.96, copies 37.15 ⇒ CPU subtotal **949.61**, label
total **1450.64** against a clean wall of 1460.82/1465.38 (0.9 % inside the labels).

**A new lever was found by diffing the emitted source, not by tuning**: the SwiGLU pack's
batched-exp2 path required four flags at once (`ONPU_SWIGLU_BATCHED_PACK`,
`ONPU_SWIGLU_CHANNEL_SCRATCH`, `ONPU_EXP2_FAST_PATH`, `ONPU_EXP2_SCALE_BITS`) and the
shipped env set only two, so it had **never executed**. Rendering both ways (27,681 B / 0
`exp2_batch4` calls → 29,877 B / 5 calls) proved it live, ABBA measured **−5.91 ms** (sign
2/2, pack label 76.30/76.65 → 71.55/72.27), and byte-equality was proven (**623,616-byte
payload byte-identical, scales identical**). Evidence:
`~/oNPU/analysis/minicpm3/prefill/batched-pack-ab/`.

**Closed this round, with the number that closes it:** `ONPU_SWIGLU_PACK_STATIC_LAYOUT=1`
measured **+218.5/+229.9 ms in both orders** because it changed the pack's output layout so
the residual fold's registration failed (`dequantize_residual_add` 32.15 → 0.00 ms, unfused
`E_28toks` 11.59 → 36.48); the `E_*`/`r_toks` set runs at **24–28 GB/s = 102–117 % of the
measured 23.9 GB/s single-thread copy ceiling** ⇒ memory-bound and irreducible; the
projection is at **73 %** of its FMA roof with **12 loads/32 FMA = 38 % of the issue budget**
⇒ loads are not the wall and no deletable instruction is left; and `ONPU_MLA_ATTN_DIRECT_VALUE`
plus the fast-causal skip each measured **0 ms** (the former because the query arrives as a
`COPY`, the latter because the scan it removes is only 2.30 ms/prefill).

## November 10 (session 4): MiniCPM3-4B decode wins too — head-blocked MLA kernels

soak-minicpm3-hb-v1 (55 °C cold start, n=3 pairs x3 trials, 64 tokens, every arm
at 55 °C, all 64 ids bit-exact, gate checker PASS): oNPU **6.0195 tok/s /
166.1 ms** vs local RKLLM **5.8260 / 171.6 ms**, paired median **1.0389
(+3.89%)**, pairs 1.0686 / 1.0191 / 1.0389, decode gap -5.5 ms/token, 312
submits/token (from 438). Trajectory: recorded 5.3807 -> 5.87 (parity) -> 6.02.

The flip lever was the CPU MLA host path (27.2 ms/token). Both dot kernels
re-read their shared operand once per head: qk re-read the packed K block for
each of 40 heads, pv the latent-cache row. The opt-in `ONPU_MLA_HEAD_BLOCK=4`
path loads the shared operand once for four heads with 16 (qk) / 8 (pv) explicit
accumulators that keep every output's ascending-c / ascending-key order, so it
is bit-exact by construction (confirmed by the soak's 64-id gate). Measured: qk
8.09 -> 7.46, pv 8.07 -> **4.11** (pv is load-bound and nearly halves; qk is
closer to the FMA roofline), CPU total 29.67 -> **25.12 ms/token**.

All three tracked models now win decode: LFM2.5-VL (both phases), ChatGLM3-6B
(prefill 1.09x, decode soak-v18 +1.15%), MiniCPM3-4B (decode +3.89%). The only
open phase is **MiniCPM3 prefill (-22.0% TTFT)**, structurally blocked host-side
(NPU prefill phase 1486.3 ms >= RKLLM's whole 1461.6 ms); see
`analysis/minicpm3/prefill/PREFILL_BUDGET.md` §6. Evidence:
`analysis/session3/minicpm3-hb-soak/`, `analysis/minicpm3/mla-head-block/`.

## November 10: ChatGLM3-6B decode qualifies — one model remains (MiniCPM3-4B)

**Result.** soak-v18 (55 °C cold start, n=3 pairs, 5 trials, 64 output tokens,
every arm started at exactly 55 °C, independent gate checker PASS): oNPU
**5.1212 tok/s / 195.3 ms/token** vs local RKLLM **5.0630 / 197.5 ms** — paired
median ratio **1.0115 (+1.15%)**, all 3 pairs ahead (1.0109–1.0129), sd 0.0010.
soak-v17 read **+1.72%** (its pair 1 was rejected by the >2 °C start-gap gate but
still read +1.43%). All 64 `generated_ids` are bit-identical to the reference on
every trial and every device. Path: 4.7711 → 5.1212 tok/s (+7.3%) across
sessions 1–3. Artifacts: `~/oNPU/analysis/session3/soak-v18.{json,log}`,
`~/vlm-bench/rkllm-target-reproduction-20261106/runs/soak-v18-20261110/`.

**The decisive lever was not host work — it was the driver's per-submit IOMMU
domain switch.** Every blocking submit whose `iommu_domain_id` differs from the
previous submit's detaches and re-attaches the IOMMU domain (smmu TLB work plus a
`pr_info`). Weight tensors are placed into three sequential domains by
`int8_weight_device`, and the old two-pass prepare (joint projections first,
standalone second) made a layer's four submits alternate domains: recorded order
`[0,1,0,0,1,1]` per layer = **111 switches/token**; `dmesg`'s ring held nothing
but switch lines. Preparing each block's standalone linears right after its
joints (`ONPU_BLOCK_DOMAIN_ORDER=1`) walks the domain cursor block-major:
**111 → 4 switches/token**, NPU phase 192.37 → 189.94 ms, submits 113 → 114 (two
layers straddle a 3 GB boundary and their down-pair merge falls back). Packed
bytes are untouched — only which domain a tensor lives in changes.

**Other session-2/3 levers on the winning stack** (all default-OFF env flags set
by the runner scripts, all bit-exact): submit merging `ONPU_MERGE_SUBMITS=2`
(171 → 113 ioctls; the ~34.6 µs fixed cost is per ioctl, not per task — PC-chain
tail patching, descriptors core-major), prepared INT8 QKV
dequant+partial-rotary+KV-cache (`ONPU_DECODE_FUSED_QKV_ROPE=1`, plus realising
the lazily-gathered QKV bias once — the `CPU:E_36_2_32_2` label was 1.042
ms/token), fused FFN/down host chain (`ONPU_WIDE_RAW_SWIGLU_DECODE=1`, ~0.9 ms),
and fast replay validation (`ONPU_REPLAY_FAST_VALID=1`, `valid()` 0.425 → 0.0183
ms/token). Full shipped env list is in `~/tinygrad/AGENTS.md`; per-label table in
`~/oNPU/progress.md` §0.4e–0.4f.

**Commits.** Main tinygrad repo: branch `codex/decode-parity-20261110` (worktree
`/home/orangepi/tg-commit`, base `3a1b2e1c9`, 9 commits / 169 files, final tree
byte-identical to the measured stack for the six lever files), exported as
format-patch to `~/oNPU/patches/tg-main-tree-20261110-commits/` and replay-
validated (`git am` onto a fresh base reproduces the branch tree hash). oNPU
repo: the session-3 series plus `analysis/session3/GIT-COMMITS.md`. The benchmark
copy `~/tg-decode-all` carries the same sources. Nothing was pushed.

**Remaining target: MiniCPM3-4B, both phases.** Best recorded cohorts: prefill
2300.4–2412.5 ms vs local RKLLM 1461.6 ms; decode 5.309–5.342 vs 5.785 tok/s.
Budget: kernel label sum 174.22 ms ≈ RKLLM's whole 174.73 ms, harness 185.86 ms
(11.6 ms outside labels), CPU MLA 27.17 ms/token. Start with the model-agnostic
levers above (IOMMU domain placement first, then submit merging/fast-valid) and
the harness/MLA analysis; the team tasks are 11–17 in the shared task board.

**Operational lessons added this session.** (a) The box is I/O- and
memory-fragile during soaks: the file-backed checkpoint + ~14 GB RSS mean any
teammate compile/test/tree copy stalls the benchmark in D-state; gate heavy work
on `~/oNPU/.hw-lock`. (b) Pre-warm before a cold-start soak so every arm starts
at the target temperature, otherwise the start-gap gate rejects pair 1. (c)
Profile attribution still needs unprofiled timing runs — profiling adds ~1.5–2 ms
to the wall.

## CPU evidence and tools

- `M/staged/rkllm-cpu-isa-v1/capture_driver.py`: phase-specific sampling, bounded SDK disassembly, targeted register observations. Inspect actual runner/model/library paths and environment.
- `M/staged/rkllm-cpu-isa-v1/markers.gdb`: run/first-token/end markers and bounded hot entries. Its current register set is smaller than the bundled full CPU snapshot helper.
- `M/staged/user_cpu_perf_v2.py`: owned userspace sampling implementation used by that driver.
- `M/staged/rkllm-cpu-fde-ranges-v1.json`: binary-specific unwind ranges.
- `M/rkllm-cpu-isa-v1/results/capture.json`, `sdk-asm/`, `cpu-samples.events.jsonl`, `targeted/phase-markers.jsonl`: recorded samples, code and entry data.
- `M/rkllm-cpu-isa-offline-v1/ours/`: generated tinygrad C, object files and disassemblies for identified helper geometries.
- `M/qwen3-zero-pad-views-v2/results/cpu-programs/`: actual Qwen3 captured PROGRAM source/binary index, including the non-ELF prepared-attention descriptor.
- `~/tinygrad/tinygrad/viz/README.md`, `tinygrad/viz/cli.py`: agent-readable profiling interface.

Observed SDK CPU evidence included FP16 vector FMA/reuse and a quantization caller deriving asymmetric min/max scaling. OpenMP samples included substantial polling. These observations require their binary, phase and operand context; they are not instructions to replace all oNPU arithmetic with FP16 or to treat wait samples as available speedup.

## NPU capture tools

- `~/npu/ops_reg/registers.xml`, `~/npu/include/rkt_registers.h`, `~/npu/include/rknpu-ioctl.h`: register/ABI descriptions; compare to the running driver.
- `~/npu/ops_rknn/ioctl.gdb`: **contains active patching**, including `_patch_last_ew_cfg_for_tasks`; not an observational baseline as inspected.
- `~/npu/ops_rknn/*taskmodify.gdb`, `trace_patch_regtargets.gdb`: mutation experiments; inspect before use.
- `~/rk3588/experimental/rknn/capture_rknpu_ioctl_readonly.gdb` and `capture_rknpu_submit_dump_gems.gdb`: candidates to inspect/adapt for observation, not blindly trusted by filename.
- `~/rk3588/experimental/rknn/dump_rknpu_task_gems.py`: GEM mapping support used in later task-bounded captures.
- `M/staged/sdk-lowk-capture-v3/capture.gdb`: bounded create/map/export/submit tracking with pre/post headers, task ranges, GEM fallback and ordered words. It hardcodes a device path and specific probe shapes; those assumptions require adaptation.
- `M/rkllm-w8a8-register-capture-v2/`: prior broad RKLLM capture; use its manifest and outputs to find an existing relevant shape.
- `M/rkllm-sdk-int8-fp16-chain-v1/`: literal SDK command/transition replay evidence.
- `~/npu/ops_reg/probe_fp16_int8_capture.py`: an executable replay/mutation probe, not a passive dump reader. It opens the NPU and uses captured device commands.

The earlier broad capture recorded thousands of submissions/tasks. Another full dump is not the default next step; first identify the exact unanswered boundary or shape.

## Backend surfaces

| File under `~/tinygrad` | Responsibility |
|---|---|
| `tinygrad/llm/kernels/rockchip.py` | Placement/configuration and phase hooks |
| `tinygrad/llm/kernels/rockchip_cpu.py` | CPU normalization, attention and activation helpers |
| `tinygrad/llm/kernels/rockchip_qkv.py` | Q/K normalization, RoPE and KV writes |
| `tinygrad/llm/kernels/rockchip_int8.py` | INT8 quantization, projection wrappers and FFN packing |
| `tinygrad/llm/kernels/rockchip_shared_pool.py` | Scoped shared workers and model runtime accessor |
| `tinygrad/llm/kernels/rockchip_padding.py` | Explicit zero-tail producer/view contracts |
| `tinygrad/llm/kernels/rockchip_replay.py` | Native mixed replay, alias/lifetime checks and synchronization |
| `tinygrad/llm/kernels/rockchip_cache.py`, `.c` | Probed ARM cache maintenance |
| `tinygrad/llm/kernels/rockchip_idle.py`, `.c` | CPU0 wake helper in the examined setup |
| `tinygrad/runtime/support/rockchip_int8.py` | INT8 register recipes, supported shapes and CBUF logic |
| `tinygrad/runtime/support/rockchip_attention.py` | Prepared NPU attention descriptor/runtime |
| `tinygrad/runtime/ops_rockchip.py` | Allocation, prepared commands, submission and grouped execution |

App selection lives in `~/oNPU/onpu/worker.py`, `rockchip_options.py`, `execution.py` and `runtime.py`. Inspect actual imports and configuration gates before enabling a benchmark recipe in serving.

## What was retained at skill creation

- Prepared commands, persistent weights, explicit NPU matrix paths and native mixed replay.
- Scoped shared host workers for qualified prepared dense INT8 prefill.
- Zero-tail storage reuse, including the packed FFN input path.
- Optional FFN loop unrolling and balanced QKV head work (`ONPU_PREFILL_CPU_TUNING`).
- Optional batch output borrowing and native invalidation for proven pending clean outputs (`ONPU_REPLAY_BORROW_BATCH`).

Recheck flag defaults and admission predicates in source. A flag's existence is not app qualification.

The completed `M/qwen3-batch-borrow-v1` cohort had 297 numerical source files, four valid timing workers and a valid 1,024-target quality worker. Candidate aggregate: 198.75 ms TTFT, 644.04 prefill-proxy tok/s, 38.39 decode tok/s. Candidate process prefill medians: 629.45 and 686.21 tok/s. The 0.17% aggregate margin over the published reference was smaller than the observed variation, so a repeatable win was not established.

Published records:

- `~/oNPU/docs/benchmark-qwen3-prefill-cpu-tuning-v1.json`
- `~/oNPU/docs/benchmark-qwen3-batch-borrow-v1.json`
- `~/oNPU/docs/benchmark-rk3588-host-tuning-audit-v1.json`
- `M/next-task-qwen3-prefill-state-v1.json`

## Lessons that change the next decision

1. A full profile/VIZ invocation can bypass native replay. Check execution, not just a flag's name.
2. A scalar metadata operand may need a real boxed CPU buffer; a constant pointer-like UOp is not interchangeable.
3. Model runtime metadata is weakly referenced to avoid state-dict traversal cycles. Use the actual accessor (`model_shared_host_pool` in this source version).
4. Test scripts incorrectly used `ContextVar is True` and an obsolete strong-reference cleanup getter. The first stopped before model load; the second failed cleanup after all quality arrays were written. Preserve each failure and verify completed artifacts independently.
5. `RNPA` descriptor bytes are not ELF. A diagnostic exporter must classify them without relabeling good inference as a numerical failure.
6. Linked microbenchmarks must use actual shared intermediate buffers; summing independently relinked node timers was misleading.
7. A scheduler-hint experiment accepted and restored all four thread settings but did not establish frequency control: the board used `ondemand`, not `schedutil`. Its production helper was removed.
8. A fused RMSNorm/quantization prototype passed 24 CPU exactness cases but saved only about 8 us per pair in the linked probe, roughly 0.5 ms/model by extrapolation. It was removed before a full-model round.
9. At that intermediate point, the numerical source snapshot was verified equal to the completed batch-borrow cohort after those experiments were removed; the subsequent CPU token-input change described below supersedes that equality. Do not revive removed flags because an old staged launcher mentions them.
10. Mainline `rocket` clock/voltage/DT changes do not directly apply to the current vendor stack. Stock-clock/IRQ tuning was proposed but not applied; a pending historical permission question is not approval. Recheck the current user's authorization.

Several older SDK-like register, GPU-bridge, parked-worker and streaming variants lost complete-model comparisons. Read their measured premise and shape before repeating them. A new model/shape or newly identified bottleneck can justify reconsideration; merely finding the same flag again cannot.

## Subsequent Qwen3 serving qualification (October 29)

The next retained option is `ONPU_CPU_TOKEN_INPUTS` in `tinygrad/llm/model.py`: owned ready CPU token storage and a multi-token view path. One-token input views keep the original contiguous decode-JIT contract; a cached-prefix regression exposed that requirement before API qualification.

- `M/qwen3-prefill-python-profile-v1/independent-verification.json`: valid measured requests/teacher arrays and cProfile evidence; supervisor status remains failed because completion metadata fields were omitted and a single-role source index was checked as multi-role.
- `M/qwen3-cpu-token-inputs-v1/`: all five workers passed, including 1,024 exact target vectors. Aggregate control/candidate TTFT: 204.24 / 199.31 ms; candidate prefill proxy 642.22 tok/s. This cohort precedes the one-token cached guard.
- `M/qwen3-f16-prefill-api-qualification-v1/qualification.json`: app qualification after the guard, with current R/A source snapshots unchanged during the test. All eight selected feature flags were observed in placement metadata, not inferred from `/proc/PID/environ` (which does not reliably expose environment additions after exec).
- `~/oNPU/docs/benchmark-qwen3-cpu-token-inputs-v1.json` and `benchmark-qwen3-api-fast-prefill-v1.json`: summary records.
- `M/next-task-qwen3-prefill-state-v2.json`: newer continuation state than v1.

The app selects the recipe for the exact F16 checksum at context 512 in Rockchip NPU+CPU mode with Auto/On prefill. API median first-text TTFT was 196.77 ms / 650.49 prefill-proxy tok/s across five measured requests; rates ranged 627.42–711.39. Actual output was 59 tokens under a 64-token budget, so API decode is not a matched 64-output measurement. No consistent matched RKLLM win was established. Streaming, a one-token cached follow-up, the 448+64 context budget, cancellation/recovery and restoration of the original sessions passed. No governor/IRQ changes were applied.

API qualification pitfalls: use a proxy-disabled localhost opener; distinguish OpenAI response IDs from server request IDs; inspect effective feature states rather than initial process environment; exercise request-recording and cleanup with mocks before a hardware lease. Do not mutate historical benchmark snapshot scripts merely to make unrelated repository-wide lint pass.


## CPU token-input optimization: reusable implementation lesson

The diagnostic profile attributed about 21.94 ms to `_prepare_jit_inputs`, including about 21.15 ms in `Tensor.realize`, while native execution occupied about 189.09 ms. These are instrumented, nested measurements, not additive unprofiled savings. The next experiment therefore targeted input preparation rather than another NPU register sweep.

The retained path creates an owned CPU int32 buffer, packs prompt tokens plus zero padding into its allocated storage, and passes a ready multi-token view. It avoids a borrowed `from_blob` lifetime and redundant input realization. Admission requires the option enabled, CPU as the default device, and CPU token embeddings. Verify the current implementation before extending this predicate.

The cached-prefix regression is essential: a one-token suffix can retain a context-sized backing buffer, whereas an existing decode JIT expects a one-token contiguous input. Keep the original contiguous path for one-token input; exercise the actual `generate` and `__call__` paths with repeated cached prompts, chunk transitions, sampled and greedy decoding, and changed buffer contents. A token-packing unit test alone misses this failure.

The backend cohort's 1,024 exact target vectors establish regression equivalence to its prior local path, not independent quality equivalence to RKLLM W8A8. The API cohort after the guard establishes serving behavior, not a replacement full-logit qualification for arbitrary later edits. Exact checkpoint/context admission remains necessary until broader cases are measured.


## Fixed-stock Qwen3 result and rejected score-vector experiment (October 29)

`M/qwen3-stock-tuning-v1` completed four separately loaded processes, each with three warmups and three measured requests: 128 prompt tokens, 64 actual generated tokens, context 512. Median TTFT was 149.501745 ms, prefill proxy **856.1773 tok/s**, and decode **38.5795 tok/s**. All twelve measured requests beat the published 642.93 / 32.91 targets; prefill ranged 825.32–862.76 and decode 37.85–38.76. This is a repeatable published-reference speed win in this workload, not independent RKLLM quality equivalence or model-maximum-context qualification.

The existing numerical recipe was retained. Supported stock settings were CPU performance governors (big cores 2.256 GHz, little cores 1.8 GHz), NPU performance governor (1 GHz), DDR performance governor (2.112 GHz), three NPU IRQs on CPU6 and CPU6 deep idle disabled. No voltage, overclock, driver or boot changes. The combined intervention does not identify each setting's individual contribution. The four blocks used identical settings; inherited control/candidate labels were report compatibility labels, not an ABBA treatment comparison.

Generated IDs and 32-target full-vocabulary teacher arrays matched across all four blocks. No new 1,024-target corpus or API throughput measurement was performed. The primary validator passed; ancillary CPU-source-export bookkeeping remained diagnostic-invalid. Preserve that distinction.

Evidence:
- `~/oNPU/docs/benchmark-qwen3-stock-tuning-v1.json`: metrics, raw trials, source hashes, conditions and limitations.
- `M/qwen3-stock-tuning-v1/job.json`: complete run, settings checks, effective IRQ routing and interrupt counts.
- `M/qwen3-stock-tuning-v1-fresh.json`: original serving sessions/settings restored and fresh replies verified.
- `/run/onpu-stock-tuning-1269030.json`: transient root helper receipt; phase restored, no errors, all nine setting readbacks independently verified against originals. `/run` evidence is ephemeral; retain the receipt with durable results.
- `M/next-task-qwen3-prefill-state-v4.json`: continuation state; prefer later verified records over historical pending entries.

The preceding score-vector candidate reduced standalone CPU normalization from about 1.26 to 1.09 ms but lost full-model performance: 655.35 versus existing-recipe 667.79 tok/s. It was removed, and both numerical files were verified byte-identical to their pre-experiment versions. Its 1,024-target worker failed before loading because moving the driver broke its helper import path. Do not rerun a losing candidate merely to repair ancillary evidence. When moving a harness, smoke-test actual imports without opening hardware; py_compile and command construction do not detect missing runtime imports.

For TinyLLAMA, the newer focused recipe is 358.06 tok/s, not the old 235.05 sweep. First measure it under explicitly recorded stock settings; do not multiply its throughput by Qwen3's gain. See `~/oNPU/docs/tinyllama-prefill-plan.md`. Its 32-query/4-KV heads and dimension 64 do not fit Qwen3's current 16/8/128 NPU attention admission predicate.


## November 5: current Gemma4 and DeepSeek API results

See [Gemma4 and DeepSeek qualification](gemma4-deepseek.md) for the current API cohorts, the shared-worker improvement, independent text-quality references, BOS-oracle correction, resumed-reference provenance and rejected experiments. This later evidence supersedes earlier pending status for these two context-512 text workloads; it does not qualify full OCR or model-maximum contexts.

## CORRECTION (2026-11-12): the "W8A8 only" fairness rule is RETRACTED as a *prescription*

The phrase below ("Matched local comparison, W8A8 only") described a **historical cohort's
configuration**; it must not be read as a rule. As a rule it was **self-authored, had no competitor
analogue, and closed the only measured-winning lever.** Verified replacement:

- **w8a8 is the model FORMAT** in the official RKLLM benchmark table (`~/rkllm/benchmark.md`: every LLM
  row is w8a8 at `optimization_level=0`; the sole FP16 mention is the img/audio encoders).
- **RKLLM's attention datapath is FP16 CNA on the NPU** (captured programs, `0x1034 = 192 = 2*96`).
  Format and datapath are different layers; both are true.
- **The rival emits no token ids** (`rkllm/rkllm.json` has no `generated_ids`), so "identical
  `generated_ids` vs RKLLM" was **never checkable**. "Bit-exact" = identical to **our own recorded
  reference** (`analysis/minicpm3/recorded_reference.json`, sha `69d2b997…`).
- Compare **timing** against RKLLM. Compare **quality** by coherence and logit distance.

**Verified final cohort `cohort-224828` (2026-11-12 22:48, 0/15 trials below 1 GHz, both comparator
medians within 5.4 ms; the thermal record is partial — rival starts 48.1 / 50.8 °C, oNPU launch
temperature not retained, no prewarm rate in `run.log`):**

| phase | oNPU | RKLLM | ratio |
|---|---:|---:|---:|
| prefill (TTFT) | **1304.3 ms** (sd 1.5) | **1395.7 ms** (sd 8.4) | **1.0701×** |
| decode | **6.160 tok/s** | **5.923 tok/s** | **1.0400×** |

**Caveat, stated in the same breath:** that prefill win requires `ONPU_ATTN_FP16_NPU=1` (default-OFF), and
that build emits **4 distinct tokens/64**. The shipped exact-FP32 build **loses** prefill by
**64.7–183.7 ms** across five strict-bucket cohorts. Measurements on this box must also respect a hard constraint:
**15 GB RAM vs oNPU-arm 9.4 GB RSS + 4.51 GB `.rkllm`** ⇒ a rival pass *after* the oNPU arm is
cold-cache invalid, so comparator passes must run **before** it.

## November 8: ChatGLM3-6B decode, five bit-exact wins (−10.57% → −3.80%)

Matched local comparison, W8A8 only, 55 °C cold-start, 3 interleaved pairs × 5 trials, `taskset -c 4-7`, clocks pinned via `~/oNPU/scripts/prepare_clocks_rk3588.sh`. Reference runs: `~/vlm-bench/rkllm-target-reproduction-20261106/runs/soak-v{3,4,5}-20261108-v1/`.

| configuration | tok/s | ms | vs RKLLM |
|---|---:|---:|---:|
| baseline | 4.5099 | 221.73 | −10.57% |
| + group=16 fused GQA | 4.6195 | 216.47 | −8.40% |
| + vectorised Q8 embedding | 4.7281 | 211.50 | −6.24% |
| + vectorised gated activation | 4.7711 | 209.60 | −5.39% |
| + attention pool with WFE | 4.8313 | 206.98 | −4.20% |
| **+ fast exp2 (soak-v5, n=3)** | **4.8513** | **206.13** | **−3.80%** |
| RKLLM (same protocol) | 5.0430 | 198.29 | — |

All five verified bit-exact: per-kernel `max|diff| = 0.000e+00` and identical `generated_ids` across every trial with the full config assembled. **Not yet faster — the objective is unmet.**

Reference config (env, not diffs): `ONPU_WIDE_RAW_SWIGLU=1 ONPU_CPU_GROUP_MAX=16 ONPU_VECTOR_SIGMOID=1 ONPU_CPU_DECODE_POOL=1 ONPU_HOST_POOL_WFE=1 ONPU_EXP2_FAST_PATH=1`. WFE is mandatory alongside the pool. `~/oNPU/scripts/run_soak_coldstart.py` sets all of it.

### What each win actually was

| win | defect | mechanism |
|---|---|---|
| group=16 fused GQA, +2.43% | `heads//kv_heads` gate capped at 8; ChatGLM needs 16 | fused path never ran; each KV row re-read 16×, 234.9 MB → 14.7 MB per token |
| vectorised Q8 embedding, +1.82% | `E_128_32_64_4` dequantised one byte at a time; report hardcoded `cpu_q8_embedding: False` | 2.696 → 0.005 ms/token |
| vectorised gated activation, +1.20% | `model.py` fallthrough `.sigmoid()` → `E_3424_4`, scalar per lane, 3 NaN chains ×4 lanes | float4 `sigmoid_pair_vector`; 4.661 → 2.061 ms net |
| attention pool + WFE, −2.9 ms | three gates held decode attention to 1 core; pool split gave only 2 of 4 workers work and the idle ones spun | `ONPU_CPU_DECODE_POOL` alone was +0.45% (noise) until `ONPU_HOST_POOL_WFE` stopped the spin; attention 5.776 → 2.917 ms |
| fast exp2, +0.47% | checked `rockchip_exp2_vector` on the hot gated-activation path | range-guarded fast path; exact at both normal and fallback ranges |

Rejected, with the measured reason (do not re-test without a new premise): removing the pool's main-thread CPU4 pin (decode 4.7317 → 4.2759, CPU+COPY 12.6 → 28.4 ms — the pin is load-bearing); threaded 3×8192 dispatch (+5.8% NPU throughput cost); `--tile-columns 11648` (silently disables the raw-SwiGLU prefill path, which requires 24576); wide-K `down` with k=13696 in one task (hardware job timeout + soft reset).

### The remaining budget, and the context trap

Per token at 64 outputs: NPU 196.30 ms, CPU kernels 8.99, COPY 0.92, dispatch ~0.5. Host total 9.91 ms against a 7.83 ms gap, so ~65% of it must go; perfect host elimination would win by only ~1.4 ms. Largest labels: `rockchip_cpu_attention` 3.911 (32%), `rockchip_quantize` 1.635, `E_1024_4` (RoPE sin/cos, 1.513), `gated_activation_vector` 1.481.

**The gap widens with context** — same session, 64 vs 256 output tokens: oNPU 4.8513 → 4.4993 (−7.3%), RKLLM 5.0430 → 4.9450 (−1.9%), so the gap goes −3.80% → **−9.01%**. CPU attention re-dots the KV window per token, so its cost grows linearly and sits on the critical path. 64-token parity would not hold; report the trend with any claim.

Scheduler CPU-time accounting at 256 outputs (`scripts/measure_cpu_time.py` in `~/oNPU`, `/proc/<pid>/task/<tid>/stat` over the process family): oNPU 1.300 cpu-s/wall and 0.2889 cpu-s/token, RKLLM 0.600 and 0.1213 — oNPU burns 2.4× the CPU time, over up to 5 threads against RKLLM's 1. Only 4% of oNPU's CPU time is real kernel work; 96% is pool spin. RKLLM exposes no per-phase labels (closed library), so its NPU/host split is not externally obtainable — only totals are comparable.
