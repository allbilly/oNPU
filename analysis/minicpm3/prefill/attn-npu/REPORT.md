# MiniCPM3-4B prefill: historical FP16 NPU-attention design and cost-model report

Owner: npu-fuse (task-24). Date 2026-11-10. Offline CPU work only; **no NPU/hardware was run by
this task**. All numbers below are either measured on this box by prior artifacts, or measured by the
CPU microbenchmark delivered with this report; NPU device times are scaled from measured primitives
and are marked as estimates.

**Current status (2026-11-14): this is a historical design/cost-model report, not a current GO
decision or timing/quality qualification.** The experimental FP16-attention path later measured
**1304.3 vs 1395.7 ms** in `cohort-224828`, but emitted **4 distinct IDs/64** with a period-2 cycle.
The output defect is **UNIDENTIFIED**; the path remains default-OFF. The current quality gate and
timing verdict are in `FINAL_VALID_PAIRED_COHORT.md` and `FINAL_SPEED_VERDICT.md`. Cost-model
projections below are historical and are not counted as savings.

## Historical implementation notes (not a timing forecast)

The original TTFT savings and win-margin estimates were modelled, not measured end-to-end. They are
withdrawn and count as **zero**; no current speed or quality conclusion follows from that cost model.

The task-24 prototype depended on `tinygrad/runtime/support/rockchip_mla_npu_pack.{py,c}` and a
three-file replay/ABI set applied together: `tinygrad/llm/kernels/rockchip.py`,
`tinygrad/runtime/ops_rockchip.py`, and `tinygrad/llm/kernels/rockchip_replay.py`. Partial application
could reject row-major plans or fail descriptor parsing. The historical prototype used ABI-9/ABI-10
trusted-operand paths; its manifest records the exact frozen files and validation scope.

The current experimental FP16 path's output defect is not assigned to attention rounding: prefill
logits and the captured attention pool/cache match in the scoped probes, while the generated arm
diverges after prefill. The generation-path cause remains **UNIDENTIFIED**; see
`../CACHE_IDENTICAL_CONTRADICTION.md` and `../ROUND21_PROBE_FAILURES_AND_LESSON.md`.

Original task-24 deliverables were this design report, pack/layout checks, plan-dump validation, an
inline exactness estimate, and a wiring proposal. The hardware prototype and current qualification
status are summarized below; do not treat the original proposal or cost model as a pending decision.

## 1. What the vendor actually does (measured capture, no re-derivation)

From `analysis/minicpm3/rkllm-regs/DOM1_HELPERS.md` + `vendor-timing/VERIFY.md`:

* The vendor trace covers 124 layer-chunks (62 layers × 2×64 rows). Its per-core `hw_ns` busy
  estimate and mean per-core gap-sum measurements are separate estimators; they do **not** establish
  a vendor host-phase total. See `../PREFILL_TABLE_CPU_NPU.md` for the corrected trace accounting.
* dom1 = attention: **9,920 submits / 160 chains per layer** = 40 heads × (QK+PV) × 2 chunks; each
  submit is a 2-task PC chain `[69-word DPU-only staging] -> [108-word FP16 CNA matmul]`.
* FP16 matmul geometries: QK `m=64, n=64/128, k=96`; PV `m=64, k=64/128, n=64`; **softmax on the CPU**
  (no LUT/EW arithmetic in any dom1 task; all DPU stages bypassed).
* The `k=96` QK geometry is the **unabsorbed** MLA form: `q_nope(64)+q_rope(32) · k_nope(64)+k_rope(32)`
  and `p_out(ctx) · v(64)`. That means the vendor materialises per-head `k_nope`/`v` from the shared
  latent cache, and its `q_b` output (40×96) is used directly — no absorbed query/value projections.

This is a mechanism comparison, not a current timing claim. An older oNPU profile measured the
**absorbed** form at **255.7 ms** for `CPU:rockchip_cpu_mla_projection` (absorbed query 64→256 and
value 256→64) and **553.0 ms** for fused attention on 256-wide operands. The later canonical
`F32W2-ON1` profile used by `PREFILL_TABLE_CPU_NPU.md` reports **197.492 ms** projection and
**467.581 ms** fused attention for its different run/configuration. The vendor's unabsorbed form
motivated the prototype design; these profile values do not establish a current phase winner or an
integrated saving.

## 2. Design: two grouped FP16 matmuls + exact CPU softmax, one custom CPU program per layer

Per layer (128-token prompt = one prefill chunk, capacity 128, context ≤ 512):

```
 c_kv f32 (128,256) ── replicate 40x fp16 ──> lazy payload (40,128,256)
        ├─ expand_k_nope: grouped FP16  c_kv @ W_kb   (n=64,k=256, 40 groups)  -> (40,128,64) f32
        └─ expand_v:      grouped FP16  c_kv @ W_vb   (n=64,k=256, 40 groups)  -> (40,128,64) f32
 kpack: k_nope + cached k_rope -> QK RHS fp16 (N16K32 layout)  (40,128,96)
 vpack: v (transpose)          -> PV RHS fp16 (N16K32 layout)  (40,64,128)
 qpack: q_nope f32 + q_rope f32 -> QK LHS fp16 row-major       (40,128,96)
 QK plan (dynamic row-major FP16):  q(40,128,96) @ K(40,128,96)^T -> scores (40,128,128) f32
 softmax_pack: EXACT reference order (causal end=r+1, -inf tail, sequential max, (s-max)*log2e,
               exp2 polynomial, sequential sum, divide, score scale 1/sqrt(96)) -> P fp16 (40,128,128)
 PV plan: P(40,128,128) @ V(40,128,64)   -> context (40,128,64) f32
 unpack_quant: context -> token-major (128,2560) f32 (stays in the existing attn_output INT8 path)
```

The whole sequence is one captured CPU program (same pattern as
`tinygrad/runtime/support/rockchip_attention.py` for Qwen3/TinyLlama, which already builds
`RockchipGroupedMatmul` version-7/8 plans, packs CPU operands into NPU buffers and submits with
embedded ioctls). Compared with the existing GQA program the changes are: (a) register-level model
shown in §3 instead of 3-core split of heads only, (b) asymmetric QK k=96 vs PV n=64 (the existing
class assumes one `dim` for both), (c) unabsorbed MLA operands (the expansions are now inside the
program), (d) 7 CPU inputs instead of 5 (replay signature extension, 2 lines).

## 3. Register-level validation (no NPU opened, `plan_dump.py` / `plan_dump.json`)

All four plans are emitted as version-8 (dynamic weights, row-major FP16) grouped descriptors and
validated against the same constraints `RockchipGroupedMatmul.__init__`/`prepare` and
`_matmul_body(..., row_major=True)` enforce. `_matmul_body` is the real recipe generator, so this
proves the word lists are in the qualified FP16 family (108 words, `k<=512, n<=512, m<=128`):

| plan | m | n | k | groups | version | body | tasks | submits/prefill |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| expand_k_nope | 128 | 64 | 256 | 40 | 8 | 108 words | 40 (14/13/13/core) | 62 |
| expand_v | 128 | 64 | 256 | 40 | 8 | 108 words | 40 | 62 |
| QK | 128 | 128 | 96 | 40 | 8 | 108 words | 40 | 62 |
| PV | 128 | 64 | 128 | 40 | 8 | 108 words | 40 | 62 |

* new submits/prefill = **248** (current profile submit-event counter: 932; captured/native NPU-label
  counts: 934, unresolved), new tasks = **9,920**; command bytes 35,840/plan.
* RHS layouts are the N16K32 blocked layout the existing attention program already uses and that the
  Qwen3 probe validated on hardware (`ka`/`va` packing in `rockchip_causal_attention.c`); the
  delivered pack kernels reproduce them byte-exactly (see §6).
* QK LHS/P probabilities use the row-major FP16 LHS path (`x.contiguous()`; no generic re-pack), which
  is why the host cost is transfer-bound instead of the 0.35 GB/s generic layout re-pack.
* Expansions share one replicated `c_kv` lhs buffer; they could be one 80-group plan (saves 62
  submits, ~2.2 ms) — noted as an easy follow-up.

## 4. Historical cost model (per prefill; 62 layers; projections COUNTED=0)

### 4a. Historical profile labels removed by the prototype
| item | ms/prefill |
|---|---:|
| `CPU:rockchip_cpu_mla_fused_attn` (qk+exact softmax+pv) | 553.0 |
| `CPU:rockchip_cpu_mla_projection` (absorbed q/v) | 255.7 |
| `E_40_128_64_4` (value-projection transpose/reshape) | 27.0 |
| **total removed** | **835.7** |

### 4-hardware. Historical FP16 arms (not the current cohort)

The task-24 prototype was exercised in older hardware windows. Its measured TTFTs and profile labels
are not paired to the current `cohort-224828` comparison and do not establish the current timing
margin or output cause. The current experimental result is **1304.3 vs 1395.7 ms** in
`cohort-224828`; it emits **4 distinct IDs/64** with a period-2 cycle, remains default-OFF, and has
an **UNIDENTIFIED** output defect. Use `FINAL_VALID_PAIRED_COHORT.md` for that cohort and
`wiring/merged/MANIFEST.md` for the frozen prototype's file provenance.

### 4b. Historical host-pack component measurements (not an end-to-end budget)

The task-24 C benchmark used production byte movements, clang `-O3 -mcpu=native -ffp-contract=off`,
40-run medians, and the documented 40-head/128-row geometry. The reported per-call measurements were:

| kernel | measured ms/call |
|---|---:|
| `mla_npu_pack_query` | 0.768 |
| `mla_npu_pack_expand_lhs` | 0.589 |
| `mla_npu_pack_k` | 0.820 |
| `mla_npu_pack_v` | 0.635 |
| `mla_npu_pack_prob` | 0.579 |
| `mla_npu_pack_unpack_context` | 0.614 |

The independent pack verification reported byte-exact output against its NumPy reference, with 0
mismatches over 3,604,608 elements. These are prototype-level component results; they do not establish
an integrated TTFT, a current host total, or a projected saving.

### 4c. Device-time estimate (withdrawn)

The prototype's QK/PV device-time values were scaled from another model's primitive measurements.
They were estimates, not MiniCPM3 end-to-end measurements, and are withdrawn from the current budget.

### 4d. Net disposition

No integrated timing follows from the component measurements above. The former modelled TTFT deltas
are withdrawn and **COUNTED=0**; use the measured same-window cohort in §5 instead.

## 5. Current output-quality status

The experimental FP16 path measured **1304.3 vs 1395.7 ms** in `cohort-224828`, but emitted
**4 distinct IDs/64** with a period-2 cycle. FP16-vs-exact prefill logits are top-1 identical at
128/128; the attention pool and all 62 `cache_k` tensors are bit-identical in the scoped probes.
The divergence is post-prefill and its cause is **UNIDENTIFIED**. The historical numeric error model
does not establish a cause or quality qualification. Keep the flag default-OFF and exact FP32 as the
shipped default; see `../CACHE_IDENTICAL_CONTRADICTION.md` and
`../ROUND21_PROBE_FAILURES_AND_LESSON.md`.

## 6. Prototype and implementation status

The task-24 CPU prototype, plan dump, and wiring bundle are historical implementation artifacts.
The FP16 path was later exercised on hardware, but its current output is unqualified and its
generated-arm cause remains unknown. `wiring/merged/MANIFEST.md` owns the frozen prototype's file
provenance; do not treat the original CPU checks or cost model as hardware quality approval.

## 7. Current risks and gates

1. The generated FP16 arm's hook selection/fallback path has not been captured; the default-off
   trace implementation still requires a hardware capture.
2. The output divergence cause is **UNIDENTIFIED**; retain FP16 default-OFF pending evidence and
   independent review.
3. The shipped exact-FP32 build remains behind by **+64.7…+183.7 ms** across five strict-clock
   cohorts; the integrated effect of the five candidate levers is unmeasured.
4. Hardware work requires the manual root clock preflight and an exclusive hardware window.

## 8. Historical implementation summary

The experimental design used a prefill-only hook, CPU packing/softmax, and four grouped matmul
calls; it was guarded by `ONPU_ATTN_FP16_NPU=1`, which remains default-OFF. The frozen implementation
details and file hashes are in `wiring/merged/MANIFEST.md`. This design summary is not evidence that
the divergent generated arm executes the same path as the direct probes.

## 9. Artifacts in this directory
`REPORT.md`; cost/layout evidence: `attn_pack_bench.c`, `attn_pack_bench_check.c`,
`verify_attn_pack_layout.py`, `plan_dump.py`, `plan_dump.json`; staged CPU harnesses:
`scripts_staged/mla_npu_attn_softmax_parity.py` (tree-kernel fp-contract parity) and
`scripts_staged/mla_npu_attn_numeric_report.py` (simulation bound for the quality gate); wiring bundle:
`wiring/{README.md, mine/, stream/}`. The verifier qualification is historical scoped evidence, not
a current output-quality verdict; current status is in `../FINAL_VALID_PAIRED_COHORT.md`.
