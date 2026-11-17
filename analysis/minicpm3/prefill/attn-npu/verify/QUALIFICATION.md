# Qualification: vendor-style FP16 NPU attention for MiniCPM3 prefill

**Status (2026-11-14): this historical qualification process did not approve the current FP16 output.**
The experimental path remains default-OFF, and its divergence cause is unidentified; see
`../wiring/merged/MANIFEST.md` and `PUBLISH.md` for current status.

Independent verifier deliverable (2026-11-10 16:20, CPU-only). Owner: verifier. This
document replaces the old "64 generated ids must be bit-identical" gate (authorized
change: the user explicitly approved the vendor-style FP16 NPU attention for prefill;
the gate becomes **quality parity vs the FP32 CPU reference + a newly recorded
reference**). It contains:

1. independent audit of npu-fuse's `attn-npu` deliverables (pack layouts, `-ffp-contract`,
   descriptors/runtime constraints, counts, host-cost model);
2. the quality-qualification harness (`verify/quality_harness.py`) with simulated
   FP16-path error statistics at production shapes;
3. the written qualification criterion (exact formula + numbers) and the hardware
   protocol for re-recording the reference and running the new soak;
4. audit verdict and red flags.

Status of the ATTENTION COST: **GO** (cost model credible, see §1.5). Status of the
unqualified claim "INT8 contract preserved / ids unchanged": **NO-GO / must be
re-measured**: our simulation shows the downstream INT8 quantizer codes differ on
~1.3 % of attention-output elements, so generated ids will very likely change - this is
exactly why the new-reference protocol is required.

---

## 1. Audit of the npu-fuse deliverables (`../REPORT.md`, `../plan_dump.json`)

### 1.1 Pack/unpack byte-exactness - PASS (reproduced independently)

Regenerated the self-check dumps with the delivered C driver and re-ran the delivered
verifier against an independent numpy model (f16 = IEEE binary16 RNE, exact-order
softmax, delivered quantizer):

```
clang -O3 -mcpu=native -ffp-contract=off -o /tmp/check attn_pack_bench_check.c
/tmp/check --check /tmp/attn_check
python3 verify_attn_pack_layout.py /tmp/attn_check
```
All checks byte-exact: qa 491,520 / ka 491,520 / va 327,680 / prob 655,360 /
exp_payload 1,310,720 / quant codes 327,680 / quant scales 128 elements, **0 bad**.

### 1.2 `-ffp-contract` requirement - CONFIRMED but the claim is one-sided (red flag #2)

With `-ffp-contract=off` the pack is byte-exact vs the numpy model (above). Rebuilt with
clang's default (`-O3 -mcpu=native`, no contract flag): **8 / 655,360 fp16 probability
elements differ (1 ulp)** vs the non-contracted numpy reference.

However: the **tree's reference kernel is compiled by tinygrad with
`clang -O2 -fPIC -ffreestanding -fno-math-errno -nostdlib` and no `-ffp-contract`
flag** (`tinygrad/runtime/support/compiler_cpu.py`), and no `#pragma clang fp
contract(off)` exists in `rockchip_mla_attention.c` - i.e. the FP32 reference softmax
that produced the recorded ids is compiled with clang's **default contraction**, while
npu-fuse verified its pack against a *non-contracted* numpy model. The two are not the
same arithmetic (8/655,360 fp16 differences prove the configurations differ). This is
quality-irrelevant (1 fp16-ulp on 0.001% of P values, then fp16-rounded for PV) but it
means "byte-identical to the reference softmax" is **not proven against the actual
reference binary**; it is proven against their numpy model. For the record: a direct
micro-test of the supplied exp2 Horner polynomial compiled with/without contraction
gave 0/1,200,000 differences on this clang - so the 8-element difference may come from
inlining/vectorisation interactions, not FP contraction per se. Action: compile the
pack kernel with the same flags as the reference kernel (or add a pragma to both) and
re-run the self-check against a dump produced by the **tree's own kernel**, not numpy.

### 1.3 Descriptor / runtime constraints - PASS

`plan_dump.json` has 4 plans: `expand_k_nope`, `expand_v`, `QK`, `PV`. Decoded
`descriptor_lib` (8 x u32 LE): m=128, n=64, k=256, cores=3, groups=40, tile=128,
marker `0x47524d4d`, **version 8**. Runtime (`tinygrad/runtime/ops_rockchip.py`):
`RockchipGroupedMatmul` accepts versions 1/2/7/8, `version==8` -> `row_major=True`,
`dynamic_weights = version in (7,8)`; constraint check `1<=m<=128`, `k`/`n` within
`_matmul_body` limits (k<=512,m<=128,n<=512 for row-major FP16) - all four plans pass
(QK: m128 n64 k96; PV: m128 n64 k128; expansions: m128 n64 k256).
`tasks_per_plan=40` (one per head), split over 3 cores **14/13/13** (consistent with
`ceildiv(groups,3)`), 108 regcfg words + 4 PC words per task ->
`40*112*8 = 35,840 cmd bytes/plan` - matches the dump.

### 1.4 Count arithmetic - PASS

4 plans/layer x 62 layers = **248 submits/prefill**; 40 tasks/plan x 4 x 62 =
**9,920 tasks** - matches the claimed numbers (and equals the vendor's own dom1 task
count, but with 248 instead of the vendor's 9,923 dom1 submits, i.e. the design batches
per-head work into 40-group plans). The earlier oNPU baseline report records **932 submits**; the
vendor trace has 12,890 event rows. These are different run/measurement sources and are not a
controlled submit-count comparison. In the later selected `F32W2-ON1` profile, the 932 submit
counter differs from its 934 captured/native NPU-label calls by two; the retained artifacts do not
explain that difference. Keep submit-event counts separate from label-call counts and do not infer a
direct comparison.

### 1.5 Host-cost model - canonical numbers corrected by npu-fuse (central delta **-373 ms**, not -491)

The production path that the replay actually executes is **stream-diag's single-threaded
pack module** (`test/runtime/bench_rockchip_mla_npu_pack.py`, pinned `taskset -c 4-7`,
loadavg 1.05, CPU6=2256000), measured by npu-fuse at **4.005 ms/layer** = 248.3 ms/prefill
(query .768, expand .589, k .820, v .635, prob .579, unpack .614). Add the 13.1 MB/layer
transfers (1.01 ms) and the sync ioctls (0.12 ms) -> **host 5.14 ms/layer = 318.4
ms/prefill**. NPU +128 ms and the version-8 finiteness scan +16 ms. Recomputing the
arithmetic (removed budget 553.0+255.7+27.0 = 835.7 ms):
`-835.7 + 318.4 + 128.0 + 16.0 = -373.4 ms`.

* npu-fuse quoted **-390 ms**: that is ~17 ms optimistic (a slip in the delta
  arithmetic; -390 would require host+NPU+scan = 445.7 ms vs the measured 462.4 ms).
  The correct central figure is **-373 ms**; still clears the >=-200 ms bar by 1.87x.
* The old report table (3.23 ms/layer, -491 ms) was contaminated by CPU load; the raw
  C bench re-runs give 2.82-2.83 ms/layer 4-worker (npu-fuse idle) / 2.001 (my idle),
  but **the 4-worker pool variant is NOT wired in this tree** - it is future work, not
  part of the current cost model. Do not quote 3.23/-491 or the 4-worker numbers.
* The report's *pessimistic* scenario (host x1.7) was calibrated against the 4-worker
  raw number; applying it to the canonical single-threaded production module now
  double-counts the single-thread penalty (older -330; with the new base it would give
  -112 ms and fail the bar). Re-derived pessimistic (host x1.1, NPU x1.3):
  `-835.7 + 350.2 + 166.4 + 16 = -303 ms` -> still passes by 1.5x. npu-fuse should
  re-base the report's pessimistic column this way.
* **Dependency structure (corrected 2026-11-10 17:20 after the Lead's 2q arm measurement; this
  replaces both earlier versions of this paragraph).** The shipping hook can only be built on
  stream-diag's row-major replay exemption, so there are two dependencies:
  **(1) HARD to run:** stream-diag's `rockchip_mla_npu_pack.{py,c}` module (the hook imports it;
  absence = `ImportError` on the first prefill attention call).
  **(2) HARD for the win - one 3-file set applied together:** `rockchip.py` (emits descriptor
  versions 9/10 + `validate_finite`), `ops_rockchip.py` (parses/metadata for 9/10), and
  `rockchip_replay.py` (the row-major weight-gate exemption). The replay file is **not optional
  cost-shaping**: without the exemption the native prefill capture fails with `unverified matrix
  weights` and the arm falls back to the non-native path - measured **TTFT 2548 ms vs 1695 ms
  baseline = a regression** (Lead 2q evidence). Partial ABI merge also raises at plan construction
  (unpatched `ops_rockchip.py` cannot parse versions 9/10).
  **Superseded:** the earlier "stock tree runs ABI 8 with scans at -373 ms" statement is WRONG for
  the shipping hook (stock replay rejects row-major plans via the weight-version gate). The scan
  term (+16 ms) therefore cannot be avoided by reverting to ABI 8; it is only a cost-margin
  contingency. Expected delta on the complete wired set = **-389 ms**; -373 remains the
  conservative cost-margin headline that includes the (non-shipping) +16 ms scan term.
  Canonical hash source: `wiring/merged/{MANIFEST.md,manifest.json}` (status now MEASURED on
  the clean candidate). **Final-clean-set audit: 12/12 sha256 match exactly** against
  `/home/orangepi/tg-exp-attnnpu` (verified 2026-11-10 17:24), including the two
  debug-stripped files - `rockchip_mla_npu_attn.py` measured `824ad3e8...` -> clean
  `dce81c87...`, and `ops_rockchip.py` measured `b04e20e4...` (Lead `/tmp/findbg.txt` hunk)
  -> clean `104c0161...`; the strip is behaviour-neutral (env-off debug blocks, shipped QK
  else-branch) and documented in `../merged/debug-strip-ops.diff`. **Test-file decision:**
  the mint keeps the frozen measured-build `test/runtime/test_rockchip_mla_npu_pack.py`
  (`f457bf81...`, 8,461 B); the updated canonical file `fcd7b06a...` (16,637 B) is present
  in `tg-exp-mlaproj` and `wiring/stream/files` (independently verified) but **DEFERRED**
  until stream-diag posts its post-window pytest log and the Lead approves. Hash chain:
  frozen `f457bf81` -> `8fe7423b` (11,555 B first draft, covered by the bundle's old
  33-passed log) -> `6a269b50`/`f591ad67` (transient snapshots, never minted) -> final
  `fcd7b06a`. Binding rule for the deferred swap: the post-window `logs/tests.log` must
  contain the test file sha256 + exact command + tree sha + pytest summary, and the
  manifest must pin that same hash before minting it.
  **MANIFEST v3 accepted** (2026-11-10 17:24): the final clean set is 12/12 sha256-verified,
  and both debug strips were independently reproduced from `pre-clean/<file>.measured` - the
  stored diffs are byte-identical to the actual file deltas (39 lines attn: measured
  `824ad3e8` -> clean `dce81c87`; 22 lines ops: measured `b04e20e4` -> clean `104c0161`). The
  strips only remove debug branches/diagnostics and restore the canonical error-message path
  (ops keeps the same exception on the failure path; attn replaces the env-off debug QK
  branch with the shipped `_grouped_fp16` call), so the measured 1289.2 ms tree and the
  minted clean tree differ only on non-shipping code paths. The `pre-clean/` measured copies
  are kept for audit.
  **exp2 guard bug fixed in this set (audit note):** the original pack `mla_exp2v` fast path had
  no large-|x| guard and produced **84,684 / 655,360 NaN probability elements on the real arm**;
  the integrated fix (Lead-authored guarded fast path + checked slow path, same polynomial,
  standalone finite on extreme scores, max err vs fp64 softmax 2.4e-4) is folded into the
  canonical pack hash. This was a blocker, not a numerical-tolerance issue - it validates that
  the quality gate's NaN/inf handling must stay in place.
* **ABI 10 risk to record in the report:** the no-scan variant trusts the in-graph pack
  kernels to produce finite operands; a non-finite value would propagate silently instead
  of being rejected by the replay finite-check. The quality gate (Q2/Q4) and a finite-
  check smoke test on the pack outputs cover the practical risk; it should still be
  documented as an assumption of ABI 10.

### 1.5b Provenance of the measured primitives - VERIFIED (red flag #1 resolved)

* Expansion rate: `/home/orangepi/oNPU/analysis/minicpm3/prefill/npumla-ab/D1/minicpm3-backend.json`
  -> `native_execution.prefill.profile`: `rockchip_grouped_40_128_64_256_3` 54.207287 ms /
  124 calls = **0.4372 ms/call**, `rockchip_grouped_40_128_256_64_3` 49.752124 / 124 =
  **0.4012 ms/call** - exactly as claimed (124 = 62 layers x 2 profiling runs).
* QK/PV basis: `.../qwen3-npu-attention-v2/results/probe.json` cases[0] (rows=128,total=128)
  `compiled_components_samples_ms.qk_call` median **0.39258** (n=20), `pv_call` median
  **0.36647**; scaling to MLA QK (x40/16 tasks x 96/128 k = x1.875) gives **0.736 ms**
  (report uses 0.72, ~2% low) and PV (x84/67 MFLOP) **0.4595 ms** (report 0.47, ~2% high)
  - the two rounding differences cancel. v3 numbers (0.416/0.374) are from a different
  artifact structure; re-check after the window. So the data source is real; the
  remaining uncertainty is the **scaling assumption** (geometry change), not the numbers.
* Remaining largest uncertainty: QK/PV scaling (2x worse -> delta ~-330 ms, still GO).

### 1.6b Plan table cross-check (from `plan_dump.json`) + integration constraints

All four plans are **version 8, row-major, dynamic weights**, 40 groups, cores=3,
tile=128: `expand_k_nope` m128/n64/k256, `expand_v` m128/n64/k256, `qk` m128/**n128**/k96,
`pv` m128/n64/k128. `submits_by_plan` = expansions 124 + qk 62 + pv 62 = 248;
`tasks_by_plan` = 4,960 + 2,480 + 2,480 = 9,920; `cmd_bytes_per_plan` 35,840; all
consistent with the runtime `RockchipGroupedMatmul.prepare` split (core chains
core, core+3, ... -> 14/13/13) and with `_matmul_body` limits (v8 non-int limit:
tile <= min(128, 65536//k); k=96/128/256 all allow tile 128; k,n multiples of 32).
Integration constraints that must be enforced by the wiring (add to the review list):
* the QK plan's `n=128` and the packs assume **one 128-token prefill chunk with
  start=0**; chunked prefill (start>0, rows<128, or prompt !=128 tokens) is not
  covered by these plans and must fall back to the exact FP32 path (or a per-chunk
  plan set must be built). Held-out prompts for Q3 must therefore be 128-token
  prompts (the criterion says so).
* expansions/`exp_payload` need `lhs.size >= 40*128*256*2 = 2.62 MB` and the expansion
  weights `40*256*64*2 = 1.31 MB`; QK rhs `40*64*96*2 = 0.49 MB`, PV rhs
  `40*64*128*2 = 0.65 MB` - the report's ~8 MB program buffer budget is consistent.
* version-8 dynamic plans re-scan the rhs for finite values on every call; the report
  counts 16 ms/prefill for this (0.26 ms/layer). Confirm in the wiring that the scan
  covers exactly the four rhs buffers and no more.

### 1.6 Assumptions that could break the cost model (ranked)

1. **QK/PV NPU rate is not measured for these geometries** - it is scaled from the
   Qwen3 attention probe (16-head/190-ctx). This is the single largest uncertainty.
   Sensitivity: +30% NPU -> delta ~-460 ms (GO); doubling the QK/PV device time
   (+128 ms) -> delta ~-363 ms (still GO); the bar (-200 ms) is missed only if the NPU
   part is ~2.6x the estimate. The expansion rate (0.437 ms/call, 124 calls) is claimed
   from the D1-arm profile label `rockchip_grouped_40_128_64_256_3`, which I could not
   reproduce from the artifacts I was given (D1 `profile.jsonl` has no populated
   `ns`/`counts` maps) - flag to npu-fuse for the raw label stats.
2. **Replay integration**: prefill graph must capture a 7-input CPU program with 4
   embedded ioctls/layer (existing `RockchipAttentionProgram` pattern); version-8
   dynamic plans pay a finiteness scan per call (~0.26 ms/layer -> 16 ms counted). If
   the scan is actually ~2x that, delta loses ~16 ms - immaterial.
3. **Transfer model**: 13.1 MB/layer at 12.8 GB/s (measured CPU memcpy). If the real
   sync/copy path is 2x slower, +63 ms -> delta ~-428 (still GO).
4. **Host packs** assumed parallelisable on the 4-worker pool; one-core column still
   passes the bar per the report.
5. **Numerics assumption** ("INT8 contract preserved, ids plausible"): see §2 - the
   data does not support exact transition; this does not affect cost, only the gate.

## 2. Quality simulation (`verify/quality_harness.py --sim`)

Simulates the authorized path at production shapes: 40 heads, 128 rows, ctx 128,
latent 256, nope 64, rope 32, v 64; FP32 absorbed reference (current tree) vs
vendor-style unabsorbed path (FP16 rounds of c_kv/q/K/V/P, FP32 accumulation), with the
**exact-order softmax and the delivered unpack+dynamic-quantize** replicated. Synthetic
Gaussian latents/queries/weights (scale-invariant relative metrics; 4 layers, seed 0).

| metric (worst over layers) | scale=1.0 | scale=0.5 |
|---|---:|---:|
| attention output max abs error | **1.92e-3** | 7.5e-4 |
| attention max error / ref RMS | **0.69%** | 0.72% |
| attention RMS error | 1.38e-4 | 5.6e-5 |
| QK scores max abs error | 1.97e-2 | - |
| probabilities max abs error (after exact softmax) | 3.3e-4 | - |
| K expansion max abs error | 1.6e-3 | - |
| V expansion max abs error | 1.6e-3 | - |
| **INT8 code mismatches at attention output** | **17,380 / 1,310,720 = 1.33%** | 8,059/655,360 = 1.23% |
| INT8 scale mismatches (rows) | 511 / 512 | 256/256 |

Interpretation: the FP16 expansion stage dominates the error budget; the resulting
attention error is ~8x larger than the Qwen3 precedent (2.3e-4) quoted in the report and
the downstream INT8 quantizer is **not** exact (1.2-1.3% codes differ), unlike the
TinyLlama precedent (`int8_transition_exact: true`). Consequence: **the old 64-id gate
would likely have failed**, and the new-reference protocol is mandatory. This also
means the plan's "quality plausible" argument is directionally right but optimistic -
only the hardware logits gate can decide.

**Independent agreement:** npu-fuse's own simulation gives 1.40%/1.75% INT8 code
mismatch (max delta 1 LSB, rel_rms 5.0e-4/7.8e-4) vs my 1.23-1.33% - two independent
simulations agree that the INT8 transition is not exact under the authorized basis; the
new-reference protocol stands. **Gate self-test (harness correctness):** constructed synthetic reference/fp16 logit
captures (64 steps x 128 vocab): a 0.2-std perturbation with stable top-1 returns
PASS (max|dlogit| 0.73 < 0.5*min margin 3.004, factor 0.243); a 6.0 logit push at one
step returns FAIL (1 flip, factor 1.946, exit code 1). So Q1/Q2 are implemented and
behave in both directions.

Caveat: the simulation uses synthetic N(0,1)-ish latents/weights (real MiniCPM3
activations may be smaller/larger but the metrics are relative to RMS and the INT8
transition is scale-invariant by construction); the CNA's true FP32-accumulation order
is unknown (numpy f32 matmul order differs), so these are representative magnitudes,
not exact predictions. Required sim bound is deliberately loose (see criterion Q4).

## 3. Qualification criterion v2 (pre-registered 2026-11-10 17:20; supersedes the no-flip gate)

**Why v2 (written before any logits capture, so it cannot be post-hoc).** The Lead disclosed
on hardware that the FP16 build's generated ids start `[1544, 59324]` vs the FP32 reference
`[59320, 0]` - a greedy flip at the FIRST generated token. The v1 criterion ("no top-1 flips
at all 64 steps") would therefore fail by construction. We record that the relaxation below
is fixed now, when the only hardware quality datum is that one flip (no logits, no margins
measured yet); thresholds are derived from the offline simulation bound (attention max error
1.9e-3 = 0.69% of RMS, INT8 code mismatch 1.33%) and generic logit-scale/margin reasoning,
**not fitted to the observed ids**. The flip is not assumed admissible: test D3 below decides
it from the reference margin.

### 3.1 Metrics computed from the two captures (FP32 reference vs FP16 build)

`d[t] = max_v |fp16_logits[t,v] - ref_logits[t,v]|`; `m[t] = ref_top1 - ref_top2` (reference
margin); `safe[t] = d[t] < 0.5*m[t]`; `ΔNLL[t] = CE(fp16, target=ref_top1) - CE(ref, target)`
nats; `KL[t] = KL(ref softmax || fp16 softmax)`; `bias = max_v |mean_t Δlogit[t,v]|`;
top-1 agreement count; determinism = two FP16 captures bit-identical; prefill-row
localization = `d[0]` (from the 128-token prefill) vs median `d[1:]` (decode steps).

### 3.2 Classification (fixed thresholds)

* **BUG** if ANY: `d_max > 1.0` (encodes the Lead's "O(1) shake => bug"), median_t `d > 0.30`,
  any flip at a step with `m > 1.0`, `bias > 1.0`, top-1 agreement `< 48/64` (75%),
  the repeat capture is not bit-identical, or `d[0] > 2 * median(d[1:])` with `d[0] > 0.5`
  (localizes a systematic prefill-pack bug). BUG => stop the lever, report the npz; no
  quality judgement and no new reference.
* **NOISE-CONSISTENT** if ALL: `d_max <= 0.5`, median_t `d <= 0.15`, mean ΔNLL `<= 0.10` nats,
  max ΔNLL `<= 0.5`, every flip has `m <= 0.5`, safe-step fraction `>= 0.90`,
  `bias <= 0.5`, top-1 agreement `>= 60/64` (93.75%), mean KL `<= 0.01` nats.
* **GREY** otherwise: neither accept nor reject; run the tier-2 discriminator (3.3) first.

### 3.3 Discriminator plan: fp16 numerics noise vs implementation bug (cheapest first)

**Tier 1 — from the same capture runs, no extra hardware.** (The FP16 build runs the same
kernels as production; the FP32 reference capture is from the current tree.)
* **D1 determinism:** run the FP16 capture twice; logits and ids must be bit-identical.
  Nondeterminism (races, replay state, uninitialized pads) => BUG signal.
* **D2 magnitude:** classify with 3.2. Offline expectation: the sim's 0.69%-of-RMS attention
  error propagates to sub-unit logit perturbation (O(0.1)), not O(1).
* **D3 flip-margin test (decides the observed first-token flip):** report `m[t]` for every
  flip. Step 0 flip is noise-consistent iff `m[0] <= 0.5`; `0.5 < m[0] <= 1.0` is GREY
  (needs tier 2); `m[0] > 1.0` is BUG. A tiny reference margin at step 0 is exactly the
  situation fp16-noise is allowed to flip.
* **D4 structure/bias:** systematic-bias test and prefill-row localization above; a layout /
  stride / scale bug produces a fixed-sign bias and/or an O(1) error localized to the
  prefill pack path, while fp16 rounding gives zero-mean, uniformly scaled noise.
* **D5 shape:** report `d[t]` for all 64 steps and the flip margins; correct fp16 noise is
  smooth in magnitude across steps, a bug shows spikes or a step-independent constant offset.
**Tier 2 — only if GREY; needs ~10-20 line env-gated debug edits in npu-fuse's hook after the
window (NOT now: hardware window is exclusive and the tree is frozen).**
* **T2a noise-injection calibration:** on the FP32 CPU attention path, inject deterministic
  N(0, 1.9e-3) noise on the attention output (`ONPU_ATTN_DEBUG_INJECT_RMS=1.9e-3`), capture
  logits, compute its `d_max`/median. If the FP16 build's error is within a factor 2.0 of
  this injected-sim reference => fp16 noise; beyond => bug. This is the quantitative version
  of "consistent with the 1.9e-3 attention error propagated".
* **T2b single-layer CPU fallback:** route block 0 (and separately the last block) back to
  the exact CPU path (`ONPU_ATTN_FP16_NPU_SKIP_LAYERS=0`). If making one block exact reduces
  `d_max` by >50% => localized systematic bug; if <=10% => distributed fp16-level noise.

### 3.4 Acceptance (quality parity)

**PARITY PASS** iff: NOISE-CONSISTENT (3.2) on the reference prompt AND the same classification
on 3 held-out 128-token prompts (per prompt: top-1 agreement >= 60/64, all flips with
`m <= 0.5`, `d_max <= 0.5`, mean ΔNLL <= 0.10) AND Q4 sim bound (attention max error / ref RMS
<= 1.0%, INT8 code mismatch <= 2%; measured 0.69% / 1.33%) AND determinism holds.
Then record the new reference (3.5) and proceed to the soak.
**PARITY FAIL** on any BUG signal, or on a held-out prompt that is GREY/BUG after tier 2; do
not record a reference, report the capture npz + classification to the Lead.
**New reference / soak:** after acceptance record `new-reference-fp16-attn.json` =
`{generated_ids (all 64, from a normal non-capture FP16 run), prefill TTFT, tree sha256, env}`
and run the soak with `run_soak_coldstart.py --recipe minicpm3 --env ...` plus
`ONPU_ATTN_FP16_NPU=1`, then
`verify_soak_gates.py --profile minicpm3 --ids-ref new-reference-fp16-attn.json`
(the `--ids-ref` override exists for exactly this). Decode is untouched, but its KV cache
comes from the new prefill, so the whole 64-token sequence changes - record all 64 ids.

### 3.5 Hardware status (clean candidate measured; confirmation arm pending)

Manifest-documented, contention-free candidate: **TTFT 1289.2 ms** (`arms/CLEAN-C1`
trial 3, decode 6.0199 tok/s, prefill submits 1180, generated ids start `[1544, 59324]`),
delta vs local RKLLM 1467.5/1524.4 ms = **-172 to -178 ms** (prefill flips from ~-13% to
~+12% faster). Supporting evidence: first FP16 arm 1543.5 ms (`ATTN2-2r` trial 3); pooled
contended preliminary 1310.8 ms (`ATTN2-2s`, discarded); **non-native fallback 2548.15 ms**
(`ATTN2-2q` trial 3, 1182 submits, JIT fallback) which is the evidence that the replay
exemption is mandatory. The cleaned deliverable tree differs from the measured tree only by
the documented debug strip; the Lead's confirmation arm is pending. The quality assessment
is independent of these timing numbers; note the coverage: 1 clean trial, so timing needs
the paired/soak confirmation before being treated as final.

### 3.6 Gate data hand-off requirements (post-window, before capture runs)

To execute the v2 gate the verifier needs from npu-fuse/Lead, as one bundle (paths + hashes):
1. **FP32 reference arm:** tree path (same prefill/user stack as the candidate, with
   `ONPU_ATTN_FP16_NPU` unset) + the exact env/flag list actually used for the candidate.
2. **FP16 candidate arm:** cleaned tree path (`/home/orangepi/tg-exp-attnnpu` expected) + env
   list including `ONPU_ATTN_FP16_NPU=1`; same flags as the reference arm except that one, so
   the logits comparison is apples-to-apples.
3. **Prompt:** tokens file path and the 64-generated-token configuration (same for both arms).
4. **Provenance:** build/tree sha256 (the merged manifest hashes are accepted), build
   identifier, and the exact `capture_logits.py` invocation planned for each arm (JIT=0 eager
   greedy hook; the native replay path is not used for the gate - no separate native npz
   exists, as agreed).
5. **Determinism:** FP16 arm captured **twice** (`fp16.npz` / `fp16b.npz`); the reference arm
   once is enough.
6. First FP16 capture only: add `ONPU_MLA_NPU_PACK_CHECK=1` (debug boundedness smoke; off for
   timing); if it trips, forward the exception text to stream-diag.

Then: `quality_harness.py --logits ref_fp32.npz fp16.npz --v2 --repeat fp16b.npz
--json-out quality-gate.json`; if NOISE-CONSISTENT and the held-out prompts pass, mint
`new-reference-fp16-attn.json` from a normal (non-capture) FP16 run and soak with
`verify_soak_gates.py --profile minicpm3 --ids-ref ...`.

**Audit of the deferred-test validation script** (`stream/logs/run_canonical_validation.sh`,
reviewed 17:27, text-only): the binding log format is correct (date, tree, tree_digest,
test_file + sha256 + bytes, exact command, pytest summary, pytest_rc) and it refuses on
`.hw-lock`; requested fixes before it is used as mint evidence: (i) require an explicit
window-closed acknowledgment (e.g. `WINDOW_CLOSED=1`) - `.hw-lock` is **absent while the
window is active** (no lock at 17:26 with PAIRED-B1 running), so the current guard cannot
prevent an in-window run; (ii) add `sort` to the tree digest or fix its "sorted" wording
(code hashes the array order); (iii) move `pytest_rc` next to the pytest summary (it is
currently printed after the bench section); (iv) record the deferred-mint context
("canonical-updated tests, DEFERRED; mint keeps frozen `f457bf81` until Lead approves") and
fix the "canononical" typo. The canonical tree's four test paths all exist and the test file
is `fcd7b06a...` (15 test functions + subtests covering the exp2 guard, large-magnitude
byte-exact, pool bytes and PACK_CHECK) - good coverage for the swap review.

**Gate capture bundle audited** (`../wiring/gate/{GATE_BUNDLE.md,run_gate_captures.sh}`,
17:28, text-only): inputs verified (checkpoint 4,331,350,208 B; tokens 646 B sha256
`045dee77...`; capture/gate script hashes `254eb78f...`/`f9d6a3fe...` match), `WIN_ENV` is
verbatim-equivalent to `scripts/probe_prefill_deepk_ab.sh` `WIN_ENV` (only a duplicated
`ONPU_HOST_POOL_WFE=1` line differs), the capture `BENCH_FLAGS` list matches the probe flags
exactly (30 flags; only argument-style `--checkpoint/--input/--tokens/--runs/--warmups` are
supplied separately), and neither `ONPU_ATTN_FP16_NPU` nor `ONPU_MLA_NPU_PACK_CHECK` appears in
the shared env -> the two arms are apples-to-apples except the authorized flag. Fixes requested
before running: (i) add the same explicit `WINDOW_CLOSED=1` + `.hw-lock` guard used in
stream-diag's validation script - the capture script currently has no programmatic window guard
and `.hw-lock` is absent while the window is active; (ii) update GATE_BUNDLE's expected-result
paragraph - "Q1/Q2 should pass comfortably" is stale because the known first-token greedy flip
makes the v1 no-flip Q1 fail by construction; describe the v2 BUG/NOISE/GREY classification
instead and state that differing ids is expected (v2 does not require ids equality); (iii) clean
or timestamp the `OUT` directory at start and record sha256 of the produced npz files in the log
(guard against stale captures mixing after a retry); (iv) log the CPU4-7/NPU clock state
before/after (pin evidence). Capture budget note: three JIT=0 captures, each a full prefill +
64 decode steps plus ~14 GB RSS, run sequentially.
**Gate-bundle fixes verified (17:30, text-only) - LAUNCH-READY.** The updated
`../wiring/gate/run_gate_captures.sh` now has, in order: `WINDOW_CLOSED=1` guard (rc 2),
`.hw-lock` guard (rc 1), fresh-`OUT` refusal (rc 3, timestamped default), and a
**candidate-tree integrity check against `wiring/merged/manifest.json`** (rc 9) that re-runs
the same 12/12 sha256 verification I did at 17:24 (npu-fuse independently re-verified
12/12 immediately before this audit; any post-audit tree change therefore forces a re-issued
bundle instead of silently gating a different build). Clock state is logged
before / after-reference / after-captures (`policy4/6 scaling_cur_freq`,
`fdab0000.npu min_freq/cur_freq`, `dmc/cur_freq`), produced npz sha256 are recorded in
`$OUT/capture.log`, and the exact gate command is printed at the end. The
"Expected result" section is correctly rewritten for v2: ids equality explicitly NOT
required, identical BUG/NOISE/GREY thresholds to §3.2, D3 `m[0]` bands, D1 determinism,
prefill-row localization, and the budget note. I exercised only the refusal path
(`WINDOW_CLOSED` unset -> rc 2, no kernels, nothing touched). **Launch precondition:** the
Lead's "window closed" message + npu-fuse's confirmation-arm result and unchanged-tree
statement; after launch I will not edit `capture_logits.py`/`quality_harness.py` (bundle
hashes `254eb78f...`/`f9d6a3fe...` are bound to the capture). If the gate returns GREY, the
tier-2 discriminators need the small env-gated debug edits in npu-fuse's hook (post-window);
if BUG, the lever stops and the npz/classification is reported; if NOISE-CONSISTENT, the
held-out prompts run and the new reference is minted.

**Gate bundle revision re-acknowledged (17:32) - reference-arm pin added, audit unchanged.**
New hashes: `run_gate_captures.sh` **`169d7df5...`**, `GATE_BUNDLE.md` **`58e25733...`**
(superseding the audited `c389d2e`-era versions); diff is a **log-only block inserted
immediately before the `WIN_ENV` array** - no new refusal path, no reordering: the guards
remain `WINDOW_CLOSED` (line 15, rc 2) -> `.hw-lock` (line 16, rc 1) -> fresh `OUT` (line 27,
rc 3) -> tree integrity (line 57, rc 9). Verified the reference-arm pin itself:
`tg-exp-stream` hashes match GATE_BUNDLE's stated provenance exactly (`model.py 4d1acc97`,
`rockchip_mla_attention.py 6c6ddbe0`, `rockchip.py 9a99f3f6`, `ops_rockchip.py 18c04c1f`,
`rockchip_replay.py 29a5a701`, `benchmark_inference.py 117b465f`) and the two FP16 wiring files
are absent from the reference tree, so the FP32 arm is provably the baseline, not a partial
wiring. `capture_logits.py` was fixed at 17:38 (new sha256 `0d48850d...`); `quality_harness.py` remains bound at `f9d6a3fe`.
Candidate tree re-verified **12/12** at 17:32. **Tier-2 ownership confirmed:** npu-fuse owns
both post-window debug edits (`ONPU_ATTN_DEBUG_INJECT_RMS` in `rockchip_mla_attention.py`,
`ONPU_ATTN_FP16_NPU_SKIP_LAYERS` in `rockchip_mla_npu_attn.py`; both env-off/byte-identical),
to be re-audited and hashed before any tier-2 capture. Launch still gated on the Lead's
"window closed" message + the confirmation-arm result and unchanged-tree statement.

**Hardware capture attempt (17:36-17:37) FAILED in launch plumbing, no data produced.**
The Lead's three capture invocations exited before the model ran: `/tmp/minicpm/gate/cap_*.log`
show `capture_logits.py: error: argument --benchmark-flag: expected one argument` (the workaround
`--benchmark-flag --warmups` is invalid argparse: a value starting with `--` must use the
`--benchmark-flag=--warmups` form), and the earlier `/tmp/minicpm/final/cap_*.log` show the
benchmark's own hard rejection `Need prompt, >=2 output tokens, warmup and measured runs` because
`capture_logits.py`'s default `BENCH_FLAGS` ended with `--warmups 0` while
`benchmark_inference` requires `warmups>=1` and `runs>=1`. No npz exists and nothing is running.
**Fix applied** (this file was not used by any live process; no capture data existed, so the hash
rebind is safe): default is now `--warmups 1`, and the `--benchmark-flag` help documents the `=`
form. New `capture_logits.py` sha256
**`0d48850d7977999828e4eabfcc5dc1167b3402749afefd3dcaded16a9e1a7a56`**; `quality_harness.py`
unchanged at `f9d6a3fe...`. The gate bundle's recorded capture-script hash is stale and will be
re-issued by npu-fuse; the gate script itself needs no change (it does not verify the capture
script hash at runtime, only the candidate tree).

**Explicit acceptance statement (pre-registered, answers the Lead's question):** under the
authorized FP16-attention basis, a changed `generated_ids` sequence **alone is NOT a quality
failure**. If the v2 classification is **NOISE-CONSISTENT** on the reference prompt and on the
3 held-out prompts (Q4 sim bound satisfied, determinism bit-identical), the sweep proceeds to
record the new reference and the `--ids-ref` soak **even though ids differ**. The decisive
first-token question is D3: the reference margin `m[0]` at the flipped step - `m[0]<=0.5` =
noise-consistent, `0.5<m[0]<=1.0` = GREY (tier 2), `m[0]>1.0` = BUG. Only a BUG classification
(or a failed held-out prompt) stops the lever.

**Capture-cost note:** each arm does a full model prepare (~50 s) plus the eager JIT=0
prefill/decode; the Lead measured ~2 min per capture, so three captures are ~6 min total - no
budget issue.
**Status after re-check at 17:38:** still NO npz anywhere under `/tmp/minicpm/` (only logs),
no capture/benchmark process running; all three `/tmp/minicpm/gate` attempts died at the
argparse error above and the earlier `/tmp/minicpm/final` attempts died at the benchmark
`warmups>=1` validation - the Lead has been informed and must retry with the fixed script
(no workaround needed; or npu-fuse's gate script patched with the warmups pair). No gate
classification is possible until the three npz exist.

**Gate-bundle correction ack (17:43).** Verified on disk: `run_gate_captures.sh`
**`169d7df5...`** (back to the audited version, workaround removed - correct now that
`capture_logits.py` defaults to `--warmups 1`), `GATE_BUNDLE.md` **`c182ffcc...`**
(ATTEMPTED/NOT EXECUTED, both argv bugs, retry required, tier-2 pointer); `capture_logits.py`
`0d48850d...`, `quality_harness.py` `f9d6a3fe...`. The earlier `2249457...`/`07bcbd27...`
pair is superseded. MANIFEST/REPORT gate_status are amended to ATTEMPTED/NOT EXECUTED; the
runtime set remains FINAL/frozen 12/12 (frozen runtime files unchanged on disk: `dd00c63...`
attn, `dce81c87...` npu-attn). **Naming divergence to resolve at capture time:** the
bundle/capture script name the FP16 arms `fp16.npz`/`fp16b.npz`, the Lead used
`fp16_1.npz`/`fp16_2.npz`; classification will use the actual files on disk and report their
exact names + sha256 (still no npz as of 17:43).

**Tier-2 staging preliminary audit** (`wiring/gate/tier2/`, text-only; NOT applied, tree
frozen): staged hashes verified - `STAGED_TIER2.md 74b7a107...`, T2a file `c0a5b26c...`, T2b
file `b4317477...`; both diffs (36/39 lines) apply cleanly to the frozen tree
(`patch --dry-run` rc=0); frozen runtime files on disk unchanged. T2b looks sound: unset env ->
empty frozenset -> byte-identical; hook returns None for the listed `block_index` (assigned in
`configure_prefill`) -> shipped exact CPU fallback; the frozen `MLANPUAttention.__init__`
accepts `pool=None` so the staged construction call remains valid. **T2a needs a fix before
use:** the deterministic LCG is evaluated in **float32** (`Tensor.arange(n, dtype=float)`;
intermediate values ~1.4e15), so all integers above 2^24 are rounded and after `%2^31` the
uniforms collapse to only a few dozen distinct values across the 1.3 M-element field: the
injected field would be patterned/quantised rather than N(0,rms), invalidating T2a. Replace
with deterministic `numpy.random.default_rng(<fixed seed>).standard_normal(n)` (or int64 LCG
arithmetic), and add a smoke assertion that a large `ONPU_ATTN_DEBUG_INJECT_RMS` visibly
changes the FP32-arm logits (guards the `mark_zero_tail`/`_zeroed` recovery interaction). Also
exclude `tier2/files/__pycache__` and `.ruff_cache` from the staged delivery (hygiene; not in
the hashed files).

**Corrected bundle/manifest hashes recorded (17:48):** `GATE_BUNDLE.md f3f8a2f5...`
(capture provenance `a87ef7d9...`, lineage `254eb78f -> 0d48850d -> a87ef7d9`, warmup-hook bug,
in-flight-reference consequence and both normalize/rerun options), `MANIFEST.md 169dc0ab...`,
`manifest.json 7e1eb0c8...` (gate_status content verified: two harness bugs, lineage, block
conditions). Runtime set still FINAL/frozen 12/12, `dd00c63...`/`dce81c87...` unchanged.
**Normalization helper accepted into the bundle (17:49):** `GATE_BUNDLE.md 14986db5...`
(option-a command + rc-2-rerun rule), `manifest.json 36105572...`, `MANIFEST.md 3ce604a1...`;
runtime set still FINAL/frozen (`dd00c63...`/`dce81c87...` unchanged). Capability verification:
`normalize_capture.py fd01dfe9...`, `capture_logits.py a87ef7d9...`, `quality_harness.py
f9d6a3fe...` all match the recorded values.
**Live capture progress (17:49, read-only):** the reference arm is on its measured trial -
the warmup trial completed (`ref.report.json` has 1 warmup trial, 64 ids; log shows `first_token`
for run 0 at 18.5 s); no npz yet. JIT=0 eager per-arm wall is much longer than the earlier
~2 min estimate (measured trial at ~7 min and still running at 17:49), so the three arms may
need ~20-30 min of window; not a blocker, just budget information. Classification waits for
`ref_fp32.npz` (+ normalizer if 128 rows) and the two FP16 arms with `a87ef7d9...`.

**Normalization helper added** (`verify/normalize_capture.py`, sha256 `fd01dfe9...`,
self-tested): if `ref_fp32.npz` has `2*tokens` rows it requires the warmup and measured halves
to be bit-identical, then writes the last `--tokens` rows + the measured-trial ids and prints
input/output sha256 for the log (rc 0); if the halves differ it refuses (rc 2) and the arm must
be rerun with `capture_logits.py a87ef7d9...`. Command:
`normalize_capture.py --npz /tmp/minicpm/gate2/ref_fp32.npz --report /tmp/minicpm/gate2/ref.report.json --tokens 64 --out /tmp/minicpm/gate2/ref_fp32.norm.npz`.

**Second capture-harness bug found while the retry is live (17:46): warmup rows pollute the
npz.** With the fixed `--warmups 1` default the benchmark runs one warmup trial before the
measured trial, and the greedy hook fires for every generate call, so the old save path
(`np.stack(captured)`) would write `(2*tokens, vocab)` rows and read `ids` from
`trials[0]` (the warmup trial). Fixed `capture_logits.py` now keeps only the measured trial
(`_select_measured_rows`, trailing `--tokens` rows) and takes the ids from the non-warmup
trial (`_measured_ids`); self-tested (select 3/8 -> [5,6,7]; 8/8 unchanged; 0 -> unchanged;
measured-ids picks the non-warmup row; empty trials -> None). New sha256 **`a87ef7d9...`**
(supersedes `0d48850d...`). The Lead's live reference run was launched with the previous
script, so its `ref_fp32.npz` will contain 128 rows: on completion either (a) normalize it
(verify the warmup and measured halves are bit-identical, then keep the last `--tokens` rows
and take ids from the measured trial; documented in the log), or (b) rerun the reference arm
with the fixed script - prefer (a) if the halves match, otherwise (b). The two FP16 arms must
use the fixed script (`a87ef7d9...`); the gate bundle capture-script hash needs a third
revision from npu-fuse for completeness.

**Tier-2 re-audit after the T2a fix (17:45): PASS - ready for a GREY contingency.** The fixed
staged files were re-verified on disk: `STAGED_TIER2.md 77d5ec9d...`, T2a
`rockchip_mla_attention.py 960472ad...` (supersedes `c0a5b26c...`), T2b
`rockchip_mla_npu_attn.py b4317477...` (unchanged), diffs regenerated with `a/`-`b/` labels -
`tier2a-inject-rms.diff b05013b2...` (33 lines), `tier2b-skip-layers.diff 92e9ab1b...` (39
lines); **both apply cleanly with `patch -p1 --dry-run` against copies of the frozen kernels**
(rc=0); staged dirs are source-only (pycache/ruff caches removed); frozen runtime hashes on
disk still `dd00c63...`/`dce81c87...`. The T2a generator is now deterministic
`numpy.random.default_rng(20261110).standard_normal((1,heads,capacity,values)) * rms` cast to
float32 at the same fused `query_key_softmax_value()` context - true Gaussian, independent of
timing/order, no float32 integer-precision collapse, no-op when unset/0. The required
smoke-first step (`ONPU_ATTN_DEBUG_INJECT_RMS=0.05` FP32 capture must visibly change
logits/ids before the `1.9e-3` calibration) is in the staged doc. On a GREY classification the
Lead unfreezes the tree, both exact hashes above are re-verified, and tier-2 captures run under
the same gate protocol; no change to the FINAL 12-file runtime set unless a fix ships.

**MANIFEST FINAL + confirmation arm (npu-fuse, 17:38).** `wiring/merged/{MANIFEST.md,manifest.json}`
status FINAL; tree frozen, **12/12 unchanged** since the 17:24 audit (independently re-verified
by npu-fuse and by me at 17:32: cleaned `dce81c87...` attn, `104c0161...` ops; runtime files
hash-identical to the canonical stream half). Confirmation arm passed on the cleaned tree:
`CLEANED-CONFIRM` trial 3 **TTFT 1305.37 ms**, decode 6.021 tok/s, submits 1180, ids
`[1544,59324]` identical to the measured build; three clean runs **1289.2 / 1305.4 / 1319.7 ms
(median 1305.4)** (`CLEAN-C1`/`CLEANED-CONFIRM`/`PAIRED-C2`) - this hardware-proves the debug
strip is behaviour-neutral. The `2q` non-native fallback (2548.1535 ms) remains the
hard-dependency evidence. D3 input: the first-token flip is still `[1544]` vs reference
`[59320]`; the reference capture's `m[0]` decides it.

**Gate-bundle revision (npu-fuse, 17:39):** `run_gate_captures.sh` **`2249457...`**,
`GATE_BUNDLE.md` **`07bcbd27...`** - the change folds the `--warmups 1` workaround into the
script's capture() and documents that the Lead's executed captures supersede the launch plan.
My fixed `capture_logits.py` is **`0d48850d...`** and supersedes the bundle's recorded
`254eb78f...` (their gate-script patch is then redundant; if kept, it must append the pair
`--benchmark-flag=--warmups` + `--benchmark-flag=1` so the benchmark receives `--warmups 1` at
the end - a bare `--benchmark-flag=--warmups` alone would be passed as an option without its
value and re-trigger the argparse error).

**stream-diag canonical validation script: CLOSED.** All four requested fixes verified
(`WINDOW_CLOSED=1` guard exercised -> refusal rc=2 with zero kernels run and no lock touched;
sorted `tree_digest` + per-file sha256/bytes lines; `pytest_rc` immediately after the pytest
block; deferred-mint context + typo fixed). Their `-n4` choice is accepted (one-shot evidence
run; the pool test pins 5 workers to CPU5-7, so the modest xdist count is safer and correctness
is unaffected by parallelism).

## 4. Hardware protocol (Lead runs; single-owner, clocks pinned)

```
# 0) prerequisites: sudo /home/orangepi/oNPU/scripts/prepare_clocks_rk3588.sh; no .hw-lock; no other CPU jobs
# 1) reference logits on the CURRENT tree (FP32 exact attention)
JIT=0 taskset -c 4-7 /home/orangepi/tinygrad/.venv/bin/python \
  /home/orangepi/oNPU/analysis/minicpm3/prefill/attn-npu/verify/capture_logits.py \
  --tree /home/orangepi/tg-exp-stream \
  --checkpoint /home/orangepi/vlm-bench/baseline-20261021/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf \
  --input /home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens \
  --tokens 64 --out /tmp/ref_fp32.npz
# 2) FP16-attention build (after npu-fuse's wiring is in): same command, --tree <new tree>,
#    extra env ONPU_ATTN_FP16_NPU=1 (and the existing lever env). Add the debug pack
#    boundedness check for this FIRST capture only: default OFF, zero production cost,
#    and it raises with bad indices + source value ranges on a non-finite pack output
#    (the ABI-10 trusted-operand smoke). If it raises, send the exception text to stream-diag.
JIT=0 taskset -c 4-7 ... capture_logits.py --tree <fp16 tree> \
  --extra-env ONPU_ATTN_FP16_NPU=1 --extra-env ONPU_MLA_NPU_PACK_CHECK=1 \
  --out /tmp/fp16.npz ...
# 3) quality gate v2 (capture the FP16 build TWICE for the determinism check)
/home/orangepi/tinygrad/.venv/bin/python \
  /home/orangepi/oNPU/analysis/minicpm3/prefill/attn-npu/verify/quality_harness.py \
  --logits /tmp/ref_fp32.npz /tmp/fp16.npz --v2 --repeat /tmp/fp16b.npz \
  --json-out /tmp/minicpm/quality-gate.json
# 4) capture-mechanism cross-check (acceptance step (d), only if the native capture is merged):
#    same FP16 build, same prompt/flags: one native --logits-out run and one JIT=0
#    capture_logits.py run, then
/home/orangepi/tinygrad/.venv/bin/python   /home/orangepi/oNPU/analysis/minicpm3/prefill/attn-npu/verify/crosscheck_capture.py   /tmp/minicpm/native.trial0.npz /tmp/minicpm/eager.npz
#    requires max|dlogit| == 0 and ids equal; PASS -> native becomes protocol of record
#    (drop JIT=0). The check must run on MiniCPM3 itself: the tiny-model test cannot
#    exercise the MLA geometry gate. If it fails, send the mismatch rows/max|d| to
#    stream-diag (likely graph-variant, not numerics).
# 5) held-out prompts: rerun 1-3 with the tokens file shifted; compare per-prompt margins
# 6) if accepted: record new-reference-fp16-attn.json, then the cold-start soak + verify_soak_gates --ids-ref
```
**Capture-only patch audited (per my request).** `../wiring/stream/logits-capture/capture-only/`
contains exactly 3 diffs / 94 lines against the clean `tg-exp-stream`: model.py 2 hunks
(two `TinyJit(self.logits)` taps + env-gated generate branch), rockchip.py 1 hunk (append
the two logits taps to the existing `in_phase` list), benchmark_inference.py 3 hunks
(`--logits-out` flag, env set, per-measured-trial npz write). No projection-phase / ABI
9/10 content; README explicitly documents the static-prefill-variant replacement and the
timing warning. Flag OFF: two never-called TinyJit attributes + two no-op `in_phase`
iterations. This is the patch to merge/validate; the older combined `files/` is a snapshot.

**Preferred once validated: stream-diag's native capture.** A text-complete patch in
`../wiring/stream/logits-capture/` (README + 3 diffs) adds `--logits-out <prefix>` to
`benchmark_inference.py`: it keeps the JIT/replay path, wraps `TinyJit(self.logits)` in the
same `in_phase` set as the greedy jits, and per generated token saves the production
last-token logits + the Python argmax id; one `<prefix>.trial<index>.npz` per measured
trial with `logits` float32 (64,vocab), `ids` int64 (64,) (row 0 = prefill last token,
rows 1..63 = decode), `first_token_ms`. `quality_harness.py --logits ref.trial0.npz
fp16.trial0.npz` now reads the ids from the npz automatically. Audit: the design is
sound (production `Transformer.logits` projects only the last token, so `reshape(-1)` is
exactly the vocab row; argmax outside the JIT is the same deterministic decision as
inside it; 64 rows for 64 tokens). Two caveats: (i) the bundle also carries
stream-diag's separate projection-phase work (ABI 9/10, `validate_finite`,
`ONPU_MLA_NPU_PROJECTION_PREFILL`, `mla_projection_hook`) - split the diffs and validate
flag-off byte-identical before merging; (ii) the capture branch replaces the
`ONPU_STATIC_PREFILL`/`greedy_uncached_jit` prefill variant with the dynamic prefill jit
(numerics identical, replay variant differs) and its `first_token_ms` includes the
0.1-0.3 ms/token capture copy - do not use capture-run timing for the TTFT A/B.
    Until stream-diag's tiny-model validation passes (ids equal normal generate, row argmax
    equals generated token, row count == tokens), `capture_logits.py` (JIT=0) remains the
protocol of record. Note on npu-fuse's request for per-step **prefill-position** logits of the 128-token
prompt: the production `Transformer.logits()`/`logits_from_embeddings()` projects **only
the last token** (`_project_logits(hidden[:,-1:])[:,-1,:]`), so those rows are not part of
the production graph; capturing them needs a new output-projection variant over all 128
rows (extra NPU work + validation). Q2 does not need them - generated-token steps plus the
held-out prompts give the margin evidence. Feasible as a separate capture variant later if
the Lead wants it. Note: `capture_logits.py` sets `JIT=0` so the greedy-argmax hook fires
eagerly; that makes the prefill slower than the replay path (per-op executor) but does not
change numerics. If the eager path is unusable in a window, the fallback is a temporary
`--logits-hook` capture inside the tree's `greedy_forward` with replay disabled for one
token (npu-fuse/Lead decision); the criterion is unchanged.

## 5. Audit verdict / red flags

* **GO on cost, central -373 ms** (corrected canonical numbers, §1.5), not -491: still
  clears the -200 ms bar by 1.87x, and the re-based pessimistic case is -303 ms (1.5x).
  The report's -491 table and its 1.7x-host pessimistic column are superseded; the 4-worker
  pack variant is future work, not wired today.
* **NO-GO on the "quality plausible / ids unchanged" narrative as a gate**: simulated
  INT8 code mismatch 1.2-1.3% and attention error ~8x the Qwen3 precedent. This is
  consistent with the authorized new-reference approach, not with a same-ids gate.
* **Red flag #1 (partially resolved)**: expansion rate now verified exactly from
  `D1/minicpm3-backend.json` (0.4372/0.4012 ms/call, 124 calls); QK/PV probe medians
  verified (0.39258/0.36647); the remaining uncertainty is the geometry-scaling assumption
  for QK/PV (2x worse -> ~-330 ms, still GO).
* **Red flag #2**: pack verified against a numpy model, not the tree's actual emitted
  reference arithmetic; clang contraction/flag parity must be settled before claiming
  "byte-identical softmax".
* **Red flag #3 (resolved)**: host-table contamination confirmed by npu-fuse; canonical
  numbers are now the production single-threaded module (4.005 ms/layer pack + transfers
  + syncs = 318.4 ms/prefill, §1.5). Remaining action: re-base the report's pessimistic
  column (old 1.7x host factor now double-counts) and fix the -390 -> -373 arithmetic.
* **Red flag #4**: replay integration (7-input signature, 4 embedded ioctls/layer,
  version-8 weight finiteness scan) is planned but unvalidated; it is the main schedule
  risk, not a cost risk.
* **Merge-set agreement (superseded by the 2q measurement):** `wiring/merged/MANIFEST.md`
  (npu-fuse, canonical hash source) now carries the correct structure: hard-to-run = pack
  module; **hard-for-the-win = the 3-file ABI/ops/replay set applied together** (replay
  exemption is mandatory - 2q: native capture rejected with `unverified matrix weights`,
  non-native fallback TTFT 2548 vs 1695 ms); complete set = -389 ms. The older
  "stock tree runs ABI-8 at -373" wording is superseded and must not be cited; -373 is only
  the conservative cost-margin headline. stream-diag's `wiring/stream/README.md` still
  contains the superseded "Not a dependency" sentence and needs alignment with the merged
  manifest.
* **Separate pending patch (not part of this gate):** stream-diag's v-SIMD pack
  (byte-exact transpose, ~6-9 ms/prefill, no API changes) - quality-neutral (byte-exact),
  it only lowers the host pack term once validated; it does not change the -373/-389
  split materially (<= -9 ms) and needs no re-qualification, only their byte-exact suite.
* Also noted from the stopped attn2 task (recorded here for completeness): a bit-exact
  row-paired CPU attention kernel was implemented and measured (-94 ms, uint32-exact at
  rows 1..128) but is obsolete under the new basis; keep for the record only.

## 6. Gate status at window close (2026-11-10 18:06) - FAILED-PENDING-FIX / provisional

**Outcome (Lead):** reference capture SUCCEEDED; FP16 arm #1 failed (`PACK_CHECK` debug hook);
FP16 arm #2 produced a **degenerate 64-token greedy sequence**; no FP16 npz exists. The v2
gate was therefore **not run**, **no classification is recorded**, and **no new reference is
minted**. The FP16 speed result (prefill TTFT 1289.2/1305.4/1319.7 ms vs RKLLM 1462.5 ms,
baseline 1697.3) is measured/reproducible but **PROVISIONAL pending the quality fix**; docs are
marked provisional. Tier-2 staging (`960472ad...`/`b4317477...`) remains the debug toolset.

**Reference artifacts verified by the verifier (read-only):**
`/tmp/minicpm/gate2/ref_fp32.npz` sha256 `949ea352...`, 128 rows, logits finite, ids = the
recorded reference `[59320,0,1345,28191,1377,1358,2017,...]`, warmup/measured halves
**bit-identical**; normalized `ref_fp32.norm.npz` sha256 `afdc0ff8...`, 64 rows, bit-identical
to the last 64 rows, measured-trial ids. This is a valid FP32 reference for the next attempt.

**FP16 arm #1 failure root cause (PACK_CHECK):** `ONPU_MLA_NPU_PACK_CHECK=1` makes the pack
module call `.numpy()` inside the JIT/replay graph construction; tinygrad then hits
`ALLOW_DEVICE_USAGE` -> `AssertionError: usage of device CPU disallowed`
(`device.py:31`, `realize.py:232`). **Protocol amendment (verifier error corrected):** PACK_CHECK
must never be enabled on a captured/JIT/native-replay run. Boundedness is covered instead by
( a) the offline CPU tests (`test_pack_outputs_all_finite` on real-scale data), ( b) a post-hoc
`np.isfinite(captured_logits).all()` scan of every capture, and optionally (c) a separate eager
`ONPU_REPLAY_NATIVE_FROM=0` probe. The next two FP16 captures should run WITHOUT PACK_CHECK.

**FP16 arm #2 red flag:** `fp16_2.report.json` shows the completed **warmup** trial ids
`[1544,59324,73440,73440,1217,73440,73440,1217,73440,1217,...]` - a period-3 attractor after
token 2 - versus the reference's normal sequence; the measured trial never finished (JIT=0
eager decode ~0.17 tok/s; ~6 min/arm observed), so no npz exists. A changed first token alone
would be fp16 rounding; a repetitive attractor points to an **implementation bug** in the FP16
prefill attention path (most likely operand/layout orientation or the K/V cache written by the
unabsorbed path), not ordinary rounding. This is exactly the class the v2 gate exists to catch;
the degenerate tail also means the earlier speed arms' `ids [1544,59324]` (head only) did not
demonstrate healthy generation - treating the win as provisional is correct.

**Diagnostic plan already staged:** (1) one FP16 capture WITHOUT PACK_CHECK (fixed capture
script, fixed ABI/replay, two captures for determinism) -> v2 diagnostic (expected BUG
magnitude, gives D3 m[0] and dlogit distribution as evidence, still do not record a reference);
(2) tier-2b `ONPU_ATTN_FP16_NPU_SKIP_LAYERS` single-block localiser (first run: only block 0
FP16; if degeneracy persists the bug is in the FP16 path itself, not a per-block mix);
(3) tier-2a noise injection on the FP32 arm must produce a *normal* generation with small
logit error, proving ordinary fp16-level noise cannot reproduce the attractor;
(4) offline pack tests + real-layer numeric report to check expansion orientation/layouts
against `attn_k_b`/`attn_v_b`, QK n=128/k=96, PV n=64/k=128, softmax mask and unpack ordering.

**Canonical validation (post-window, verifier-run at 18:08): PASS.** `WINDOW_CLOSED=1
logs/run_canonical_validation.sh` -> 41 passed, 5 skipped, 23 subtests passed, `pytest_rc: 0`
(pytest `-n4`, tree `/home/orangepi/tg-exp-mlaproj`), binding log
`wiring/stream/logs/tests.log` with `tree_digest 1849f8c9...`, test file
`fcd7b06a...` (16,637 B), `manifest_pin_required fcd7b06a...`; host pack bench 3.859 ms/layer
(239.3/prefill). This satisfies the deferred-test swap evidence for npu-fuse/stream-diag; the
Lead still approves the swap.

## 7. Lead decisions at session close (2026-11-10 18:09) - recorded

1. **Test-file swap: APPROVED for the NEXT mint only.** The current frozen 12-file set stays
   exactly as measured (test file `f457bf81...`) so the 1305.4 ms result remains byte-traceable;
   **no re-mint now**. When the FP16 attention fix re-manifests, pin the canonical test file
   `fcd7b06a...` (16,637 B) and attach the canonical-validation log as its binding evidence:
   41 passed / 5 skipped / 23 subtests / `pytest_rc: 0`, `tree_digest 1849f8c9...`,
   `wiring/stream/logs/tests.log`, host pack bench 3.859 ms/layer.
2. **Reference capture reusable**: `ref_fp32.norm.npz` sha256 `afdc0ff8...`, ids = the
   recorded reference. Next session needs only **two FP16 captures** (~6-10 min each at JIT=0),
   **without PACK_CHECK**; boundedness via the offline pack-finite test +
   post-hoc `np.isfinite(logits).all()`.
3. **Degenerate-ids reading accepted** (period-3 attractor after token 2 = implementation bug,
   not fp16 noise). v2 is run **as a diagnostic only** (record aggregates + D3 `m[0]`) until a
   fixed build is NOISE-CONSISTENT on the reference prompt and the 3 held-out prompts; only
   then mint the new reference and run the `--ids-ref` soak.
4. **Debug order forwarded to npu-fuse** as given: (i) expansion orientation vs
   `attn_k_b`/`attn_v_b` semantics; (ii) QK/PV ABI n/k assignment; (iii) softmax mask/scale;
   (iv) output unpack ordering. **Tier-2 stays frozen and re-audited** for the fixed-build
   diagnostic: T2a `960472ad...`, T2b `b4317477...` (staged doc `77d5ec9d...`); any edit
   requires a fresh verifier re-audit before use.
5. No further work this session; box free, window closed, runtime set frozen/unchanged
   (`dd00c63...`/`dce81c87...`).

**Addendum (18:11, stream-diag acknowledgement).** stream-diag accepted the canonical-validation
log as **delivery-completeness evidence only** - not a swap: the frozen 12-file set keeps
`f457bf81...` (no re-mint; the Lead's "next mint only" approval for `fcd7b06a...` stands for a
future fixed-build mint), and they will not request a swap or re-audit. `CANONICAL.md` now
records the log values (41/5/23, rc 0, `tree_digest 1849f8c9...`, `test_sha256 fcd7b06a...`,
bench 3.859 ms/layer). The PACK_CHECK limitation is documented as a hard property: eager-only;
the replay-side finite-error channel would be a new ABI (out of scope for the frozen set, which
is why protocol (c) - offline pack-finite test + post-hoc `np.isfinite(logits)` - is the adopted
boundedness path). Runtime set/hashes unchanged (`rockchip_mla_npu_pack.py 516d6f2f...`, etc.);
no gate classification or reference was recorded from the broken capture; T2 tools remain
npu-fuse's; native `--logits-out` stays deferred item (d). stream-diag offered an independent
second look at the future gate-npz aggregates - useful as a cross-check when a valid FP16 pair
exists, not as a replacement for the pre-registered v2 verdict.
