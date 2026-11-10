# Qualification: vendor-style FP16 NPU attention for MiniCPM3 prefill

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
per-head work into 40-group plans). The report's "current prefill 932 submits" is the
oNPU baseline; the vendor's measured prefill stream is 12,890 submits - both numbers are
internally consistent, but do not mix them in one comparison.

### 1.5 Host-cost model - arithmetic verified; measurements NOT reproducible as stated

Reported table: packs 0.777 + transfers 1.010 + syncs 0.120 (host) + softmax 1.266 =
3.23 ms/layer; x62 = 200.3 ms. Delta = -835.7 (removed CPU attention+projection)
+200.3+128 (NPU expansions+QK+PV)+16 (replay weight scan) = **-491.4 ms** (matches
report -491). Pessimistic (-330): 324.3+166+16 -> -329.4; optimistic (-546):
180+110+0 -> -545.7. All three arithmetic paths are exact.

Independent re-measurement on this box (`attn_pack_bench_check` bench_main, 4 threads):
`HOST_TOTAL_MS_PER_LAYER = 2.001` (qpack .162, kpack .253, vpack .120,
softmax_pack .643, unpack_quant .283, exp_payload .148, 2x memcpy .394) vs the
report's 3.23. The per-kernel numbers differ in both directions (their softmax 1.266 vs
mine .643; their kpack .107 vs mine .253), which is consistent with their bench having
run under CPU contention (many teammates active earlier) rather than a different
configuration. With my measured host number the delta would be **-565 ms**, i.e. the
report's -491 is conservative. Verdict: cost GO holds under either measurement; but the
primitive table should be regenerated on an idle box before the number is quoted.
Red flag #3: ask npu-fuse for the exact bench command/pinning/conditions.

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

**Gate self-test (harness correctness):** constructed synthetic reference/fp16 logit
captures (64 steps x 128 vocab): a 0.2-std perturbation with stable top-1 returns
PASS (max|dlogit| 0.73 < 0.5*min margin 3.004, factor 0.243); a 6.0 logit push at one
step returns FAIL (1 flip, factor 1.946, exit code 1). So Q1/Q2 are implemented and
behave in both directions.

Caveat: the simulation uses synthetic N(0,1)-ish latents/weights (real MiniCPM3
activations may be smaller/larger but the metrics are relative to RMS and the INT8
transition is scale-invariant by construction); the CNA's true FP32-accumulation order
is unknown (numpy f32 matmul order differs), so these are representative magnitudes,
not exact predictions. Required sim bound is deliberately loose (see criterion Q4).

## 3. Qualification criterion (replaces the bit-exact ids gate)

Reference recording: run `capture_logits.py` on the current tree (FP32 exact attention)
-> `ref_fp32.npz` = 64 greedy-logits rows (prefill last token + 63 decode steps) and
`ids`. Then the same on the FP16-attention build -> `fp16.npz`. Compare with
`quality_harness.py --logits ref.npz fp16.npz --ids-ref ... --ids-sim ...`.

**Q1 (greedy parity):** for all 64 steps, `argmax(fp16_logits[t]) == argmax(ref_logits[t])`.
No flips allowed. (This is the direct replacement for id equality.)

**Q2 (margin):** let `d[t] = max_v |fp16_logits[t,v] - ref_logits[t,v]|` and
`m[t] = ref_top1[t] - ref_top2[t]` (top-1 minus top-2 reference logit). Require
`max_t d[t] < 0.5 * min_t m[t]`. Report both numbers. If a step has `m[t] < 2*d[t]`,
that step is flagged; acceptance then requires zero such steps (strict) - the recorded
numbers go into the QUALIFICATION addendum.

**Q3 (held-out prompts):** repeat Q1+Q2 on 3 additional 128-token prompts (the recorded
tokens file shifted by 0/64/128 positions, or other task prompts). Require Q1 everywhere
and Q2 with the per-prompt minimum margin; report the per-prompt min margin.

**Q4 (attention-quality necessary bound, from simulation):**
`attention max error / ref RMS <= 1.0%` and `INT8 code mismatch <= 2%`.
Measured: 0.69% / 1.33% -> PASS. This is a necessary condition only (not sufficient),
kept as a guard against a buggy pack/descriptor that would blow up the error.

**Acceptance rule:** Q1+Q2+Q4 pass on the reference prompt AND Q1+Q2 pass on all
held-out prompts -> new path accepted, its logits+ids are recorded as the new reference
for this build. If Q1 fails but the difference is a single low-margin step and all
held-out prompts pass, the Lead may still accept it as a *new numerics basis* - then it
must be documented in the report and the new ids used for the soak; if Q1 fails on
multiple steps or a held-out prompt, treat the lever as not quality-qualified.

**New reference / soak:** after acceptance record `new-reference-fp16-attn.json` =
`{generated_ids, prefill TTFT, tree sha256, env}` and run the soak with
`run_soak_coldstart.py --recipe minicpm3 --env ...` plus the new flag, then
`verify_soak_gates.py --profile minicpm3 --ids-ref new-reference-fp16-attn.json`
(the `--ids-ref` override was added to the verifier for exactly this case). Decode is
untouched by the change, but its KV cache comes from the new prefill, so **the whole
64-token sequence (not only the first token) changes** - the new reference must cover
all 64 ids.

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
#    extra env ONPU_ATTN_FP16_NPU=1 (and the existing lever env)
JIT=0 taskset -c 4-7 ... capture_logits.py --tree <fp16 tree> \
  --extra-env ONPU_ATTN_FP16_NPU=1 --out /tmp/fp16.npz ...
# 3) quality gate
/home/orangepi/tinygrad/.venv/bin/python \
  /home/orangepi/oNPU/analysis/minicpm3/prefill/attn-npu/verify/quality_harness.py \
  --logits /tmp/ref_fp32.npz /tmp/fp16.npz
# 4) held-out prompts: rerun 1-3 with the tokens file shifted; compare per-prompt margins
# 5) if accepted: record new-reference-fp16-attn.json, then the cold-start soak + verify_soak_gates --ids-ref
```
Note: `capture_logits.py` sets `JIT=0` so the greedy-argmax hook fires eagerly; that
makes the prefill slower than the replay path (per-op executor) but does not change
numerics. If the eager path is unusable in a window, the fallback is a temporary
`--logits-hook` capture inside the tree's `greedy_forward` with replay disabled for one
token (npu-fuse/Lead decision); the criterion is unchanged.

## 5. Audit verdict / red flags

* **GO on cost** - arithmetic is clean, the report's -491 ms is credible and probably
  conservative (my re-measured host cost gives -565 ms); the bar survives +30% NPU
  pessimism and doubled transfers. Regenerate the primitive table on an idle box before
  quoting the number.
* **NO-GO on the "quality plausible / ids unchanged" narrative as a gate**: simulated
  INT8 code mismatch 1.2-1.3% and attention error ~8x the Qwen3 precedent. This is
  consistent with the authorized new-reference approach, not with a same-ids gate.
* **Red flag #1**: QK/PV NPU rate is extrapolated, not measured for these geometries;
  expansion-rate label source could not be independently reproduced from the artifacts.
* **Red flag #2**: pack verified against a numpy model, not the tree's actual emitted
  reference arithmetic; clang contraction/flag parity must be settled before claiming
  "byte-identical softmax".
* **Red flag #3**: host-cost primitive table not reproducible as delivered (mine 2.00 vs
  reported 3.23 ms/layer); likely CPU contention during their measurement, but the raw
  command/pinning must be recorded.
* **Red flag #4**: replay integration (7-input signature, 4 embedded ioctls/layer,
  version-8 weight finiteness scan) is planned but unvalidated; it is the main schedule
  risk, not a cost risk.
* Also noted from the stopped attn2 task (recorded here for completeness): a bit-exact
  row-paired CPU attention kernel was implemented and measured (-94 ms, uint32-exact at
  rows 1..128) but is obsolete under the new basis; keep for the record only.
