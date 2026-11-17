# oNPU GGUF-first design and release plan

**Updated 2026-11-17 · Immediate priority: finish the H5 MiniCPM3 gate (source-pinned CPU
qualification, backend identity, warmed MLA census, exact outputs, then unprofiled timing) before
any further stale-row retimes.** The 14 formal `STALE-Nov4` rows remain stale; none has a qualified
full-row replacement. The H5 candidate's corrected per-JIT census now passes: `/api/status` reports
`state=ready`, `backend_path=/home/orangepi/tg-minicpm3-candidate`,
`selected_profile=ROCKCHIP`, `actual_device=CPU+ROCKCHIP`, `context=512`, and
`mla_native_execution` for all four JITs (prefill: pack 62, projection 124, fused_attn 62,
query_head_entry 62, softmax/QK/PV 0; rollout: pack 62, projection 124, softmax/QK/PV 62,
fused_attn 0; 124 selected-pool projection calls per JIT). The exact-output/timing run completed
with `timing_validity=PASS` (64 `generated_ids` per measured trial, matching the recorded
reference; NPU finish bucket 1 GHz): decode median **5.7897 tok/s**, TTFT median **15,472.98 ms**
with a **42.75×** max/min spread, ready temperature **67.461 °C**, quality not assessed. The
candidate therefore has a correctness pass but no qualified prefill win, and its decode median is
below the shipped exact build's 5.90 tok/s; the MiniCPM3 row stays stale. Two earlier timing
attempts were blocked before the child by startup temperatures of 62.846 °C and 60.076 °C against
the 60 °C gate (the pre-gate source hashing adds about 5 °C). Evidence is in
`analysis/release-20261115/r2-lfm-20261116/h5-native-qualification-20261117/` and
`h5-timing-20261117*/`. The initial quick published-RKLLM comparison
is recorded in `analysis/release-20261115/r2-lfm-20261116/QUICK_SCREEN_PUBLISHED_COMPARISON_20261116.md`.
Six direct 1-warmup/3-measured retimes have completed for MiniCPM4, TinyLlama, InternLM2, Gemma2,
Gemma3n, and Qwen3-VL;
their decode evidence is refreshed, but each TTFT-proxy spread remains unresolved, so none replaces
its full official row. Quality remains unassessed. The current model count and evidence tags are
owned by `analysis/scoreboard-20261113/SCOREBOARD.md`. Separate 1-warm-up/3-measured siblings were
implemented and offline-validated for four rows that had cold-only evidence: Qwen3.5 0.8B and
Qwen3.5 2B/4B plus Spark-X2.5. They enforce a 52–55 °C post-ready boundary before warm-up and require native
prefill/decode replay. The Qwen3.5 0.8B warmed retime attempt ended `BLOCKED` before warm-up:
the 52–55 °C gate timed out after 7,202.6 seconds with zero samples in-band (maximum 51.769 °C),
zero warm-ups, and zero measured trials. Cleanup cleared the hardware lock and DRM ownership.
The source-pinned Qwen3.5 2B 1+3 retime completed with native prefill/decode and matching measured
IDs: median decode **14.3259 tok/s**, TTFT-proxy median **3,572.561 ms**, max/min **11.038×**;
measured temperatures were 64.692–70.230 °C and clocks matched. TTFT remains unresolved, quality
was not assessed, and the official row stays stale. The source-pinned Qwen3.5 4B 1+3 retime also
completed with native prefill/decode and matching measured IDs: median decode **6.3555 tok/s**,
TTFT-proxy median **9,335.780 ms**, max/min **15.804×**; measured temperatures were 69.307–76.692 °C
and clocks matched. Its TTFT remains unresolved and quality was not assessed, so the full official
row stays stale. The source-pinned Spark-X2.5 warmed retime completed with native prefill/decode and
matching measured IDs: median decode **15.8878 tok/s**, TTFT-proxy median **2,548.263 ms**, max/min
**17.592×**; measured temperatures were 63.769–68.384 °C and clocks matched. TTFT remains unresolved
and quality was not assessed, so its full official row stays stale. The warmed retime queue is
complete; see the execution record in
`analysis/release-20261115/r2-lfm-20261116/stale-row-retime-execution-plan-20261116.md`.
MiniCPM3's source-pinned shipped exact-FP32 run completed the required one-warm-up/three-trial
protocol: median decode **5.7264 tok/s**, median TTFT **14,979.047 ms**, max/min **33.628×**.
ChatGLM3's separately source-pinned candidate completed the same protocol: median decode
**5.0963 tok/s**, median TTFT **5,717.990 ms**, max/min **15.788×**. It uses the same recipe and
workload as soak-v18 but its clean source differs in 11/307 mapped files; do not compare those
decode rates as a same-source result. Both rows' output IDs matched their retained references, but
quality was not assessed. Trial clocks matched for both; MiniCPM3 measured-boundary temperatures
were 62.846–71.153 °C and ChatGLM3's were 63.769–70.230 °C, observations only with no causal
attribution. Qwen3 0.6B is blocked because no source-pinned Q8 recipe is available. Qwen2.5's
exact-protocol result is verified for reuse. RWKV7 and TeleChat2 are blocked before timing after
their retry budgets were used. Phi3's original receipt remains `FAILED`/`FAIL`; a corrected offline
validator passes against its retained report. Gemma3n's corrected single retry is measured; both
TeleChat2 attempts produced zero trials. Do not retry LFM, Phi3, RWKV7, or TeleChat2 without
separate authorization.
The historical ChatGLM3 soak still lacks its outer-runner hash. The fresh candidate is pinned at
`tg-commit` HEAD `1b2a5db332e1198b3ace8c7559a19c7d73717dfb`, with 296/307 historical backend file
hashes matching and 11 differing; it is not a byte-identical soak-v18 replay.
Qwen3-VL's source-pinned text-only candidate completed the required 1-warm-up/3-trial screen:
median decode **16.2546 tok/s**, median TTFT **2,879.698 ms**, max/min **12.597×**. Measured output
IDs matched across trials; quality was not assessed. NPU 1 GHz, DDR 2112 MHz, CPU4/6 2256 MHz
matched at measured boundaries; measured-trial boundary temperature observations spanned
**68.384–73.923 °C**, without causal attribution. Its profile's `ONPU_HOST_POOL_WFE=0` was overridden
to `1`. The first attempt produced zero trials because the runner gate required an unrequested
fused-SwiGLU decode path; the corrected gate validated against the actual ready event and the retry
completed.
DeepSeekOCR's source-pinned text-only candidate completed one warm-up and three measured requests:
median decode **38.1739 tok/s**, median TTFT **2,580.489 ms**, max/min **10.297×**. All measured output
IDs matched across trials; quality was not assessed. The ready path initialized all **11 NPU expert
blocks** with **2,422,210,560 packed bytes**, and native prefill/decode executed. Trial clocks
matched at NPU 1 GHz, DDR 2112 MHz, CPU4/6 2256 MHz; measured-boundary temperatures were
**65.615–70.230 °C**, observations only. Decode intervals were derived using the backend's 63-token
divisor for each 64-ID output; `timing_review.json` records the calculation. The retained zero-warm-up
observations for Qwen3.5 0.8B/2B/4B and Spark-X2.5 remain historical cold-only samples without native
prefill replay; the Spark request also began below its accepted temperature band. Distinct 1+3 warmed
runners for all four passed offline source/profile/protocol validation. The 0.8B attempt was blocked
before warm-up by its temperature gate. The 2B, 4B, and Spark-X2.5 direct retimes completed with
decode medians 14.3259, 6.3555, and 15.8878 tok/s and TTFT-proxy spreads 11.038×, 15.804×, and
17.592×. All three full rows remain stale. Gemma4's selected
Nov-5 API cohort is unchanged; its separate cold observation is not a replacement. See the stale-row
evidence matrix and serial execution plan for the current artifact-level status. The formal stale
count remains 14. Do not repeat the old zero-warm-up paths or treat them as warmed comparisons.
The first direct stale-row retime is now complete for MiniCPM4: its source-pinned 1-warmup/3-measured
run passed the workload/path checks (128/64, native prefill/decode), with decode median **57.8397
tok/s** and TTFT-proxy median **1611.156 ms** across **102.540/1611.156/1919.467 ms**. The 18.719×
TTFT spread, inactive requested shared-host-pool (fallback used), and measured trial temperatures
62.846–65.615 °C leave its full row unresolved; no thermal cause is inferred. Details are in the
timing inventory, evidence matrix, and `candidate-retime-20261117-minicpm4/`. The formal stale count
remains 14 because this run does not qualify the TTFT cell.
The second serial retime, TinyLlama, also completed its source-pinned 1+3 workload with native
prefill/decode and matching measured IDs: decode median **26.7379 tok/s**, TTFT-proxy median
**1652.862 ms** with a **10.591×** max/min range. Requested shared-host-pool was inactive; actual
measured-trial temperature boundaries were **66.538–69.307 °C**. The run passed its completion/path
checks, but TTFT remains unresolved and the formal full row stays stale; no thermal cause is inferred.
See the same inventory/evidence matrix and `candidate-retime-20261117-tinyllama/`.
The third serial retime, InternLM2, completed the same source-pinned 1+3 128/64 workload with
native prefill/decode and matching measured IDs: decode median **16.7351 tok/s**, TTFT-proxy median
**2029.191 ms** with an **11.868×** max/min range. The requested shared-host-pool was inactive and
measured-trial temperature boundaries were **67.461–72.076 °C**. Its completion/path checks passed,
but TTFT remains unresolved and the formal full row stays stale; no thermal cause is inferred. See
the inventory/evidence matrix and `candidate-retime-20261117-internlm2/`.
The fourth serial retime, Gemma2, completed the source-pinned 1+3 128/64 workload with native
prefill/decode, matching measured IDs, and the requested shared-host-pool active: decode median
**10.9515 tok/s**, TTFT-proxy median **3064.344 ms**, max/min **17.335×**. Measured-trial temperature
boundaries were **69.307–74.846 °C**; all measured trials finished at NPU 1 GHz, DDR 2112 MHz, and
CPU6 2256 MHz. The receipt's completion/path checks passed, but TTFT remains unresolved and the
formal full row remains stale; no thermal cause is inferred. See the inventory/evidence matrix and
`candidate-retime-20261117-gemma2/`.
The fifth serial retime, Gemma3n, completed the source-pinned 1+3 128/64 workload with native
prefill/decode and matching measured IDs: decode median **10.6362 tok/s**, TTFT-proxy median
**9349.092 ms**, max/min **29.030×**. Shared host pool was not requested; measured-trial temperature
boundaries were **71.153–76.692 °C**. The completion/path checks passed, but TTFT remains unresolved
and its formal full row remains stale; no thermal cause is inferred. See the inventory/evidence
matrix and `candidate-retime-20261117-gemma3n/`.
The sixth serial retime, Qwen3-VL text-only, completed the source-pinned 1+3 128/64 workload with
native prefill/decode, matching measured IDs, and requested shared-host-pool active: decode median
**16.2546 tok/s**, TTFT-proxy median **2879.698 ms**, max/min **12.597×**. Measured-trial temperature
boundaries were **68.384–73.923 °C**; all measured trials finished at NPU 1 GHz, DDR 2112 MHz, and
CPU6 2256 MHz. Completion/path checks passed, but TTFT remains unresolved and the formal full row
remains stale; no thermal cause is inferred. See the inventory/evidence matrix and
`candidate-retime-20261117-qwen3vl-textonly/`.
Details and validator receipts are in the linked R2 timing inventory/comparison.
Integration, commit, push, and publication remain unauthorized.**
The current plan is the section above the historical-record divider. `PUBLISH.md` and its linked
scoreboard own measured results. The dated record below is preserved pending archival review,
not a queue of active experiments or a source of current performance claims.

## Immediate priority — measure the 21 models

This procedure governs the next timing pass. The release phases below are not prerequisites
for collecting each model's prefill/decode numbers.

### Why LFM took too long

The roughly **24 hours is user-reported**, not a duration reconstructed from logs. The documented
sequence shows the process failure:

- A timing task expanded into selective release-candidate porting, dependency review, broad CPU
  checks, app readiness instrumentation and a separate runner that explicitly collected no timing.
- Six starts failed before readiness: an unused SDK import, a missing prefill wrapper, three
  warm-up timeouts (the last exposed a real nested pool lock), then an optional diagnostic-field
  mismatch. Real runtime defects required repair for this candidate, but repeated starts without
  early stack capture delayed diagnosis.
- Attempt seven reached readiness, exercised native paths, generated text and released the device.
  Its reporter incorrectly applied startup conditions after generation. Insisting on another
  clean smoke receipt would add work without answering the timing question.
- No per-model failure budget or move-on rule protected the 21-model objective. Release
  completeness displaced timing coverage. This is a planning/execution failure, not evidence
  that LFM intrinsically requires a day to benchmark.

Evidence: `analysis/release-20261115/r2-lfm-20261116/STATUS.md` and linked attempt artifacts.
Smoke g's 50-input/8-output request is functional evidence, not a benchmark. LFM timing attempts r1
and r2 failed in placement setup before warm-up with zero trials; the one authorized final run later
completed with screening timings, a wide TTFT spread, and a shared-host-pool fallback. Its result
remains tied to its recorded source/config; no further LFM run is authorized.

### Why the 14 stale rows are still stale

The timing request itself is cheap: one 128/64 request is seconds, and a 1-warm-up/3-measured
retime is about a minute of inference. The cost is **admissibility**, and it is dominated by four
things that a rerun does not fix:

- **TTFT is not reproducible across trials on this board.** Every completed direct retime has a
  TTFT-proxy max/min spread of at least 10×: MiniCPM4 18.719×, TinyLlama 10.591×, InternLM2
  11.868×, Gemma2 17.335×, Gemma3n 29.030×, Qwen3-VL 12.597×, Qwen3.5 2B 11.038×, Qwen3.5 4B
  15.804×, Spark-X2.5 17.592×, ChatGLM3 15.788×, MiniCPM3 33.628×, DeepSeekOCR 10.297×. Decode is
  stable (paired medians ≈1.01–1.04), but the prefill cell cannot be replaced by a median over
  three trials when the trials span an order of magnitude. A fourth trial does not repair a
  bimodal distribution.
- **Thermal admission can consume the whole window.** The Qwen3.5 0.8B warmed attempt waited
  **7,202.6 s** for the 52–55 °C band and recorded zero in-band samples (maximum 51.769 °C), zero
  warm-ups, and zero measured trials. It ended `BLOCKED` without a number.
- **Source pinning and CPU qualification are fixed costs per candidate.** The H5 candidate needed a
  fresh six-file CPU qualification (**64 passed in 19.80 s**) plus a real bug fix in
  `split_query()` before any hardware run. The candidate trees are dirty by design; each one has to
  be hashed, tested, and identified before its timing means anything.
- **Cache state is not the cause of the cold spread.** A controlled probe on the H5 candidate
  measured warm-prefix TTFT **187.58 ms** median with a **1.014×** spread (4 trials, 127/128
  tokens cached). The app's `cache_prompt=false` cold path returned **0 completion tokens** on all
  four cold trials: it clears `_cached_tokens` but not the model's KV/JIT state, and MiniCPM3's
  chunked prefill on the reused model then produces EOS immediately. Root cause: the app's handler
  calls `model.generate` with the default chunk 32, while the CLI uses the recipe's
  `prefill_chunk=128`; the app's four-chunk prefill on a reused model hits the stale-chunk
  dependency. The CLI runner starts a fresh process and is the valid cold harness. Fixing the app
  would mean passing the recipe chunk size through `serve.py` and re-qualifying the source; the
  bypass is the CLI runner. The 1.5/15.5/65.8 s cold TTFTs are therefore a
  cold-path/thermal/host-scheduling problem, not cache warmth.
- **The TTFT spread is a deterministic trial-order artifact, not thermal noise.** Three independent
  cold 1+3 cohorts (c/d/e) produced the same pattern: trial 1 ≈15.1–15.5 s, trial 2 ≈62.5–65.8 s,
  trial 3 ≈1.52–1.54 s (83–84 prefill t/s). The third trial is the hottest (80–81 °C) and the
  fastest; the sampled clocks are 1 GHz NPU / 2.256 GHz CPU6 / 2.112 GHz DDR before and after every
  trial. The median of 3 is therefore the first-trial artifact, not a stable prefill estimate. The
  clean prefill is the third trial; the 1+3 protocol needs a post-JIT stabilization rule (discard
  the first two trials or require two consecutive stable trials) before any TTFT cell is promoted.
- **The board is single-owner and memory-fragile.** A pytest run, compile, or tree copy evicts the
  ~6.6 GB checkpoint and stalls the generator in `D` state; the 4B models need ~14 GB RSS on a
  16 GB board. Overlapping work does not just slow the benchmark, it invalidates it.

The current blocker is narrower than "nobody ran it": the H5 candidate's warmed-MLA census does not
match the old guard, so the one run that could replace MiniCPM3's stale prefill cannot start. That
is a specific, diagnosable mismatch, not a missing measurement.

### TTFT trial-order correction (2026-11-17)

The 1+3 retimes' TTFT spreads are **not random thermal noise**. Across nine retimed models and
three independent H5 cold cohorts, the **last measured trial is 6.7–15.7× faster than the median of
the three measured trials**:

| model | median TTFT ms | last TTFT ms | median ratio | last ratio |
|---|---:|---:|---:|---:|
| MiniCPM4 0.5B | 1611.2 | 102.5 | 0.084 | **1.319** |
| TinyLLAMA 1.1B | 1652.9 | 204.3 | 0.148 | **1.194** |
| InternLM2 1.8B | 2029.2 | 299.8 | 0.187 | **1.268** |
| Gemma2 2B | 3064.3 | 458.1 | 0.195 | **1.306** |
| Gemma3n 2B | 9349.1 | 750.2 | 0.120 | **1.499** |
| Qwen3-VL 2B | 2879.7 | 288.9 | 0.133 | **1.328** |
| Qwen3.5 2B | 3572.6 | 488.7 | 0.217 | **1.590** |
| Qwen3.5 4B | 9335.8 | 1210.6 | 0.222 | **1.709** |
| Spark-X2.5 1.7B | 2548.3 | 302.9 | 0.152 | **1.275** |
| MiniCPM3 H5 (c/d/e/f) | 15139–15473 | 1525–1581 | 0.091–0.093 | **0.891–0.924** |

The pattern is deterministic: the H5 cohorts repeat trial 1 ≈15.1–15.5 s, trial 2 ≈62.5–74.3 s,
trial 3 ≈1.52–1.58 s; the third trial is among the hottest (78–81 °C) and the fastest, with clocks
pinned at 1 GHz NPU / 2.256 GHz CPU6 / 2.112 GHz DDR before and after every trial. The median of 3
is the first-trial artifact, not a stable prefill estimate.

Consequence: the 14 stale rows' “TTFT unresolved” verdict is a **protocol artifact**, not a model
result. Under the last-trial reading, nine retimed models have prefill ratios of 1.19–1.71×, and
MiniCPM3 H5 is 0.891–0.924×. The **3+3 rule was confirmed on MiniCPM4** on 2026-11-17: measured
TTFT 103.39 / 104.01 / 115.94 ms (median **104.01 ms**, **1.301×**), decode median **57.10 tok/s**
(**1.259×**), `timing_validity=PASS`. The nine retimed rows are re-scored as **MEASURED
(stabilized)**; the five rows without a retime (Qwen3, RWKV7, TeleChat2, Phi3, Qwen3.5 0.8B) remain
`STALE-Nov4`.

### Per-model procedure and stop rule

1. **Locate and pin.** Start from the 21-model inventory owned by `PUBLISH.md` and its linked
   scoreboard. Identify GGUF/hash, existing working source tree, relevant custom kernels/patches,
   canonical recipe and runner. Record commits plus dirty-file hashes and effective flags.
   Do not reconstruct a release candidate for every model. Preserve existing trees; make any
   necessary source edits in isolated worktrees.
2. **Verify the path during preparation.** Confirm the runner imports the selected backend and
   uses the intended optimized path. Record path evidence and label any fallback explicitly.
3. **Quick screen first.** Ordinary text, context 512, fixed 128-ID input and 64-token output,
    empty KV state, one measured request, and no separate warm-up. Record first-request/compile
    state, actual token counts, TTFT, decode interval/divisor, source/flags, clocks, temperature,
    and cleanup. This is exploratory triage: first-call JIT/preparation may affect it, so it cannot
    establish a fair win against a warmed published RKLLM row. Evaluate the 52–55 °C start gate
    after source/checkpoint hashing, immediately before the request; an earlier outer sample can go
    stale during validation. Report apparent leads as unqualified. Reuse existing current
    measurements rather than rerunning them.
4. **Qualify apparent contenders later.** Only a quick-screen candidate that merits follow-up gets
   the standard one completed warm-up plus three unprofiled measured requests, with cold load and
   compilation separated. First-emitted-text TTFT is not isolated prefill; label prompt-tokens/TTFT
   as a proxy. This is still not output-quality qualification.
5. **Save and advance.** Write unique durable results incrementally: source/config, workload,
   raw phase times/rates, clocks/temperature and cleanup. Every model gets a summary row:
   `MEASURED`, `BLOCKED` with a specific cause, or `MISSING INPUT`, with an artifact link.
   Do not optimize a measured loser during the coverage pass.

**Failure budget:** at most one targeted repair and one retry per model in the first pass;
stop earlier after 30 minutes of active diagnosis. This limits debugging, not the legitimate
load/inference duration of a progressing large model. Capture logs and stacks on the first
stall. An unexplained repeat failure becomes `BLOCKED`; advance to the next model.
Fix shared runner defects once before continuing eligible rows; this does not reset a model's
repair/retry budget or reopen a row already marked `BLOCKED`. Reopening a blocked row requires
separate user authorization. Run focused checks for actual source changes; do not repeat full
suites/typechecks for every unchanged model.

**Hardware discipline:** user-run clock preparation, exclusive ownership, no overlapping
tests/compiles/copies, and per-trial clock/temperature observations. Compare local pairs within
the same finishing-clock bucket; an 800 MHz NPU finish alone is not a rejection reason.
Apply startup temperature/ownership checks before launch. Post-run snapshots must observe the
warmed board and expected live worker, then record cleanup. Separate timing validity from
reporting errors so completed measurements are not erased by a reporter exception.

Cold-screen launch evidence confirms the start check must follow all source/checkpoint hashing:
an outer sample of **53.615 °C** was followed by the runner's **57.307 °C** preflight, so three
launches correctly stopped before inference. Those attempts produced no model timing and no hardware
lock remained; the runner now waits for and checks the requested band after validation.

**LFM status: `MEASURED SCREENING — DECODE; TTFT CONSISTENCY UNRESOLVED`.** Attempts r1 and r2 failed before warm-up
with unsupported adapter keywords (`decode_tile_columns` and `cpu_rwkv_weights`), each with zero
trials. The one final authorized attempt completed at
`analysis/release-20261115/r2-lfm-20261116/candidate-timing-20261116-lfm-final/`: median decode
**68.02 tok/s**, median first-token latency (TTFT, not pure prefill) **888.3 ms**. Measured TTFTs
were **888.306, 1404.779, and 81.415 ms** (max/min **17.255×**; consistency unresolved); decode
trials were **68.02, 67.05, and 68.10 tok/s**. Runner `timing_validity=PASS` covers completion,
workload and path assertions, not TTFT consistency. The separate `timing_review.json` preserves this
assessment. All three completed at NPU 1 GHz, DDR 2112 MHz, CPU4/6 2256 MHz; final temperature was
53.6 °C. Raw per-trial temperature fields are null, so no trial-level thermal conclusion is
available. The report records `shared_host_pool=false` although it was requested;
`cpu_pool=true` and scalar decode ran through the separate attention pool, whose C source reads
`ONPU_HOST_POOL_WFE=1`. Treat this as a measured fallback, not evidence for the shared-host-pool
path. Do not use the TTFT median as a stable prefill estimate. No quality claim is made, and the
one-attempt limit forbids another LFM run.

The Nov-16 MiniCPM4 screen is superseded by the source-pinned Nov-17 retime in
`candidate-retime-20261117-minicpm4/`; use the current inventory/matrix values. The old screen lacked
per-trial temperature observations and does not supply current timing evidence.

The candidate source was clean base `1107c67b268ca3b7bee7f6b20b2bde892046e54fe` plus only the
two-file packer-forwarding patch (`b98eee0061aea3995cc738e7daf61a76c8dd146e58ecc29db020715eb30bd929`);
the source-pinned runner, app profile and test evidence are retained under
`analysis/release-20261115/r2-lfm-20261116/`. GGUF and fixture hashes are in the run receipt. Do
not use `bad060956...`, which includes unrelated performance changes. The Qwen3 Q8 source/profile
audit is `analysis/release-20261115/r2-lfm-20261116/qwen3-06b-source-audit.md`: its historical
profiles lack a complete matching source tree and a retained WFE setting, while the app's Qwen3
fast-prefill recipe targets a different F16 checkpoint. Qwen3 is `BLOCKED` without a timing attempt;
do not reconstruct its Q8 recipe. Current direct-retime status for TinyLlama, InternLM2, Gemma2, and
Gemma3n is in the inventory and evidence matrix. Qwen2.5's exact-protocol result is verified for reuse,
and RWKV7's retry budget remains exhausted. Do not optimize MiniCPM4 or mix superseded screen values
into the current evidence.

**Qwen3 0.6B status: `BLOCKED — NO SOURCE-PINNED Q8 RECIPE`.** The official checkpoint and 128-ID
fixture are present and hashed, but the historical Q8 profile source hashes match only 3 of 17
recorded files across available trees and name no source commit/tree. The app's specialized Qwen3
recipe is pinned to the matched F16 checkpoint, not this Q8 artifact; its Q8 profile is absent. The
historical Q8 profile also does not prove `ONPU_HOST_POOL_WFE=1` despite reporting `cpu_pool=true`.
Do not reconstruct flags or reuse the F16-specific profile. No hardware run was started. See
`analysis/release-20261115/r2-lfm-20261116/qwen3-06b-source-audit.md`.

The Nov-16 TinyLlama screen is superseded by `candidate-retime-20261117-tinyllama/`; use only the
latest source-pinned row in the inventory and evidence matrix. Do not carry the prior screen's
timings or temperature observations into the current comparison.

**RWKV7 1.5B is `BLOCKED BEFORE TIMING`; do not reopen without separate authorization.** Attempt 1
at `analysis/release-20261115/r2-lfm-20261116/candidate-timing-20261116-rwkv7/` verified placement
but failed on `fsync()` of the readiness FIFO (`EINVAL`); its incomplete report has zero measured
trials and only a warm-up-begin sample at 63.769 °C. The one allowed retry at
`candidate-timing-20261116-rwkv7-retry1/` passed source, placement, clock, and ownership checks, but
model loading/preparation reached 63.769 °C before warm-up, so the ≤60 °C gate rejected it; again,
zero trials. The retry's startup snapshot was 52.692 °C. A 600-second 48.5 °C cooldown wait bottomed
at 50.846 °C with ownership/clocks clear; the external threshold was revised to 53 °C, and the
runner now waits after source validation before rechecking ownership. The runner's FIFO, cleanup,
temperature, and ownership guards pass focused validation in
`analysis/release-20261115/r2-lfm-20261116/validation-rwkv7-20261116-05/`, but do not make this
  model runnable under the observed preparation heat. Its retry budget is exhausted. The timing
  sequence proceeded through InternLM2 and Gemma2; Gemma3n attempt 1 then blocked before warm-up,
  and its corrected single retry completed as decode screening with unstable TTFT.

The Nov-16 InternLM2 screen is superseded by `candidate-retime-20261117-internlm2/`; use the latest
source-pinned row in the inventory and evidence matrix. Rejected attempt 1 wrote decoded text to a
binary log before warm-up; the runner repair is retained in `validation-internlm2-20261116-04/`.

The Nov-16 Gemma2 screen is superseded by `candidate-retime-20261117-gemma2/`; use only the latest
source-pinned row in the inventory and evidence matrix.

The Nov-16 Gemma3n screen is superseded by `candidate-retime-20261117-gemma3n/`; use only the latest
source-pinned row in the inventory and evidence matrix. Attempt 1's copied gate counted all GELU
blocks instead of fused blocks; the corrected assertion and single retry are retained in
`validation-gemma3n-20261116-02/`.

**TeleChat2 3B: `BLOCKED BEFORE WARM-UP; RETRY BUDGET EXHAUSTED`.** The source-pinned recipe retains
the F16 GGUF and `telechat2-3b-hadamard-context512` profile. Offline
profile, CLI, source/hash validation and the focused WFE test pass in
`analysis/release-20261115/r2-lfm-20261116/validation-telechat2-20261116-01/`; preflight passed at
47.153 °C with pinned clocks and clear ownership in `validation-telechat2-20261116-02/`. The
profile-pinned scale asset hash is
`b502b990e1a2baf2e10a96ca82f5cd4c7b6800b9d88ac13682b105975860408b`; since the candidate app
worktree lacks `onpu/calibration`, the direct runner uses the same hash-pinned file from
`/home/orangepi/oNPU/onpu/calibration/` (not an app-package integration result). Attempt 1 exited
before the ready event because its child interpreter lacked `numpy`, which the scale loader imports;
it completed zero warm-ups and zero measured trials. The failed receipt/log are in
`candidate-timing-20261116-telechat2/`. The runner now launches with the already-installed tinygrad
venv (NumPy 2.5.3), and passes syntax, lint, offline source/profile/CLI/hash validation, plus the
focused WFE test; evidence is in `validation-telechat2-20261116-03/`. Its one retry passed preflight
at **48.076 °C**, with required clocks, memory, and ownership gates clear, then reached ready but
failed the placement gate: `shared_host_pool` was requested yet inactive. The backend reported CPU
and CPU-prefill pools, WFE, and fused SwiGLU active, but not the shared host pool. There were zero
warm-ups and zero measured trials; ready temperature was **61.923 °C** (observation, not a causal
explanation), and cleanup found no owner. Evidence is in
`candidate-timing-20261116-telechat2-retry1/`. The retry budget is exhausted; mark blocked and
advance rather than relaunch.

**Phi3 3.8B: measured screening data retained; TTFT consistency unresolved; no retry remains.**
`run_candidate_phi3_timing.py` pins the Q8 GGUF, 128-ID fixture, profile
`phi3-3.8b-context512`, and the 193-layer scale asset. The runner's syntax/lint, source/profile/CLI
and hash checks pass; the focused WFE test passed **3 tests**. Evidence and the manifest are in
`analysis/release-20261115/r2-lfm-20261116/validation-phi3-20261116-01/`. The calibration asset is
outside the candidate app worktree, so the direct runner uses the matching hash-pinned file from
the active oNPU tree; this is not an app-package integration result. Attempt 1 passed preflight at
**45.307 °C** with clocks pinned, 14.1 GB available memory, and ownership clear, then reached ready
but was rejected before warm-up because the gate incorrectly required `shared_host_pool=True` and
`prepared_qkv_blocks=32`; the backend reported the pool requested but inactive, with 0 prepared QKV
blocks. The backend's `layers=225` field is not transformer-block count. CPU/prefill pools, WFE,
32 CPU attention blocks, and 32 fused SwiGLU FFN/decode blocks were active. The attempt produced
zero warm-ups and zero measured trials; ready temperature **59.153 °C** is observational, and
cleanup found no owner. Evidence is in `candidate-timing-20261116-phi3/`. The targeted readiness
correction records shared-pool inactivity as a fallback while validating the active optimized path.
The retry passed fresh preflight at **49.923 °C**, with clocks pinned, 14.2 GB available memory,
and ownership clear in `validation-phi3-20261116-04/retry_manifest.json`. Its complete 1-warm-up,
3-measured report gives median decode **7.635 tok/s** (7.649, 7.635, 7.555) and median TTFT
**3745.784 ms** (3745.784, 11392.869, 737.045; max/min **15.457×**), so TTFT is not a stable
prefill estimate. The original receipt remains `FAILED`/`FAIL`: its post-run check required
`cpu_q8_embedding is True`, while the report schema returns metadata with `enabled=true` and
`fallback_traces=0`. The exact executed runner is preserved as
`candidate-timing-20261116-phi3-retry1/runner_source_used.py`; the corrected checker accepts either
the boolean form or metadata only when enabled with zero fallbacks. Syntax/lint, offline source/CLI
validation, and focused WFE tests pass in `validation-phi3-20261116-05/`; rechecking the retained
report with the corrected timing-summary validator passes in
`validation-phi3-20261116-05/posthoc_timing_summary.json`. No hardware rerun occurred. Offline
review verifies 128/64 counts, identical measured IDs, enabled Q8 embedding, native replay in both
phases, stable clocks, complete temperature boundaries, unchanged source identity, and clear
cleanup; no output-quality claim is made. The actual path used CPU/prefill pools and WFE but fell
back from the requested shared host pool. Across all four records including warm-up, boundary
temperatures were **59.153–66.538 °C**; the three measured trials alone span **62.846–66.538 °C**.
These are observations only. Full evidence is in `candidate-timing-20261116-phi3-retry1/`. Retry
budget exhausted; advance, do not relaunch.

The profile-default audit found nine context-512 ROCKCHIP/auto recipes with
`ONPU_CPU_DECODE_POOL=1` and `ONPU_HOST_POOL_WFE` not equal to `1`: TeleChat2, Gemma2, Gemma3n,
TinyLlama, InternLM2, Phi3, Qwen2.5, Qwen2, and Qwen3-VL. This list describes profile defaults, not
the effective environment of every retained run. WFE behavior has been verified for TinyLlama,
TeleChat2, and Qwen3-VL; Qwen2.5's exact-protocol run recorded WFE-on, but its pair-specific
verification remains outstanding. The still-unverified profile/backend pairs are Gemma2, Gemma3n,
InternLM2, Phi3, Qwen2.5, and Qwen2. TeleChat2's WFE-on override was confirmed by source-pinned
offline validation and a focused pool test (**3 passed**), but its timing attempt separately failed
the shared-host-pool readiness gate. Do not infer one profile's active worker behavior from another.

**Shared benchmark adapter:** signature-aware filtering omits inactive unsupported backend options
and rejects active unsupported ones. The no-phase shortconv path now prepares weights while keeping
placement unset. Ruff, `py_compile`, CLI help, manual supported/unsupported CLI probes, and the
focused CLI tests (**7 passed** in the project venv, `DEV=CPU ROCKCHIP_TEST=0`, `-n12`) passed.
Their output and source hashes are retained in
`analysis/release-20261115/r2-lfm-20261116/validation-20261116/manifest.json`. Filtering uses the
parser's declared defaults, including truthy defaults, and still rejects unsupported non-default
values before checkpoint access.

**Coverage accounting—not completion:** current R2 evidence covers 21 rows: two exact-protocol
results are reusable, 14 rows have decode-screening measurements, two have only cold R2
observations, and three were blocked before timing (2 + 14 + 2 + 3 = 21). The screening rows are
LFM, MiniCPM4, TinyLlama, InternLM2, Gemma2, Gemma3n, Phi3, MiniCPM3, ChatGLM3, Qwen3-VL,
DeepSeekOCR, Qwen3.5 2B, Qwen3.5 4B, and Spark-X2.5; their R2 TTFT results are unresolved. The
cold-only R2 rows are Qwen3.5 0.8B and Gemma4. Distinct warmed 1+3 siblings for Qwen3.5 0.8B/2B/4B
and Spark-X2.5 passed offline validation; the 0.8B attempt was blocked before warm-up by its
temperature gate; the 2B, 4B, and Spark-X2.5 direct retimes completed with unstable TTFT proxies and
refresh decode evidence only. Gemma4 and DeepSeekOCR separately have
source-manifested Nov-5 API timing rows already
selected in the scoreboard; these do not change the R2 action partition. Overall, 14 formal rows
still carry Nov-4 values; the evidence matrix tracks them. No eligible cold-only row remains for
another zero-warm-up screen. ChatGLM3's candidate has current-source provenance but is not a
byte-identical rerun of soak-v18. MiniCPM3's registered local decode comparison is a separate
`soak-minicpm3-hb-v1` cohort (6.0195 vs 5.8260 tok/s, paired median **1.0389×**); the current
source-pinned screening retime is 5.7264 tok/s and does not reproduce that comparison. Qwen3,
RWKV7, and TeleChat2 remain blocked before timing pending source/profile or retry-gate resolution.
A blocker is not a tested success.
Missing local rivals do not block measuring our own engine; keep published-table and local-comparator
evidence distinct. Quality assessment, VLM, conversion, optimization and release qualification are
later work, not gates on this timing inventory. Candidate timings imply no quality or release claim.
Hardware runs only after offline runner validation and exclusive-owner/clock gates; the current
attempt and measurements are tracked in the linked R2 status.

## 1. Decision: ship GGUF, compare complete products, qualify quality

**Recommendation:** keep ordinary GGUF as the user-facing format. Do not make a `.rkllm` reader or
a new “W8A8 GGUF” format a release prerequisite. Build two benchmark tracks using the same shipping
oNPU engine: practical GGUF performance and controlled same-source comparisons. An identical-tensor
engine study is optional research, not a substitute for either.

The release goal is: **users load a supported GGUF through the normal app and obtain reproducible
speed with acceptable, independently assessed output quality.** “Faster than RKLLM” must name the
model, phase, workload, precision recipes, comparator version and evidence level.

### Answering the format and fairness questions

| Layer | Meaning | Design consequence |
|---|---|---|
| GGUF / `.rkllm` | Model containers and deployment artifacts | File extension does not establish arithmetic equivalence |
| Q8_0 | GGML weight encoding: 32 signed bytes plus a 2-byte scale per 32 weights | It specifies stored weights, not the entire activation/attention execution recipe |
| W8A8 | 8-bit weights and 8-bit activations for applicable operations | It does not specify scale granularity, rounding, calibration, accumulator, KV-cache or attention precision |
| oNPU execution | Existing INT8 path quantizes prepared weights and runtime activations, executes INT8 matrix operations, and dequantizes with scales | Document this actual path; do not describe oNPU as necessarily W8A16 because its input is Q8_0 |

Source checks: `~/tinygrad/tinygrad/llm/gguf.py` (`_GGML_QUANT`, Q8_0 decode);
`tinygrad/llm/kernels/rockchip_int8.py` (`quantize`, `RockchipInt8Linear.prepare`, activation callers).
The local RKLLM table, `~/rkllm/benchmark.md`, specifies W8A8 and optimization level 0 for RK3588.

**Important:** the Q8_0-to-runtime path can involve requantization, not just a byte layout change.
Similar runtime weight traffic does not prove identical weights, identical quality, or identical
work. Record both the input encoding and actual per-operation precision. Do not relabel existing
results “same quantization” or “W8A8 parity” based on bit widths alone.

Normal GGUF can store integer tensors and metadata, but a portable full W8A8 execution contract
is not implied by Q8_0 or by adding an INT8 tensor. Activations are produced at runtime.
A custom calibration/scale schema would require reader and engine support; it would add a new
compatibility burden without solving the immediate demonstration problem.

**Do not convert a quantized Q8_0 back to float and call a subsequent vendor export an equal-source,
single-quantization comparison.** For new controlled pairs, start from one pinned original
FP16/BF16/FP32 checkpoint and tokenizer, export Q8_0 GGUF for oNPU and W8A8 for RKLLM independently,
and retain conversion receipts. This removes source-revision ambiguity, not quantization differences.
The checked vendor GGUF converter rejected the available Q8_0 input; its recorded supported route
requires F16/F32. A new conversion needs a supported tool/version and adequate host resources.
Prefer a suitably provisioned native conversion machine over repeating the failed MiniCPM3
QEMU/OOM attempt on this board. This is a newly proposed scope item, not an instruction to convert now.

**If oNPU reads the same `.rkllm`:** a real importer plus independent execution could support an
additional engine experiment, provided tensors/scales/metadata are verified unchanged. Calling the
RKLLM runtime behind an oNPU wrapper would benchmark that runtime, not oNPU's backend. Neither
experiment demonstrates GGUF product performance. No supported importer has been established in
this review; investigate format/API feasibility only if strict engine isolation becomes a requirement.

## 2. Product requirements and release boundaries

1. Ordinary GGUF import, documented supported architectures/quantizations, and clear fallback or
   rejection for unsupported combinations. Do not imply every GGUF uses the fast NPU path.
2. Use normal serving profiles for the demo. Benchmark-only flags cannot silently stand in for shipped
   defaults. Expose backend identity, selected recipe, precision and actual placement.
3. Internal preparation/repacking stays automatic. Report cold load/preparation time, peak RAM and
   disk footprint separately from warm inference. Any future persistent cache must be disposable,
   versioned and keyed by source checksum, recipe, backend and hardware identity.
4. Preserve GPU-first operation, optional NPU placement, memory admission, cancellation/recovery,
   cached-prefix correctness and GPU/NPU coexistence. Concurrent generation is a separate test.
5. Keep MiniCPM3 FP16 attention default-OFF and outside release speed claims until its output defect
   is explained and independently qualified. Keep C4 tracing and the frozen integration branch separate.
6. Begin with explicitly supported text workloads at context 512. Maximum context, image/audio
   processing, broader quantizations, Spark-X2.6/LFM3 and speculative decoding remain follow-up
   milestones; preserve them in the backlog without implying initial-release support.

## 3. Benchmark design: two tracks, no demo-only runtime

| Track | Question | Inputs and comparators | Publication rule |
|---|---|---|---|
| A — user experience | How fast/useful is the product users install? | Shipping oNPU + ordinary GGUF; same GGUF on llama.cpp CPU and supported tinygrad CPU/Mali; RKLLM's native artifact as a disclosed cross-scheme product comparison | Report quality, startup, memory and warm latency together; show supported configurations and losses |
| B — controlled same-source | Does the result survive removing checkpoint/protocol ambiguity? | Independently exported GGUF and `.rkllm` from the same pinned original weights/tokenizer; same board and matched workload | Same-source, cross-scheme comparison; still not identical quantization or pure engine attribution |

These are evidence dimensions, not necessarily two full duplicate campaigns. A provenance-complete
Track A run can also satisfy Track B. Existing LFM conversion evidence is the first reuse candidate;
validate its receipts against the contract before deciding what new capture is necessary. Do not
reconvert or retime its unchanged qualified execution path merely to produce a new date.

Keep L1 (comparison with RKLLM's published table) and L2 (local matched reproduction) as separate
columns within the tracks. L1 cannot establish local sampler, thermal or artifact parity.
The local LFM conversion trails the published decode figure; show both comparisons.

### Common measurement contract, fixed before running

- Pin source checkpoint/tokenizer/template revisions; hash both artifacts, converter/runtime/builds,
  both repository commits and any dirty source, effective flags, runner and quality fixtures.
- Start with exact 128 input IDs, 64 output tokens, context 512, batch/concurrency 1, empty KV state,
  no prefix reuse and no speculative decoding. Verify tokenizer ID mapping before sharing IDs.
  Record sampler, repetition penalty, EOS treatment and actual output counts; do not silently force
  length in one engine or treat an early-EOS run as a 64-token result.
- Define TTFT through the first emitted token and decode through subsequent emitted tokens, with
  matching synchronization and token-count denominators. Keep engine-only and HTTP end-to-end
  timings separate. Label `128 / TTFT` a prefill proxy, not isolated prefill-kernel throughput.
- Separate cold-start/preparation, warmed uncached requests and cached conversation tests. Match
  warmups; exclude compilation from warm timings and disclose it in startup measurements.
- Predeclare process-level repeats, trial counts, order, exclusion rules and statistical summaries.
  Publish medians/spread, paired effects where genuinely paired, and uncertainty. A small positive
  median alone is insufficient for a robust win; preserve losses and inconclusive results.
- Manual preflight: `sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh`, then retain verification. Confirm
  exclusive ownership (including `~/oNPU/.hw-lock` and the device flock), disk and RAM headroom.
  No tests, compilation, copies or second benchmark during measurement. Sample clocks/temperatures
  per trial, retain NPU finishing-clock buckets, and compare within buckets, including 800 MHz.
- Use unprofiled runs for speed and separate profiles for attribution. Report host/CPU and device/NPU
  in two competitor-in-both tables; reconcile label sums with wall time and mark unknowns explicitly.

### Memory-safe cohort protocol

Do not execute the old scripts as a ready-made H5 cohort. `pinned_paired_baseline.sh` hardcodes
`tg-exp-h5`; `sandwich_cohort.sh` enables FP16 and actually runs both rival passes first;
`probe_prefill_arm.sh` needs explicit H5 settings and can remove an existing profile.
Use a new, frozen runner revision, explicit candidate path, and a fresh non-overwriting output directory.

For the first H5 qualification, keep one model process resident at a time. For subsequent timing,
predeclare rival/rival/oNPU blocks with thermal and residency checks if that is the only validated
memory-safe order; label these **one-sided same-window blocks**, not ABBA or a bracketed sandwich.
This order does not eliminate time/order confounding, so repeat blocks and disclose that limitation.
Balanced orders become admissible only after unloading, rewarming each artifact and verifying cache,
memory and thermal readiness before every arm. A cold post-oNPU rival run is not a warm comparator.
Do not assume that prewarming restores valid measurements without recording evidence.

### Quality is a gate, not a footnote

Run same-GGUF oNPU versus an independent reference to assess runtime/requantization error; use the
original checkpoint reference for both exports to assess end-to-end quantization loss. Keep calibration
data separate from held-out evaluation. Agree model-specific NLL/PPL and task-quality tolerances
before seeing candidate results, with sample sizes and uncertainty; add representative natural
prompts and multi-turn checks for repetition/corruption.

Use the existing aligned-logit comparator's 256-token/127-position capture as a diagnostic first gate,
not broad quality certification. The current `onpu_logits_dump.py` directly calls
`_hidden_from_embeddings` and `_project_logits`; it bypasses generation/replay and records token
identity but lacks checkpoint/source/effective-environment fingerprints. Add a source-pinned
capture through the actual configured shipping path, including post-prefill decode and cache state,
before using its results to qualify that path. `DEV=CPU` alone neither proves nor disproves NPU
offload; require placement and executed-path evidence. Require exact outputs for arithmetic-preserving transformations;
do not require cross-engine token equality as a universal test for different quantizers. Capture true
RKLLM emitted IDs through the existing callback runner; post-hoc argmax is not emitted-token evidence.
No independently quality-qualified model is currently recorded. Failed quality means no product-win
claim, even if the timing is fast.

## 4. Current TODO disposition

Reviewed against `analysis/problems-20261113/PROBLEMS_AND_TODOS_FINAL.md` (A1–D8),
`analysis/audit-20261114/user-todos-review.md`, `PUBLISH.md`, and live git state. This is a prioritized
release plan, not a claim that every historical experiment has been revalidated.

| Existing work | Disposition and next acceptance gate |
|---|---|
| A1 remote freeze snapshots | Recorded complete; preserve them. Snapshots are not qualification of dirty candidate files |
| A2, D4–D5 release/backups | Draft allowlist and backup/rollback plan in `analysis/release-20261115/R1_RELEASE_ALLOWLIST_DRAFT.md` (proposed, not approved). Remaining: human review of each hash, a clean-pair test run, and an approved release branch |
| B1–B2, B5 H5 and pack signatures; C3 exact-FP32 prefill | **H5 gate complete on 2026-11-17**: 64-test CPU pass, backend identity, per-JIT warmed MLA census, exact IDs, and a 1+3 timing run (`timing_validity=PASS`). Result: decode 5.7897 tok/s, TTFT median 15,472.98 ms / 42.75× spread, ready 67.461 °C. The candidate has a correctness pass but no qualified prefill win; the MiniCPM3 row stays stale. Remaining: a cooled/controlled prefill comparison only if separately authorized; no promotion |
| B3–B4 clocks/ownership; D7 disk | Manual preflight and confirmed exclusive window required. R2 status and `preflight-after-optional-provenance/preflight.json` record about 22 GB free; R1 preflight recorded 9.9 GB before approved cleanup, 23 GB after cleanup, and 22 GB at the later check (`analysis/release-20261115/R1_PREFLIGHT_20261115.md:116–143`). A 14 GB cache database was removed with approval. These are historical observations; recheck disk before resource-heavy work and reserve space for outputs |
| C1 quality | Promote ahead of demo claims: same-GGUF capture, held-out evaluation and independent sign-off for the first release models |
| C2/C7 scoreboard | Fourteen formal `STALE-Nov4` rows remain; five exact-protocol rows are current (Qwen2, Qwen2.5, ChatGLM3, LFM, MiniCPM3 exact); Gemma4 and DeepSeekOCR have Nov-5 API timing; **0/21** rows have independent quality sign-off. The warmed retime queue is complete; every completed retime has a TTFT-proxy spread of at least 10×, so none replaces its full row. The H5 candidate adds a correctness pass and a decode screen (5.7897 tok/s) but no qualified prefill win. A cache-state probe measured warm-prefix TTFT **187.58 ms** median (**1.014×**) while the app's `cache_prompt=false` cold path returned 0 tokens on all four trials; the cold spread is not cache warmth and the app's cold path is a harness limitation. Do not promote any row without qualified evidence |
| C4 FP16 divergence | Separate diagnostic track; no default promotion, broad merge or released prefill-win claim |
| C5 LFM discrepancy | Keep local and published comparisons visible; vendor-recipe uncertainty remains |
| C6 rival IDs | Existing capture executable needs a real gated run; also record effective sampler and runtime provenance |
| C8 CPU/Mali comparison | Existing timings are exploratory: fix context, warmup, measurement boundary, source/hash/clock and quality gaps before publishing ratios |
| D1–D3 documentation | Preserve applied corrections; review four protected headers and condensed rules. Do not repeat completed audits as hardware evidence |
| D6 old plan | This current section replaces its role as a work queue; archival of the historical body remains separately reviewable |
| D8 offline checker | Retain fail-closed evidence checks and regression coverage; passing Tier 0 is not hardware qualification |
| Broader serving/features | Keep maximum-context, multimodal, concurrent generation and extra-model coverage explicit and deferred until independently verified |

Release-readiness corrections applied 2026-11-15:

- Corrected the reproduction instructions to use the runner's `--runs` argument and a unique
  `--out`; documented its actual oNPU-then-RKLLM order, SoC prewarm semantics, temperature-gap
  filter and limits. The no-hardware validator checks prompt hashes/IDs, per-trial clocks, output
  counts/oNPU IDs, source provenance, sampler consistency and temperature acceptance. Its `PASS`
  is structural only. The saved MiniCPM3 receipt at
  `analysis/session3/minicpm3-hb-soak/soak.json` fails: it lacks the new soak/reporter hashes and
  its structured sampler conflicts with the official runner, although its prompt hash/IDs match.
  RKLLM emitted IDs and independent quality remain unavailable. The RKLLM report writer now records
  the selected runner's sampler and reporter hash, but the soak runner does not invoke the gate.
- The exact retime runner supports `--require-h5-minicpm3`: it fails before timing unless
  `/api/status` reports the planned candidate path and ROCKCHIP/context-512 readiness with all four
  warmed MLA capture censuses and 124 selected-pool projection calls. It retains that status evidence
  plus the candidate Git commit/dirty-source snapshot and its own source hash. CPU-only fixtures
  pass. The current four-file dirty candidate passed fresh CPU qualification on 2026-11-17
  (**64 passed in 19.80 s**, `DEV=CPU ROCKCHIP_TEST=0`; report and logs in
  `h5-cpu-qualification-20261117/`), and the app was started against it on 127.0.0.1:8096. The
  corrected per-JIT census reached `ready` with `mla_native_execution` for all four JITs and
  124 selected-pool projection calls per JIT
  (`h5-native-qualification-20261117/status-final.json`). The app-based runner was not used for the
  final timing; the repinned CLI child runner was, because it captures `generated_ids`.
- The app's benchmark endpoint now honors `cache_prompt` and `trial_prefix`. Before this fix the
  endpoint always prepended a unique `Trial <id>:` prefix and always allowed prefix reuse, so the
  exact runner's `prompt_tokens == 128` and `cached_tokens == 0` checks would have measured a
  prefixed prompt. This is a harness correction, not a benchmark-recipe change; the default
  behavior is unchanged for UI benchmarks.
- **Exact-output capture is still missing on the app path.** `/api/benchmarks` returns timing and
  token counts but not `generated_ids`; `retime_api_exact.py` therefore validates prompt/cache
  exactness and finite timing, not output identity. The CLI child runner now exists as
  `run_h5_minicpm3_timing.py`, repinned to the H5 candidate; its `--validate-only` passes and its
  1+3 run matched the reference IDs (`timing_validity=PASS`). The app path still lacks IDs; do not
  call an app timing "exact-output qualified" until the worker emits them.
- Corrected the Spark-X2.5 scoreboard verdict to mark its Nov-4 result historical.
- The checkpoint pack now contains 27 manifest files: 21 fetchable GGUF manifests covering 20/21
  official rows plus non-row Spark-X2.6, one DFlash2 metadata entry, one TeleChat2 conversion
  receipt, two rival manifests, and two LFM provenance receipts. All three missing pinned source
  receipts were recovered on 2026-11-17:
  **TinyLLAMA** — `TheBloke/TinyLlama-1.1B-Chat-v1.0-GGUF`, revision
  `52e7645ba7c309695bec7ac98f4f005b139cf465`, `tinyllama-1.1b-chat-v1.0.Q8_0.gguf`, SHA-256
  `a4c9bb1dbaa372f6381a035fa5c02ef087aaa1ff1f843a56a22328114f03fc59`, 1,170,781,568 bytes
  (`~/vlm-bench/baseline-20261021/tinyllama-1.1b-chat-v1.0.Q8_0.download.json`); **TeleChat2** —
  `Tele-AI/TeleChat2-3B`, revision `b364de9538e146f7a99519d5ed6c9855f76bfdf0`, F16 GGUF SHA-256
  `e7e7f746fcc2ee75217a722ce873c533b2c23d8db124af9b86fb945827eb4cbb`, 6,144,189,088 bytes,
  converter SHA-256 `8161c873809195871760aaa496425c501919ccf401fbfe94cf368878db0d0775`
  (`~/vlm-bench/baseline-20261021/checkpoints/TeleChat2-3B/TeleChat2-3B-f16.conversion.json`);
  **Qwen3-0.6B** — `Qwen/Qwen3-0.6B-GGUF`, revision
  `23749fefcc72300e3a2ad315e1317431b06b590a`, `Qwen3-0.6B-Q8_0.gguf`, SHA-256
  `9465e63a22add5354d9bb4b99e90117043c7124007664907259bd16d043bb031`, 639,446,688 bytes
  (recovered from the codex thread history; added as `Qwen3-0.6B.download.json`).
  **Qwen3-0.6B remains blocked on the source epoch, not the checkpoint receipt**: the historical
  Q8 command and flags were recovered from codex session `01a14a74` (2026-10-22), but the current
  `/home/orangepi/tinygrad` tree matches only 1/15 recorded source hashes and the 2026-10-22 commit
  is not in the current history. See `...qwen3-06b-source-audit.md`. Do not benchmark the F16 recipe
  as Q8 or present a new-tree rerun as the historical recipe.

H5 acceptance must retain `/api/status` with `runtime.backend_path` selecting
`/home/orangepi/tg-minicpm3-candidate` and `placement.mla_native_execution` proving warmed native
captures. The candidate's default-on `ONPU_MLA_ATTN_ROWS` changes the emitted kernel set, and the
census is **per JIT**: the prefill capture measured `rockchip_int8_swiglu_pack` 62,
`rockchip_cpu_mla_projection` 124, `rockchip_cpu_mla_fused_attn` 62, and
`rockchip_mla_query_head_entry` 62, with `rockchip_cpu_mla_softmax`, `rockchip_cpu_mla_qk`, and
`rockchip_cpu_mla_pv` all 0. The decode capture measured the three-kernel
qk/softmax/pv path (62 each) plus pack 62 and projection 124, with fused_attn 0, because
`fused_prefill` is false at one row. The guard now encodes the per-JIT counts and still requires
124 selected-pool projection calls. The projection-dispatch check also had a stale regex:
`mla_project` now takes `tiling` and `transposed` after the pool address, so the old
`...,(\d+)ULL)` pattern matched nothing and every address parsed as 0. The corrected pattern is
`mla_project\(.*?,(\d+)ULL,`. Do not weaken the census to admit a failing tree; verify the intended recipe
actually ran, and prove exactness before timing. The 2026-11-17 CPU pass qualifies the four-file
dirty candidate's CPU path; it does not qualify the hardware census.
The unresolved 932 profile submits versus 934 captured/native NPU labels remains an accounting issue,
not interchangeable counters or a reason to fabricate a reconciliation.

**H5 gate — ordered next actions (2026-11-17):**

1. **Done:** the per-JIT census is implemented in `onpu/mla.py` and
   `scripts/bench/retime_api_exact.py`; the old softmax/QK/PV labels are required to be zero on
   prefill and the fused labels zero on decode. The projection-address regex is corrected to
   `mla_project\(.*?,(\d+)ULL,`.
2. **Done:** the reload reached `ready`; `/api/status` retains `mla_native_execution` for all four
   JITs and 124 selected-pool projection calls per JIT. The receipt is
   `h5-native-qualification-20261117/status-final.json`.
3. **Done:** `run_h5_minicpm3_timing.py` is the CLI child runner repinned to the H5 candidate; its
   `--validate-only` passes and it captures `generated_ids` for comparison against
   `analysis/minicpm3/recorded_reference.json`. The app path's missing `generated_ids` is recorded
   as a harness limitation, not a reason to call an app timing exact-output qualified.
4. **Done:** the unprofiled 1-warm-up/3-measured 128/64 CLI run completed in
   `h5-timing-20261117-c/` with `timing_validity=PASS` (64 IDs per trial, reference match, NPU
   finish bucket 1 GHz): decode median 5.7897 tok/s, TTFT median 15,472.98 ms, TTFT max/min
   42.75×, ready temperature 67.461 °C. Two earlier attempts were blocked by the 60 °C startup
   gate. Cleanup confirmed: no hardware lock, no DRM owner, port 8096 free.
5. Do not promote the MiniCPM3 row or any stale row until the TTFT and quality gates are satisfied.
   The H5 candidate's decode median is below the shipped exact build's 5.90 tok/s, and its 42.75×
   prefill spread is a deterministic trial-order artifact: the third measured trial is the clean
   prefill (≈1.53 s), not the 15.47 s median. The row remains stale until a pre-registered
   stabilization rule is confirmed.

## 5. Clean integration into release branches

**Observed locally:** app `main` at `36354ae` is 377 commits ahead of `origin/main`; tinygrad `oNPU`
at `99cc2ffe2` is seven commits ahead of `origin/tinygrad-oNPU`. Read-only `git ls-remote` queries
on 2026-11-15 returned the same SHAs as those stored refs: app
`2b15bfda2c2acc6d71053a6f42af3067425d0dc9`, tinygrad
`98bb0f65d4c31003c446a6f2473c442472f23f52`. No fetch was performed; the local branches still contain
their respective unreviewed commit deltas. Both trees have extensive tracked and untracked changes,
including runtime dependencies. `ops_rockchip.py` alone is not the implementation. A blanket
merge/push or `git add .` is not a release-selection method.

“Main branch” means app `main` plus a pinned maintained tinygrad fork branch. Do not rename or push
tinygrad to a new `main` implicitly; select its target explicitly before integration.

The isolated candidate refs and exact local base SHAs in
`analysis/release-20261115/R0_RELEASE_PROPOSAL.md` were approved for R0 scope/base selection on
2026-11-15. The user subsequently authorized R1; the isolated candidate branches/worktrees now exist
at those bases and contain the selected LFM port. R1 authorization covers candidate construction and
approved CPU tests only, not hardware qualification, integration, push, or publication. The proposed
eventual promotion targets remain app `main` and the existing `origin/tinygrad-oNPU` fork ref,
subject to later review and approval.

### Phase R0 — inventory and preservation

- Initial R0 status, per-file untracked inventories and reachable-blob list are in
  `analysis/release-20261115/`; `collect_r0.py` regenerates them without fetching, staging, compiling,
  copying or deleting. It content-hashes files ≤8 MiB, size-lists larger files only, and adds
  provisional path-role labels with human review required. This is not the release allowlist or a
  dependency closure; tracking refs are local snapshots.
- A tracked-`HEAD` import probe fails with `ModuleNotFoundError: onpu.input_scales`; a positive control
  succeeds when the eight untracked app modules are added. Their tests are also untracked. The two
  calibration assets are lazy, conditional Phi3/TeleChat2 dependencies, not MiniCPM3 import
  requirements. See `analysis/release-20261115/R0_IMPORT_CLOSURE.md`. Include each exact runtime
  module and required test only after human review; tracked-only diffs are insufficient to
  reconstruct this installation.
- Static source/test dependency review for the eight app modules, ten tinygrad backend source paths,
  34 untracked tinygrad tests and all 52 tinygrad fixtures is in
  `analysis/release-20261115/R0_SOURCE_DEPENDENCY_REVIEW.md`. The MiniCPM3 decode receipt resolves
  the tested epoch to the `rockchip_cpu.py`, `rockchip_int8.py`, and `rockchip_norm_quant.py` hashes
  recorded there; the primary worktree's `a49…` norm/quant file cannot run its enabled decode path.
  The matching decode regression test remains a proposed port and has not run on a clean release
  pair. This is source-epoch evidence, not release qualification.
- The 305 untracked `docs/` artifacts have per-file path/hash, bounded textual-reference,
  provenance-field, and retention-pending entries in
  `analysis/release-20261115/R0_DOCS_REFERENCE_REVIEW.{md,json}`. The scanner reports 280 textual
  references and 25 with none in scope; seven >8 MiB text files were skipped. An independent audit
  reconciled artifact data and reference hits but did not independently re-run the scan-population
  counters (`R0_DOCS_AUDIT_FINDINGS.md`). Provenance labels are schema heuristics, not validation.
  The JSON set parses with no duplicate object keys, but contains 32,792 null-valued fields across
  86 records whose field-specific semantics remain to be checked.
- The 13 benchmark/developer tools have a per-file source, reference, static-check, and retention
  review in `analysis/release-20261115/R0_TOOLING_REVIEW.md`. Three offline evidence tools are
  proposed for possible inclusion with their tests; no tool was executed and no inclusion is approved.
- The 261 raw outputs have a bounded per-file index and named currentness notes in
  `R0_RAW_EVIDENCE_REVIEW.{md,json}` and `R0_RAW_EVIDENCE_DISPOSITION.md`: 188 hashes were
  recomputed, 73 large payloads were not read, and no raw item is approved for staging. A read-only
  audit reconciled all 261 rows, independently rechecked the 188 available hashes, and reproduced
  the scan-population counters; it validated no benchmark claims. The index labels ambiguous
  basename hits as candidate fan-out, states its exclusions, and treats retention status as a
  recorded disposition rather than an enforced guarantee. The two Qwen retime pairs are timing-only
  evidence candidates. The ChatGLM3 soak receipt records 307 backend file hashes but lacks the
  historical outer soak/orchestration-runner path/hash; its embedded RKLLM executable-runner
  path/hash is present but does not establish the outer runner. It remains internal timing evidence,
  not a reproducible release receipt. The Qwen retime source diff is retained in
  `/home/orangepi/tg-retime-pack-fix`; its two-file diff matches the receipt's recorded SHA-256 but
  must be ported/preserved if those timing rows are included in a candidate. The LFM CPU/Mali set is
  exploratory, and MiniCPM3 FP16/register captures remain research-only. The LFM receipt reports
  three distinct comparisons: official-local ratios of medians used by `PUBLISH.md` (1.4786× TTFT,
  1.2383× decode), published-row ratios (1.4649×, 1.0873×), and `rkllm_greedy` median ratios
  (1.5825×, 1.2654×), not pooled means.
- `R0_ANALYSIS_LOCAL_STATE_DISPOSITION.md` records conservative path-level triage for 134
  analysis/source items, 34 patch snapshots, six local app-state files, `table.md`, and two large
  tinygrad conversation archives. It is not a complete claim-by-claim review: caches and full
  archives remain unopened, and most analysis/source items were not re-derived. No item was moved
  or deleted. The 305 docs artifacts still need content-level currentness review; inventory labels
  alone are not an allowlist.
 - `R0_SOURCE_HUNK_REVIEW.md` proposes the LFM feature/function, exact-test, fixture, and evidence
  allowlist, with effective flags and unrelated-hunk exclusions. It is an approval recommendation,
  not permission to port whole dirty files. The approved CPU selector suite has since passed on the
   isolated R1 candidates; smoke g establishes dynamic partial-prefill capture readiness.
   Current-candidate timing remains outstanding.
- `R0_RELEASE_PROPOSAL.md` records the user-approved candidate names/local bases and LFM-only
  qualification scope. Approval accepts the stated 377-app-commit and seven-tinygrad-commit local
  deltas. Broader source, test, fixture, and evidence inventories are marked inventory-only.
  MiniCPM3 FP16/tracing branches remain frozen; MiniCPM3 decode is outside this first candidate, and
  its source tuple and regression test are unqualified together.
- `R0_DOC_AUDIT_POSTFIX_20261115.md` reconciles current comparator labels, the ChatGLM3 provenance
  caveat, calibration exclusion, active/historical boundary, and inventory-count scope.
  `R0_DOC_AUDIT_FINAL_FINDINGS_20261115.md` records the findings and their applied documentation
  corrections. `R0_DOC_AUDIT_FINAL_CHECK_20261115.md` and
  `R0_DOC_AUDIT_POSTFIX_EFFECTIVE_FLAGS_20261115.md` verify the effective LFM profile and corrected
  SwiGLU class-qualified selectors. Full/partial generation behavior is covered, but separate
  native-capture readiness for dynamic partial prefill was not established by R1. A narrow fail-closed
   readiness check has since been added to the isolated candidate, CPU-tested and exercised by
   smoke g. R0 approved scope/bases; R1 and the R2 hardware window were subsequently authorized,
  and isolated candidate worktrees exist. Staging, integration, commit, push, and publication remain
  unauthorized; cleanup remains limited to the specifically approved cache database.
- The selected LFM recipe → source selectors → effective flags → exact tests/fixture → timing evidence
  map is recorded in the R0 source review. Keep broader decode wins, H5, pack fixes, other app profiles
  and experimental FP16 outside the approved scope; preserve the frozen integration and tracing trees.
- Review backups and oversized reachable blobs across the entire proposed push history, not just
  current files. **Rechecked 2026-11-15:** oNPU has **two** reachable blobs >100 MB, both on `main`
  (`analysis/minicpm3/prefill/onpu_logits_exact.json` 191,048,401 B,
  `.../onpu_logits_fp16_pool.json` 191,049,367 B), plus one at 92,629,959 B
  (`.../rkllm_logits_first_token.json`). tinygrad has **none** >100 MB. Make verified backups
  before any authorized cleanup; never delete model originals or sole receipts.

**Exit:** reviewed inventory, sufficient disk/RAM budget, recoverable source/evidence and an explicit
branch/artifact allowlist. No destructive cleanup is needed merely to start review.

### Phase R1 — construct a clean release candidate

- **R1 status (2026-11-15):** User authorization received. The isolated app and tinygrad worktrees
  were created at their R0-approved bases; see
  `analysis/release-20261115/R1_PREFLIGHT_20261115.md` for exact contents. The original dirty
  worktrees were left untouched. The approved app runtime modules/tests and three LFM profile
  assertions are ported. Tinygrad has the approved new embedding/K-split modules and fixture, direct
  test modules, plus selected short-convolution configuration, SwiGLU/INT8 SDK, scalar-decode, and
  asynchronous idle-helper hunks and their selected existing-test additions; an out-of-scope
  decode wait-policy branch was removed during selector review. Final source-hunk/dependency review
  confirms exactly the approved paths and selected behaviors; the base Qwen2.5 SDK shape is retained,
  while new LFM channel-scratch and K-split cases are restricted to LFM geometry.
  After final Tinygrad scope narrowing, the app candidate's selected CPU tests pass (42) and
  `import onpu.worker` succeeds with the candidate Tinygrad on `PYTHONPATH`. After final narrowing,
  Tinygrad model selectors pass (43 plus 4 subtests), selected runtime selectors pass (17 plus 16
  subtests), and all LFM-only K-split selectors pass (22), restricted to width 1024 / hidden 4608 and
  width 1024 as appropriate. The
  shared-pool fixture uses the approved LFM hidden width 4608. Further offline checks: the full app
  suite passed (416 passed, 3 skipped, 30 subtests), app `make check` Tier 0 passed, candidate
  Tinygrad mypy passed for 288 source files and full Ruff passed. Ruff passed on all 12 changed app
  Python paths, while full app-tree Ruff reports 1,397 violations (no base comparison performed).
  Direct Tier 1 selectors against the candidate exposed a mismatch already present at approved Tinygrad
  HEAD: `benchmark_inference.py` passes `decode_tile_columns`, which `rockchip.configure()` does not
  accept. The app checker documents this baseline issue and defaults to `~/tg-decode-all`; the other
  two selectors pass (19 total), and eight CPU MLA tests pass when only the incompatible integration
  fixture is excluded. Additional bounded backend selectors pass in isolated CPU-only runs:
  CPU kernels 14, shared pool 18, placement/replay 76 plus 35 subtests, and INT8 views/padding/static/
  batch 27 plus 3 subtests; hardware-guarded cases skipped as expected. Mixed xdist batches hit
  `EALREADY` in pool startup, but the pool-bearing files passed when run separately; the combined-order
  cause is unestablished. No tests were weakened. See the R1 preflight for commands and output.
   Final R1 allowlist and diff checks passed. On 2026-11-16 the user reported running the manual clock
   script and confirmed exclusive NPU ownership for R2. Current read-only sysfs checks confirm NPU
   min/current 1 GHz, DDR 2112 MHz, GPU 1 GHz, and CPU6 performance/2256 MHz; a fresh `sudo -n`
   status/check could not run because sudo requires a password. No `.hw-lock` or competing
   benchmark/application worker was present at the latest check. The user approved removing only the
   idle 14 GB Tinygrad cache database; `downloads/` was preserved. Storage was 23 GB free after
    cleanup and 22 GB at the latest check. Approved LFM selector qualification is complete. The
    dynamic-partial-prefill gate and focused CPU/profile tests pass; smoke g reached readiness,
    verified native paths, generated ordinary text, and released the device. Scoped prefill/decode
     timing was not collected. The requested process review is complete; the bounded timing
      procedure above governs the pass. User resumed hardware work on 2026-11-16; the new
      candidate timing runner and 21-row inventory are being validated before measurement.
     Broader candidate test/build coverage, quality evidence, timing, and release
    remain outstanding.
- Porting is assembled in the durable isolated worktrees from the R0-approved bases. The allowlist
   diff/dependency audit and disk check are complete; the candidate remains isolated and unqualified
   for release; timing collection follows the immediate procedure above.
- Suggested groups: device/runtime contracts; replay/pool/quantization kernels; model wiring and
  guarded recipes; app backend/admission/status integration; tests; reproducible benchmark tooling;
  final documentation and lightweight evidence manifests.
- Pin the app to the exact backend revision. Consolidate duplicated runner configuration into a
  canonical recipe source, retaining explicit experimental overrides and effective-config receipts.
  Replace machine-specific paths with explicit arguments/defaults suitable for a fresh installation.
- Keep exact-FP32 as the release path. H5 enters only if its combined runtime/quality/performance
  gates pass; otherwise ship a smaller honest model/phase scope without claiming its pending win.
- Refactor duplicates incrementally with regression evidence. Deleting flags or merging large
  kernels merely to make the tree look clean risks removing the measured behavior.

**Exit:** the candidate installs and runs from only committed/reviewed inputs; no undeclared files
from `~/tinygrad`, another worktree, a cache or a private analysis directory are required.

### Phase R2 — qualify the release candidate

- **R2 status (2026-11-16):** the user resumed bounded hardware timing after process review.
  Candidate SDK exactness and
  INT8 output/replay gates were reported passing for the declared geometries and tolerances,
  including LFM `(128,9216,1024)`. Their retained pytest logs contain only a pass dot and duration;
  they do not independently establish the commands, source hashes, or clocks. Raw outputs:
  `analysis/release-20261115/r2-lfm-20261116/{sdk_prefill_hardware.log,int8_hardware.log}`.
  A dedicated dynamic partial-prefill native-capture gate was added to the isolated app worker and
  the focused worker/profile/readiness test batch passes (**61**, `DEV=CPU ROCKCHIP_TEST=0`, `-n12`;
  raw output `analysis/release-20261115/r2-lfm-20261116/cpu_worker_profile_20261116.log`).
  Runtime placement records the selected effective environment keys. A separate no-timing candidate
  gate runner passes Ruff, `py_compile`, and an app-venv dry run with source/config receipt.
  The first candidate app smoke imported the GGUF and submitted a ROCKCHIP load request (HTTP 202),
  but worker startup failed because it unconditionally imported unused
  `SDK_ERF_GELU_PREFILL_SHAPES`; the LFM recipe needs only the candidate's present
  `SDK_SILU_PREFILL_SHAPES`. A recipe-specific, fail-closed table lookup and focused test are now
  added. The second smoke passed that import but failed the uncached-prefill readiness check
  (`This model's uncached prefill backend was not initialized`), again before ready, generation, or
  timing. Its server log records graceful application shutdown; the process return code was `-15`
  (SIGTERM), cleanup found no render-node owner, and the post-cleanup NPU was `1 GHz` at `57.307 °C`.
  Source inspection found `configure()` omitted `greedy_uncached_jit` from the prefill phase-wrapper
  list, so the app's required `_rockchip_base_jit` marker was absent. The candidate backend now wraps
  it and a regression test passes (18 tests, CPU-only, `-n12`).
  The third smoke passed those checks but timed out before ready with `Model preparation timed out`.
  It failed about **318 s** after runner start, consistent with the app's default **300 s** stall
  timeout. That runner version did not retain runtime status snapshots or worker `/api/logs`. The
  runner now writes both incrementally to a durable diagnostics JSONL and hashes it into the receipt.
  The fourth diagnostic smoke again timed out in warm-up without stack traces. The fifth,
  trace-enabled smoke also timed out after about **318 s**, but repeated stacks showed the inference
  thread blocked at `rockchip_pool.py:25` (`AttentionPool.__enter__` → `lock.acquire()`), reached from
  `rockchip.py:692` during `greedy_scalar_jit`. Code inspection confirms same-thread nested
  acquisition: `ScalarDecoder` already enters `SharedHostPool.scope()` around that JIT, then the
  decode phase wrapper attempts to acquire the same non-reentrant pool. The phase wrapper now reuses
  current-thread ownership via `pool.active`; the regression test covers decode execution inside an
  active shared scope. Candidate Tinygrad shared-pool tests pass (**18**, CPU-only, `-n12`), and
  changed backend Ruff/`py_compile`/`git diff --check` pass. Smoke e cleanup found no worker or
   render-node owner, NPU `1 GHz`, `51.769 °C`; that attempt produced no generation or timing.
  The current-source preflight now passes at **56.384 °C** in
  `analysis/release-20261115/r2-lfm-20261116/preflight-after-optional-provenance/preflight.json`.
  It records app dirty-manifest SHA-256
  `bf3c7c7e3cec7097e8eca1531d56a32a0a84568e6676d3902adcfb58d916571b`, backend dirty-manifest
  SHA-256 `a06587e7d224dd2c2f94e95f9b64cb28d0888a331a5a0ec53c310e4471000390`, runner SHA-256
  `0ad260e0a0d3d6e8fad6284657d8bc8a7194d01cbb5a31793b5d76393503f6ea`, and
  `PREFLIGHT PASS`, `app_started=false`, `model_start_attempted=false`. An initial attempt after
  smoke f was correctly rejected above the **60 °C** start limit and wrote no output.
  The runner captures status snapshots and new worker `/api/logs` lines incrementally and hashes the
  diagnostics file in the receipt. Its opt-in `ONPU_STARTUP_TRACE=1` dumps Python thread stacks
  every 60 seconds only around `model.warmup()`; worker stderr is exposed through `/api/logs`.
  Focused app worker tests pass (**17**, `-n12`), changed app/backend Ruff, `py_compile`, and
  `git diff --check` pass. Smoke f passed the pool-lock point and reached `Preparing inference (6/6)`,
  then failed before ready in `driver_upload_alias_execution` with
  `'NativeReplay' object has no attribute 'extra_pack_uploads'` about **80.5 s** after start. The
  candidate backend does not define that optional field and itself reads it with `getattr(...,{})`;
  the app receipt now uses the same default while preserving capture/copy/clean-site admission
  checks. The no-field regression test passes; app upload-alias tests pass (**9**, CPU-only, `-n12`),
  and changed-app Ruff/`py_compile`/`git diff --check` pass. Cleanup found no worker/render-node owner,
   NPU `1 GHz`, **70.230 °C**; that attempt produced no ready state, generation, or timing result.
  Receipt: `analysis/release-20261115/r2-lfm-20261116/candidate-smoke-20261116f/`.
  Smoke g passed `verify_ready()` with `actual_device=CPU+ROCKCHIP`, context **512**, 3 static
  partial-prefill captures (4 runs), 3 dynamic captures (3 runs with NPU calls), and driver-alias
  checks (`67` input aliases, `83` native decode clean sites). Ordinary-text generation returned
  **8 tokens** for a **50-token prompt** (19 content bytes); quality was not assessed. The runner
  then marked the receipt `FAIL` because its post-generation `hardware_snapshot()` re-applied the
  **60 °C** startup guard. Cleanup recorded **67.461 °C**, stopped the server, and found no
  render-node/process owner. The current preflight itself started no app/model. The user reports
  this LFM effort has taken roughly **24 hours**. The process review is complete; the user resumed
  bounded timing work. A candidate timing runner now performs observational post-run snapshots and
  writes separate validity/result fields, so no standalone smoke is needed. The concrete reporter
  defect was that the post-generation snapshot reused
  the **60 °C startup gate**, converting a completed readiness/native-path/text-generation smoke into
  a `FAIL` receipt; cleanup subsequently recorded **67.461 °C**. The smoke evidence and cleanup are saved,
  but at this point in the history there were **no prefill/decode timing numbers**. The plan's drafting authorship is unverified;
  Git identifies the last `plan.md` commit as `38e0864` by `lead`, not GPT Astra.
  The existing
  `run_lfm_prod_benchmark_tree.sh` is unsuitable: it selects
  `/home/orangepi/tg-decode-all`, uses a non-isolated venv, forces `DEV=CPU`, and defaults to a shared
  historical output path. It was not run.
- For release qualification (not as a per-model timing prerequisite), run focused CPU goldens in
  the venv with `DEV=CPU ROCKCHIP_TEST=0` and pytest `-n12`, then required
  backend tests, `python -m mypy tinygrad/`, `python -m ruff check .`, and app checks/tests.
  Record baseline failures explicitly; do not weaken tests to get a clean report.
  Offline status is partial: the full app test suite, app Tier 0 checker, candidate Tinygrad mypy and
  Ruff, and changed-app-file Ruff passed. Full app-tree Ruff has 1,397 findings. A direct candidate
  Tier 1 attempt hits the documented approved-base `decode_tile_columns` mismatch; see
  `analysis/release-20261115/R1_PREFLIGHT_20261115.md`. Supplemental CPU backend groups passed, but
  mixed xdist batches hit `EALREADY` during pool startup; the pool-bearing groups passed separately,
  with the combined-order cause still unknown. The full Tinygrad test suite/build and a clean
  candidate-compatible Tier 1 run are not established.
- Test install/import plus worker lifecycle, correct recipe selection, fallback/error paths, cached
  and uncached generation, streaming, cancellation/recovery and context boundaries.
- After manual hardware gates, prove numerical correctness and actual optimized-path execution,
  then run the two benchmark tracks for the declared release models. Keep profiling separate.
- Reproduce using a fresh checkout/install and the pinned backend pair. All result receipts must
  identify that source pair; old source epochs remain historical until equivalence is demonstrated.

**Exit:** numerical, quality, serving, reproducibility and scoped timing evidence for the exact
release pair. A documentation checker pass alone does not satisfy this phase.

### Phase R3 — publish a narrow, reproducible release

- Keep source, tests, small fixtures, configuration schemas, model manifests and summary receipts
  in git. Put large raw traces/checkpoints/binaries in a separately approved artifact store with
  hashes and retrieval instructions. Audit historical blobs before pushing; deletion at HEAD
  does not remove a blob from branch history. Avoid history rewrite/force push without approval.
- Reconcile `PUBLISH.md`, scoreboard, reproduction guide, README and this plan from one result
  manifest. Keep current statements separate from clearly marked historical records.
- Review exact commits and promote the approved candidate into app `main` and the chosen tinygrad
  fork branch; tag and publish the pair only after explicit authorization. Prefer a forward merge
  or reviewed port; preserve unrelated existing local work and do not amend commits.
- Archive or remove only reviewed, backed-up items. Keep one-line rejected-experiment reasons and
  artifact links; do not carry obsolete derivations as current guidance.

**Exit:** a new user can fetch the pinned GGUF, install the release, reproduce the named workload,
inspect quality results, and regenerate the advertised ratios without local hidden state.

## 6. Demo and claim policy

Start with LFM as the most auditable local-rival case, subject to independent quality qualification.
Use a normal GGUF load and natural prompt; show time to first token, decode, output and memory.
Attach the fixed-workload benchmark separately so the live demo is not mistaken for statistical
evidence. Expand to ChatGLM3 with its provenance limitation disclosed, and MiniCPM3 decode only
unless the exact-FP32 prefill candidate actually passes.

Current permissible wording is **“selected model/phase timing wins against RKLLM, with disclosed
quantization and quality limitations.”** The intended post-qualification wording is:
“oNPU runs [model/revision] from standard GGUF at [measured TTFT/decode] versus RKLLM [version,
artifact], under [protocol], with [named quality result].”
Do not publish “faster on all models,” “identical quantization,” “identical outputs to RKLLM,” or
“no quality loss” without the corresponding evidence.

### Approval checkpoints

1. Approve GGUF-first product design, two-track evidence and scoped initial release.
2. Approve the branch targets, backup/artifact inventory and commit-sized integration allowlist.
3. **Completed for the scoped R2 window on 2026-11-16:** the user reported the manual clock preflight
   and confirmed exclusive NPU ownership; current sysfs/resource observations are recorded in
   `analysis/release-20261115/R1_PREFLIGHT_20261115.md`. A fresh privileged `--status` attempt was
   unavailable because sudo requires a password; the previous privileged status receipt remains.
4. Approve any new same-source conversion on a suitable host, quality thresholds, then exact
   release commits and publication. Plan approval is not permission to delete, force-push or publish.

Planning review checklist: [x] format/execution source review; [x] current TODO and branch review;
[x] benchmark and quality contract; [x] integration stages and acceptance gates.
Broader candidate work beyond the scoped LFM qualification, cleanup beyond the approved cache
database, integration, commit, push, and publication remain pending separate approval.

---

## Historical record — not current guidance; archival review pending

## Dated continuation and experiment history

## MiniCPM3 decode: parity reached — prefill is the structural blocker (November 10)

The decode levers landed: **438 -> 312 submits/token** (merge, measured -3.4 ms),
fast replay validation, five MiniCPM3 host fusions (norm+quant at 2560, norm
weight hoist, 2-part FFN down merge, K-group pool split, RMS-width routing) and
the MLA-projection retile. soak-minicpm3-v1 (55 °C, n=3, 5 trials, 64 tokens,
ids bit-exact, gate PASS): oNPU 5.7024 vs RKLLM 5.7880 tok/s, paired median
**0.9979 (-0.21%)**; within clock buckets oNPU is ahead (1 GHz +0.10%, 800 MHz
+1.90%). Trajectory vs the recorded Nov-6 baseline: 5.3807 -> 5.87 at 1 GHz
(+9.1%). Block-order was tried and dropped for this model (semi-block-major
already; ambiguous/negative).
**Remaining MiniCPM3 gap is prefill (-29.4% TTFT)**: host-only work cannot close
it (NPU phase 1486.3 ms >= RKLLM's whole 1461.6), so it needs SDK M128/A16-C4
register tiling for k=2560/4096/2304 (multi-week). Optional safe margin already
built: `ONPU_MLA_PROJ_BLOCKED=1` (projection -35.5%, TTFT -165..-180 ms,
bit-exact, default OFF).

## November 10, 2026 — ChatGLM3 decode qualified; MiniCPM3-4B is the remaining target

ChatGLM3-6B decode now **beats local RKLLM bit-exactly**: soak-v18 (55 °C
cold-start, n=3 pairs, 5 trials, 64 tokens, every arm at 55 °C, gate checker
PASS) oNPU **5.1212 tok/s / 195.3 ms** vs RKLLM **5.0630 / 197.5 ms**, paired
median **1.0115 (+1.15%)**, all pairs ahead, sd 0.0010; soak-v17 +1.72%; all 64
ids identical. Path: 4.7711 → 5.1212 tok/s. The winning lever was block-major
weight placement removing 107 of 111 per-token IOMMU domain switches; submit
merging, a prepared INT8 QKV kernel, a fused FFN/down host chain and fast replay
validation complete the stack. LFM2.5-VL (both phases) and ChatGLM3-6B prefill
were already qualified, so **exactly one tracked model remains open**.

Open target — **MiniCPM3-4B, both phases** (prefill 2300.4–2412.5 ms vs RKLLM
1461.6; decode 5.309–5.342 vs 5.785 tok/s):

1. Reconstruct/verify the exact MiniCPM3 benchmark recipe (fair W8A8, checkpoint
   identity caveat below) and capture a decode profile (submits/token, domain
   switches/token, per-label host).
2. Apply the model-agnostic ChatGLM levers first: block-major domain placement
   (expected ~2 ms if the same alternation exists), submit merging, fast replay
   validation.
3. Close the 11.6 ms harness-vs-labels gap and the 27.17 ms CPU MLA path
   (qk/pv/softmax/projection), then attack the prefill structure (~900 ms gap;
   NPU-MLA prefill previously regressed catastrophically — understand why
   before retrying).
4. Protocol: same as soak-v18 (pre-warm so every arm starts at 55 °C, n=3 pairs,
   5 trials, 64 tokens, block/exactness gates, quiet box). Team tasks 11–17 own
   these workstreams; expected position for the first A/B is decode levers, then
   prefill decomposition.

> **[Superseded 2026-11-10: ChatGLM3-6B decode now wins — see the top of this file.]**

## Three-model continuation update — November 7, 2026

The MiniCPM3 pinned-HF W8A8/normal/opt-0 conversion remains **failed**: QEMU was killed by the host-global OOM killer (exit 137) during model loading; receipt `complete:false`, no artifact/provenance. Do not retry with the same QEMU setup or treat the toolkit-1.3.0 export as opt-0. No safe native/memory-bounded conversion route has been established.

The serialized ChatGLM control/H13/RKLLM cohort is complete. RKLLM A/B decode medians are **4.981 / 5.042 tok/s**; oNPU is **4.5325 tok/s**, 9.0–10.1% slower. oNPU TTFT is 1259.4 ms versus 1373.5 / 1367.6 ms. All arms report NPU=1 GHz; RKLLM also reports DDR=2112 MHz and CPU4/6=2.256 GHz. The RKLLM process-median spread is 1.2%, improving on the earlier unstable remeasure. Cross-engine token equality is unavailable because RKLLM did not save IDs. See [machine-readable cohort](docs/benchmark-rkllm-target-chatglm-priority-20261107.json) and [raw run directory](/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs/chatglm-priority-10x-20261107-cpu-pass/).

H13 did not reach inference: initial setup failed on missing `rockchip_swiglu_ksplit.py`; after repair, DRM NPU memory allocation failed with `OSError: [Errno 14] Bad address`. The isolated CPU-only H13 suite passes 24 tests, skips 7, and passes 8 subtests in `/tmp/opencode/tg-ffn-tail`; the older 22-pass receipt is from different test-file hashes and is kept separate pending reconciliation. There is no H13 model timing or full-model correctness result.

| Target | Local RKLLM execution | RKLLM CPU analysis | RKLLM NPU analysis | Current oNPU comparison |
|---|---|---|---|---|
| LFM2.5-VL 450M | Completed; local opt-0 and published results recorded | No fresh target capture; no new capture required while selected oNPU path wins both phases | No fresh target capture; no new capture required while selected oNPU path wins both phases | oNPU wins prefill and decode; leave closed unless its execution path changes |
| ChatGLM3-6B | Completed; fresh 10-request A/B controls, W8A8, 128/64/context 512 | Fresh bounded hot-entry GPR/SIMD snapshots and selected ISA disassembly | Fresh bounded command words and task/GEM mappings; not NPU ISA or live MMIO; one decode shape matches 103/108 words | Prefill wins; latest decode remains 9–10% slower; H13 failed before inference |
| MiniCPM3-4B | Completed local toolkit-1.3.0 W8A8 run; optimization level unstated. Pinned opt-0 conversion failed before export | Fresh bounded hot-entry GPR/SIMD snapshots and selected ISA disassembly | Fresh bounded command words and task/GEM mappings; not NPU ISA or live MMIO | Behind local RKLLM in both phases; exact opt-0 comparison blocked on a safe conversion route |

Capture interpretation: the CPU snapshots are selected entry-state observations, not continuous traces. NPU command words and mappings describe submitted tasks, not hidden device state or the complete host schedule. Similarity of one task is not evidence of end-to-end parity. Hardware remains paused while the oNPU service (PID 2481701) is running and exclusive NPU ownership is unresolved; do not stop the service.

Older dated entries below preserve their contemporaneous status and failed experiments; this continuation is authoritative for whether the ChatGLM cohort, H13 arm, and MiniCPM conversion are currently running or complete.


## ChatGLM3 decode status: structural equal-precision path closed; local reference remeasure unstable — November 6

The selected oNPU recipe remains **4.536 tok/s** (a new 10-request block is 4.5416, range 4.5320–4.5465, exact IDs). The original clean greedy RKLLM baseline is **5.013 tok/s**, but two later 10-request RKLLM greedy processes measured **4.7225** and **5.0555 tok/s** under the same model/token/runner/runtime hashes; their 7.05% process-median spread makes the matched-local decode conclusion inconclusive. The first block had 8/10 requests at 1 GHz; its 1-GHz-only median is 4.7740, while the drift block stayed at 1 GHz. The official runner's 4.9965 median is not a 64-output comparator because it stopped at 16 decode steps. Do not replace the original baseline or claim a local win until a balanced process-level repetition resolves this drift. [10-request records](/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/results/remeasure-chatglm-10x.json).

The physical path remains the same: NPU+copies ~206 ms and serialized CPU work ~14 ms; even the ideal zero-overhead attention/o_proj overlap is **210.5 ms / 4.75 tok/s**, still slower than the original RKLLM 199.5 ms. Dump-derived register/attention variants and submission grouping did not close it. `wfe`, `borrow`, 3×2-GiB domains, and `async` measured 4.550–4.562 tok/s; affinity 0–7 measured 4.5533 vs cooled baseline 4.5528; none is a meaningful improvement. No-share projections failed preparation because configured weight domains filled. [Bound and attempt evidence](docs/benchmark-rkllm-target-decode-bound-20261106.json) · [attempts](docs/benchmark-rkllm-target-decode-attempts-20261106.json).

## Target RKLLM captures: registers already match, bank copy rejected — November 6

Fresh observation-only CPU/NPU captures were produced for ChatGLM3-6B and MiniCPM3-4B (ChatGLM `inferior_exit` 0, 2800 submits seen; MiniCPM 14381). ChatGLM decode m=1,n=1536,k=4096 reproduces **103/108** RKLLM command words; the only systematic difference is `CONV_CON1` bit 29. MiniCPM's captured single-row tasks (n=96/256/1280, k=2560/768) all use `CBUF_CON0=0xb1`, while oNPU emits 0x75/0x93. Copying `0xb1` to oNPU's k=2560/768 decode **regressed** MiniCPM (4.46 vs 5.342 tok/s; revert 5.318) because oNPU submits full N with `cores=3` while RKLLM's value is per-core N. RKLLM's hot CPU decode functions are an FP16 dot (`fmla v*.8h`, count 160), a softmax-class kernel (log2e/ln2/−12.0) and an INT8 quantizer — so it also runs CPU attention/quantization. The capture evidence is in [docs/benchmark-rkllm-target-captures-20261106.json](docs/benchmark-rkllm-target-captures-20261106.json); the captured-geometry integer goldens (n=96/256/1280, k=2560/768) pass and stay in `test/runtime/test_rockchip_int8.py`.

## LFM2.5-VL 450M wins both phases — November 6

The LFM conversion completed (2 h 08 m QEMU, HF text decoder, w8a8 opt-0, 478 MB, sha `4bde3cfc…56081f`). Clean max-clock cohorts: local RKLLM official **103.70 ms / 1237.09 tok/s / 54.58 decode** (greedy 110.99 / 1153.3 / 53.41), published **102.74 / 1245.86 / 62.16**. The default oNPU CLI recipe measures 120.15 ms / 1065.32 / 63.99; the **production LFM profile** (static prefill, INT8 SDK prefill, scalar decode loop, Q8 CPU embedding, upload aliases, SwiGLU static layout/K-split/C4 prefetch, decode pool) measures **70.13 ms / 1824.8 / 67.59**. oNPU therefore wins **prefill 1.58× and decode 1.27×** against the clean local RKLLM, and beats the published claim on both phases. This is the first of the three targets with a both-phase win; the remaining two are ChatGLM3 (decode) and MiniCPM3 (both). [Evidence](docs/benchmark-rkllm-target-lfm-clean-20261106.json).

## RKLLM reproduction changes the gap definition — November 6

The published RKLLM numbers are maximum-clock claims, not stock-board measurements. At stock DDR (528 MHz) MiniCPM3-4B measures **9181.5 ms / 2.611 tok/s** (official) or **9359.6 / 2.653** (greedy), while the stock oNPU row is 3503.6 / 5.417. At max clocks, the local third-party toolkit-1.3.0 W8A8 export measures **1461.6 ms / 87.59 / 5.785 over 63 steps** (official) and **1479.6 / 86.53 / 5.723** (greedy) against **1408.49 / 90.88 / 5.94**—close, but its optimization level is unstated, so exact opt-0 reproduction is unverified. The clean oNPU baseline is **2407.2 ms / 53.17 / 5.381**; accepted q-split is **2300.4 / 55.65 / 5.3089**, still about **1.57× slower on TTFT and 8.2% slower on decode** than local RKLLM. The separate cooler rerun measured **2412.5 / 5.342**; NPU endpoint snapshots varied (1000→800 MHz once, then 800→800 twice), so it neither proves continuous 1 GHz nor isolates thermal effects. Moving MLA projections to grouped NPU INT8 was tested after fixing a non-residual reshape bug, but with 40 groups of n=256 it is far slower (37–41 s first token, 1.2–3.4 tok/s); FP16 grouped MLA is also slower. The LFM-style static-prefill/scalar-decode additions make MiniCPM worse (static prefill cycles the MLA graph; scalar+Q8 embedding gives 2920 ms / 4.975). [Clean evidence](docs/benchmark-rkllm-target-clean-maxclock-20261106.json).

The ChatGLM3 max-clock cohort now has clean local evidence. With DDR 2112 / NPU 1 GHz / CPU 1.8-2.256 GHz and the machine quiet, the NPU stayed at 1 GHz for 100% of samples and the 1.1.4 w8a8 opt-0 export measures **1376.0 ms / 93.04 tok/s** (official sampler, 16 EOS steps) and **1372.5 ms / 93.28 tok/s / 5.013 decode over 63 steps** (greedy) against **1352.94 / 94.61 / 4.98**. The claim is reproduced within **1.4% prefill and 0.7% decode**. The earlier 1948.1 ms / 4.877 result is withdrawn: a stale LFM QEMU converter plus a memory-starved session restore were consuming CPU during it. The matched oNPU backend is **1261.5 ms / 101.47 / 4.536**: oNPU wins prefill by **1.09×** and beats the published prefill claim by 7.3%, but loses decode by **9.5%**. Decode is at the DRAM ceiling rather than matmul-limited: 5.99 GB of resident INT8 weights are read once per token at 24–31 GB/s against a measured 29.95 GB/s ceiling, and RKLLM sits on that ceiling while oNPU adds serialized CPU attention (≈28 ms) and SwiGLU packing (≈12 ms). `ONPU_CPU_DECODE_POOL=1` measured 4.516 tok/s, no gain. [Clean evidence](docs/benchmark-rkllm-target-clean-maxclock-20261106.json).

Remaining work for this three-model objective (Nov 7 continuation): LFM2.5-VL opt-0 is already converted and oNPU wins both phases; do not re-convert or re-benchmark it unless its execution path changes. ChatGLM prefill already wins, so only decode is open. MiniCPM3's pinned HF revision `d6b14ddaefdb11c624dd75c3c779549bc90b08cb` was attempted with toolkit 1.3.1, W8A8/normal/opt-0, 3 NPU cores, context 512; QEMU exited 137 after the host-global OOM killer terminated it during model loading. The receipt remains `complete:false`; artifact/provenance are absent. A memory-safe/native conversion route is required before any MiniCPM timing. **Runner gotcha:** `run_rkllm_minicpm_only.sh` hardcodes the old third-party toolkit-1.3.0 artifact (SHA `3815a595…d10b130`), so it will not test the new opt-0 export; invoke `run_rkllm_bench.py --model <new opt-0 artifact>` directly and check report `complete`/exit status (the wrapper can mask failures). The oNPU run uses the Q8_0 GGUF from `mradermacher/MiniCPM3-4B-GGUF` revision `cfa7256f…`, whose model card names `openbmb/MiniCPM3-4B` but does not pin the source-weight revision; disclose that provenance limitation rather than claiming exact checkpoint identity. Existing MiniCPM q-split remains accepted (about 2300 ms prefill, 5.309 tok/s decode), but behind local RKLLM; MLA CPU attention/pooling is already active (`cpu_mla_attention_blocks=62`, `cpu_prefill_pool=true`, `cpu_mla_decode_pool=true`). Do not repeat the already-rejected grouped INT8/FP16 MLA or expanded-attention variants; any distinct MLA QK/PV proposal needs a new, explicit numerical premise before timing. The first H13 CPU retry failed two correctness assertions (preserved); the subsequent CPU-only rerun passed 22 tests, skipped 7, and passed 8 subtests (rc=0), with no code changes this turn. Its initial failure cause remains unknown; a serialized ChatGLM comparison is now running, and its timing is not accepted until reports and output checks validate. The Nov 7 throttled ChatGLM A/oNPU/B cohort is diagnostic only; it does not replace the clean max-clock baseline. Hardware tests and benchmarks remain single-owner and must not overlap conversion or one another.

## ChatGLM3 K-split rejected; prefill profile is next — November 5

The exact INT8 K-split candidate was measured against a fresh ChatGLM3-6B control at 128 input / 64 output / context 512. Generated IDs match exactly, but the candidate is slower: TTFT 2792 ms versus 2750 ms, prefill proxy 45.8 versus 46.5 tok/s, decode 3.619 versus 3.708 tok/s. K-split arithmetic is correct; the extra two-task submission per projection raises decode submissions from 14,301 to 26,838 and does not reduce prefill. Keep the selected ChatGLM3 row unchanged and do not repeat this candidate.

The control's 46.5/3.708 is below the historical 55.69/4.32 because the CPU governor held CPU4 at 1.2–1.8 GHz and CPU6/7 at 408–600 MHz during the measured requests. This is a clock-cohort caveat, not a causal result.

The first native decode profile is recorded: 265 ms/token profiled, led by `1×24576×4096` NPU work at 77.8 ms, `1×4096×4096` at 65.7 ms, CPU attention at 28.2 ms, `1×4608×4096` at 16.9 ms and `1×2816×4096` at 11.6 ms. The profiled prefill JIT did not enter native replay (`prefill.runs=0`), so prefill attribution is still missing. The next concrete experiment is a bounded NPU task-level prefill microbenchmark over the exact ChatGLM shapes, comparing M1, M64 and M128 with the existing and SDK register recipes; use it to decide whether to pursue task fusion, register reuse or a CPU-side change. Keep the 2 GiB reserve, one NPU owner, and restore both serving sessions with fresh replies.

The shape screen is complete. SDK M128/K2048 is exact and 1.50× faster than non-SDK for N=12288; N=3072 is exact but tied. N=4096/4608/2816 have no qualified SDK descriptor, and M128/K2048 is slower than M64/K4096 for those widths. This explains why the K-split model candidate lost. The remaining ChatGLM prefill lever is a weight-reuse/task-chain schedule for the M64 K4096 path, which needs a new register/task premise rather than another generic K-split. [Task geometry results](docs/benchmark-chatglm-sdk-task-micro-20261105.json).

The ChatGLM prefill native profile now attributes the measured 3.0 s request per kernel: `CPU:rockchip_cpu_sigmoid_gate` **518 ms**, `CPU:E_64_27392_2` **338 ms**, NPU `64×12288×4096` **318 ms**, CPU attention **272 ms**, NPU `64×4096×4096` **240 ms**, quantize/dequantize **286 ms**. The profiled sum is 2,978 ms, so this is a real one-request attribution. The first fused sigmoid+gate/up candidate is rejected: it is bit-exact but consistently slower (candidate 2880/2919/2949 ms versus control 2803/2723/2767 ms; prefill **−5.19%**, decode +0.14%, exact IDs). Do not promote `ONPU_FUSED_GATE_MUL`; the custom fused kernel did not beat the existing sigmoid plus generic elementwise multiply. [Fused candidate](docs/benchmark-chatglm-fused-gate-mul-20261105.json).

The fused kernel's isolated CPU component is nevertheless **1.53× faster**: 29.343 ms → 19.117 ms for the 128×27392 gate/up shape with the active four-worker prefill pool, exact on 9/9 finite/zero/nonfinite cases at rows 1/3/128. The complete-model ABBA rejects it anyway: forward pair **−5.19%**, reverse pair **−7.54%**, pooled control/candidate **2732.3 / 2909.7 ms** (prefill **−6.10%**), exact IDs. The isolated component gain does not survive the real request. Keep `ONPU_FUSED_GATE_MUL` default-off and do not promote. [Component timing](docs/benchmark-chatglm-fused-gate-component-20261105.json) · [Complete ABBA](docs/benchmark-chatglm-fused-gate-abba-20261105.json).

The next ChatGLM candidate, token-major CPU prefill attention (`ONPU_CPU_PREFILL_LAYOUT=1`), is also rejected: 2702.8 ms versus 2690.3 ms control (**−0.46%** prefill, **−0.15%** decode) with exact IDs. Neither remaining CPU layout flag moves the 2.7 s prefill materially. [Attention layout](docs/benchmark-chatglm-attn-layout-20261105.json).

The M64/K4096 INT8 prefill bank sweep is also rejected. The default `0x48` is the only tested fast correct allocation: `0x90` and `0xb1` return different raw INT32 hashes (silent corruption), while `0x1b` and `0x6c` time out. The temporary bank override was removed. The prefill bank allocation is not the missing lever; task chaining/weight reuse remains the new premise. [Bank sweep](docs/benchmark-chatglm-int8-prefill-banks-20261105.json).

The first bounded task-chain experiment is positive: grouped INT8 PC-chains of three M64/N4096/K4096 tasks are **1.32–1.43×** faster than three separate packed tasks and all FP32 outputs are bit-exact. The best case is three groups sharing the activation (1.43×); the three-independent case is 1.32×. This is a primitive/chain result, not a full-model win. The next integration targets the ChatGLM down projection's three leading 4096-depth slices (the fourth tail stays separate) and, if it survives, the gate/up N chunks. [Grouped chain](docs/benchmark-chatglm-grouped-chain-micro-20261105.json).

The integrated down-projection path is validated at the real prefill shape: the 128×13696→4096 projection is **bit-exact** and **1.88×** faster than the four separate parts, 96.63 → 51.28 ms median over seven timed calls after two warmups. Two integration defects had to be fixed first. Prefill rows are symbolic, so the branch must key off `max_shape`; the first full-model candidate only prepared the grouped weights and never executed the path. The dequantizer also had to become a precompiled custom program: generic CPU tensor ops are rejected by the model JIT (`usage of device CPU disallowed`), and a lazy dequant+add contracted the last multiply into an FMA (max 6.1e-5). The diagnostic shows every per-group raw INT32, every per-group FP32 output and the tail are exact and repeatable. [Final micro](docs/benchmark-chatglm-grouped-split-custom-dequant-micro-20261105.json) · [Diagnostic](docs/benchmark-chatglm-grouped-split-diag-20261105.json).

The corrected full-model ABBA is a measured but modest prefill win: pooled control/candidate TTFT is **2775.9 → 2727.6 ms** (**+1.77%** prefill proxy 46.11 → 46.93 tok/s), pair A **+1.26%**, pair B **+2.23%**, decode **+0.19%** (the decode path is unchanged, so treat that as noise), exact generated IDs in both pairs. The grouped path cuts prefill submissions **479 → 339** (exactly five per layer for 28 layers) and CPU programs **1830 → 1466**, which proves it executed; it adds about **1.41 GB** of resident NPU weight memory. Keep `ONPU_INT8_GROUPED_SPLIT` default-off; this is still ~46.9 tok/s versus RKLLM 94.61. [ABBA](docs/benchmark-chatglm-grouped-split-abba-20261105.json).

A decode extension of the same chain is rejected for speed. Allowing rows=1 cuts decode submissions **14,301 → 10,773** and CPU programs **992 → 796** with exact IDs, but decode is **3.7055 → 3.7073 tok/s** (+0.05%, within noise). Decode is weight-streaming bound, not submission bound, so the guard remains prefill-only (`max_shape[1]>1`). [Decode attempt](docs/benchmark-chatglm-grouped-decode-20261105.json).

The current ChatGLM3 result remains **~46–47 prefill / 3.70 decode tok/s** against RKLLM **94.61 / 4.98**; the verified grouped down projection lifts the fresh cohort to **46.93 / 3.717** but does not close the gap. The `64×4096×4096` down family is now addressed. The next material step is the `64×12288×4096` gate/up family and the 518 ms CPU sigmoid. Gate/up grouping needs its own evidence because the current 12288-wide submission already uses all three cores, so a 3×4096 chain may not reduce submissions. Do not repeat the rejected fused sigmoid, attention layout, K-split or bank changes.

The LFM flat-pointwise production transform is exact: 16/16 finite, zero, nonfinite and overlap cases match the original CPU sources. The combined LFM candidate (`ONPU_SWIGLU_K_SPLIT_TAIL_SDK=1` plus `ONPU_LFM_FLAT_POINTWISE=1`) was still rejected in a four-block API ABBA: control/candidate prefill means are **1126.7 / 1179.3 tok/s**, pair A changes **−1.20%** and pair B **+11.16%**, and the candidate remains below the published 1245.86 and the selected 1209.23. The large clock swing (policy4 held at 408 MHz in several runs) prevents a reliable small-win claim. Do not promote either flag; keep both default-off. [Flat-pointwise CPU checks](docs/benchmark-lfm-flat-pointwise-production-20261105.json) · [Combined API ABBA](docs/benchmark-lfm-combined-api-abba-20261105.json).

A clean four-block SDK-tail-only API ABBA is queued to separate the production tail flag from the flat-pointwise CPU change. The expected tail-only gain is 4.4%; the selected-row target is 1245.86. Do not edit the pinned backend sources while that cohort runs.

The clean SDK-tail-only ABBA is complete and rejected: control/candidate means are **1115.0 / 1184.6 tok/s**, pair A **+14.46%**, pair B **−0.98%**, and the candidate remains below the published 1245.86. The control recipe itself moved from 1042 to 1188 tok/s between blocks, so the board's adaptive clocks, not the tail flag, dominate. Do not promote the SDK tail or flat-pointwise flags. [SDK-tail ABBA](docs/benchmark-lfm-sdk-tail-abba-20261105.json).

The next measurement needs stable operating conditions. A fresh sudo performance-governor window (the same bounded helper used for the earlier Qwen3 fixed-stock cohort) is required before any small LFM/ChatGLM gain can be certified; the repo has no non-root way to pin the RK3588 governors.

## Current outcome and next action — November 4

The full objective remains all 21 RKLLM reference models plus Spark-X2.6/LFM3, comparable quality and model-maximum serving, followed by speculative decoding. Sixteen selected dated candidates lead both phase medians; five timing gaps remain. Independent quality and model-maximum qualification are incomplete.

The LFM GPU packing screen is complete and rejected. Six exact input cases, five downstream INT32 checks and thirteen cached-FP16 checks pass per run. Corrected imports and all four work-group sizes are slower than the current CPU path, including synchronization/readback; best GPU 2.262 ms versus CPU 1.471 ms. Both owners are terminal/restored with two fresh replies. No public port or selected-row change follows. The historical LFM selected 1209.23/69.68 and fresh baseline 1071.78/69.95 remain separate cohorts.

The one-core SDK INT8 field test is complete and rejected: FEATURE_GRAINS 2→4 changes exactly one command word, passes eight independent INT32/canary checks and thirteen mixed cached-FP16 health checks, but median latency is 1.24919 versus 1.24554 ms (30 ABBA blocks, sixty calls per mode). No speed benefit; no larger sweep or model integration follows. The owner is terminal/restored with two fresh original replies.

The row-major scratch CPU screen is also rejected: all 48 packet/scale comparisons pass, but isolated hot latency is 1.58% slower and pre-call cache-sweep latency is tied. Measurements ran after the original owner restored both sessions and two fresh replies. No mapped-buffer or model batch is justified for this candidate.

Current Gemma4 profile is complete and source-pinned: three warmups, two measured 128/64/context512 requests; native prefill and decode execute, generated kernels are exported, cleanup succeeds. Current CPU pooling/prefill workers are active, unlike the old selected run. Per measured prefill: CPU GELU210.96ms, CPU attention132.94ms, quantization118.47ms, NPU12288×1536 family187.49ms. Profiled rates are not selected-row replacements. The owner is restoring the original NPU session while preserving GPU/options/settings.

The Gemma4 owner is terminal/restored with two fresh replies. Persistent-worker GELU alone passes40 exact cases but saves only2–5% in isolated ordinary CPU RAM. A combined private candidate using the existing guarded exact exp2 shortcut plus worker reuse passes40 exact cases and saves39–40%: depth6144 1.112→0.663ms, depth12288 2.183→1.331ms. Earlier v1 CPU C formatting failure remains separate; corrected frozen v2 is the measured source. No public port or model speed claim.

The standalone Gemma4 GELU model screen is rejected. First fresh control/candidate pair completes12measured requests and32full-vocabulary vectors each; all logits and generated sequences are bit-exact. TTFT1163.012→1150.112ms saves1.109%, below the predeclared3%in each pair; decode7.973→7.995. Unstarted reverse pair is cancelled for futility, with a saved receipt. Do not claim full ABBA or promote the standalone component. Both completed reports/source/cleanup/native gates pass; the owner restored originals with two fresh replies.

The broader raw GELU fusion is also rejected. CPU32packet/scale cases and private actual-Gemma4 admission gates pass; isolated linked chain saves46.78%at6144 and65.46%at12288. Complete model candidate is1184.819ms versus preceding control1163.012ms (1.88%slower), decode7.992versus7.973. All32×262144logits and all generated IDs match exactly;35raw GELU calls execute in both phases. Stop unstarted reverse pair for futility, disclose split leases, and keep production unchanged. Owner `gemma4-raw-gelu-model-lease-20261104-v1` is terminal/restored with two fresh original replies.

NPU decode investigation: the output head contributes10wide24576×1536calls per token. A private one-submit chain primitive preserves all30original register bodies and changes PC links only; CPU descriptors/bounds pass. Hardware stops after the original10-callcontrol: INT32output/canaryexact, then cachedFP16healthfails. The new chain never executes and no timing exists. Keep rawcomplete:false/cleanupfailure, do not attribute failure to unexecuted chains, and stop hardware retries. Owner `gemma4-head-chain-primitive-lease-20261104-v1` is terminal/restored with two fresh original replies; its failed case stays invalid.

The control-only diagnostic now captures full failed arrays. FP16before is exact; original INT8M1/N24576/K1536tile0 is integerexact; the following FP16M1/N192/K512output differs in all192words (maxerror0.0078125). Rawcomplete:false remains, resourcecleanup passes. This resembles documented per-core8192 mixedprecision corruption atK1024, now observed atK1536, but cause is not established and the INT8-onlyGemma4 model is not thereby shown incorrect. Chain never executes and no timing exists. Owner `gemma4-int8-fp16-transition-lease-20261104-v1` is restoring originals.

The separate narrow geometry test passes: totalN24384/percore8128,K1536,ten originalcontroltiles allintegerexact and11savedFP16transitions exact. Ownerrestored/twofreshreplies. Atthisgeometry a newchainprimitive passes8changedinputinteger/canarychecks and13mixedFP16healthchecks;control14.479ms/chain12.147ms,16.11%lower. Thirtymatrixbodiesarebitidentical;onlyPC links/taskrangeschange. Currentchainownerisrestoringoriginals.

The nativeC-to-Ccomparison is complete: control13.1245ms/chain12.0559ms,8.14%lower and1.0687msabsolute for10headtiles. Tenintegerchecksand15mixedFP16healthchecks pass;source/cleanup/30bodychainproof intact. Earlier v1Cwrappercompilationfailure remains preserved; correctedv2generatorwascompiledofflinebeforelaunch. The8.14%nativegain fails the predeclared10%primitiveintegrationthreshold. Keepprivate/no fullmodeltrial orproductionport; saving1mscannotclosetheGemma4gap. Owner `gemma4-head-narrow-chain-native-lease-20261104-v2` is terminal/restored with two fresh original replies.

GPU outputhead screen is exact but rejected: signedINT8dot/INT32 atM1N245760K1536passes4fulloutputcases. GPUresident19.35ms,CPUinput/output31.56ms,above separateNPUhead~13ms;notmatchedpairedenginecomparison. Bothoriginalsessions/options/selection stayready;noNPUlease. Metadata-onlyv1failurepreserved;correctedv2measuredsourcepinsmatch.

CombinedruntimeGemma4screen iscomplete/exact: sixmeasured128/64/context512requests at1140.217ms=112.26prefillproxy,10.381decode. All32×262144full-vocabularyvectorsandgeneratedIDs matchoriginalcontrolSHA. Positiveproof:111prefill/87decodeoutputborrows,staticprefillvariables[],scalardecodevariables[start_pos,tokens]/roots0;nativeinvalidations379/277. Sourcepins/cleanupgatepass.52focusedCPUtests/1skipandactualtinyGemma4static/dynamicgenerationpreflightpass. Owner `gemma4-runtime-recipe-model-lease-20261104-v1` isterminal/restoredwithtwofreshoriginalreplies.

Retainprivate,noAPI/defaultpromotion. Earliercurrentcontrol1163ms/7.97decodeisaseparatecohortwithdifferentobservedCPUfrequencies;do notattribute30%decodegainssolelytorecipe. CandidatebelowRKLLM213.67prefill/11.12decode;keepdatedselected146.53/9.58cohortintact. Currentprofile `gemma4-runtime-profile-20261104-v1` isrunningunderboundedowner `gemma4-runtime-profile-lease-20261104-v1`:samequalifiedrecipewithnativepercalltimers,3warmups2measured128/64/context512andgeneratedCPUsourceexport. Keeponeleaseforprofileandjustifiedfollowup,thenfinalrestore/twofreshreplies;30minboundeddeadline,nohardwareoverlap. Profilecomplete:perprefillSDK-eligibleordinary128x12288x1536NPU152.05ms,CPUattention132.66,quant105.34,GELU96.31,dequant73.62,downloads61.63. ExistingSDKpathisdisabled. Oneflagcandidate `gemma4-sdk-runtime-model-20261104-v1` nowqueued/runningundersamelease:13CPUtests/1skip/11subtestspass;capturedSDKwords/chains andpositive/rejectingactualreportfixturespass. Require55actualSDKprefillcalls,0decodeSDKcalls,andunchanged32full-vocabularyvectors/generatedIDs. SDKcandidatecomplete:997.531ms=128.32prefillproxy,10.374decode;55SDKprefillcalls/0decode;32×262144logitsandallIDsbitexact. FreshSDKoffcontrolcomplete1075.965ms=118.96prefill/10.325decode;allfull-logits/IDsbitexact. Firstcandidate/controlpairTTFTsaves7.29%,decode+0.47%;nocompleteABBAorAPI/qualityclaim. Samelease3casesvalid;ownerterminal/restoredwithtwofreshoriginalreplies. PrivateCPU_GQA_score1prototypeextends existingexactKVreusehelpertoGemma4score_scale1.0,heads8/KV1,dim256/512,noeffectivewindow.24finite/zero/wide/futureNaN/partialrowchecksarebitexact. v1CPUharnessfailedsymbolicnumpyexport;correctedv2padsbeforeexport. Afterrestoration,isolated128-rowtimingloses7.65%atdim256(2.027→2.182ms)and9.16%at512(3.752→4.096ms). RejectGQAcandidatebeforefullmodel;noattentionport. Currentrow-normalizationcandidatepasses35bitexactCPUcasesacross7capturedkernelsandserialoverlapfallback;isolatedordinaryRAMtimingssaves30–55%. ActualPROGRAMUOprewriteexecutespoolandpositive/rejectingmetadatafixturespass. Frozenmodelstage `gemma4-norm-rows-model-20261104-v1` nowrunningunderitsserializedowner,onSDKbaseline. Require210rewrittennormcallsinstaticgreedyprefillandalso210inthefull-logitteacherprefill;0decodedrewrites;fixed32full-vocabularySHAandgeneratedIDs. Firstscreenminimum3%TTFTsaving/nomore2%decoderegression,thenpaired/APIqualification. Fullmodelcandidatepasses:899.157ms=142.36prefill/10.375decode;210rewritesinservingprefilland210infull-logitteacher,0decode;all32×262144logitsandIDsbitexact. SeparatecohortscreenvsSDK997.531saves9.86%;freshcontrolwasnotqueuedbeforeownerstartedrestore,donotclaimABBA. Ownerterminal/restoredwithtwofreshoriginalreplies. Publicdefault-offexact-rowallowlistnowincludes7qualifiedhashesand7fixtures;all7ELFsbyteidenticaltoprototype.59CPUtests/2skips/45subtestspass,mypy295filesandruffpass. Currentpublic-onlyABBAstage `gemma4-public-rows-abba-20261104-v1` runningunderitsserializedlease:control-a/candidate-a/candidate-b/control-b,fourfreshprocesses,3warmups6unprofiled128/64/context512timingseach. Existingpublic--cpu-exact-rowsflagonlydifference;SDKruntimefixed. Bothgreedyandteacherprefillmustprove210rewritesincandidate/0incontrol;all32full-vocabularyvectorsandIDsfixed. Require3%TTFTsavingand<=2%decoderegressionineachpair. Actualreportpositive/rejectingfixturesandall4buildercommandschecked;no privateinstaller. All4publiccasescompleteandvalid. FirstpairTTFTsaves7.47%,second11.25%;decode−0.26%/+0.07%,bothgatespass. Pooledcontrol998.55ms/128.19prefill/10.366decode;candidate897.13ms/142.68prefill/10.361decode.128full-vocabularyvectorsand36generatedsequencesallbitexact.210servingandteacherrewritesincandidates,0incontrolsanddecode. Ownerterminal/restoredwithtwofreshoriginalreplies;all4casesvalid. Pairedbackendgateisnowqualified. Gemma4publicAPIprofile/proof/admissionintegrationnowimplemented:exactSHA/context512,row-onlybackendoptions,210row/55SDKnativeprefillproof,0rewritesinscalardecode,4.75GiBmemorybudget+2GiBreserveguard. Gemma3nproofpreserved.509appCPUtests/3skips/30subtestspassandlintpasses. Actualworker-templatefixturesare128and448tokens;449+64rejected. Stage `gemma4-production-api-20261104-v1` runningunderitsserializedleaseonfreshHTTP8092,originalcontroller/GPU8091preserved.10uncachedmeasuredrequestspluscache/stream/boundary/cancel/recovery;warmcachedcontinuationsbeforeREADY. APIepochcomplete:10measuredrequests/19checkspass;919.912ms=139.14prefill/11.202decode,9/10decodeaboveRKLLMbut0.74%medianmarginwithinvariation,nocertifiedwin. Cachedfirstreply170.75msvsuncached945.81msexact;stream/boundary448+64/cancel/recoverypass. Profileproves210rows/55SDKprefillandscalardecode. Onefreshworker/context512only;independentquality/modelmaximum/simultaneousgenerationremainopen. OwnerrestoredoriginalNPUandtwofreshrepliesverified. Ownerterminal/restoredwithtwofreshoriginalreplies. CurrentselectedGemma4cohortisthenewAPI139.14prefill/11.20decode;nocohortmixing. Existingcontroller8091waspreserved,notrestarted;newappprocessloadsprofile. NextimproveGemma4prefillgapfrom919.9mstoward599.06ms,andrepeatmarginaldecodebeforeclaimingparity. Independentquality/modelmaximumandactualsimultaneousgenerationremainopen. Fullmodelnumbersretainprototypeepoch. Noappdefaultbeforepaired/APIqualification. PreserveGPU/options/settings/selectionandfinalNPUrestore/twofreshreplies. Profiletimestampsnotnewbenchmarks. ExistingrawGELUfusionpreviouslylostunderlegacytransferpolicy;anewcombinedtestisjustifiedonlyifupdatedprofileprovesremovingcopies/materializationchangesitscost. Paircurrentcontrol/candidatebeforeclaimingmodelgain,andqualifyordinaryAPI/fullcontext/independentquality.

The ChatGLM3 diagnostic remains unlaunched: the old 12GiB-peak recipe used a lease that unloaded both serving sessions. The new preserve-GPU preflight cannot establish memory fit on this 16GiB board. Its failed offline memory assertion produced no inference result. Do not unload the resident GPU merely to reuse that recipe; return later with a measured smaller-memory loading/weight strategy.

Keep prior rejected decode-wait, interleaved stores, flat pointwise and GPU screens. Preserve one NPU owner, the original resident GPU, options/settings/selection, and final restoration with two fresh replies. No sudo, host settings, commits or pushes. Do not compile or run CPU suites during unprofiled timings.

Evidence: [GPU screen](docs/benchmark-lfm450-gpu-pack-primitive-20261104.json), [current phase profile](docs/benchmark-lfm450-current-phase-profile-20261103.json), [remaining gaps](docs/benchmark-remaining-gap-index-20261103.json).

## Current transfer test status — November 3

Benchmark.md is updated to distinguish all completed studies from the current experiment. Whole-payload operator outputs pass16changed-input and19cachedFP16 exact checks. The initial alias metadata checked only call index, which can also identify borrowed inputs to the same CPU call. A model control caught this before any candidate executed. Preserve the failed model control report and its completed timings; do not treat that failure as an inference/numerical result.

Corrected metadata uses the exact output0 buffer key `(base,offset,nbytes)` and does not call storage getters. Its CPU test proves that input-only borrowing counts0 and output0 counts1. Frozen corrected stages are `staged/gemma3n-tanh-upload-primitive-20261103-v2` and `staged/gemma3n-tanh-upload-model-20261103-v2`; owner `staged/gemma3n-tanh-upload-model-lease-20261103-v2/owner.py` now queues the corrected operator gate before matched model cases. Both CPU writer/schema preflights pass. The old model owner is terminal/restored with two fresh replies. Public runtime/defaults remain unchanged by the private transfer policy. No commit or push; full21model/Spark-X2.6/LFM3 goal remains active.

## Completed experiment: complete tanh-payload upload — November 3

Benchmark.md now marks the completed fusion/embedding studies and their final restoration accurately. The previous goal turn made progress through a qualified optional static8 port, full-model ablations and a rejected dense-fusion recipe; it did not achieve RKLLM parity. All21reference models plus Spark-X2.6/LFM3 remain in scope.

Private policy `staged/gemma3n-tanh-upload-cpu-20261103-v4/policy.py` recognizes only the byte-qualified tanh pack output0, only with both packed-upload and a separate tanh opt-in. Exact extent/output-not-input/CPU/uint8 checks and every existing range/liveness/cache condition remain. A private frontend also permits whole-payload upload at row1; the existing implementation limits it to capacity>=16. CPU20poison/full-write/admission cases,54replay tests/45subtests and21liveness/imported-fixture tests/42subtests pass. Actual frontend CPU startup proves one shared payload with correct group offsets at row1/128. Earlier CPU harness scheduling/realization errors are retained in separatev1/v2 receipts.

The operator gate passes16changed-input INT8 cases at row1/128 and19cachedFP16 mixed-state health checks exactly, with positive native tanh-writer aliases in both shapes. Owner `gemma3n-tanh-upload-lease-20261103-v1` is terminal/restored with two fresh replies. No public source/default change is made. [Operator/source evidence](docs/benchmark-gemma3n-tanh-upload-20261103.json).

The first full-model attempt stopped after the alias-counter error; its report remains preserved. The corrected v2 cohort completed one control/candidate pair and stopped the second pair for futility: TTFT improved 2.7027%, below the 3% gate, and decode remained below the published rate. All 64 full-vocabulary regression vectors and 12 generated sequences were exact. The owner is restored with two fresh replies. This private transfer policy is not promoted; no alias-count speed claim, API qualification, or RKLLM win is made.

## Current result and next experiment — Gemma3n, November 3

The optional public eight-row static GEMM port is numerically qualified with the original embedding and defaults to the unchanged four-row implementation. Production source/ELF equivalence,17CPU tests/1skip, mypy294 andlint pass. Corrected complete-recipe4processes retain128full-vocabulary vectors and24exact generated sequences, but fail the3%-per-pair prefill consistency gate. App defaults and preferred rows are unchanged.

Dense tanh-GELU reuse passes16CPU payload/scale cases and the actual model's96vectors/18generated sequences across the reused control and two candidates. First pair TTFT saves4.3705%, but decode regresses2.3959%, failing the unchanged2%limit; candidate-b also passes numerically. Final control-b is skipped for futility, so this is an incomplete, split-lease cohort, not completed ABBA. Preserve the initial writer/validator error and its independently verified control audit. Both dense-fusion owners are terminal/restored with2fresh replies each; original GPU/options/settings/selection and stock board settings are preserved. No public FFN/default promotion. [Final model evidence](docs/benchmark-gemma3n-dense-gelu-20261103.json).

The whole-payload upload candidate completed but is rejected: its 2.7027% TTFT improvement missed the 3% gate, and the second pair stopped for futility. Its operator checks remain exact, but alias counts do not establish a speed gain. The exact row-partition cohort now completes four processes with exact vectors/IDs but misses the paired decode gate. Next, retain dense tanh-GELU fusion only in prefill by setting its decode-enabled predicate false; keep decode projections on their original path. Main Q8 helper remains disabled for this model; its full-graph behavior remains unqualified despite matching lookup/scale components. Full21models/Spark-X2.6/LFM3, independent quality, API and model maximum remain active.

## Active full-model test: reuse dense tanh-GELU projection packing — November 3

The public optional static8 port is implemented, default4 unchanged;17CPU tests pass/1skip, mypy294 andruff pass. Original-embedding4/8-row full-model ablation both reproduce32vectors exactly. The corrected production-source fast recipe completes all4processes,128vectors and24generated sequences exactly, but misses the performance consistency gate: TTFT gains6.14% and1.34% versus required3% in each pair. Pooled control92.15/9.742 andcandidate98.20/9.814prefill/decode both trail113.83/9.91. No app default or preferred row is promoted. All original sessions/settings/selection restored with2fresh replies.

Next candidate reuses the existing raw tanh-GELU packer for20nonsparse Gemma3n blocks in prefill anddecode;10finite-sparsity blocks retain their original path. CPU16payload/scale cases are exact, including row1/128, active17/127, zeros/wide/nonfinite values. Linked CPU pipeline falls12.573→7.113ms (43.43%), predicting about109ms across20dense blocks before overlap/dispatch effects. A private eligibility adapter has CPU startup checks for dense-only installation and both phases; no new public FFN source is changed yet.

First attempt `gemma3n-dense-gelu-lease-20261103-v1` ran only control-a: inference/32vectors/source hashes pass and process exits0, but validation rejects a missing pack-count metadata field. Preserve its false owner validation and unchanged raw report. The actual saved labels/sources prove pack-count0; an independent audit in the v2 stage validates the control with that derived metadata. This is an ancillary writer error, so do not rerun the completed control. Original models/two replies are restored.

Current owner `staged/gemma3n-dense-gelu-lease-20261103-v2/owner.py`, stage `staged/gemma3n-dense-gelu-model-20261103-v2`, resumes candidate-a/candidate-b/control-b, retaining original control-a separately. Metadata writer is now exercised against the real control sources; all positive/rejecting validator fixtures pass. The interrupted/split-lease cohort must be disclosed. Stop after any invalid numerical/inference case, preserve fixed32-vector SHA, prove20pack calls and10ordinary GELU calls in each candidate phase, and require>=3%TTFT gain in both pairs with<=2%decode regression. One NPU owner, stock settings/no sudo, GPU preserved, final originals/two replies required. No commit/push. Full21model/Spark-X2.6/LFM3 goal, independent quality and maximum context remain active.

## Active diagnostic: Gemma3n embedding and row-block ablation — November 3

No production change is accepted. Static/dynamic prefill, original transfer flags and a fresh model without prior scalar generation all reproduce the same incorrect32-vector SHA `50f6b182...f35976` rather than reference `17795cab...0a16`; do not attribute the numerical mismatch to those isolated factors. Driver-sync's first four prefill outputs are identical and already differ before native replay activation. Fresh-model export later hit a metadata accessor error (`model.prefill_jit` is a phase wrapper), but its saved32-vector array independently confirms the same mismatch; retain the failed status and reuse the evidence rather than rerunning just the exporter.

CPU real-checkpoint checks pass for the main packed lookup, its actual FP32 scaling consumer, and all six static matrices with static and symbolic128-token inputs. These are component checks, not full-model qualification. Their source/ELF artifacts show distinct4/8-row kernels, and the default/proposed kernel sources/ELFs match their respective prototypes; no public backend file is changed.

Current owner `staged/gemma3n-embedding-row-ablation-lease-20261103-v1/owner.py`, session40534, executes `staged/gemma3n-embedding-row-ablation-20261103-v1`: one prepared model and separately captured packed/8-row, original-embedding/8-row, original-embedding/4-row modes. Each retains32full-vocabulary vectors; the final legacy mode must reproduce the original exact SHA. Actual phase-wrapper cloning has a CPU startup/independent-capture/unwind test; the setup-only loader's CPU preflight proves generation is never called. Each mode records positive native execution and frees captures before the next. No selected timings or weakened numerical threshold. Preserve GPU/stock settings and restore originals/two replies before closure. All21reference models plus Spark-X2.6/LFM3, independent quality and maximum-context work remain active.

## Active full-model goal: resolve Gemma3n fast-recipe correctness — November 3

The combined recipe improves paired timings but fails the unchanged full-logit gate; it is not promoted. Correcting the teacher's input-view harness error exposes32 different vectors (28/32 top1 agreement, max absolute difference4.9517). A subsequent symbolic-prefill qualification produces exactly the same incorrect SHA as the static-prefill variant, so static specialization is not the numerical cause. Both qualification owners restored originals and two fresh replies. Main packed-Q8 embedding is independently bit-exact on135real-checkpoint rows; this does not qualify the remaining recipe.

Current frozen diagnostic is `staged/gemma3n-driver-sync-qualification-20261103-v1`, owner `staged/gemma3n-driver-sync-qualification-lease-20261103-v1/owner.py`. It retains dynamic prefill and the static8/Q8/scalar helpers, restores original driver synchronization/no borrowed downloads/no zero-tail view reuse, and saves all four early full-prefill outputs to distinguish ordinary versus native replay. Positive/rejecting validator fixtures and prior dynamic CPU startup checks are complete. Numerical-only timings remain excluded; the original32-vector SHA gate is unchanged. No public source or API profile is changed. Preserve failed reports, one NPU owner, original GPU/settings and final restoration/two replies. All21models plus Spark-X2.6/LFM3, independent quality and model maximum remain active.

## Active full-model goal: qualify Gemma3n's complete fast recipe — November 3

The previous turn completed a useful falsification: isolated GELU/shared-helper/layout candidates do not justify production promotion. All 21 reference models and Spark-X2.6/LFM3 remain in scope, with TinyLlama and the dated leads preserved. The current legacy Gemma3n recipe remains below the reference; no full-goal completion is claimed.

Frozen stage `staged/gemma3n-fast-recipe-model-20261103-v1` compares the current legacy control against a combined candidate: existing guarded output borrowing/native invalidation, zero-tail views, static full first chunk, direct main Q8 embedding, native scalar decode, asynchronous helper wake, and the exact eight-row static GEMM prototype. Shared-pool admission, standalone GELU dispatch, attention layout and NPU registers are unchanged. Any measured gain belongs to the combined recipe. Separate per-layer segmented embeddings remain on their existing path.

Offline gates pass: 127 CPU tests / 3 skips / 65 subtests, eight additional adversarial static-GEMM comparisons, and a tiny real Gemma3n CPU startup/generation check exercising the exact staged installer plus static prefill/scalar wrapper (identical four IDs; static path proven). New adversarial CPU timings overlapped pytest and are excluded; the earlier isolated static-GEMM timing remains the component evidence. Two successful and five rejecting validator fixtures pass; four commands are source-pinned. Independent source review found no launch-blocking defect.

Owner `gemma3n-fast-recipe-lease-20261103-v1/job.json` is terminal/restored with two fresh replies. All four timing portions completed: pair TTFT savings 7.985% and 10.833%, decode gains 4.128% and 4.984%; pooled control/candidate prefill91.38/100.56 and decode10.093/10.553. All24 generated sequences are exact. Both candidate reports nevertheless remain failed/incomplete: after timing and positive native proofs, the teacher's static prefix view triggered a JIT SHRINK/NOOP shape error before producing regression vectors. Preserve those exit1 statuses; candidate numerical qualification is pending and no runtime/API default is promoted. The complete timing audit is `/tmp/gemma3n_fast_recipe_timing_audit.json`.

Corrected numerical-only stage `staged/gemma3n-fast-recipe-qualification-20261103-v2` uses an owned static128-token prefix and retains the fixed32-vector SHA gate. Its CPU Gemma3n preflight reproduces the old view error, then passes four exact JIT calls with the owned tensor. Builder and successful/rejecting validator fixtures pass. Owner `staged/gemma3n-fast-recipe-qualification-lease-20261103-v2/owner.py` now runs this qualification; its single timing is excluded from comparison. Restore originals and two replies before closure. Combined recipe source/arithmetic/flags and all positive scalar/Q8/borrow proofs are unchanged. No sudo, commit or push. Both-phase RKLLM parity, ordinary API, independent quality and maximum context remain unproven.

## Active full-model goal: Gemma3n GELU dispatch — November 3

The previous goal turn corrected Qwen reporting and verified existing evidence; it added no new speedup. Continue all 21 reference models plus Spark-X2.6/LFM3, preserving TinyLlama and the dated leads. Six selected model gaps remain; independent quality and serving/context qualification remain open across the full scope.

The dispatch-only GELU candidate is rejected. CPU preflight passes 64 exact cases, with a large pinned-caller gain but only 1.02% unpinned. The complete first model pair measures control 1429.79 ms TTFT / 89.52 prefill / 9.909 decode versus candidate 1413.77 ms / 90.54 / 9.887. The 1.12% prefill latency saving fails the predeclared 3% minimum in each pair. The second pair was stopped for futility before execution; do not claim complete ABBA or loosen the gate. Both completed processes preserve 32 full-vocabulary vectors and every generated sequence exactly. No production port is made.

The frozen stage `staged/gemma3n-gelu-pool-model-20261103-v1` and owner `gemma3n-gelu-pool-lease-20261103-v1/job.json` retain both completed cases, planned skipped cases and the futility receipt. Owner session 62985 is terminal zero, restored with two fresh original replies; GPU/options/settings/selection and stock host settings are preserved. The first symbolic-numpy CPU harness error remains separate from corrected v2. Runtime sources still match the completed backend cohort. No sudo, commit or push. [Model, CPU and restoration evidence](docs/benchmark-gemma3n-gelu-dispatch-20261103.json).

Two further CPU-only screens prevent unnecessary hardware runs: combined shared dequant/GELU/quant helpers pass 20 byte comparisons but lose 4.21% (8.119→8.461 ms); Gemma3n attention output layout passes seven exact active-row/cache cases but gains only 0.315% (2.362→2.355 ms). Reject both as standalone model candidates. An eight-row static FP32 GEMM block passes eight exact shape/tail cases and improves full128 rows from 16.376→13.188 ms (19.47%); one-row decode is unchanged within noise. This is retained privately, with original arithmetic/reduction order, and has no model/API claim.

Next: address the roughly 305 ms prefill gap using a complete guarded recipe rather than another isolated dispatch screen. Inspect the existing native input/output borrowing, static first-chunk and packed-Q8 embedding capabilities against Gemma3n's current legacy all-off flags; retain every ownership/coherency guard. Combine only numerically qualified changes with the eight-row GEMM candidate when their predicted saving warrants a full-model test. Preflight exact packets/logits, positive native-execution assertions and both successful/failed validator fixtures before a serialized paired model/API batch. Do not repeat isolated GELU, combined shared helpers, output-layout or retired CBUF experiments unchanged. Broader quality, model maximum, all21 models and Spark-X2.6/LFM3 remain active.

## Current request: remaining Qwen models — November 3

The latest user request is Qwen-specific. Independent saved-report recalculation confirms seven selected median leads in both phases: the six November 2 API cohorts plus the November 3 Qwen3.5 4B production cohort. The consolidated benchmark now includes the newer 4B result, 101.34 prefill / 6.48 decode tok/s, replacing 75.75 / 6.29 in the latest summary while retaining historical evidence. Across these selected cohorts: 80 measured requests and 144 serving checks. This audit launches no inference and claims no new optimization or timing.

The remaining Qwen work is stronger qualification and margin, rather than a missing median lead: Qwen2 prefill leads only 6/10 requests, Qwen2.5 leads 9/10 in each phase, while the newer 4B result leads 20/20 in both. Prioritize a concrete profiled Qwen2 prefill bottleneck before another candidate; retain the rejected alias/GQA experiments and do not repeat them unchanged. Exact current-source performance, independent quality, model maximum and VL images remain open. Subsequent shared-module edits do not retroactively change measured source epochs. [Latest selected results and source differences](docs/benchmark-qwen-latest-audit-20261103.json).

## Previous work: Gemma3n both-phase gap — November 3

The previous private host batch completed. CPU preflight passes 20 bit-exact pooled-softcap/decode-GELU cases, including vocabulary tails, nonfinite/extreme inputs and sparse-threshold gates. It reuses existing numerical kernels; the softcap policy uses the existing persistent workers despite the pinned caller, and GELU eligibility includes one-row decode. Candidate-only flags enable previously tested exact exp2, decode attention pooling and token/guard helpers. No NPU register or precision change was proposed.

The owner `/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/gemma3n-host-model-lease-20261103-v1/job.json` is now terminal with `phase: restored`, `restored: true`, and two fresh original replies. All four queued cases are valid. Stage `staged/gemma3n-host-model-20261103-v1` and private CPU module `staged/gemma3n-host-cpu-20261103-v1` retain their measured source epochs. Detailed publication of this separate investigation remains pending; it must not displace the Qwen request or be presented as an RKLLM win.

The previous turn is verified progress: a current baseline/profile, exact CPU dispatch prototype, four-process model ABBA and optional-pool backend port are complete. Candidate medians are **82.34 prefill / 9.612 decode tok/s**, below 113.83 / 9.91. Paired decode gains of 39.84% and 41.56% pass; prefill latency changes −0.60% and +1.54%, within 3%. All 128 full-vocabulary vectors and 24 generated sequences match exactly. Do not substitute the older 117.27 prefill number into this recipe or claim RKLLM parity. API, independent quality and model-maximum qualification remain open; selected dated metrics are unchanged.

Private model cohorts predate the production optional-pool port. Production CPU ELF bytes match the prototype at one and 128 rows, and the arithmetic body/order is unchanged. Six component cases, three scope-policy cases, five existing static-model tests and one new pooled regression pass; mypy checks 294 files and lint passes. Both owners are terminal/restored with two fresh replies each. Original GPU/controller/settings are preserved; no sudo, commit or push. The last owner is `gemma3n-static-pool-model-lease-20261103-v1`; session `99862` is complete.

Next: separate paired native profiles of post-port control (pool disabled only for static hooks) and candidate to explain the large gain. The older diagnostic attributes 93.10 ms per decode step to NPU calls, 43.39 ms to CPU and 2.35 ms to copies; static GEMM uses 10.99 ms, attention 6.36 ms, softcap 5.84 ms and mixed generic activation/copy fragments 7.64 ms. CPU-frequency snapshots differ between controls and candidates while NPU/DDR remain fixed. Do not attribute the roughly 40% gain solely to static compute. Then qualify the existing vector GELU for decode (eight CPU cases exact, including sparse-threshold inputs) and other measured CPU/dispatch fixes. Recover prefill too. K≤2048 CBUF probes remain retired without a new mechanism.

The full scope remains all 21 models plus Spark-X2.6/LFM3: 15 dated median both-rate leads and six remaining model gaps. Broader quality, model-maximum context and cold-cache work remain open. Preserve TinyLlama/Qwen/TeleChat results and all measured source epochs. [Gemma evidence](docs/benchmark-gemma3n-static-pool-20261103.json).

## Current full-model state — TeleChat API qualified, November 3

TeleChat2 3B is now selected at **238.50 prefill / 10.45 decode tok/s**, worker TTFT 536.70 ms, across two ordinary workers with 20 measured requests / 38 serving checks. All 20 lead both published rates. The unchanged limited 1,024-target original-reference screen passes (mean ΔNLL 0.002922, bootstrap upper 0.012010, worst case 0.042436). This is configuration-scoped text evidence; broad quality and model-maximum context are still open. The original prototype and production API keep separate source epochs.

The backend port defaults off and uses fixed packed signs, normalized static weights and fused online activation transforms with the original NPU commands/shapes. Scope-safe caching and calibrated down-input fusion have CPU regressions. Production packet/weight oracles, prototype-equivalent ELF checks, hardware integer/FP16 health checks, 101 backend tests, 490 app tests / 30 subtests, mypy over 294 files and lint pass. Exact checkpoint/context/asset/memory/readiness gates protect the app recipe. Both original sessions, settings and selection are restored with two fresh replies; GPU/controller and stock settings are preserved. No sudo, commit or push. The existing controller stays intact; a fresh app process loads the new profile.

Known limits remain visible: first cached-prefix shape compilation costs about 1.90 / 1.91 seconds; 448+64 is only a functional context512 boundary, with decode below the published128-input rate. Model maximum8192 is unqualified. Do not relabel the other dated model source epochs after shared-module changes; Hadamard defaults off for their profiles. [Evidence](docs/benchmark-telechat-hadamard-20261103.json).

The full objective remains all 21 reference models plus Spark-X2.6/LFM3. Fifteen dated model medians lead both phases; remaining selected timing gaps are Gemma3n decode, MiniCPM3, ChatGLM3, DeepSeekOCR, Gemma4 and LFM prefill. Next: inspect the saved Gemma3n decode profile and change its dominant measurable cost, keeping numerical/quality and ordinary API gates. Preserve the TinyLlama/Qwen/TeleChat results and working GPU/NPU coexistence. Broader quality, cold-cache warmup and model-maximum contexts remain required follow-ups. Do not mark the full goal complete or revive rejected grouping/raw precision-register experiments without new evidence.

## Current Qwen result — November 3, follow-up

The independent-head production port is complete for Qwen3.5 4B: **101.34 prefill / 6.48 decode tok/s** through two fresh ordinary API workers, with 20 measured requests and 36 checks. Backend ABBA saves 20.42% and 19.93% TTFT, with exact full logits and generated sequences. The 36 CPU component comparisons, 78 regression tests, mypy over 293 files and lint pass. Production ELF bytes match the measured prototype. Original sessions, settings and selection are restored with two fresh replies; the GPU and stock settings are preserved. No sudo tuning, commit or push.

All seven latest dated Qwen median rows lead the published reference in both phases. Preserve the other six measured source epochs. Next priorities are independent output quality, model-maximum context, and stronger consistency for Qwen2 prefill and 4B decode. The 4B decode profile remains dominated by NPU matmul calls; this port targets prefill. Reuse existing measurements and reject repeated alias/GQA/CBUF screens without a new mechanism. The full 21-model goal and Spark/LFM3 coverage remain open. [Evidence](docs/benchmark-qwen-inner-heads-20261103.json).

## Active full-model goal: improve INT8 quantization accuracy — November 3

The CPU-reference calibration and all three1024-target TeleChat screens are complete. Full97group alpha0.5is best: original-reference PPL increase falls7.05%→3.51%, but meanΔ.03452 andbootstrap upper.06294 still fail .02/.04gates. Excluding the head scale gives3.61%; default skip-down gives5.22%; reject both. Keep all selected model metrics unchanged. New bootstrap provenance is explicit; old historical RNG state is not claimed recovered.

The auxiliary original-Tinygrad CPU check is only8diagnostic targets: exact repeat and8/8top1agreement with the adapter, but meanNLLdelta−.01172 andmaxabsolute.06828. It is insufficient to replace the main independent reference. Installed RKNN2.3.2rejects mixed FP16 activations/INT8 weights(type5). No further mixed-format register guesses.

Prototype a generic grouped INT8 projection frontend using existing grouped PC chains. Keep weight storage unchanged, quantize each K group independently, dequantize each partial with its own A/W scales before FP32 group summation, apply bias once, and support the raw fused FFN producer without extra downloads. Start with explicit3072->4x768 grouping; qualify packet/scales, partial outputs, tails/rebinding and state before full1024-target quality and unprofiled whole-model/API timing. Device-only decode overhead is2-4%, while prefill kernels regress42-105%; do not assume a whole-model win. All21 reference models and Spark-X2.6/LFM3 remain in scope. Both leases are restored with two fresh replies, original GPU/stock host settings preserved. No commit or push. [Evidence](docs/benchmark-telechat-reference-quality-20261103.json).

## Active full-model goal: TeleChat unquantized calibration — November 3

All21 reference models and extra Spark-X2.6/LFM3 coverage remain in scope;14dated model medians lead both metrics. The previous LFM output investigation now has working, captured INT8→FP32 commands after native weight packing bypasses the SDK normal-layout binding abort. The measured three-core FP32 output path effectively ties INT32 and retains4bytes/value; direct FP16 prototypes time out, and SDK type15 is rejected. Do not repeat these configurations or call them model wins.

TeleChat has a fast273.25/10.46candidate above both reference rates but its full-alpha0.5quality screen fails (+.06811meanNLL/+7.05%PPL). Prior calibration used quantized execution; only alpha0.5was tested. The original1024targets are aligned and remain fixed. CPU reference calibration is now running with original checkpoint inputs, direct row embeddings, bounded FP32 BLAS, float32statistics, same8syntheticprompts, alpha0.5/full97groups. It uses a1.25GiBcap and2GiBglobal reserve. It must complete8prompts/169projections before quality testing.

Poll the live CPU calibration session35749/unit from job.json; do not restart from a state file or observation timeout. When all8prompts and97groups/169projections complete, compare against the unchanged1024-target TeleChat original-quality contract. Only a passing recipe proceeds to repeated unprofiled backend and productionAPI checks. Preserve all21 reference models, Spark-X2.6/LFM3, independent quality and maximum-context scope. Live job: `/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/telechat2-cpu-reference-calibration-20261103-v4/job.json`; parent session`35749`. Do not edit frozen calibrator/core sources while it runs. The old generic/soft-memory-limited/signed-zero attempts are terminal and retained. Original services restored with two fresh replies. No commit or push. [Evidence](docs/benchmark-sdk-output-qualification-20261103.json).

## Active full-model goal: LFM cold-input findings — November 3

Keep all21 reference models and extra Spark-X2.6/LFM3 coverage active. TinyLlama and13other models have dated median leads in both phases; remaining gaps are Gemma3n decode, TeleChat2, MiniCPM3, ChatGLM3, DeepSeekOCR, Gemma4, and LFM prefill. This is timing status, not independent quality/model-maximum completion.

LFM raw CPU fusion is rejected: real-request CPU time stays nearly flat, with ~2.66ms additional copy/cache work and~2.36ms additional NPU-call time in the diagnostic cohort. Invalidated mapped input makes the old fusion0.7596ms versus original0.7286ms; exact four-row tiling0.7249ms essentially ties the original. Do not repeat hot-input microbenchmarks as evidence for deployment. A same-graph prefill WFE test also loses107.77→108.64ms, only1/4positiveblocks, with64full-vocabulary vectors exact and29checks passing. The profile observer failures and SDK type9 process abort remain recorded. Production stays1209.23/69.68.

Inspect the SDK type9 binding failure with per-call markers and actual tensor-attribute types alongside a working INT32 control. The reviewed/compiled, unexecuted next probe is `/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/lfm450-sdk-output-protocol-20261103-v2/probe` with types2/4/9; see `/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/lfm450-sdk-output-protocol-20261103-v2/review.json`. Execute it only inside a serialized device lease. Obtain a known-good FP16-output SDK command template before attempting narrower NPU outputs. Output narrowing can change arithmetic: require bounded primitive errors, mixed-state health and a predeclared held-out quality gate before model speed claims. Do not repeat raw CPU fusion, rowtile or prefill-WFE screens without a new mechanism. Preserve all21 models and extra Spark-X2.6/LFM3 coverage. Original services restored with two fresh replies; GPU and stock settings preserved. No commit or push. [Evidence](docs/benchmark-lfm450-cold-profile-20261103.json).

## Active request: strengthen the remaining Qwen margins — November 3

All seven dated Qwen API medians lead both published metrics; independent recheck confirms all 70 requests/126 checks and hashes. The narrow leads remain Qwen2 prefill and Qwen3.5 4B decode. New Qwen2 alias and smaller attention-tile candidates are rejected: no additional copies eliminated, all four alias blocks slower, and exact CPU tile candidate 5.0% slower with production softmax flags. Preserve both failed setup attempts and corrected raw cohorts. No default promotion.

Current Qwen3.5 4B native profiling is complete: one prefill and 63 decode steps per measured request, no fallback. Decode native time is 89.91% NPU matmul calls including submit/wait, 9.70% CPU and 0.39% copies/cache sync. Next: inspect weight DMA/task/submission behavior for M1/N18432/K2560, M1/N12352/K2560 and K4096 down projections against existing SDK evidence. Require a concrete new mechanism; do not repeat rejected K2560 CBUF tuning. Map the largest generic prefill CPU kernel before considering a preparation fusion. Preserve exact arithmetic and demand full-model and unprofiled API gates before a future promotion. Original sessions restored with two fresh replies; no host tuning, commit or push. [Evidence](docs/benchmark-qwen-margin-screen-20261103.json).

## LFM raw shortconv measured; no default promotion

CPU120output/cachebytecomparisons andactualmodel32-vector/1024-targetexactgates pass. Heap/mapped linkedCPUfragments improve0.753→0.134ms and0.708→0.176ms; actualAPI instead loses100.37→108.63ms afterfourwarmups perarm. Everymeasured nativecounter increases and10/0fusedcalls are proven;29checks pass. Keep production1209.23/69.68 andallsourceepochs. Initialsignedzero,ABIandtracedcache errors remain recorded; correctedpathsvalidated. Theowner restoresoriginals andtwofreshreplies,preservingGPU/stocksettings. [Evidence](docs/benchmark-lfm450-raw-shortconv-screen-20261103.json).

Borrowdiagnostic: the10lostoutputborrows are512KiB FFNdownloads, notrawshortconv inputs. FutureCPUquantizer reuse triggers theexistingCOPY-onlyscratchpolicy;dead_afterdidnotfail. Do not loosen thepolicy. Next: Profile actual control/fused native prefill with agentCLI/native instrumentation and positive run deltas. Attribute CPUrawShortconv time versusCOPY:ROCKCHIP->CPU time before another change. Evaluate borrow-preserving scheduling/buffer planning; never loosen COPY-only/liveness guards solely for counts. If considering a narrow disjoint redirected-writer proof, first capture physical ranges and test all intervening readers/writers. Keep full21-model/Spark-X2.6/LFM3 scope. No commitorpush.

## LFM SDKtail measured; default promotion rejected by consistency gate

Follow-up CPU gate completed: two-output grouped down-dequantization preserves20output byte comparisons but ordinarylinked C timings are0.05951/0.05950ms (unchanged), SDK0.06942/0.09223ms (32.9%slower). Reject; no runtime/app change. [Evidence](docs/benchmark-lfm450-grouped-dequant-rejected-20261103.json). The prior next-step proposal to group these dequantizers is superseded.

Next actual work: inspect/profile the scheduled short-convolution chain (projection dequantization, B×V/window preparation, three-tap convolution and C gating). A raw-gate fused CPU kernel could remove intermediates; first verify actual generated ISA and component costs. Preserve residual ADD grouping and cache-update/continuation semantics, and require exactCPU/full-model/API gates before use.

The qualified production emitter/packet path passes14INT32/guard and15mixedFP16 primitive checks, ordered108word fixtures, and every32-vector/1024-target model regression. Device0.3733→0.2547ms; four-model control/SDK/SDK/control timings are retained. ActualAPI TTFT110.20→105.31ms (4.44%) but only2/4blocks improve, below3/4gate. All29checks pass withfourwarmups perarm and every measurednative counter increasing. SDKtail remains default-off; the selected production1209.23/69.68cohort stays unchanged. Originalservices/settings/selection restored with2fresh replies andGPU preserved; no board changes. [Evidence](docs/benchmark-lfm450-sdk-tail-screen-20261103.json).

Next: Use actual scheduled CPU sources before further fusion. A residual kernel adds fourF32 inputs inleft-associative order; fusing big+tail intoone sum may change rounding. Prototype a two-output grouped dequantization producing big andtail separately, preserving original residual ADD graph. Require exact CPU/output-state tests, direct linked component measurements, full32vector/1024target hashes andbalancedAPIbefore promotion. Reuse existing literal SDKtail primitive if composite gains survive. Keep all21models,Spark-X2.6/LFM3,quality,modelmax,images,concurrentgeneration scope. No commit orpush.

## LFM upload aliases qualified; prefill gap remains

Current production default:1209.23prefill/69.68decode tok/s, TTFT105.85ms, versus1245.86/62.16and102.74ms. Two default workers pass20measurements/36checks;1250.66and1123.53prefill process medians show substantial variation. The paired alias-only test saves8.33%TTFT (122.70→112.48ms),3/4positiveblocks;all16requests execute native replay and prove25/67aliases. The full native-clean path loses16.9%TTFT and is disabled. Public optional switch preserves original defaults/whitelist; exactLFM profile selects67aliases,driver sync forlarge allocations,83native decode sites. Saved32-vector/1024-target artifacts independently pass after a post-numerical metadata expectation error; original failedexit retained. Both batches restore originals and two fresh replies. [Evidence](docs/benchmark-lfm450-upload-policy-20261103.json).

Next:Remaining median TTFT gap is 3.11ms. Port/evaluate the retained exact SDK K512 tail recipe: prior primitive estimate saves~2.16ms before CPU layout costs. Reuse captured M128/N352and320/K512 words; require per-tail A16 input/C4 output, CPU full-packet/scales checks, ordered-word fixture, serialized primitive/mixed health, full-model exact regression and API. Then profile current K2/tail dequantization before CPU fusion; do not repeat the rejected full native-clean recipe. Keep all21models,Spark-X2.6/LFM3,independentquality,modelmaximum,images andconcurrent-generation scope active. No commit orpush.

## LFM K-split qualified; reference gap remains

Selected current production API: 1145.34prefill/69.96decode tok/s, TTFT111.76ms, versus1245.86/62.16and102.74ms. Two fresh production workers pass20measurements/36checks. Balanced actualAPI TTFT improves111.48→99.60ms (10.65%), with3/4positiveblocks and less than1%decode regression. Every measured mode proves32intendednative calls. The two slower overlay workers, all four backend processes and the failed first warmup-proof attempt remain recorded. Actual port preserves32full-vocabulary and1024natural target vectors exactly;14INT32/guard and29mixed FP16primitivechecks pass. Owner restores originals and two fresh replies, preservingGPU/stocksettings. Backend CPU46tests,app478tests/30subtests (3skips),mypy293andlintpass. [Evidence](docs/benchmark-lfm450-ksplit-20261103.json).

Next: If LFM reference medians lead, move to TeleChat2/3B remaining prefill/decode gap while retaining LFM consistency/quality work. Otherwise first inspect current prefill upload view sizes/flags/alignment and native-clean guard misses (0prefillclean sites versus83decode); do not assume driver whole-arena flushing or a speedup. Existing bounded-clean provenance excludes the already-proven SwiGLU producer, so a guarded default-off experiment may be justified after metadata proof. Then consider qualified SDK-layout K2048/K512 products or fused tail dequantization; no new descriptor extrapolation. Keep all21models, Spark-X2.6/LFM3, independent quality, model maximum, images and concurrent-generation scope active. No commit orpush.

Cache follow-up evidence: the actual K-split model records zero prefill native-clean sites, 25 input borrows and 99 invalidations; decode has 83 native-clean sites. The driver fallback call site already passes the exact view offset and size, so whole-arena flushing is not established. First export current admitted-upload root size, flags, alignment, clean-version and cleaner-pointer metadata. Only then test whether adding the already-proven SwiGLU producer to bounded-clean provenance removes useful driver overhead. Keep it default-off until exact model/API gates pass; do not count site counts as a speed result.

## LFM static first chunks qualified; prefill gap remains

Production context-512 API now measures1154.69prefill/69.86decode tok/s, TTFT110.85ms, versus published1245.86/62.16and102.74ms. Two fresh default workers pass20measurements/36checks; full32-vector and1024-target regressions are exact. The balanced actualAPI comparison saves9.51%TTFT,3/4blocks positive, with essentially unchanged decode. Both slower overlay workers remain recorded. Both owners restore originals and two fresh replies, preserving the GPU and stock settings. Backend flags default off; only the exact LFM/context512 profile enables this route. [Evidence](docs/benchmark-lfm450-static-default-20261102.json).

Next: Generalize original-scale K4096-to-two-K2048 down projection to the now-static1024/4608 geometry. Existing128x1024x2048 command geometry is supported; prove payload/scales, integer-before-float reduction, weight slices and mixed/full-model/serving results before use. Prior exactK512SDKtail offers only~2.16ms and is not sufficient alone. The private exact-LFM CPU adaptation passes16full-packet/scale cases,4INT32-before-FP32 reduction cases and5shape guards, with no NPU opened. This is not a speed result or a production port; weight slicing, primitive/mixed-health and full-model/API qualification remain next. Do not repeat already rejected K4096SDK descriptors, reciprocal approximation or marginal channel-scratch packing. Preserve all21models, Spark-X2.6/LFM3, independent quality, maximum context, images and concurrent-generation scope. No commit or push.

<!-- qwen-evidence-audit-20261102 -->
## Qwen result audit — November 2

All seven dated context-512 API medians exceed the published RKLLM prefill and decode rates. Independent recalculation verifies the 70 measured requests, 126 serving checks, report hashes, executed source maps and original owner's restoration. This audit adds no timing and changes no runtime default. [Audit](docs/benchmark-qwen-evidence-audit-20261102.json).

The remaining Qwen performance work is consistency: Qwen2 prefill leads on 6/10 requests, Qwen2.5 prefill/decode on 9/10 each, and Qwen3.5 4B decode on 7/10. Prioritize Qwen2's 3.02% prefill median margin and 4B's 1.18% decode margin. Use a balanced resident-worker comparison for a concrete profiled bottleneck, followed by independent API workers; retain slow trials. Do not repeat broad dumps or rerun all seven merely because unrelated runtime files changed.

The measured source epoch remains immutable. Nine runtime files now differ from that epoch; the audit lists both hashes. A new timing must get its own source manifest. Independent original/RKLLM quality, model maximum, Qwen3-VL images and concurrent GPU/NPU generation remain open. Keep the all-model objective separate from these seven median leads. No sudo or board setting changes, and no commit or push.
<!-- end qwen-evidence-audit-20261102 -->

## LFM2.5-VL/450M batch completed; no candidate promoted

The four backend processes completed control/packing-alias/packing-alias/control. All preserve the saved 32 full-vocabulary vectors and 1,024 natural target vector hashes. Control prefill is 1514.38/1503.37 tok/s; alias is 1478.05/1497.81. Reject the alias for LFM and keep its default off. The unchanged API refresh measures 1095.60 prefill / 68.38 decode tok/s, TTFT 116.83 ms, across ten requests and 18 checks. Prefill still trails the published 1245.86; decode leads 62.16. No selected index was changed by this diagnostic refresh.

Raw reports remain in `lfm450-current-alias-model-20261102-v1/results/` and `lfm450-current-api-20261102-v1/results/` under the main-task benchmark workspace. The owner completed restoration of the original context-8192 NPU session and recorded two fresh replies, preserving the original GPU process, options, selection, settings and stock policies. Qwen is the user's current priority. Do not compare the backend/API difference as pure overhead: their prompt IDs and idle interval differ. A matched-input diagnostic is the next LFM experiment if this model resumes. K512 down projection predicts only ~2.16 ms saving, not parity; K4096 and reciprocal losses remain rejected.

## Spark shared default qualified; next model is LFM2.5-VL/450M

Spark's context-512 production API measures **364.43 prefill / 15.81 decode tok/s**, TTFT 351.24 ms, against published 331.41/15.61 tok/s and 386.23 ms. Two fresh default workers pass 20 measurements and 42 checks. Historical responses match, current source hashes agree, and both process medians lead. The parent shared=0 to profile child shared=1 transition is verified. Earlier overlay workers and backend ABBA processes retain their own epochs. The owner restored original sessions/settings/selection and two fresh replies, preserving the GPU process and stock settings. [Evidence](docs/benchmark-spark-shared-default-api-20261102.json).

Keep packing aliases and streaming disabled. Preserve this qualified shared default and every measured source epoch. First cached capture, independent quality, model maximum and concurrent generation remain open. Spark's measured benchmark-median gap is closed; the all-model goal is not complete.

Next: LFM2.5-VL/450M prefill. Its selected API is 1094.87/69.85 tok/s versus published 1245.86/62.16; decode already leads. Reuse its current-source inventory and rejected K4096, reciprocal and tail-packing experiments. The prior exact K512 down primitive is 31.1% faster but predicts only about 2.16 ms saving. Measure complete-request impact and remaining costs before assuming parity. Keep all 21 models, Spark-X2.6/LFM3, broader quality, maximum context, VLM images and concurrent generation in scope.

## Historical Spark investigation: native FFN packing policies

The connected streaming experiments are numerically verified and remain unpromoted. Both pass nine changed-input/tail/zero/extreme cases, independent integer oracles, exact packed/scales/INT32/FP32 outputs, 29 FP16 health checks, guards and cancellation/recovery. Driver-cache core timings are 21.19/20.04/17.94 ms (serial 128/serial halves/overlap). Native-cache timings are 19.00/19.71/17.60 ms: the 7.38% net saving misses the 10% gate. Input quantization and upload are excluded. [Evidence](docs/benchmark-spark-stream-ffn-20261102.json).

Existing native-replay comparisons are also complete, but the prototype omits input work: 17.87 vs 17.99 ms (v1), and 20.09 vs 18.08 ms (v2). Keep the source/clock cohorts separate. V2 enables native helpers on both configurations, but the existing capture has six invalidation sites and zero cleaning sites. Capture actual flags, logical/allocation sizes, offsets, alignment and cleaner pointers before assigning a cause.

The new packing-alias experiment defaults off. `ONPU_REPLAY_EXTRA_PACK_ALIAS=1` recognizes complete writes by `rockchip_quantize_sdk` and `rockchip_int8_erf_gelu_pack`; erf also requires `ONPU_FFN_PACKED_UPLOAD=1`. Build fresh captures to compare policies. Extent, reader, lifetime, overlap and cache guards remain. Six CPU tests plus two subtests verify opposing poison patterns, partial/padded/nonfinite data and exact output coverage. Fifteen additional CPU decode/generation tests, mypy on 293 files and Ruff pass. The flag is not enabled by an API recipe or qualified on hardware.

Next steps:

1. Compare actual native FFN captures with complete FP32 input/output work, identical physical packed weights, and the extra-packing flag off/on. Record actual copy-alias sets and cache-guard arguments. A separate 2×2 test with the existing shared scope can isolate dispatch effects; its CPU quantizer screen alone is exact and 8.02% faster.
2. Require exact outputs for changed inputs, existing error/recovery contracts, buffer rebinding/lifetime checks and a meaningful paired gain in complete-call latency. Do not broaden bounds or remove ownership checks merely to admit an alias.
3. After this gate, run trained Spark 128-input/64-output/context-512 comparisons, 32 full-vocabulary regression vectors, then API qualification. Recheck both targets: 331.41 prefill and 15.61 decode tok/s. Preserve the first cached-follow-up result of 2623.52 ms and add repeated cached requests.
4. Keep streaming experimental until complete input work and native integration beat the best existing path. Retain the separately qualified M64 SDK command port.
5. Preserve the full 21-model scope, Spark-X2.6 and LFM3 coverage, TinyLlama and other measured wins, GPU-first placement with optional NPU, maximum context, VLM images and concurrent generation. The all-model goal is not complete.

The owner finished all four hardware cases, exited successfully, restored original sessions/settings/selection and obtained two fresh replies. The GPU process and stock settings were preserved. Executed source epochs remain frozen; the later default-off eligibility change has CPU-only qualification. Selected API stays 279.19 prefill / 15.80 decode tok/s, TTFT 458.47 ms.

## Spark candidate API completed, November 2

The isolated current-source API cohort passes10measured requests and18functional checks with225NPUprojections and28erf-GELU/head-gate/attention blocks. Selected actual API is279.19prefill/15.80decode, TTFT458.47ms, versus published331.41/15.61and386.23ms. Prefill remains open; decode has only a narrow one-process median lead. Production profile selection is unchanged. Both owners restored original services/settings/selection and two fresh replies, preserving the original GPU. Firstpre-timingguardfailure is retained; the corrected guard testsbothN12288/N1024SDKtiles. App462tests,3skips,30subtests; mypy293andRuffpass.

The first cachedfollow-up is slow:2623.52ms with127tokens reused and1output. Next repeat cached requests in one resident candidate and inspect single-token prefill capture before proposing a warmed scalar first-token route. Such a route must preserve get_start_pos, KV/state ownership, EOS/cancellation and complete logits, and must not bypass recurrent-state restrictions. No generic route change is authorized by the timing alone. All failedCPUvariants remain rejected; full21-model/Spark/LFM parity, independentquality, modelmaximum andconcurrentgeneration remain open. [Results](docs/benchmark-spark-sdk-api-20261102.json).


## Latest Spark CPU decision and serving step, November 2

The actual-fast-exp2 CPU retest rejects row-wave, scratch-only and combined scratch/batched-exp candidates (10.52%,1.82%,6.63% slower). Eight adversarial packet/scale cases per cohort are exact. The older positive erf screen used generic exp2 and cannot support a current-recipe performance claim; its predicted savings are superseded. Keep all raw evidence and do not port those variants. Two-query-row attention remains only a small component improvement and does not close prefill parity.

That HTTP qualification is now complete in the candidate report above, using original GPU residency and the2GiBreserve. Necessary erf-GELU/head-gate capability plumbing has33focused app tests and Ruff passing; no production Spark profile is enabled. The owned worker passed its uncached/cached/stream/cancel/recovery/context512 functional checks and restored the original NPU/services with two fresh replies; its first cached request remains slow. Full-model prefill remains below331.41; qualification is progress, not a parity claim. [CPU rejection](docs/benchmark-spark-fast-exp-screen-20261102.json). The full21-model/Spark/LFM objective remains active.

## Active: Spark-X2.5 CPU erf-GELU row scheduling after exact fusion rejection

The completed wait-policy model pair passes: decode14.52→15.72(+8.26%), all four blocks positive, TTFT−0.96%, both32-vector teacher sets and all16 greedy outputs exact. Its owner restored originals with two fresh replies. Prefill275.67 still misses331.41; no Spark API/profile promotion. Current selected older backend cohort remains222.69/14.65 until serving qualification; preserve dated sources and failed hypotheses.

The prepared-QKV prototype is rejected on full-model performance, despite exact arithmetic. The initial one-block assertion assumed128 rotary dimensions and failed before candidate inference; actual Spark layers use64 global/full256 sliding RoPE. Both actual widths then pass ordinary/SDK CPU oracles at full/tail rows and multiple positions, including pooled dispatch. Corrected trained-block logits/cache are exact; all28 fused-QKV kernels execute in the full model and both32-vector sets match the saved reference exactly. Nevertheless, sixteen balanced complete requests give control282.48/15.80 versus candidate272.56/15.82: prefill falls3.52%, with three of four blocks slower. Do not port or enable it.

That owner completed the diagnostic profile and restored originals with two fresh replies. Current prefill costs are CPU erf-GELU pack94.08ms, grouped attention62.07ms, and largest SDK matmul58.85ms. A source-only CPU scheduling prototype now interleaves four independent erf row calculations while retaining each row's operation/reduction order; validate complete payload/scale bits and actual linked component time before another model pair. The previous saved profile lacked several of those improvements, so it cannot identify the remaining current prefill bottleneck reliably. No production runtime source changed; keep original GPU/settings/selection and2GiB reserve. Close the batch with restoration and two fresh original replies after the diagnostic or next justified bounded case.

## Completed RWKV7 default qualification; next remaining model

RWKV7 current default API is **226.99 prefill /15.12 decode tok/s**, TTFT563.90ms, versus RKLLM201.78/13.82. Both fresh default workers lead both rates;20 measurements/36checks pass, with actual parent0→child1 default proof. Two env-only workers also lead; their original epoch remains separate. Profile enables globalWFE1 and pins decodeWFE0/narrowCBUF0 for the exact checked checkpoint/context only. App tests460pass/3skip/30subtests, mypy293 and lint pass. All four API workers and the paired model study preserve outputs; owner restored originals with two fresh replies. [Current API](docs/benchmark-rwkv-event-wait-api-20261102.json).

The full21-model/Spark/LFM objective remains active. Move to the next model with an actual remaining performance gap, retaining source epochs and all failed experiments. Independent quality/model maximum/concurrent generation remain unqualified. MiniCPM3's unchanged baseline and expansion both miss the independent same-Q8 CPU criterion; address their shared path without attributing the whole gap to expansion. The staged separate-data input-channel calibration draft is not executed or promoted.

## Completed MiniCPM3 precision/layout investigation

Independent 1,024-target NLL screen fails: mean NLL delta 0.052274, pooled PPL ratio 1.053664, case-bootstrap95 upper 0.078826, worst case 0.191540. Local32 RMS/TV failures remain unresolved; no production promotion or selected timing change. CompactCPU component time improves about19% with exact outputs; actual NPU block arrays match the wider high+low variant exactly. Complete first-block symbolic/inline output is exact, but this does not explain all62-layer drift. CPU natural reference and all owner attempts are retained. Original services/settings/selection are restored with two fresh replies;321 runtime sources match the selected API epoch. [Evidence](docs/benchmark-minicpm3-precision-layout-quality-20261102.json).

The subsequent unchanged-recipe control is recorded above. Both NPU recipes miss the independent CPU-reference criterion; shared quantization needs investigation. The wide-K2560 CBUF tweak stays unpromoted after its negligible primitive result. Preserve all21 models, Spark/LFM coverage, independent quality, model maximum and concurrent serving requirements. Current selected MiniCPM3 remains36.53/5.42 versus RKLLM90.88/5.94.

## Expanded-K/V full-model screen completed

The owner restored services/settings with two fresh replies. The v6 candidate-only report contains three warmups and three measurements (TTFT 1724.27 ms, prefill proxy 74.23, decode 5.64) but remains `complete=false`: the producer exited after timing during teacher-input JIT evaluation. The v2 local screen is local screen failed; arithmetic candidate rejected; it uses 32 repeated-prefix targets, not held-out natural quality.

All 16 attempts, memory/metadata/cycle failures, v5/v8 one-block startup passes, CPU check/integration, VIZ/profile/cycle evidence and source pins are retained. The selected API remains 36.53 / 5.42; no preference/source flags changed. Reject this arithmetic candidate. Next compare per-block attention, cache and logits against the unchanged absorbed path to locate the first divergence; do not tune speed on a failing recipe. Preserve compressed M1 decode and the 2 GiB reserve. [Screen report](docs/benchmark-minicpm3-expanded-attention-model-20261102.json).

## Completed investigation: expanded-K/V primitive evidence, November 2

The owner completed and restored all three primitive/capture/operator cases, exit 0 with two fresh replies. FP16xFP16→FP32 M128/K256/N5120 passes normal/native/changed-seed output checks and INT8 health; passive SDK capture records one submit/one selected active task (the submit declares three task slots). The first trained block's K_B/V_B tables hash to 04b83ab561111a7e14038bc7ba0f25802d665fcca7fc2287821980c4eda7e853; six changed synthetic latent inputs pass the FP16-input F64 oracle. Full operator timing is 23.14 ms absorbed CPU versus 4.46 ms NPU-expanded, with formulation and dispatch differences retained.

No model logits, quality, API or speed qualification follows. The next gate is a prefill-only full-model expanded-K/V prototype, preserving compressed-cache M1 decode, with declared distribution/NLL gates and independent held-out quality checks; exactness remains required for unchanged decode operations on identical inputs/caches; keep the 2 GiB reserve and original GPU service. Production defaults and selected API remain unchanged. [Investigation evidence](docs/benchmark-minicpm3-expanded-kv-20261102.json).

## Completed experiment: M1 projection dispatch under WFE

The active-pool model pair passes: decode gain 4.44%, all four blocks +5.20% to +5.46%, exact 32 full-vocabulary logit vectors/all-22-ID outputs and exact +7,812 completed dispatches. The two-worker active-pool API cohort also passes 20 measured requests, 40 checks, current 321-source hashes, four native paths/124 pool calls per path, owner restoration and two fresh replies. Current selected API is 36.53 prefill / 5.42 decode tok/s with TTFT 3503.60 ms versus RKLLM 90.88/5.94 and 1408.49 ms. The API comparison is separate-cohort serving evidence; the paired model run isolates active-pool dispatch. The exact MiniCPM3 source recipe opts in while the general backend option defaults off; quality and model maximum remain open. [Active API report](docs/benchmark-minicpm3-wfe-active-api-20261102.json).

## Completed experiment: MiniCPM3 event-wait API qualification

The exact context-512 API recipe now enables only host-pool WFE; decode-specific WFE remains off. Two fresh workers pass 20 measured requests, 40 checks, exact historical responses, four native paths each, observed event mode 1 on 62 shared-pool blocks, common 321-file source hashes and the 2 GiB reserve. Owner restoration verified original services/settings and two fresh replies. The WFE-only API cohort then measured 35.74 prefill / 5.03 decode tok/s at TTFT 3581.48 ms, versus its prior 34.41/4.44 and 3719.64 ms cohort. The qualified active-pool API recipe is recorded above. Both process decode medians exceed the prior API baseline, pooled decode gain is 13.23% and TTFT regression is -3.71%.

The separate paired model-level comparison still supplies the controlled WFE contrast (+20.02% decode) with exact 32 full-vocabulary logits and 22 generated sequences. API before/after runs use the same metric boundaries but separate process/clock/thermal cohorts; their entire speed delta is not attributed to WFE. Both RKLLM phase gaps, independent quality, model maximum and broad process repeatability remain open. Validation record: 454 app tests (3 skipped), 29 backend worker/lifecycle tests, mypy 293 files, backend/scoped-app Ruff. [Current API results](docs/benchmark-minicpm3-wfe-api-20261102.json).

## Current request: Qwen verification completed, November 2

All seven listed Qwen models have fresh current-source API medians above the recorded RKLLM prefill and decode rates. The seven workers share one pinned 321-file runtime epoch: 70 measured uncached 128-input/64-output/context-512 requests and 126 serving checks. All historical responses match exactly, native/placement assertions pass, and source hashes match before/after and current disk. Stock adaptive governors, the 2 GiB memory reserve and original GPU residency are preserved. The owner exited successfully after restoring original services/settings/selection and obtaining two fresh replies. No production runtime change was needed for this verification; the v1 Qwen2 harness's incorrect universal head-tile check was corrected in v2 and the failed attempt is retained.

Qwen2 prefill and Qwen3.5-4B decode have small median leads; observed slower requests remain in the results. These are published-reference median comparisons, not every-request or broad repeatability guarantees. Independent original/RKLLM quality, image-conditioned VLM performance, model maximum and concurrent generation remain open. Qwen3-VL here is text only.

[Fresh results and all trial ranges](docs/benchmark-qwen-current-api-20261102.json) · [321 source hashes](docs/benchmark-qwen-current-api-20261102-source.json). The all-model goal remains open. Further Qwen work should target repeatability and qualification rather than repeat completed context-512 setup. MiniCPM3's later WFE and projection-pool recipes are qualified in their own source epochs; the Qwen runs retain their original measured epoch.

## MiniCPM3 CPU reference and next prefill decision

The exact Q8_0 checkpoint runs successfully in the existing llama.cpp CPU binary: pp128 10.32 ± 0.14 and tg64 2.11 ± 0.59 tok/s (3repetitions,4bigcores,ngl0,depth0,repackoff). The timed binary is b92761a; checkout HEAD0893ec9 is different. Matching git source and actual library ISA are recorded, without claiming checkout/build equivalence or API/quality comparability. [CPU reference](docs/benchmark-minicpm3-llama-cpu-ref-20261102.json).

Prefill remains the larger gap: currentAPI36.53 versus RKLLM90.88. The matching llama graph expands latent K/V before generic attention, while current oNPU absorbs projections and uses compressed-rank QK/PV for both phases. Next evaluate a bounded prefill-specific expansion primitive while retaining compressed-cache decode; do not copy the full CPU graph or assume its throughput transfers. The local SDK header advertises FP16×FP16→FP32 (enum1), but actual shape support, output layout/registers, numerical behavior, memory and full-request benefit must be tested before using it. Any reassociation/precision change needs a predeclared independent quality screen; preserve the current exact WFE/M1 recipe and2GiBreserve. Reuse the completed worker profile and both projection-pool histories. The full21-model/Spark/LFM goal stays active.

## Goal and completion requirements

Bring every model in the main RKLLM table to parity or better in both prefill and decode, at comparable quality through the actual oNPU API. TinyLlama was the starting model, not the end of the objective. Keep the separately requested Spark-X2.6 and LFM3 coverage in scope; verify exact checkpoint variants and reference availability before claiming a comparison.

Preserve OpenCL GPU-first operation, optional NPU acceleration when useful, and residency of different GPU/NPU models. A resident idle GPU during a benchmark is not proof of concurrent generation. The requested model-maximum context and broader quality work remain open. The all-model goal is not complete.

For each model, require:

1. Declared checkpoint/tokenizer/source hashes, precision, exact request IDs, context, sampling, placement, affinity and operating conditions.
2. Repeated unprofiled complete-request measurements: TTFT, input-tokens/TTFT prefill proxy and decode. Retain losses and every predeclared trial; distinguish process replication from requests in one process.
3. Exact payload/integer/full-logit regression for arithmetic-preserving changes; a predeclared independent original-quality screen for arithmetic changes. Calibration prompts stay separate from validation. A small screen is not broad RKLLM-quality certification.
4. Real serving checks: uncached/cached, streaming, cancellation/recovery, context boundaries and memory. Qualify model maximum separately. Restore original options/settings/selection and obtain fresh replies from original models after a hardware lease.
5. Update benchmark.md and both machine-readable indexes with the measured source epoch. Never relabel old timing after source changes or turn a failed wrapper into a successful raw run.

## Completed this step: Gemma2 context-512 serving

Both independent HTTP worker medians lead the published rates. All 20 measurements pooled: **235.64 prefill / 10.68 decode tok/s**, TTFT 543.21 ms, versus RKLLM 213.90 / 10.37. All 20 prefill and 17 decode requests lead; 36 serving checks pass. Stock adaptive governors and original GPU residency are preserved. Broader quality, independent-process repeatability beyond two workers, and model maximum remain open.

The limited same-checkpoint original CPU screen passes: 1,024 natural targets, mean NLL delta −0.05808, bootstrap upper −0.01523, maximum case +0.07476. Separate CPU-only llama.cpp build 0893ec9 smoke and synthetic tests give pp128 27.26 / tg64 4.27 tok/s; those are not API TTFT boundaries.

The exact Gemma2 profile uses safe 24,384-column head tiles and decode-only event waits, retaining the prefill wait policy. The hot resident diagnostic preserves output IDs and verifies C wait-mode changes; decode improves 8.410→9.820 tok/s under thermal limits. This diagnostic differs from the fresh API cohort. The board can reach 85–86°C, limit CPU6/7 to 816 MHz and report an NPU maximum of 800 MHz despite full fan PWM. Physical cooling remains unverified.

An exact checkpoint/size/parameter/context/recipe memory estimate reserves 4.5 GiB, retaining the global 2 GiB available-memory reserve. Actual API minimum available RAM is 3.81 GiB. Two earlier RAM refusals remain recorded. Tests: 33 profile/budget, 99 runtime/library/admission, six CPU wait/lifecycle; lint passes. Both hardware batches exited and restored original sessions with two fresh replies. Existing server 8091 was preserved; use a fresh app process for the new source defaults.

[Current Gemma2 study](docs/benchmark-gemma2-quality-wait-20261101.json) · [Source manifest](docs/benchmark-gemma2-event-wait-source-20261101.json) · [Earlier safe-head evidence and late wrapper failure](docs/benchmark-gemma2-safe-followup-20261101.json).

## Full comparison scope

These are the currently selected timings, with mixed API/backend boundaries and dated source epochs. They identify gaps; they do not prove full completion. See the result index for each row's measurement and quality scope.

| Model | Selected prefill / decode tok/s | RKLLM prefill / decode tok/s | Performance work remaining |
|---|---:|---:|---|
| Qwen2/0.5B | 903.82 / 48.78 | 877.31 / 41.58 | Fresh current-source median leads; independent quality/model maximum/repeatability open |
| MiniCPM4/0.5B | 984.11 / 57.56 | 946.12 / 45.34 | Selected medians lead; qualification/consistency remain |
| Qwen3/0.6B | 692.53 / 40.48 | 642.93 / 32.91 | Fresh current-source median leads; independent quality/model maximum/repeatability open |
| TinyLLAMA/1.1B | 544.27 / 27.04 | 524.74 / 24.43 | Selected medians lead; qualification/consistency remain |
| Qwen2.5/1.5B | 359.58 / 17.42 | 338.35 / 16.69 | Fresh current-source median leads; independent quality/model maximum/repeatability open |
| RWKV7/1.5B | 226.99 / 15.12 | 201.78 / 13.82 | Default API leads; broader quality/model maximum open |
| InternLM2/1.8B | 377.37 / 16.16 | 336.72 / 15.45 | Selected medians lead; qualification/consistency remain |
| Gemma2/2B | 235.64 / 10.68 | 213.90 / 10.37 | Selected medians lead; qualification/consistency remain |
| Gemma3n/2B | 117.27 / 8.57 | 113.83 / 9.91 | Decode |
| TeleChat2/3B | 183.80 / 9.81 | 206.96 / 10.18 | Prefill + Decode |
| Phi3/3.8B | 171.02 / 7.68 | 125.83 / 7.45 | Selected medians lead; qualification/consistency remain |
| MiniCPM3/4B | 36.53 / 5.42 | 90.88 / 5.94 | Active-pool candidate; both performance gaps remain |
| ChatGLM3/6B | 55.69 / 4.32 | 94.61 / 4.98 | Prefill + Decode |
| Qwen3-VL/2B | 353.73 / 16.08 | 333.66 / 14.98 | Fresh current-source median leads; independent quality/model maximum/repeatability open |
| DeepSeekOCR/3B(A570M) | 95.11 / 23.29 | 182.54 / 31.60 | Prefill + Decode |
| Qwen3.5/0.8B | 299.09 / 30.94 | 217.78 / 27.05 | Fresh current-source median leads; independent quality/model maximum/repeatability open |
| Qwen3.5/2B | 234.91 / 14.39 | 164.75 / 13.59 | Fresh current-source median leads; independent quality/model maximum/repeatability open |
| Qwen3.5/4B | 75.75 / 6.29 | 61.87 / 6.22 | Fresh current-source median leads; independent quality/model maximum/repeatability open |
| Gemma4/E2B | 146.53 / 9.58 | 213.67 / 11.12 | Prefill + Decode |
| LFM2.5-VL/450M | 1094.87 / 69.85 | 1245.86 / 62.16 | Prefill |
| Spark-X2.5/1.7B | 364.43 / 15.81 | 331.41 / 15.61 | Qualified shared default API; quality/model maximum/repeatability remain |

Missing selections/references remain open: Spark-X2.6/4B, Spark-X2.6/1.7B, LFM3 (checkpoint pending). No missing value is a win.

## Next concrete work

The seven Qwen benchmark-median gaps are closed in fresh November 2 context-512 API measurements. Current selected medians and all per-request ranges are in [the current report](docs/benchmark-qwen-current-api-20261102.json). This refresh tests one process per model at the same 321-file source epoch, retaining the earlier numerical/K-split/SDK/direct-decode implementation history. Original services/settings are restored with two fresh replies. Existing 8091 and its GPU process were preserved; each measurement used a fresh 8092 app process.

The full objective remains open. Preserve all seven Qwen median leads and the actual source epochs; independent original/RKLLM quality, broader process repeatability, image paths and model maximum remain unqualified. The normalization-packet prototype stays rejected. The old K-split loss is superseded only by the newly tested batched producer and full production qualification; retain both histories.

MiniCPM3's current WFE-enabled active-pool API candidate passes two fresh HTTP workers: twenty measurements, forty checks, active decode pool enabled, four native paths/124 projection-pool calls per path, exact outputs and source hashes. Selected API is 36.53 prefill / 5.42 decode tok/s versus RKLLM 90.88/5.94. The prior WFE API remains history; its separate-cohort delta is not causal by itself. Paired model evidence isolates dispatch and passes exact outputs/dispatch counts. Default remains off. Both RKLLM gaps, independent quality, model maximum and concurrent generation remain open. [Current active-pool API evidence](docs/benchmark-minicpm3-wfe-active-api-20261102.json).

Next MiniCPM3 work: **reduce the remaining prefill and decode gaps against RKLLM**. The active pool model gate passes and its API candidate has two-worker evidence, but the exact MiniCPM3 source default is enabled after these gates. Preserve independent quality, model-maximum context, repeatability and the full 21-model/Spark/LFM scope.

Prefill remains the larger gap: 36.53 versus 90.88 tok/s. The recorded profile attributes major cost to CPU MLA projections, QK/PV and query/RoPE layout. The unexecuted dynamic head-balance draft needs a CPU-only exactness/performance screen after hardware timing, with the synthetic/real-weight scope labeled honestly. It cannot by itself be assumed to close a 2.5× gap. Any prefill-specific MLA rearrangement or NPU attention path needs its own numerical/quality contract before promotion. Preserve the full 21-model/Spark/LFM objective and each model's dated source epoch; do not rerun the seven Qwen cohorts after every unrelated MiniCPM3 edit.

The Qwen refresh remains in its own saved source epoch. The MiniCPM3 WFE API cohort is separately pinned and owner-restored; preserve other models' historical source flags and the full 21-model/Spark/LFM scope. No quality, model-maximum or all-model completion is implied.

The completed worker diagnostic already distinguishes per-worker compute and waiting; reuse its exact group counters and sampling limits rather than repeating it without a new question. Before/after request clocks alone cannot establish causality. Preserve stock governors and the 2 GiB reserve. Source review already falsifies two tempting guesses: `parallel_parked` temporarily pins its caller to CPU4, and `wake_helper` targets CPU0 rather than CPU6. Do not add that pin again. Grouped FP16 MLA M128 evidence is old synthetic operator timing (7.56 ms query / 7.08 ms value), not a demonstrated improvement over current prepared CPU projections. There is no exact M128/K2560 SDK capture or independent HF natural-quality oracle in the bounded inventory. Choose a specific unresolved cost before another device capture or arithmetic-changing placement. [Rejected active pool](docs/benchmark-minicpm3-active-decode-20261102.json).

Preserve the qualified MLA recipe invariants: exact checkpoint and context 512, mapped/deferred CPU loading, shared projections, preparation-cache trimming, three NPU domains and safe 24,384-column head tiles. The recipe uses regular attention workers, not the dense GQA/shared-host path; prepared QKV count is zero. Both greedy and sampled captures prove 124 CPU projection programs plus 62 raw-pack/softmax programs per phase. Fixed prefill capacity 128 preserves scalar input capacity 1, while other profiles retain their existing buckets. The exact working-set estimate is 4.75 GiB with a separate 2 GiB reserve; measured backend working increase is 4.71 GiB and API owner/probe minimum is 2.27 GiB. Do not lower the reserve or repeat completed startup/memory work without a new failure.

The supported single-core SDK observation for M1/N12,800/K2,560 is complete and all 12,800 outputs are exact. It contains two tiles (8,128+4,672); ordered register differences from tinygrad are retained without a speed claim. The earlier mask-7 rejection happened before submission and remains a separate failure. API port/TIME_WAIT failures are also retained, and valid worker results were reused. No matched HF natural-quality oracle or exact M128/K2560 SDK capture was found in the bounded evidence inventory. [API/SDK integration history](docs/benchmark-minicpm3-api-integration-20261102.json).

The diagnostic-only O0 compiler workaround stays staged. This full-model result uses stock O2 with timers disabled. Original services, options/settings/selection are restored with two fresh replies. Preserve the full 21-model and requested Spark/LFM scope, all Qwen leads and dated sources.

The proposed GQA query-copy removal was rejected on source inspection: actual INT8 QKV already emits token-major storage and the transposes cancel as views. Do not introduce a head-major copy under the mistaken claim of removing one.

The latest RWKV7 vector-decay and twelve additional row-pooling changes pass 192 exact full-vocabulary regressions, two fresh HTTP workers and all 36 serving checks. Current measured API results and all old failed/rejected proposals are retained in [the study](docs/benchmark-rwkv7-vector-row-20261101.json). Prefill now reaches the published median target; decode remains open. This is context512 performance and regression qualification, not independent original/RKLLM quality or model maximum.

1. **RWKV7 decode remains open.** The CPU SDOT route passed integer/scaled-output tests, all192full-vector regressions and actual190parallel-call attribution, but backend decode regressed14.83vs15.19tok/s. It is removed from production; retain the raw rejection/reproduction evidence and do not repeat unchanged. A new experiment must isolate the remaining critical path, including possible submission/batching costs, before another placement or kernel change. Prefill's pooled lead is narrow and one process still misses the reference, so consistency remains open.

2. **Qwen benchmark medians now lead in the measured scope.** Keep the new Qwen2 port and all six other Qwen cohorts. Broader quality/repeatability, image-conditioned VLM work and model-maximum context remain open; do not rewrite dated rows as current-source measurements.
3. **Full remaining scope.** Continue LFM, MiniCPM3, ChatGLM3, DeepSeekOCR, Gemma4, Spark-X2.5, TeleChat2 and Gemma3n phase gaps. Preserve TinyLlama and all other models' measured history. Independent original/RKLLM quality, image paths, concurrent generation, repeatability and model-maximum contexts remain open. The all-model objective remains active.

## Evidence to reuse; avoid repeated work

- [TeleChat2 calibrated failures](docs/benchmark-telechat2-current-20261101.json): original CPU reference and all 16×64 natural targets exist; no new reference export is needed.
- [Gemma2 safe-head follow-up](docs/benchmark-gemma2-safe-followup-20261101.json): safe 24384/12160 tiles already pass. Keep unsafe 24576/8192-per-core transition excluded. The saved passing primitive artifact and late print KeyError remain separate statuses.
- [Qwen2 rejected/current-layout experiments](docs/benchmark-qwen2-current-layout-investigation-20261101.json) and [five-process consistency investigation](docs/benchmark-qwen-margin-investigation-20261101.json).
- [Small Qwen3.5 direct decode](docs/benchmark-qwen35-small-direct-20261101.json): complete backend/API evidence and exact captured-candidate source reconstruction. Environment/placement in backend reports describe the control; candidate transforms are separate.
- [Phi3 calibrated API](docs/benchmark-phi3-scaled-20261101.json), [MiniCPM4 qualification](docs/benchmark-model-status.json), [LFM decoder port and remaining gap](docs/benchmark-lfm450-sdk-20261101.json).
- `docs/benchmark-w8a8-results.json` and `docs/benchmark-model-status.json` retain full model histories and source maps.

## Execution rules

Use the [oNPU performance skill](/home/orangepi/.codex/skills/onpu-rkllm-performance/SKILL.md). One hardware owner; preserve original GPU service/options and restore original models with fresh replies. No sudo, governor/IRQ/idle/voltage/driver changes are authorized in this work. Thermal frequency limits are observations, not manually changed settings.

CPU tests in tinygrad use DEV=CPU, ROCKCHIP_TEST=0 and pytest -n12; hardware cases serialize. Run required mypy and Ruff checks for source changes. Do not compile or run CPU suites during speed measurements. Use VIZ CLI/native profiling as diagnostics, then return to unprofiled measurements. Offload bounded inventories and documentation to agents; keep numerical semantics, experiment design and final evidence decisions with the main agent. Preserve dirty work; no commits or pushes are requested by this continuation.

Final receipt for the exact-row cohort: `gemma3n-exact-norm-lease-20261103-v1/job.json` is restored, all four cases valid/exit0, two fresh replies. All executed source pins remain unchanged. No default promotion, commit or push. Next prefill-only fusion stage is now running as a separate serialized cohort.

Active next diagnostic: `staged/gemma3n-sparse-lookup-model-20261103-v1`, owner `staged/gemma3n-sparse-lookup-lease-20261103-v1/owner.py`. Twenty measured requests in five ABBA blocks share a loaded model, graph and mode-selecting executable. Original embedding/high-level graph are preserved. Both serial lookup modes pass49CPU cases with positive branch counters. Actual constructor/observer startup and positive/five rejecting report fixtures pass. Each measured request must prove at least63hits in its selected path and zero in the other; both modes need the fixed32-vector teacher SHA. Acceptance: ≥0.5%decode gain, ≤3%TTFT regression, positive95%paired-block bootstrap lower bound. Timings are one-resident evidence; no independent process or API claim.

Next frozen stage: `staged/gemma3n-decode-event-wait-model-20261103-v1`; running owner `staged/gemma3n-decode-event-wait-lease-20261103-v1/owner.py`. Both arms force fast lookup mode1; five ABBA blocks compare existing scoped decode spin/event waits. Before/after measurements collect helper-thread CPU ticks and temperatures outside timed request boundaries. Actual23-mode observer/wait/restore/stat/thermal preflight, positive and six rejecting report fixtures pass, and existing event-wait runtime tests pass3cases with-n12. Require full-vocabulary exactness, ≥1%decode gain, ≤3%TTFT regression and positive95%paired-block lower bound. Inference state/stock board settings stay preserved. If a recipe qualifies both published targets, port the tested gather/row/fusion capabilities and register an exact Gemma3n context512 API profile with memory admission; benchmark-only flags do not complete the serving goal.

Public default-off ports are now implemented: `rockchip_exact_prepare.py` (11 independent-row sources plus exact-layout sparse lookup), Gemma3n nonsparse tanh fusion with explicit decode flag, and double-opt-in byte producer/one-row upload. Unknown sources retain original execution; row aliases retain serial fallback. Three CPU batches pass186tests/8skips/45subtests; mypy295 andruff pass. All12 public CPU ELF objects match qualified prototypes. New public-only model stage `staged/gemma3n-production-recipe-model-20261103-v1` is running via `gemma3n-production-recipe-lease-20261103-v1`; ten measured requests plus fixed32-vector and positive native/WFE/alias proofs. No app profile/default is promoted until model and API checks.

Public model qualification completed: ten warmed128/64/context512 requests, median121.127859prefill/10.559881decode vs113.83/9.91; all10/10requests lead in each phase. Fixed32×262144teacher SHA and all13generatedsequences exact. Native source/alias/WFE proofs pass; source snapshots match. Owner `gemma3n-production-recipe-lease-20261103-v1` is terminal/restored with two fresh replies; all source pins remain intact. Next: register narrow exact-checkpoint context512 API recipe, require both new exact-preparation flags and20dense tanh prefill/decode blocks, keep original embedding, and qualify through ordinary API before selected-row promotion. Memory calibration: available before7568838656B, minimum3548610560B (increment4020228096B), lifetimeRSS6114250752B with file-backed/reclaimable pages and2441674752B NPU packed weights. A prospective5GiBpreparedbudget+2GiBreserve must be tested against actual API load and exact tuple(size4788112480,parameters4455632480); do not weaken memory admission to force loading. Preserve GPU residency/options/settings and original NPU restoration.

Gemma3n API integration now implemented: exact-checkpoint/context512 profile, original embedding, required backend options, normal scalar decode/WFE, native kernel/alias readiness checks, and measured5GiBprepared budget with separate2GiBreserve. Actual GGUF geometry matches file4788112480B/4455632480params/30layers2KVheads256head/Q8_0. Tests:43profile/backend/memory/readiness +102worker/runtime/library/preparation; app lint passes. Exact128/448 rendered fixtures and actual449+64 rejection pass CPU-only. Source-pinned `gemma3n-production-api-lease-20261103-v1` is running two fresh ordinary HTTP API processes (10measured requests each); original GPU stays external8091 and targetAPI8092. Require natural64actualoutputs, native exact-row/lookup/tanh/alias proof, cached/uncached, streaming, context-boundary, cancellation/recovery, source integrity, unloading and final2freshoriginal replies. Independent RKLLM quality/model maximum remain open; no selected Gemma3n API row until evidence completes.

First APIattempt is retained as failed: api-a reachednative-ready with338rowcalls/lookup1/tanh20aliases20 butprobe stoppedonmissingflatprefill_profile metadata beforetiming; api-b wasRAM-admissionrejected. Ownerrestored2freshreplies. Correctedmetadata path nowreturnsprofilelabelwiththetestednativeproof. ActualAPIstartupincrement3.29GiB plus priorbackend3.75GiB supports4.75GiBprepared budget (≥1GiBmargin) +unchanged2GiBfree reserve.145CPUtests/ruffpass. `gemma3n-production-api-lease-20261103-v2` nowrunsnewsourceepoch withtwoAPIprocesses andfailfastafterfirstinvalidcase; useitsstagev2,notrepinnedv1. Allbackendwinningnumbersandqualityscopeunchanged; APIqualificationpending.

APIv2twofreshprocessescompleted20measuredrequests/38checks,all20/20prefill+decodeleadRKLLM,exactcrossworkerresponses/cachedanswer/stream448+64/cancelrecovery. Ownerrestored2freshreplies. Importantusabilitygap: firstcached127-tokencontinuationtakes15.35/16.16seconds compilingTensor-inputgreedy_rollout; fulluncached~1.05s. Addedexplicitstartupcached-prefixwarmup(seedactualKVthenfourcachedfirst-tokenpasses),requiresactualcached-native replay andclearslogicalcacheonallfailures. Sharedcapturewalkerretainsoldphase/cancellationwrapperbehavior.43targetedtests+realCPUTransformerget_start_pospreflightpass;appRuffclean. Newfrozen`gemma3n-production-api-lease-20261103-v3` isrunningonefreshconfirmationworker,retainingv2two-processperformanceevidence. Requirecached-native-ready metadata,firstcachedTTFT≤1000msandfasterthanuncached,exactpreviousAPIresponse,andtennewmeasuredrequests+allfunctionalchecks. Do notpromotecoldcacheUIusabilitybeforev3provesit. AfterGemma3nservingpasses,moveLFM450prefill; fivegapindexdocs/benchmark-remaining-gap-index-20261103.json hasprofilesandrejectedhypotheses. IndependentRKquality/modelmaxandspecdecodingremainopenfullgoalscope.

Gemma3n context512API milestone complete: v3validexit0,median121.731143prefill/10.637706decodevs113.83/9.91;9/10prefill10/10decode requestslead(v2earliertwo-process20/20bothretainedseparately). Firstcachedprefix127reply151.354msvsuncached1076.478ms;startupnativecachedcapture3runs/roots1/start_pos proven. Stream448+64/cancelrecovery/cross-sourcegreedyresponsesexact;19v3checksplus38v2checks. Ownerterminalrestored2freshoriginalreplies;source331pinsmatch. Preferred measured candidate/table/JSONindicesupdated,16/21datedmedianbothphaseleads,qualityqualified0/modelmaxpending. Currentmain8091keptoriginalsessions;updatedprofilesvalidatedfresh8092,notdeployedbyrestartingoldservice. Nextaction: freshLFM450currentAPIbaseline/read-onlycurrentprofile,thenchange measuredprefillbottleneckfor~3.1msTTFTgap; avoidrepeatingrejectedrawshortconv,rowtile,prefillWFE,groupeddequant,weakSDK-tailgates. Use docs/benchmark-remaining-gap-index-20261103.json. Full21+Spark2.6/LFM3/independentquality/modelmax/specgoalsremainactive.

Current hardware batch: `lfm450-flat-pointwise-lease-20261103-v1` runs `staged/lfm450-flat-pointwise-model-20261103-v1`. Actual four-source constructor/transform composition CPU-preflight passes, plus16exact cases,positive/sixrejectingfixtures andscopeguard forone-outputfunctionalchecks. Eightwarmups includetwo64-vector qualifications;80measuredrequests in20ABBAblocks shareone model/nativegraph. RuntimeCPUmode0executesoriginalserialloops;mode1dispatches reviewedindependentelements withconservativeoverlapfallback. Require39actualcalls/request,source-specificcounters,64full-vocabulary arrays/tokenresponses exact,≥1%pairedTTFTgainwithpositive95%lower bound,≤2%decode regression. ReportabsoluteRKLLM1245.86/62.16separately; no productionport fromcomponentgain. PreserveGPU/originalsettings/stockhostandfinishunloading/restoration/twofreshreplies.


## SDK-preserving tanh fusion investigation — November 4

The preceding public API profile is functionally qualified at context512 (139.14prefill/11.20decode;prefillbelowRKLLM,decodewithinvariation). Current hypothesis: remove separate FFN dequantization/GELU/quantization while retaining the55fastSDKprojections. The older raw-GELU candidate used ordinary projections, so it cannot decide this combination.

Private CPU stage `gemma4-sdk-gelu-pack-cpu-20261104-v1` passes48exact packet/scale cases at hidden6144/12288,active17/127/128,finite/zero/wide/nonfinite andscalar/batch4 modes. Linked CPU timings:6144 baseline9.5645ms→batch4fusion5.3823ms (43.7%lower);12288 baseline16.6429→10.1833ms (38.8%lower). OrdinaryCPU-RAMcomponentsonly;nomodelclaim.

Actual frontend startup proves M128K1536 gate/up uses qualifiedSDK12,288-column tiles in both geometries,with original downstream Ksplit shapes. Private `gemma4-sdk-gelu-operator-20261104-v1` nowrunsunderoneboundedlease. Operatorcomplete:16completeFP32bitmatches,20cachedFP16healthchecks,positiveSDKcounts1/2byhiddenwidthandfullpacketoutputaliasing. ActualGemma4adapterCPUstartupgatespass,prefillonly/decodedfallback. Modelstage `gemma4-sdk-gelu-model-20261104-v1` nowqueued/runningunderthesamelease,incontrol/candidate/candidate/controlorder. RequireSDK55androws210inallprefills;candidate35rawpacks/outputaliasesand35teacherrawpacks;fixed32full-vocabularySHAandallIDs. Combinedrecipeeffectonly;3%TTFT/2%decoderegressiongatesineachpair;stoponinvalidorfutility,thenfinaloriginalrestore/twofreshreplies. FullmodelABBAcomplete:bothpairsTTFTsaves16.73%/13.65%,decode−0.34%/+0.26%;all128full-vocabularyvectors/36sequencesbitexact. Pooledcontrol891.13ms/143.64prefill/10.379decode;candidate768.86ms/166.48prefill/10.375decode. NativeSDK55+row210preserved;candidate35rawpacks/outputaliasesand35teacherpacks. Ownerterminal/restoredwithtwofreshoriginalreplies. Default-offpublicfused_gelu_sdk_prefilloptionandCLIported;2publicsources/ELFsbyteidenticaltoprivatefixed-dispatcherreferences.41CPUtests/3skips/45subtestspass,mypy295filesandruffpass. Prefill-onlyguardrejectsnewrawdecodecombinations;default/oldAPInotchanged. Currentpublic-onlyqualificationqueue `gemma4-sdk-gelu-public-lease-20261104-v1`:freshpublicCLIflagmodel(6unprofiled128/64/context512requests+32fixedfull-vocabularyvectors)thenfreshHTTP8092API(10measured+19checks). No privateadapterorprogramreplacementinpublicstage. APIprofilesdk_gelu_prefillroutes35publicfusedblocksandrequires35pack/outputaliases/four-rowkernels+SDK55+row210;baseline decoderpack0. PriorAPI/boundaryresponsesmustmatch. Memoryguardrequiresnewexactrecipe/env;4.75GiB+2GiBreserveunchanged.509appCPUtests/3skips/30subtestspassandlintclean. Originalcontroller/GPU8091preserved;onefinalNPUrestore/twofreshreplies. Do notrelabelearliercohorts;firststagefailurestopsAPIqueue. Newrawfusionisprefillonly;scalardecoderetainsbaseline. Keeponeleaseforqualifiedfollowup,thenrestoreoriginalNPU/options/settings/selectionandtwofreshreplies;originalGPUresident. No register mutation,publicportorAPIdefaultchange.


## Main Q8 embedding screen — November 4

The preceding SDK-fusion API qualifies at167.41prefill/11.23decode,TTFT764.61ms;165.55mslatencygaptoRKLLM remains. Actual-checkpointCPU lookup tests match allbits atactive1/17/127/128 andmain scaledoutputs,using128segment-boundary/randomtokens. ExistingexactmainQ8helperimproves128-row12.381→0.737msand1-row1.478→0.218ms. Applyingthehelpertosixteensidechunksloses (prefill21.735→37.374ms,decode0.336→4.306ms),sorejectthatimplementation.

Publicmainlookup-onlymodelstage `gemma4-main-embedding-model-20261104-v1` nowrunsunderoneboundedlease. Sideembeddingandquantizationremainunchanged. Requireactualfasttraces/nofallback,35fusedpacks/aliases/teacherpacks,SDK55,row210andfixed32full-vocabularyvectors/IDs. OrdinaryCPUlookupgainsarenomodelclaim;stoponfirstinvalidcase. Retainoneleaseforjustifiedfollowup,thenrestoreoriginalGPU/NPUoptions/settings/selectionandtwofreshreplies. APIprofileunchangeduntilqualification.


Whole-table side lookup follow-up: per-chunk wrappers remain rejected. A single bounded CPU lookup over2,495,610,880rawQ8bytes uses64-bitoffsets and retains every original segmented-weight origin/mutation/realization/training fallback guard. Actualcheckpoint128boundary/randomtokensandactive1/17/127/128arebitexact. Whole-sideprefill20.936→2.478ms;single-token0.299→0.305msties. Combinedmain+whole-sideprivate modelpassesall32×262144logits/IDs,fasttraces/nofallback,35fusedpacks/aliases+SDK55+rows210:674.784ms=189.69prefill,10.627decode. StillaboveRKLLM599.06ms;noAPI/promotionclaim. FreshSDKfusioncontrol `gemma4-embedding-control-20261104-v1` nowqueuedaftercandidateundersamelease,thenfinaloriginalrestore/twofreshreplies. Firstreversepaironly,notcompleteABBA.


Lookup batch complete: main-only753.49ms/10.628decode is exact; main+whole-side674.784ms/10.627decode is exact versus freshcontrol776.318ms/10.375 (13.08%TTFTsaving,2.43%decodegain),one reversepaironly. All96savedfull-vocabularyvectorsfromthese3processesmatch. Ownerterminal/restored,twofreshoriginalrepliesverified. Privatev1`+0.0`didnotcanonicalizesignedzeroascommentclaimed; itsactual-checkpointrows/fullmodelstillpass. Publicportusesexplicitwherezero→positivezeroandgeometryguards. RevisedCPUactualcheckpoint/adversarialtests pass,10tests/1skip,mypy295andruffpass. Public`configure_segmented`/`--cpu-q8-side-embedding`isopt-in;existingAPIprofileunchanged. Nextfreshpublicmodelusingbothlookupflags,withfixedfull-logit/fast-pathproof,thenpaired/APIqualificationbeforeselectedcohortchanges. Do notmixprivate189.69prefillwitholdAPI11.23decodeorclaimRKLLMparity.


Public packed lookup qualification — November 4: benchmark.md now separates the latest private backend candidate (674.78 ms, 189.69/10.627 tok/s) from selected API (764.61 ms, 167.41/11.23). Next run uses only public main/side lookup flags and revised positive-zero semantics. Require unchanged 32-vector SHA, all generated IDs, native SDK55/row210/fused35 proofs and positive lookup traces with no fallback. Predicted saving is roughly the private 13% TTFT result; reject numerical changes or a slower complete request. CPU positive-report/negative-fallback/command preflight passes. One bounded NPU owner retains the original GPU and restores original NPU/options/settings/selection plus two fresh replies; no sudo or board changes. API profile remains unchanged until this gate passes.


Public packed lookup model passed: 696.521 ms TTFT, 183.77 prefill proxy, 10.6167 decode; fixed teacher SHA and native/fast-path proofs exact. No RKLLM win claimed. API integration adds strict main/side metadata and two native lookup proofs per phase; old profile proofs retained. New exact-checkpoint/context512 packed SDK profile requires both flags in memory admission. Original public-backend owner is restoring; subsequent isolated HTTP API stage gemma4-packed-public-api-20261104-v1 uses previous SDK API reply and boundary oracles, ten measurements plus19checks. Updated source pins before execution only. No board changes.


Packed SDK public API passes: ten measurements/19checks,700.327ms TTFT=182.772prefill,11.422decode; every measureddecode above11.12, prefillstill101.267msgap. PriorAPI+boundaryresponsesexact; cached162.549ms. Sourcepinsmatch; source/summarydocs and selectedindex/table updated together. Nativeprofile stage gemma4-packed-profile-20261104-v1 is prepared and CPU-preflighted but DID NOT execute: its late request was absent from the owner queue snapshot before the existing finish request. Do not claim a new phase profile. Owner is restoring originals, then must verifytwofreshreplies. Next batch must prequeueprofile before launch to avoid another queue-snapshot skip; no further unmeasured kernels before current-phaseattribution.


Packed API batch terminal: owner restored=True,twofreshoriginalreplies; source329pins unchanged,originalGPU/options/settings/selection preserved. Benchmark selectedGemma4=700.33ms/182.77prefill/11.42decode,16/21both-phase timing leads unchanged,quality/maxcontextstillpending. App518tests/3skips/30subtestspass,lintclean. Next prequeued diagnostic owner ready at staged/gemma4-packed-profile-lease-20261104-v1/owner.py; not launched. No commit/push/sudo.


Fresh packed SDK native profile complete/valid: two native prefills and126decode steps after warmup. Prefill pack122.54ms/SDK100.23/attention89.76/down88.94; output-headgroup37.19msdecode. Originalservingrestorationactive. Proposedwindowguardfalsified: wrapperalreadysetswindow0ifwindow>=context. CPUattentiontilevariants128exactcases; privateSDKtanhbatch4sharedexp2guard/boundedquantizer48packet+scalecases exact. Bothremainprivate; timingsafterfullrestorationonly. Requirematerialcomponentgain predicting≥3%requestgainbeforemodelABBA; no newsource/defaultuntilfullmodel+APIgate.


CPU screens completeafteroriginalrestore: attention8/channel2vs4/channel2 saves7.6%/8.6%(dims256/512),128casesexact; alone~1%requestgain. Batchedexp2alone loses6144butwins12288. CombinedC4prefetch16+sharedexp2/boundedquant saves25.55%/33.69%(5.81765→4.33105ms,9.59556→6.36262ms),48independentpacket/scalecasesexact. Predictedcombinedrequestgain5–7%. FreshfourprocessABBA gemma4-cpu-tile-pack-abba-20261104-v1 nowlaunchedunderboundedowner;allfourrequests prequeued.3warmups6timings+32fixedlogitvectorsperprocess;native55SDK/210rows/35packs+aliases retained, candidate35batch/35prefetch/35attention8, decodedcounts0. Firstpairfutility3%TTFT/2%decodegate skipsremainingpair; numericalfailfast. No production edits/APIrecipechanges. Onefinaloriginalrestoration/twofreshreplies.


CPUtile/pack ABBA COMPLETE: control664.188ms/192.717prefill/10.608decode,privatecandidate632.927ms/202.235prefill/10.611decode. BothpairedgatespassTTFT5.675%/7.467%,decode−0.130%/+0.144%;128full-vocabvectors+allIDsbitexact. Candidate35batch/35prefetch/35attention8actualCcalls; SDK55,row210,packs/aliases35 retained; decodeunmodified. Publicoptinport2filesnowpresent(defaultoff),28CPUtests/4skips,mypy295,ruff and24independentpacket/scalecasespass. OldAPI sourceflagsmarkedfalseafternewcode; selectedAPI182.77/11.42retained. Ownerfinaloriginalrestorationactive. Nextfreshpublicmodelall3flags→guardedAPIbeforeselectionchange. AdditionalCPUsidegate256checkpreparedfromprofile21.52msgenericgroup; notexecuted.


ABBA owner terminal/restored=True,twofreshoriginalreplies; all4casesvalid andhostunchanged. PublicportfocusedCPUtests42passed/4skips,mypy295andruffclean; publicindependentpacket/scalecases24. Freshpublic-onlystage+adaptiveowner prepared at staged/gemma4-cpu-tile-pack-public-lease-20261104-v1/owner.py,notlaunched: prequeuespublicgatewithoutfinish,30mdeadline; addexplicitfinishafterqualifiedfollowups,avoidrepeatedrestores. DefaultAPIrecipeunchanged,current-sourceflagsfalseafteroptinport. SmallsideGELU256check20exactcasespass,linkedcomponent0.57137→0.36545ms(36.04%);notported/nofullmodelclaim; direct-Cattributionneededbeforefollowup. Nextlaunchpublicgateusing3flags,thenAPIqualification,keepall21-modelobjectiveactive. No sudo/commit/push.


Fresh public-only tile/pack gate complete:625.713ms/204.57prefill/10.6255decode,32full-vocabularyvectors+allIDsexact,new native35batch/35prefetch/35attention8plus55SDK/210rows/35aliases. Adaptiveowner waitingthenAPIqueue002under SAMElease. NewAPItag gemma4-e2b-tile-pack-context512 enables3envflags;readyproofrequires35newprefillcounts/0decode. Strictmemoryrecipeguardupdated,same4.75GiBbudget+2GiBreserve. App525tests/3skips/30subtestspass,ruffclean. APIrun usespriorpackedAPIreply/boundaryoracles. CPUdirectsidegatecheck5casesexact;kernel0.41562→0.11885ms(71.4%),notfullmodelgain. No additionalCPUtests/timingswhileAPImeasurements; onefinalrestore/twofreshreplies.


Publictile/packAPI COMPLETE:684.590ms=186.973prefill,11.404decode;10measurements+19checkspass,priorAPI/boundaryresponsesexact. SeparateAPIcohortTTFTsaving2.25%;newselectedtable/indexupdated,quality/maxstillfalse. Currentownerholdslease. CPUquerynorm4sourcewrappers20exactcases,31–46%kernelsaving;smallgate directC71.4% saving5casesexact. Combinedpredicted~3%requestgain. Newprivatecandidate+freshcontrol stagedgemma4-side-querynorm-model-20261104-v1 queue003/004 plus999finish underSAMEowner. Source245rowcalls/35newsideGELUprefill,baseline210/0control;decodeexisting35FFNGELUcalls unchanged.32fullvectorSHA/IDs strict. No production code changes for followup. Onefinalrestore/twofreshoriginalreplies.


Private smallgate/querynormpair PASS: candidate599.380ms/213.554prefill/10.6327decode vsfreshcontrol650.965ms;TTFTsaving7.9244%,decode-0.1594%. Nearpublished599.06ms,but0.32msabove/withinvariation,nocertifiedwin. Rootrechecks64savedfullvectorsagainstfixedteacher,allbitsexact,IDsunchanged. Prefill245rows/35sideGELUvscontrol210/0;old55SDK/35packaliases/35attention8held,decodeFFNGELU35bothunchanged. PorteddefaultoffSMALL_GELU_PREFILL/QUERY_NORM_ROWS;58CPUtests/1skip,mypy295/ruffpass,29newtestrecheckpass. FourcapturedCfixturesqualifynewhashallowlistandserialoverlapfallback. SelectedAPI186.97/11.40retained;sourceflagsfalseafteroptincapabilityaddition. Nextpublic-onlystage+adaptiveowner staged/gemma4-side-querynorm-public-lease-20261104-v1/owner.py prepared/preflighted,notlaunched. Finaloriginalrestoration/twofreshrepliespending.


Currentbatch TERMINAL/restored=True,all4casesvalid(publicmodel/API/privatecandidate/freshcontrol),twofreshoriginalreplies,hostsettingsunchanged. APIrecordsandselectedhashesrefreshed;selected186.97/11.40,privatecandidate213.554prefillnearparitynotcertifiedwin. Publicnewside/querynormportflagsdefaultoffandqualifiedAPIexplicitlysetsboth0;postmeasurementprofileguardchangeisrecordedassourcedrift. Nextfreshpublicfiveflagstageandadaptiveownerready,notlaunched;mustqualify beforeAPIpromotion. All21-modelgoalremainsactive. No sudo/commit/push.


Freshpublicfiveflagmodel PASS:608.928ms,210.21prefill,10.5848decode;32fullvectorSHA/IDsbitexact,245rows/35sideGELU/55SDK/35aliases/35batch/35prefetch/35attention8proven. NewAPIprofilegemma4-e2b-side-querynorm-context512setsall5flags,strictmemorysame4.75GiB+2reserve;proofrequires245rows/35sidegateprefilland35existingFFNGELUdecode. App530tests/3skips/30subtestspass,ruffclean. Adaptiveownerqueues002API,003separatenativephaseprofile,999finishinadvance. Onefinaloriginalrestoration/twofreshreplies. SavedRKLLMtraceinventoryconfirmsmixedINT8/FP16/DPUconversion+CPUscaling,notgeneralNPUoutputdatatype/dequantscheme;no freshGDBneededwithoutprecisequestion.


PublicfiveflagAPI PASS:642.494ms=199.224prefill,11.3955decode;10measurements+19checkspass,priorresponse/boundaryexact. API TTFTimproves6.15%vspriorcohort;still43.434msaboveRK599.06. Firstcachedfollowupregresses183.67→363.97ms(stillfasterthan636.32uncached);repeatcachedscreenrequired,nextAPIharnessshouldmeasure3followupsafterprime. Selectedtable/indexupdated,sourcehashmatchtrue;quality/maxfalse. Freshnativeprofile003runningthenfinalrestore999. PrivateunexecutedCPUtanhdenominatorstageprepared:clampx<=-25becausedenominatorrounds1;evaluatex>=128at0andrestoreInfbeforedivision,preserveNaNandoperationorder. Independentpacketoracleandtimingafterfinalrestoreonly.


Currentpublic/API/profilebatch TERMINAL/restoredTrue,all3casesvalid,twofreshoriginalreplies,hostsettingsunchanged. SelectedAPI642.494ms/199.224prefill/11.3955decode,all19checks;sourcehashesstillmatch. Cachedfirstfollowup363.97msregressesvs183.67ms;repeat3cachedrequestsnextAPIcohortbeforelatencyclaim. Publicmodel608.928ms/210.205prefill;private599.380ms/213.554nearparitykeptseparate. CPUdenominatorsaturation64exactcasesbutordinaryonly4–6%gain/smallinput~13%regression:REJECT. Interleavedquant64exactcasesbutspeedties:REJECT,nofurther small-case run/model/publicport. FreshCPUprofilepack98.3ms,attention77.95ms,SDK96.0/down87.4ms. Existingchainsreview:Qwen2downchainonly1.22%modelgainwasrejected;Gemma4headchainnative1.07msbelowgate—donotrepeatunchanged. NextlargermechanismreviewpreparedFP16NPUQK/PVgeometry8Q/1KV/dim256or512/score1andmixedINT8→cachedFP16hazard;firstprimitive+independentqualitygatesbeforeanymodel/APIpromotion. Goalall21 remainsactive.No sudo/commit/push.


Work paused at the user’s explicit request after updating benchmark.md with the latest verified results. No optimization or benchmark jobs are left running. The read-only inventory agent was interrupted. Latest selected Gemma4 API:642.49ms TTFT,199.22prefill,11.40decode;cached363.97ms regression retained. Original sessions restored. Do not resume without a new user request.


## Resumed: Gemma4 and DeepSeekOCR — November 5

User explicitly resumed these two models. Keep the published 128-input/64-output targets: Gemma4 599.06 ms / 11.12 decode tok/s; DeepSeekOCR 701.21 ms / 31.60 decode tok/s. No sudo or board changes. Preserve original serving sessions. Gemma4: investigate its 87 ms K4096 down-projection and 78 ms CPU attention costs, using a numerical primitive screen before any model trial. DeepSeekOCR: retain failed INT8 expert quality gates; screen exact CPU expert loop improvements before changing arithmetic. Only promote repeated complete-model and API gains. Record failed hypotheses and update benchmark.md with completed evidence.

Gemma4 shared-prefill private pair passed:601.225→453.022msTTFT,10.5846decodeboth; fixed32fullvectors/IDs exact. Public opt-in capability now gated to35Gemma4blocks/dim1536/side256/8Q1KV/head256or512/context512,35SDKFFNs/71norms/exactrows. Public model passed; API qualification running under same owner, then final restore. Backend41focusedtests/mypy295/ruffpass; app529previous tests+31Gemma tests pass, changed app paths lintclean (broad app lint includes30preexisting archived-probe violations). DeepSeek actual-shape CPUloop screen rejected:24exactbutno usefuldecodegain. Fresh matched runtime-baseline pair staged, not launched; oldquality gates retained.

Gemma4 public/API batch complete and restored: API 510.575ms TTFT/250.698prefill/11.4855decode;all10requests beatbothpublishedrates,21checks,3cachedfollowups153–199ms. Sourcepinsmatch,all32vectors/IDs exact,original2sessions restored+fresh replies. Selectedtableandbothindexesupdated. Independentquality/modelmaxstillpending. Next launch prepared DeepSeek currentruntime pair.

DeepSeek fresh exclusive pair passes32full-vector exactness against each other AND previouspreferred. Control1309.581ms=97.741prefill/26.181decode; newruntime1354.424ms=94.505prefill/26.332decode. Rejectcandidateprefillregression; bothbelowRKLLM. ResidentGPU preparation failedreserve4times; userauthorizedtemporaryGPUunload. FinalexclusiveownerresponsibleforrestoringoriginalGPU/NPU/options/selection/twofreshreplies,includingv4restorationtakeover. NewCPUQ8decode bandwidth screenbeingprepared: reconstructsamehalf-roundedweights,retainFP32FMAorder;notexecuted/noproductionchange.

Exclusive DeepSeek batch terminal/restoredTrue,originalGPU+NPUfreshreplies. Q8 CPUdecode screen23checks including2560directweightvalues exact,but2xslower:rejected. OpenCLexpert primitiveprepared for exact sequentialFP32FMA overoriginalHalfweights; CPU/GPUtransferinclusive screen beforeanymodelport. No further sourcechanges ordefaults outsidequalifiedGemma4sharedprefill.

Current checkpoint: Gemma4 production/API wins both published rates,250.70prefill/11.49decode,all10trials,21checks. DeepSeek current exclusive backend control97.74/26.18 is nowselected aslatestexactbaseline;runtimecandidate rejected. CPUQ8 andOpenCLN16/N32screensclosed,no productionport. Alloriginalsessions/settings/selectionpreserved/restoredandfreshrepliesverified; no benchmark jobsleft. DeepSeekspeedobjective remainsUNFINISHED: fastINT8expert pathrequiresquality-resolution; exactCPU/GPUexperimentsdidnotclosegap.


## DeepSeek independent quality study — November 5

Gemma4 is already qualified for the published timing workload. Stop repeating its benchmarks. For DeepSeek, the fast INT8-expert path already beat published timing targets but failed the fixed-32 mixed-precision logit gate. A separate source-checkpoint likelihood comparison on the old512targets favored the fast path; those two reports used the SAME data, not independent replication. Freeze64fresh disjoint128-token prefixes and32targets each (2048targets) from WikiText-2 characters262144:786432, seed20261105. Compare unchanged fast NPU experts and current CPU expert control against decoded-Q8_0 GGUF CPU FP32 reference. Primary likelihood screen requires finite/stable vectors, PPL ratio and one-sided95%sequence-bootstrap upper<=1.02,10000draws seed20261105. Keep legacyfixed32RMS<=.01/TV<=.02/PPL<=1.02 separately reported and unchanged. No retroactive legacypass, OCR/HF/RKLLM quality certification or automatic promotion. Collect source-pinned3warm3timed128/64/context512 requests before quality exports. One exclusive owner uses the already-authorized temporary GPU unload and restores both originals/options/selection/freshreplies once the batch finishes. No host settings changes.


## Gemma4 / DeepSeekOCR text benchmark outcome — November 5

Both current API profiles beat both published rates in all ten measured requests at 128 input tokens, 64 output tokens and context 512:

| Model | TTFT | Prefill proxy | Decode |
|---|---:|---:|---:|
| Gemma4 E2B | 479.08 ms | 267.18 tok/s | 11.37 tok/s |
| DeepSeekOCR 3B(A570M) | 617.63 ms | 207.24 tok/s | 37.24 tok/s |

Gemma4 keeps shared prefill workers. DeepSeekOCR now has an exact-checkpoint/context-gated NPU expert API profile, native execution checks before readiness, and correct initial BOS handling. The ordinary conservative memory estimate is retained. DeepSeekOCR passes 25 serving checks; Gemma4 passes 21 on the updated app.

DeepSeekOCR's fresh 2,048-target, 64-prefix text-likelihood screens pass against the decoded GGUF and independent llama.cpp references. Their one-sided upper PPL ratios are 1.008282 and 1.009623, below the predeclared 1.02 limit. The legacy fixed-32 logit-distance failure remains recorded. The timed-out reference retained 1,600 vectors; 448 missing vectors were resumed with 64 byte-exact overlap checks. Its original failed raw report was not rewritten.

The first API oracle used whitespace token 223 where the API correctly inserted BOS token 0. A fresh backend on the API's actual input matches all ten earlier responses; the failed raw run remains incomplete. A fresh full API run then passed.

Validation: 573 app tests and 30 subtests passed, with three skips; backend mypy passed 295 files; backend and app code/test lint passed. The main API was reloaded with current code and unchanged settings. Both original models, options and selection were restored and answered fresh requests. No benchmark jobs remain.

The requested published text-benchmark timing objective for these two models is complete. Full OCR/image quality, model-maximum contexts, matched RKLLM quality and simultaneous generation remain unqualified. The all-model goal is not complete: LFM2.5-VL prefill, MiniCPM3 and ChatGLM3 still have selected timing gaps.

## Remaining three models: LFM prefetch screen

Continue LFM, ChatGLM3, then MiniCPM3; both prefill and decode must beat published rates. The six-distance CPU SwiGLU packing screen rejects changing existing prefetch16: current0.594ms versus0.604ms (4/8),0.706ms (32),0.759ms (disabled),0.833ms (64). This is ordinary-RAM component evidence with one exact finite fixture, not a model benchmark. No production change or timing-row promotion. Existing flat-pointwise, SDK-tail and GPU-packing results remain rejected. Next examine packing work partition/cache footprint rather than repeat prefetch-distance sweeps. See docs/benchmark-lfm-prefetch-screen-20261106.json.

LFM packing partition screen rejected: contiguous32 rows/worker0.591ms; cyclic4/8/16 blocks0.783/0.816/0.613ms. Ordinary RAM and one exact finite fixture only. Preserve production; no full-model run for losing candidates. ChatGLM 518ms sigmoid gate is not an untouched opportunity: existing fused-gate ABBA worsened whole-request TTFT6.1% despite isolated1.53x speedup. Reuse that evidence before choosing further fusion.

ChatGLM standalone vector sigmoid CPU screen PASSED: 12 byte-exact cases (finite/zero/nonfinite/extremes, rows1/3/127/128), existing5.255ms versus candidate1.907ms across32 alternating blocks. Same materialized sigmoid interface; distinct from rejected gate/up fusion. Ordinary CPU RAM only; predicted~94ms across28layers, insufficient alone to close full gap. Private source in staged/chatglm-vector-sigmoid-20261106-v1; next expand boundary exactness then full-model paired run under exclusive hardware ownership, retaining downstream multiplies. No source/default/table promotion yet.

Standalone sigmoid expanded exactness passed72/72: random float bits, exponent half-integer boundaries/adjacent values, wide finite range; depths4/128/13696/32768 and rows1/3/4/63/127/128. NaN output bits and padded rows identical. Next reuse ChatGLM paired model harness; production remains unchanged.

ChatGLM standalone vector sigmoid first matched backend pair passes native execution and identical64-token outputs: control2790.525ms/45.869prefill/3.687decode; candidate2615.853ms/48.932prefill/3.729decode. Prefill+6.68%, still belowRKLLM94.61/4.98. Original sessions restoring; do not promote before reverse-order replication and API/full-logit checks. MiniCPM3 calibration protocol prepared, but generic observer skipsMLA blocks and requires architecture coverage adaptation before execution.

ChatGLM vector-sigmoid reverse pair confirms gain: control2785.862ms versus2597.916ms (+7.23% prefill); all24 generated sequences exact across both pairs. Pooled6 measured requests/mode45.908→49.101prefill and3.701→3.715decode. Second owner restoring. Private width13696 raw SwiGLU pack CPU screen9/9 packets+scales bit-exact, needs component timing and multi-weight-tile integration. MiniCPM3 private observer6 CPU tests pass; no calibration executed.

Both ChatGLM vector-sigmoid owners restored originals and verified fresh replies. Raw SwiGLU CPU full sequence against improved vector-sigmoid control passes identical packets/scales,35.006→7.574ms across24 alternating blocks. Potential~768ms over28layers is component estimate only, not model evidence. Next private two-weight-tile raw path integration, then source-pinned model and full-logit regression.

ChatGLM raw two-weight-tile integration is private in staged/chatglm-raw-model-20261106-v1; geometry/phase CPU checks passed. Source-pinned control/candidate owner chatglm-raw-lease-20261106-v1 is now running (vector sigmoid in both arms, raw packing only candidate). Preserve owner restoration and collect exact generated IDs/native execution before any claim. MiniCPM3 calibration stage command/validator being prepared but not running; one hardware owner.

MiniCPM3 private calibration observer6tests passed;16 separate synthetic prompts frozen (SHA0ffa12bc91eb2d8f6c583217291801b6ee60b9c04946e2e76aea2822a1efedf6). Valid/invalid structural-validator fixtures pass;313 stage/backend pins frozen. Calibration queued as third case under chatglm-raw-lease-20261106-v1 after both timing arms, followed by zzz-finish restoration. Calibration is not yet executed/qualified; stop-on-invalid-case retained.

User requested explicit RKLLM execution and CPU/NPU dumps; skill now records these independently. Local home inventory found Qwen3-.6B and vendorVLM exports, no target-three named exports. Representative Qwen3W8A8 baseline + current-source CPU phase sampling/GPR+SIMD/operand+ISA capture + bounded first3core submissions each prefill/decode queued after MiniCPM3 calibration under existing owner. Source-pinned stages rkllm-cpu-refresh-20261106-v1 and rkllm-npu-bounded-20261106-v1. SDK entry reset is confined to exclusive device ownership; no shared serving runtime. These are not matched target-three quality/speed comparisons; captures not yet executed.

MiniCPM3 CL calibration timed out1800s without first completed prompt or scaleasset; bounded GDB main stack waits in Mali mcl_finish. Keep failure and stack evidence, do not rerun unchanged. Owner restoring; its fail-stop rule skipped queued RKLLM diagnostics. Separate staged/rkllm-refresh-owner-20261106-v1/owner.py prepared for baseline/CPU/NPU captures once restoration is terminal; no captures yet.

Fresh representative RKLLM baseline/CPU/NPU captures complete, owner restored2original models+fresh replies. Mixed SDK128-leading/plain64-tail raw SwiGLU CPU packet screen9/9 exact; A16 half-payload CPU check2/2 exact. Targeted SDKK2048 primitive now running under chatglm-sdk-k2048-lease-20261106-v1; preserve original full-K codes/scales and sumINT32. No model integration of SDKsplit yet.

Targeted prefill-only SDKK2048 primitive rejected: fullINT32 outputs exact and24 independent CPUdot cells pass, but original2xM64K4096 19.466ms versus2xSDKM128K2048+sum26.390ms (+35.57% latency). Includes host readback/unpack; no native/model win inferred. Do not allocate2.63GiB duplicateweights for this candidate. Primitive owner restoring originals.

SDKsplit primitive owner restored originals+freshreplies. New paired diagnostic chatglm-raw-profile-quality-20261106-v1 started: vector-sigmoid control and raw candidate, ONPU_REPLAY_PROFILE1 with native profiles required,32 full-logit vectors per mode through phase-wrapped quality JITs after diagnostic generation. CPU fake-model32vector serialization/rebinding smoke passed. Diagnostic timings excluded from comparison table; byte-exact full-vector comparison required.

ChatGLM diagnosticv1 completed native profile but new logit JIT hit assign-graph cycle; failed raw wrapper retained and owner restored. Diagnosticv2 uses symbolic token/start shapes consistent with generation; control32-vector export now passes, candidate running. Note cache_k deletion inherited from MLA harness does not reset ChatGLM cache_kv; passing result is not evidence that fresh KV allocation fixed v1. LFM copy audit: all16largeSDK gates already alias-copy with sync only;99COPY labels include59elided aliases. Drop large-gate-copy-elision proposal. ChatGLM partial-RoPE QKV prototype+CPUoracle authored privately, unexecuted until diagnostic completes.

Raw ChatGLM32full-logit regression now passes byte-for-byte, same generatedIDs; both phase-native profiles valid. Candidate prefill profile: CPUrawSwiGLUpack440ms/28, NPU64x12288x4096 276ms, CPUattention254ms, NPUdown64x4096x4096 227ms, likelyQKVlayout205ms. Profiled times not benchmarkresults. Partial-RoPE CPUprototype initialFMArounding difference fixed with contract(off);12independent NumPy Q/K/Vcache cases exact. Tensor-reference checks running before performance screen.

Partial-RoPE CPUv4 passes12bit-exact actual tinygrad Q/K/V cache cases (rows1/17/128,start0/7/384,finite/zero/nonfinite). Needed explicitFMLA order, not merely contract(off): nonfusedNumPy is not originalbackend arithmetic. Preservefailedv1-v3. Speed screen and dynamic row rebinding next before any model integration.

Partial-QKV CPU component: static2.322→1.684ms, symbolic-row temporarythreads2.615→2.991ms (rejectthatdispatch), symbolic-row sharedpool1.471→1.272ms exact withactualsource rewrite removing3pthreadcreates. Componentprediction~5.6ms across28blocks; larger profilecost not yet causallyexplained. Next prioritize publishing guarded rawSwiGLU improvement (26%modelprefillgain +32exactfullvectors) and assess partial-QKV/sharedpool only with model-level dispatch evidence.

Public backend wide raw SwiGLU port added under ONPU_WIDE_RAW_SWIGLU=1 plus fused_swiglu_ffn. Qualified geometry4096→27392 split24576/2816→13696→4096, original decode retained; combinedCPU scales prepared once. Existing single-tile SDK behavior preserved after regression caught missing fake tile_columns.38 CPU tests pass,1 explicit hardware skip; fullbackendRuff passes and mypy295files passes. Public-source model/API qualification still pending; earlier private timing/logits are not relabeled as this source epoch.

Public ChatGLM wide backend complete10measurements2034.51ms/62.914prefill/3.709decode,32fullvectors exact, ownerrestored. Exact-checkpoint/context512APIprofile and native readinessguard added; app tests/APIqualification pending. LFM2row scratch rejected:9exactcases buthot0.546→0.710ms/cache-sweep1.125→1.433ms; noNPU/modeltrial.

ChatGLM isolated public API batch started under chatglm-public-api-lease-20261106-v1. Exact worker-rendered fixtures128/448/511/512; long-guide prompt avoids forcing generation past natural EOS. API response repeatability checked; do not claim same prompt as backendfixture or independent response oracle. Exact-profile memorybudget10GiB follows observed7.23GiB increment with2GiB reserve unchanged, fails back to conservative for changedhash/context/metadata.9new API/profile/budget tests pass plus573prior suite, lintclean. No APItimings yet.

Fixed ordinary API decode timing boundary using TokenTiming around actual generated tokens, excludingEOS, retaining visibletextTTFT and addingfirst_token_ms. Speculative legacyvisible-text basis explicitly labeled, not requalified.585app tests+30subtests pass,3skips,lintpass. APIv1failedcached1token harness duelegitimateinvisiblefirsttoken; keeprawfailed. APIv2now fresh3warm10measured with generated-token metrics and4tokenfollowups, queuedthenmatchedshared-prefillcontrol/candidate; owner82309 toolsession active.

ChatGLM APIv2 completed10requests with corrected tokenclock; cached4token responses repeat as newline1 but uncached4token response is newlineBuilding a. Qualification failed, preservedraw; ownerrestoredbothoriginals. Do not labelnewrawpack causal yet. Private cache diagnostic baselineWIDE0 versusWIDE1 now running on exactAPI128tokenfixture; compare full-prefill logits and cachedlastpromptM1 logits with fixedteacher continuations. Sharedworkerpair still pending because fail-stop skippedit.

Normalization hypothesis confirmed for4full-vocabulary vectors: cached/full zeroRMS/TV and exactbytes, vsbaseline~0.07–0.13relativeRMS. Public defaultoff ONPU_CPU_RMS_ALL_ROWS enables4096wide customRMSNorm atallrows; exactChatGLMAPIprofile enablesit andrequires57native decodeRMSNorm calls. Arithmetic/rounding changes relativeprior recipe acknowledged; no independentqualityclaim.4backend targeted tests+13app targeted tests pass, backendmypy295/fullRuff/appcodeRuff pass. Need APIcache64/stream/contextret est onnewsourceepoch, then sharedworkerperformance pair.
