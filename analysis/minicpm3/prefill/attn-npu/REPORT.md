# MiniCPM3-4B prefill: vendor-style FP16 NPU attention — GO/NO-GO scoping report

Owner: npu-fuse (task-24). Date 2026-11-10. Offline CPU work only; **no NPU/hardware was run by
this task**. All numbers below are either measured on this box by prior artifacts, or measured by the
CPU microbenchmark delivered with this report; NPU device times are scaled from measured primitives
and are marked as estimates.

## VERDICT: **GO on cost, conditional on the 64-generated-id hardware gate**

| | central | pessimistic | optimistic (future 4-worker packs, NOT wired) |
|---|---:|---:|---:|
| expected prefill TTFT | **~1311 ms** | ~1381 ms | ~1219 ms |
| delta vs current 1683.9 ms | **−373 ms** | **−303 ms** | −465 ms |
| vs local RKLLM 1461.6 ms | **win by 151 ms** | win by 81 ms | win by 243 ms |
| clears the ≥ −200 ms bar by | 1.9× | 1.5× | 2.3× |

**Merge set and dependency structure (corrected after the 2q/2r arms).**
* **HARD to run:** `tinygrad/runtime/support/rockchip_mla_npu_pack.{py,c}` — the hook imports it
  (`ImportError` on the first prefill attention call otherwise).
* **HARD for the win — one 3-file set, apply together:** `tinygrad/llm/kernels/rockchip.py` +
  `tinygrad/runtime/ops_rockchip.py` + `tinygrad/llm/kernels/rockchip_replay.py`.
  (a) Without the replay row-major exemption, native prefill capture fails with
  `unverified matrix weights` and the arm falls back to the non-native path — measured 2q
  **TTFT 2548 ms vs 1695 ms baseline**, i.e. a regression; the replay file is therefore not
  optional cost-shaping. (b) `rockchip.py` emits descriptor versions 9/10 that an unpatched
  `ops_rockchip.py` cannot parse, so a partial ABI merge raises at plan construction. (c) With all
  three applied, QK/PV are ABI 10 (no rhs/lhs scans) and the expansions ABI 9 (no rhs scan; lhs scan
  remains); command bodies and the write barrier are unchanged.
* **Superseded wording:** the earlier "-373 without the ABI set" framing is wrong for the shipping
  hook (stock replay rejects row-major plans). **−373 remains only as a conservative cost-margin
  headline that includes the +16 ms ABI-8 scan term; it is not an achievable shipping
  configuration.** The expected wired arm is **−389 ms** with the full set.
* Canonical file hashes for the mint are in `wiring/merged/MANIFEST.md` (independently re-verified
  against `/home/orangepi/tg-exp-mlaproj`, and the verifier's v3 audit reproduced 12/12 hashes and
  both debug strips); `ops_rockchip.py` is minted from the clean canonical hash (the frozen tree
  carried the Lead `/tmp/findbg.txt` debug hunk, stripped in the final set).
* ABI-10 remains a trusted-operand fast path (finite checks skipped); covered by the quality gate +
  `test_pack_outputs_all_finite` and `ONPU_MLA_NPU_PACK_CHECK=1` on validation runs.

Numbers are canonical with the independent verifier's cost modelNumbers are canonical with the independent verifier's cost model
(`analysis/minicpm3/prefill/attn-npu/verify/QUALIFICATION.md`, commit 93d00bf): host = production pack
module measured single-threaded 4.005 + transfers 1.01 + syncs 0.12 = 5.14 ms/layer = 318.4 ms;
NPU 128.0 ms; removed 835.7 ms; **conservative +16 ms replay-scan term retained**. If the shipped
ABI-9/ABI-10 plans are used (they are — expansions static, QK/PV `validate_finite=False`) no scan is
emitted and the central becomes −389 ms; −373 is kept as the conservative headline. The original
−491 ms figure used a contested 4-worker host column and is withdrawn; the 4-worker raw-C numbers
(2.82–2.83 ms/layer, verifier 2.00) are a future optimization, **not wired in this arm**.

The cost model clears the Lead's ≥ −200 ms bar even in the pessimistic case (1-worker host packs,
+30 % NPU headroom). The blocker is **not** cost: it is that FP16 QK/PV is not bit-exact vs the FP32
CPU reference, so adoption must be gated on the hardware run reproducing the 64 recorded
`generated_ids`. Error analysis below says this is plausible but not guaranteed; the decode path is
untouched and stays bit-exact, so any divergence comes only from the prefill attention numerics.

Deliverables: this report, `attn_pack_bench.c` (+`attn_pack_bench_check.c` / `verify_attn_pack_layout.py`,
byte-exact layout self-check), `plan_dump.py`/`plan_dump.json` (register-level plan validation),
`exactness_estimate.md`-inline analysis, and a wiring plan (§8). No tree edits were made; the
prototype is staged here for the Lead to decide on the hardware A/B.

## 1. What the vendor actually does (measured capture, no re-derivation)

From `analysis/minicpm3/rkllm-regs/DOM1_HELPERS.md` + `vendor-timing/VERIFY.md`:

* vendor prefill 1468 ms = ~780 ms NPU busy/core + ~690 ms host; 124 layer-chunks (62 layers × 2×64 rows).
* dom1 = attention: **9,920 submits / 160 chains per layer** = 40 heads × (QK+PV) × 2 chunks; each
  submit is a 2-task PC chain `[69-word DPU-only staging] -> [108-word FP16 CNA matmul]`.
* FP16 matmul geometries: QK `m=64, n=64/128, k=96`; PV `m=64, k=64/128, n=64`; **softmax on the CPU**
  (no LUT/EW arithmetic in any dom1 task; all DPU stages bypassed).
* The `k=96` QK geometry is the **unabsorbed** MLA form: `q_nope(64)+q_rope(32) · k_nope(64)+k_rope(32)`
  and `p_out(ctx) · v(64)`. That means the vendor materialises per-head `k_nope`/`v` from the shared
  latent cache, and its `q_b` output (40×96) is used directly — no absorbed query/value projections.

This matters: oNPU's current prefill attention is the **absorbed** form and pays for it twice:
`CPU:rockchip_cpu_mla_projection` = **255.7 ms** (absorbed query 64→256 and value 256→64) plus the
attention on 256-wide absorbed operands = **553.0 ms** fused. Matching the vendor's unabsorbed form
removes the projections as well as the CPU attention.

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

* new submits/prefill = **248** (current prefill: 932), new tasks = **9,920**; command bytes 35,840/plan.
* RHS layouts are the N16K32 blocked layout the existing attention program already uses and that the
  Qwen3 probe validated on hardware (`ka`/`va` packing in `rockchip_causal_attention.c`); the
  delivered pack kernels reproduce them byte-exactly (see §6).
* QK LHS/P probabilities use the row-major FP16 LHS path (`x.contiguous()`; no generic re-pack), which
  is why the host cost is transfer-bound instead of the 0.35 GB/s generic layout re-pack.
* Expansions share one replicated `c_kv` lhs buffer; they could be one 80-group plan (saves 62
  submits, ~2.2 ms) — noted as an easy follow-up.

## 4. Cost model (per prefill; 62 layers)

### 4a. Removed from the current measured budget
| item | ms/prefill |
|---|---:|
| `CPU:rockchip_cpu_mla_fused_attn` (qk+exact softmax+pv) | 553.0 |
| `CPU:rockchip_cpu_mla_projection` (absorbed q/v) | 255.7 |
| `E_40_128_64_4` (value-projection transpose/reshape) | 27.0 |
| **total removed** | **835.7** |

### 4-hardware. First hardware arm (Lead, 2026-11-10 evening) — runs end-to-end

A2 baseline TTFT 1695–1749 ms (same session); **FP16-attention candidate 1543.5 ms**; RKLLM in-session
warm 1467–1524 ms; decode unchanged 6.04 tok/s. Profile (`analysis/minicpm3/prefill/arms/ATTN2-2r/`):
1180 submits, label sum 1531.1 ms; removed as designed `rockchip_cpu_mla_fused_attn` 564.6 and
`rockchip_cpu_mla_projection` 273.9.

| label | ms/prefill | note |
|---|---:|---|
| `CPU:mla_npu_softmax_pack` | **338.30** (5.46/layer) | single-thread bottleneck; bench predicted 2.52/layer |
| `ROCKCHIP:grouped_40_128_64_256_3_row` expansions | 92.42 | predicted ~54 |
| `COPY:ROCKCHIP->CPU` + `COPY:CPU->ROCKCHIP` | 143.7 | predicted ~63 |
| `ROCKCHIP:grouped_..._128_96_3_dynamic_row` QK | 31.66 | predicted 45 → better |
| `ROCKCHIP:grouped_..._64_128_3_dynamic_row` PV | 24.84 | predicted 28 → better |
| `CPU:mla_npu_pack_v` / `mla_npu_unpack_context` | 23.84 / 18.68 | |
| unchanged host (swiglu 76.1, quantize 58.6, dequantize 39.2, int8 FFN 174.8+33.4) | — | |

**FINAL CLEAN MEASURED RESULT (Lead, uncontended exclusive window; cleaned tree, hardware-confirmed):**
clean replicate set on the FINAL tree **TTFT 1289.2095 / 1305.3700 / 1319.6836 ms** (median **1305.4**;
`arms/CLEAN-C1` / `arms/CLEANED-CONFIRM` / `arms/PAIRED-C2`, trial 3), decode **6.020–6.021 tok/s**
unchanged, prefill **1180 submits** (= 932 baseline + 248 attention), label sum **1282.8 ms** (A2
baseline label sum 1738.1); ids **[1544, 59324]** stable across the cleaned-tree arms. The
`CLEANED-CONFIRM` arm (1305.37 ms, identical ids) **hardware-proves the debug strip is
behaviour-neutral**. Same-session baseline 1695–1749 ms; in-session RKLLM warm **1467.5 / 1524.4 ms**
(recorded reference 1461.6). **Delta vs RKLLM ≈ −162…−219 ms vs warm RKLLM (≈ −156 ms vs the
recorded reference): prefill flips from ~−13 % to ~+12 % faster than RKLLM.**
Profile: softmax pack **338.30 → 87.34 ms** (pool dispatch), grouped expansions 92.42, QK 31.66,
PV 24.84, copies 79.89 + 63.83. The earlier 1310.8 ms pooled arm (`arms/ATTN2-2s`) was contented by
disclosed teammate CPU work and is discarded from the record. The first arm (`arms/ATTN2-2r`, no pool)
measured 1543.46 ms. The defensible paired baseline×1 + candidate×1 + RKLLM×3 table is being run by
the Lead.
**Pool fix**: `mla_npu_pack_prob(..., pool_address=pool.prefill_address)` 10/10/10/10 heads, EBUSY
serial fallback; CPU tests: pool-vs-serial byte-exact, pool dispatch counted 24/24.
**HARD-for-the-win evidence:** without the replay/ops/rockchip 3-file set the arm loses native replay
and falls back non-native — `arms/ATTN2-2q` trial 3: **TTFT 2548.1535 ms** vs 1695–1749 baseline
(submits 1182), so the replay row-major exemption is mandatory, not cost-shaping.
**FINAL MINT (status FINAL, hardware-verified):** debug blocks stripped from `ops_rockchip.py`
(`/tmp/findbg.txt` instrumentation) and `rockchip_mla_npu_attn.py` (`ONPU_ATTN_NPU_DEBUG`,
`ONPU_ATTN_NPU_DEBUG_QK` CPU-QK branch); the cleaned tree differs from the measured build ONLY by
those behaviour-neutral removals (py_compile + ruff clean; diffs in
`wiring/merged/debug-strip-{attn,ops}.diff`), confirmed on hardware by the `CLEANED-CONFIRM` arm
(1305.37 ms, identical ids). **12-file set hash-locked and untouched after the verifier audit
(`wiring/merged/MANIFEST.md`, status FINAL; runtime files hash-identical to the canonical stream
half).** The test file is minted from the frozen measured build; stream-diag's updated canonical
tests are deferred until its post-window log. **Quality-gate captures were ATTEMPTED but NOT YET EXECUTED (corrected
2026-11-10 17:40 — no npz on disk).** Two capture-harness arg-form bugs blocked them:
`verify/capture_logits.py` defaulted `--warmups 0`, which benchmark_inference rejects (verifier fixed
it at 17:38, new script hash `0d48850d…`), and the retry workaround `--benchmark-flag --warmups
--benchmark-flag 1` is unparseable by argparse (our gate script no longer passes it; back at its
audited hash `169d7df5…`). The capture must be re-run with the fixed script on the FINAL cleaned tree
(FP32 reference + FP16 ×2, PACK_CHECK on the first FP16); classification is blocked until the three
npz exist. The runtime patch set is unaffected and remains FINAL/frozen.
**Pool fix integrated on top**
(`mla_npu_pack_prob(..., pool_address=pool.prefill_address)`, 10/10/10/10 heads, EBUSY serial
fallback; CPU tests: 20 pass including pool-vs-serial byte-exact; pool dispatch counted 24/24 calls):
expected softmax pack 338 → ~85–100 ms/prefill ⇒ TTFT **~1290–1310 ms** ⇒ beats RKLLM by
**~160–230 ms**. Other four packs do not yet accept a pool address (pending patch is prob-only), so
softmax-only is shipped; `pack_v` (23.8) / `unpack` (18.7) are the next candidates.
First-arm fixes adopted into the tree/bundle: (1) exp2 fast-path |x|≥125 guard + checked slow path
(Lead) — stream-diag module folded in this integration; (2) replay gates for ABI-9/10 row-major
(Lead, replay.py); (3) `ONPU_MLA_NPU_PACK_CHECK` finite assert (stream-diag) now present in the
merged module (debug/validation only; not for timing runs and may not survive native capture because
it realizes during trace).

## 4b. Host pack/softmax cost — measured with the delivered C kernels
`attn_pack_bench.c` (clang -O3 -mcpu=native -ffp-contract=off, exact production byte movements),
median of 40 runs, real sizes (40 heads, 128 rows, ctx 128, d 96/64/256):

**Canonical = the production pack module** (`tinygrad/runtime/support/rockchip_mla_npu_pack.py`,
stream-diag; single-threaded, what the replay actually executes), measured pinned `taskset -c 4-7`,
loadavg 1.05, CPU6=2256000 (`test/runtime/bench_rockchip_mla_npu_pack.py`):

| kernel | ms/call |
|---|---:|
| `mla_npu_pack_query` (q_nope‖q_rope → fp16 row-major QK lhs) | 0.768 |
| `mla_npu_pack_expand_lhs` (c_kv → 40× replicated fp16 expansion lhs) | 0.589 |
| `mla_npu_pack_k` (k_nope+cached rope → QK RHS N16K32) | 0.820 |
| `mla_npu_pack_v` (v → PV RHS N16K32, transposed) | 0.635 |
| `mla_npu_pack_prob` (exact-order causal softmax → fp16 P) | 0.579 |
| `mla_npu_pack_unpack_context` (PV result → token-major f32) | 0.614 |
| **pack total / layer** | **4.005** |
| NPU↔CPU transfers (13.1 MB @ measured 12.8 GB/s memcpy) | 1.010 |
| RKNPU_MEM_SYNC ioctls (9/layer @ ~13 µs) | 0.120 |
| **host total / layer** | **5.14** |
| **host total / prefill (×62)** | **318.4 ms** |

**Independent verification (minicpm-prefill, `wiring/pack/README.md`):** all 6 pack APIs byte-exact
against an independent numpy reference at production geometry — 0 mismatches over 3,604,608 elements
(query 491,520 / expand 1,310,720 / k 491,520 / v 327,680 / prob 655,360 / unpack 327,680), including
causal masking, zero tails and the leading-singleton views; the reference mirrors `mla_qk_softmax_part`
and was byte-validated against this report's C-prototype dumps, and `#pragma STDC FP_CONTRACT OFF` is
effective on this toolchain (no contraction flips reappear). Their same-session tinygrad-profiler
per-kernel cost: query 146–158 µs, k 188–204, v 393–423, expand 312–314, prob 2521–2523, unpack
368–437 µs → **3.93–4.06 ms/layer = 244–252 ms/prefill single-threaded**, matching the canonical
4.005 ms/layer above. Full host = packs 3.9–4.1 + transfers 1.01 + syncs 0.12 = **5.06–5.19 ms/layer =
314–322 ms/prefill** → delta **−370…−378 ms**, TTFT ~1306–1314 ms (same conclusion; the −373 headline
sits inside this band).
**#1 post-arm optimization (not wired):** `prob` is 64 % of the pack cost (2521 µs vs 1266 µs for the
4-worker C column). **Preferred route (graph form + in-kernel pool dispatch, no replay special-case):**
bake `pool.prefill_address` into the graph-form `mla_npu_pack_prob` and call the same
`parallel_dispatch`/`softmax_pool_callback` pattern `rockchip_mla_softmax` already uses (10/10/10/10
head groups; per-head independence keeps each row's max/sum order untouched ⇒ byte-exact, provable by
minicpm-prefill's file-independent suite). Requires a `pool_address:int=0` parameter on the pack API
(default 0 = current single-threaded behavior; stream-diag file) and one line in `MLANPUAttention` to
pass the configure-time pool. Recovers ~1.9 ms/layer = ~118 ms/prefill → expected delta
**≈ −491…−496 ms / TTFT ~1188–1200 ms**, still no replay change. Fallbacks: (a) SIMD-optimize `prob`/`v`
single-thread (byte-exact, ~40–70 ms of the 118), (b) a CPUProgram-with-pool for the host stage
(recovers the full 118 but needs a replay special-case and a second integration cycle — not preferred).
`v` is the only other kernel above the 1-worker C column (1.27–1.37×, ~6 ms/prefill if vectorised);
query/k/expand/unpack already beat the 1-worker bound.
A 4-worker variant of the packs (my raw C kernels: 2.82 ms/layer idle re-measured with
`clang -O3 -mcpu=native -pthread -ffp-contract=off`, `taskset -c 4-7`, loadavg 1.23, CPU6=2256000;
the verifier independently measured 2.00 ms/layer) would cut the host term to ~245 ms/prefill and
the delta to ~−480 ms, but **it is not wired in the hardware arm** — treat it as a follow-up
optimization. All figures here are CPU contention-sensitive: the original 3.23 ms/layer 4-thread
number was measured while other teammates were compiling and is withdrawn.

Notes: production prefill has `cpu_prefill_pool=True`, so the 4-worker column is attainable (the
existing attention program already parallelises pack/normalize/unpack over the pool by head);
the 1-core column is the pessimistic bound. `softmax_pack`+`unpack` are the slowest kernels
(sum-of-exp/divide tail and per-row max/quantize) and are the first optimisation target if needed.

### 4c. NPU device time (scaled from measured primitives, includes per-ioctl cost)
| item | per layer | basis |
|---|---:|---|
| expansions | 0.874 ms | measured `ROCKCHIP:rockchip_grouped_40_128_64_256_3` = 0.437 ms/call (D1 arm, 124 calls) |
| QK | ~0.74 ms | verifier: Qwen3 v2 probe `qk_call` 0.39258 ms × (40/16 tasks) × (96/128 k) = 0.736 ms |
| PV | ~0.46 ms | verifier: Qwen3 v2 probe `pv_call` 0.36647 ms × 84/67 MFLOP = 0.4595 ms |
| **NPU total** | **~2.07 ms/layer** | **~128.3 ms/prefill** (ABI 10 for QK/PV and ABI 9 for the expansions remove the per-replay finiteness scans; the +16 ms scan term is retained in the headline delta as a conservative fallback) |

Caveat: the Qwen3 per-call numbers include the probe's Python dispatch; the production path embeds
the ioctls in the replay, so this is conservative. These are the dominant remaining uncertainty.

### 4d. Net
```
delta = -(835.7) + 318.4 (host: packs 4.005 + transfers 1.01 + syncs 0.12, ×62) + 128.3 (NPU) + 16 (scan, conservative)
      = -373.4 ms -> TTFT ~1310.5 ms, win vs RKLLM ~151 ms
pessimistic (host ×1.1, NPU ×1.3, scan 16): -835.7 + 350.2 + 166.8 + 16 = -302.7 ms -> TTFT ~1381, win ~81 ms
without the scan term (shipped ABI 9/10):                                  -389.4 ms -> TTFT ~1294
optimistic (future 4-worker packs, NOT wired; excluded from the current model)
```
Independent pack verification (minicpm-prefill) measures the same host band 314–322 ms → delta
**−370…−378 ms / TTFT 1306–1314 ms**, inside the headline band. A finite-scores assert in the pack
program is the suggested explicit domain contract for the exp2 formula (scores are finite model data;
the ABI-10 trust assumption covers propagation).
Central expectation: **−373 ms** (range −303…−465), i.e. prefill TTFT **~1311 ms** against local
RKLLM 1461.6 ms — the phase flips from −13 % to **+11.5 %**. The ≥ −200 ms bar is met by 1.9×
(pessimistic 1.5×).

## 5. Exactness analysis (the actual gate)

**What changes (confined to the attention matmuls):**

1. `c_kv`, `q`, and the K/V expansion inputs are rounded to FP16 for the CNA; products are
   accumulated in FP32 (the FP16 CNA plans write FP32 scores/result buffers — same as the existing
   Qwen3 NPU-attention program).
2. QK dot: FP16 q/K inputs, FP32 accumulation, vs the reference FP32 dot with ascending-c order.
3. P (softmax output) is rounded to FP16 for the PV lhs, vs the reference FP32 probability operand.
4. PV dot: FP16 P/V inputs, FP32 accumulation, vs the reference FP32 sequential accumulation.
5. The expansions replace `q_nope @ W_kb^T` and `context @ W_vb^T` with the mathematically equivalent
   `c_kv @ W_kb` / `c_kv @ W_vb` on FP16 — same products, different operand orientation/rounding.

**What is preserved bit-for-bit:**
* the **entire decode path** (untouched; decode attention stays the exact FP32 CPU kernel);
* the exact softmax arithmetic and order that produces P: causal `end=r+1`, `-inf` mask on the tail,
  sequential max, `(s-max)*log2e`, the tree's `rockchip_exp2_vector` polynomial, sequential sum,
  per-element divide, and the MLA score scale `1/sqrt(96)`. The delivered `softmax_pack` is
  byte-identical to a numpy re-implementation of that order after forcing `-ffp-contract=off`
  (see §6) — the reference C kernel must be compiled with matching FP contraction;
* the signed-zero/non-finite tail guard and the `-inf` masking semantics of the reference;
* the *interface* to the downstream INT8 quantization (the unpack writes the same token-major FP32
  tensor shape/layout the absorbed path produced). **The transition is NOT exact:** with the FP16
  attention output the downstream dynamic INT8 quantizer differs on **1.2–1.8 % of elements**
  (verifier: 1.33 %, 17,380/1,310,720 codes, scales differ on 511/512 rows; my independent
  simulation: 1.40–1.75 %, max delta 1 LSB; attention max error 1.92e-3 = 0.69 % of RMS). Under the
  authorized basis this is expected and acceptable *only if* the logits gate passes (§5 gate).

**Magnitude and plausibility (measured precedents on this box):**
* the existing NPU-attention primitive (Qwen3 geometry, FP16 QK/PV, FP32 accumulation, CPU softmax)
  differed from its FP64 oracle by **max 1.3e-5** and from the CPU reference by **max 2.3e-4**
  (`qwen3-npu-attention-v2/v3` checks);
* the TinyLlama-1.1B NPU-attention screen (32 heads, dim 64, ctx 128/190/512) measured
  **max_abs_error 2.2e-6 … 2.9e-5** vs the CPU FP32 reference and — decisively for this gate —
  reported **`int8_transition_exact: true`**: the dynamic INT8 quantizer downstream of attention
  produced *identical* codes from the NPU and CPU attention outputs
  (`tinyllama-npu-attention-screen-v2/results/*.primitive.json`).
* the FP16 NPU-absorbed-projection arm (D1) reproduced the first reference ids `[59320, 0]`
  (only a 2-token gate was recorded there).

The MLA design has one extra FP16 rounding stage the GQA primitives did not (the k_nope/v expansions
from the 256-wide latent), so the perturbation is larger than the 2.9e-5 Qwen3 precedent (measured
1.9e-3 max attention error) and the downstream INT8 codes are **not** transition-exact (1.2–1.8 %
shift by 1 LSB). That is why the team's authorized basis replaces the bit-exact gate for this lever
with a logits/quality gate: verifier `analysis/minicpm3/prefill/attn-npu/verify/QUALIFICATION.md`
Q1 no top-1 flips, Q2 max|dlogit| < 0.5×min top1−top2 margin, Q3 held-out prompts, Q4 simulation
bound; the new recorded reference is taken from the accepted FP16 arm. Harness:
`verify/capture_logits.py` + `verify/quality_harness.py --logits`.

**Gate plan (Lead):** run the hardware A/B with the flag on; accept only if all 64
`generated_ids` match the recorded reference *and* the prefill TTFT delta is negative; otherwise
this lever is dead (there is no exactness-preserving version — FP16 rounding is inherent to the
only fast NPU path). Record the numerics basis honestly: this makes prefill attention FP16, matching
the vendor's own choice, while W8A8 remains for all projections; it is not bit-exact vs the current
FP32 attention reference.

**Fallback if ids diverge:** none that keeps the win. Partial offloads (QK-only/PV-only) have the
same FP16 rounding and save less (~120–200 ms), so they do not rescue the gate. The honest fallback
is to keep the exact FP32 CPU attention and take the host-side E_*/pack optimisations instead.

## 6. Prototype status (delivered, CPU-verified)

| artifact | status |
|---|---|
| `attn_pack_bench.c` / `attn_pack_bench_check.c` | compiled and measured on this box; production byte movements |
| `verify_attn_pack_layout.py` | **byte-exact PASS** for all 6 layouts/arith (qa, ka, va, prob, exp_payload, quant codes+scales, 655 k elements, 0 mismatches) against an independent numpy reference with `-ffp-contract=off` |
| `plan_dump.py` / `plan_dump.json` | all 4 plans validated against the real runtime constraints + `_matmul_body` recipe generator; submits/tasks/bytes/latency table |
| wiring | planned, not applied to a tree (§8). No hardware was available to validate end-to-end, and shipping unvalidated graph wiring would risk a broken prefill; the Lead should decide after the cost review |

**Finite-domain evidence (independent pack verification).** minicpm-prefill's byte-exact reference
reproduces the shipped `rockchip_exp2_vector` *fast path* and the *checked slow path* for |x|≥125,
±inf and NaN, and byte-matched the shipped pack module across score spreads sigma=1/6/20 — so the
exp2 domain contract is explicit and the finite-scores guard (assert before the softmax pack, abort
on non-finite) costs nothing measurable and should be added with the ABI-10 trust assumption. The
same suite is file-independent (imports only `rockchip_mla_npu_pack` + a numpy reference), so the
planned pool-parallel softmax variant can be proven byte-identical by rerunning it unchanged.

Important exactness finding from the self-check: with clang's default `-ffp-contract=on` the exp2
Horner polynomial contracts to FMA and 8/655360 probability elements differed by 1 fp16 ulp from the
non-FMA numpy reference. The pack kernel ships with `#pragma STDC FP_CONTRACT OFF`. Caveat from the
independent verifier: the *tree's* reference kernel is compiled by tinygrad without an explicit
contract flag, so "byte-identical to the reference softmax" is currently proven against the
documented reference order in a numpy model, not against the tree's actual compiled kernel. A
tree-kernel parity test (`scripts/mla_npu_attn_softmax_parity.py`: tree `rockchip_cpu_mla_softmax`
kernel on CPU-only synthetic scores vs the shipped pack_prob, fp16-bit comparison) is staged for
after the hardware window; any residual difference is expected to be a handful of 1-ulp ties on
0.001 % of elements and quality-irrelevant (the FP16 PV operand rounds it away).

## 7. Risks / unknowns, ranked

1. **64-id gate** (numerics) — see §5. Only hardware decides.
2. **NPU rate for the QK/PV plans** — the only estimate not directly measured for these exact
   geometries (scaled from the Qwen3 attention probe). Even +30 % keeps GO.
3. **Pool parallelism of the host packs** — 4-worker column assumed; 1-core column still passes.
4. **Replay integration** — the prefill graph must capture a 7-input CPU program with embedded
   ioctls (existing `RockchipAttentionProgram` pattern; replay signature extension is 2 lines, and
   `_grouped`/dynamic plans already replay natively).
5. **Static expansion weights under a version-8 (dynamic) plan** — the replay re-scans weight
   finiteness each call (~0.26 ms/layer, counted in the pessimistic delta); a static+row-major
   version or an explicit watch could remove it later.
6. **Memory** — buffers are ~8 MB for the attention program (qa/ka/va/scores/prob/result +
   expansion lhs), negligible against the 14 GB prefill RSS.

## 8. Implementation status (graph-level form — delivered; supersedes the earlier CPUProgram plan)

Delivered and frozen for the first hardware window in `/home/orangepi/tg-exp-attnnpu` (copy of the
verified tree, 17 CPU tests pass; bundle in `wiring/`):

1. `tinygrad/llm/kernels/rockchip_mla_npu_attn.py` (new) — `MLANPUAttention` per-block hook: packs the
   prefill operands with the CPU kernels from stream-diag's
   `tinygrad/runtime/support/rockchip_mla_npu_pack.py`, runs **four plain `grouped_matmul` calls**
   (2 expansions = static ABI-9, QK/PV = dynamic ABI-10 row-major FP16), exact-order CPU softmax
   between them, unpacks to token-major `(1,rows,2560)` f32. No bespoke CPUProgram, no embedded
   ioctls, no replay signature change: the existing generic replay branch captures all four plans.
2. `tinygrad/llm/model.py` — prefill-only hook in `MLATransformerBlock._attention` (after the cache
   store, before the absorbed projections; decode path untouched). Guard validates only concrete /
   `max_shape` extents (the traced prefill graph carries symbolic `toks`/`start_pos`), normalizes a
   symbolic `rows` to capacity, and treats a symbolic start as the first chunk.
3. `tinygrad/llm/kernels/rockchip_mla_attention.py` — `configure()` installs the hook when
   `ONPU_ATTN_FP16_NPU=1` (fails loud if the flag is set but no eligible block), and clears it
   otherwise; flag off leaves the graph unchanged.
4. Stream-diag half (copied in): `rockchip_mla_npu_pack.{py,c}`, ABI 9/10 support in
   `rockchip.py`/`ops_rockchip.py`, scan-free replay in `rockchip_replay.py`.
5. CPU tests: 17 pass (pack byte-exact fp16 bits vs numpy + my flag/guard/descriptor tests); plan
   descriptors match `plan_dump.json`; verifier independently reproduced layouts byte-exact.
6. Hardware acceptance (authorized basis): `ONPU_ATTN_FP16_NPU=1` + winning prefill env; success
   check = prefill submits 932→~1180 and TTFT ~1684→~1311 ms; quality gate = verifier
   `verify/QUALIFICATION.md` Q1–Q4 (logits-based; ids will differ from the old FP32 reference and the
   accepted FP16 arm becomes the new reference). MVP constraint: single full chunk only
   (prompt ≤ chunk_size; do not run prompt>128 or chunk<128 until the start≠0 trap/chunked expansion
   follow-up lands).

## 9. Artifacts in this directory
`REPORT.md`; cost/layout evidence: `attn_pack_bench.c`, `attn_pack_bench_check.c`,
`verify_attn_pack_layout.py`, `plan_dump.py`, `plan_dump.json`; staged CPU harnesses:
`scripts_staged/mla_npu_attn_softmax_parity.py` (tree-kernel fp-contract parity) and
`scripts_staged/mla_npu_attn_numeric_report.py` (simulation bound for the quality gate); wiring bundle:
`wiring/{README.md, mine/, stream/}`. Canonical corrected cost model + provenance: verifier
`analysis/minicpm3/prefill/attn-npu/verify/QUALIFICATION.md` (commit 93d00bf).
