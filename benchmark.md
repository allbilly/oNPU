# Model Performance Benchmark

## Regression remeasurement — November 10, 2026

Every current claim in this file was re-run after the session-3 changes; all
reproduced within tolerance and the ChatGLM/MiniCPM3 wins/parity hold:

| model | metric | recorded | remeasured | verdict |
|---|---|---|---|---|
| ChatGLM3-6B | oNPU decode | 5.1212 tok/s | **5.1207 / 5.1206** | no regression |
| ChatGLM3-6B | paired ratio | 1.0115 | **1.0159** | win holds |
| MiniCPM3-4B | oNPU decode | 5.7024 tok/s | **5.8484 / 5.8383** | no regression |
| MiniCPM3-4B | paired ratio | 0.9979 | **1.0093** | parity holds (within noise) |
| LFM2.5-VL 450M | decode / TTFT | 67.59 tok/s / 70.13 ms | **68.26 / 70.5** | no regression |

One breakage was found and fixed: the recorded LFM production recipe pointed its
`PYTHONPATH` at the main `/home/orangepi/tinygrad` tree, whose
`benchmark_inference.py` is newer than its committed `rockchip.py`
(`TypeError: configure() got an unexpected keyword argument
'decode_tile_columns'`). The same recipe now runs against the consistent
benchmark tree (`scripts/run_lfm_prod_benchmark_tree.sh`) and reproduces the
numbers. Root fix: merge the prepared main-tree branch
`codex/decode-parity-20261110`. The other 21 tracked models have no touched code
path (all session levers default-OFF; the oNPU app was not changed); four
architectures (Gemma2, InternLM2, MiniCPM4, RWKV7) were smoke-tested
successfully on the current benchmark tree. Full report:
[analysis/regress-20261110/REPORT.md](analysis/regress-20261110/REPORT.md).

## READ THIS FIRST — the comparison is cross-scheme, and the MiniCPM3 prefill result has two arms — November 14, 2026 (latest; supersedes any claim that does not name its model, phase, attention path and cohort)

Two corrections landed after the sections below were written. Read them before quoting any row in
this file.

### Published-table portfolio status — November 14 update

The **18/21** figure in the November 4 table below means the selected oNPU medians were ahead of
the published RKLLM rates in both prefill and decode. It is a dated result, not the current
portfolio count. Since then, exact-128-token retimes changed two rows:

| Model | Current oNPU TTFT / decode | Versus published RKLLM |
|---|---:|---|
| Qwen2 0.5B | 151.301 ms / 43.6088 tok/s | **0.964× prefill (LOSE) / 1.049× decode (WIN)** |
| Qwen2.5 1.5B | 366.766 ms TTFT / 17.8547 tok/s | **1.031× TTFT (prefill proxy) / 1.070× decode; both favorable (timing only)** |

These are timing-only comparisons against the published table, not paired local RKLLM runs; neither
has independent output-quality sign-off. The current scoreboard has exact-protocol measurements for
five official models and retains November 4 values for sixteen. It does not establish a current
portfolio-wide win count. The later LFM, ChatGLM3 and MiniCPM3 results are build- and cohort-specific
as detailed in §A; in particular, MiniCPM3's experimental both-phase timing lead requires the
withheld default-off FP16 path. See the [current scoreboard](analysis/scoreboard-20261113/SCOREBOARD.md) for
the complete row-by-row status.

### A. The two MiniCPM3 prefill arms are from different cohorts — never mix them

The prefill numbers in this file were measured in **two thermal windows ~30 h apart**
(soak-v5 2026-11-11 16:47, cohort-224828 2026-11-12 22:48), and the rival median moved
between them: **1427.3 ms** (soak-v5) → **1403.0 ms** (soak-v6) → **1395.7 ms** pooled
(cohort-224828). The separate soak-v5 → soak-v6 drift is **−24.3 ms** over a **7.3 h** gap;
that is a *different* pair of windows and must not be quoted as the same number. A cell that
puts an oNPU median from one window against an RKLLM median from the other is **not a
comparison** (this file's own rule: "a rival figure from a different cohort is not a
comparison"). The only admissible rows are these three:

| cohort (tree, attention path) | oNPU | RKLLM | same window | verdict |
|---|---:|---:|---|---|
| **soak-v5** (`tg-exp-h5`, **exact FP32, shipped**) | **1477.5 ms** | 1427.3 ms | ✅ paired ABBA | **LOSE +54.7 ms, sign 0/7, p=0.0156** |
| **soak-v6** (same build + batched pack) | **1466.1 ms** | 1403.0 ms | ✅ paired ABBA | **INCONCLUSIVE (+55.8, sign 2/7, p=0.453); on its 5 normal-mode pairs LOSE +59.7 ms, sign 0/5** |
| **cohort-224828** (`tg-exp-attnnpu`, `ONPU_ATTN_FP16_NPU=1`) | **1304.3 ms** | **1395.7 ms** | ✅ single window, two comparator passes | **WIN 1.0701× (+91.4 ms)** |

**All rows are measured; they differ in build and attention path.** On the shipped exact-FP32
build the current answer is **LOSE on soak-v5** (+54.7 ms, sign 0/7); soak-v6 is formally
**INCONCLUSIVE** (+55.8, sign 2/7, p=0.453) because the rival flipped modes, and is 0/5 on its
five normal-mode pairs. The strict-bucket spread is **+64.7…+183.7 ms** across five cohorts. On
the default-OFF `ONPU_ATTN_FP16_NPU=1` build the
clock says **1.0701× faster** — `cohort-224828`, 1304.3 vs 1395.7 ms, sd 1.5, both arms
NPU-pinned 1 GHz, two comparator medians 5.4 ms apart (5.455 exact) — but that build's output diverges
(4 distinct ids/64) for an **unidentified** reason and is withheld. The exact-FP32 rows above
are a **separate** measurement of the shipped build, not a rebuttal of the clock win.
Decode wins in the same cohort (6.160 vs 5.923 tok/s = 1.0400×).

**Current claims, one row per build and cohort:**

| Model (128 in / 64 out / ctx 512; **oNPU Q8_0 GGUF vs rival w8a8**) | Cohort | Local RKLLM | Local oNPU | same-cohort verdict |
|---|---|---|---|---|
| LFM2.5-VL 450M | clean local, Nov-6 | 103.70 ms / 54.58 tok/s | 70.13 ms / 67.59 tok/s | **WIN both**: 1.479× prefill / 1.238× decode; 1.087× decode vs published 62.16 tok/s. **Auditable** (rival self-converted, receipt on disk) |
| ChatGLM3-6B | soak-v18 | 1352.1 ms prefill / 5.0630 tok/s | 1123.5 ms / 5.1212 tok/s | **WIN both**: 1.203× prefill / paired median 1.0115 decode (pairs 1.0109–1.0129); 64/64 ids match our recorded reference; rival emits no ids |
| MiniCPM3-4B, shipped exact FP32 — decode | soak-minicpm3-hb-v1 | 5.8260 tok/s | 6.0195 tok/s | **WIN**: paired median 1.0389 (pairs 1.0191–1.0686; ratio of medians 1.0332); ids match our recorded reference |
| MiniCPM3-4B, shipped exact FP32 — prefill | soak-v5 / soak-v6 | 1427.3 / 1403.0 ms | 1477.5 / 1466.1 ms | **LOSE on soak-v5** (+54.7, sign 0/7); **soak-v6 formal INCONCLUSIVE** (+55.8, sign 2/7), 0/5 on its five normal-mode pairs; strict-bucket spread +64.7…+183.7 ms |
| MiniCPM3-4B, `ONPU_ATTN_FP16_NPU=1` (default OFF, withheld) | cohort-224828 | 1395.7 ms / 5.923 tok/s | 1304.3 ms / 6.160 tok/s | **WIN both on the clock**: 1.0701× / 1.0400×. **Not shippable**: 4 distinct ids/64, post-prefill divergence cause UNIDENTIFIED |

⇒ **The blanket sentence "all three models win both phases" is not valid.** Each row above has
its own build and cohort qualification: LFM wins both and is the only *auditable* row;
ChatGLM3 wins both same-window; MiniCPM3's shipped exact-FP32 build wins decode but loses
prefill, and its prefill win exists only on the withheld fp16 build. What differs between rows
is evidence grade and build gate, not one shared verdict.

### B. The prefill win is real and gated; the build that produces it is unshippable until the divergence is explained

`cohort-224828`'s five measured trials emit **4 distinct ids / 64**:

```
[1544, 59324, 73440, 73440, 1217, 73440, 73440, 1217, …]   (short cycle)
```

whereas the recorded reference stream (`analysis/minicpm3/recorded_reference.json`) is
`[59320, 0, 1345, 28191, 1377, 1358, 2017, …]` — **22 distinct / 64** — and the exact-FP32 arm
(`soak6-*/p1-onpu`) reproduces that reference exactly. The lever was rejected on 2026-11-10,
but that **certification is SUPERSEDED**: the 2026-11-12 measurements put the lever's
**prefill** logits at **max │Δ│ 0.0064 vs the exact build (top-1 128/128)** and the attention pool and
`cache_k` **bit-identical**, so the divergence is **post-prefill and its cause is UNIDENTIFIED**.
The lever is therefore **withheld (post-prefill output divergence, cause UNIDENTIFIED)**, not a
proven precision limit (evidence:
`analysis/minicpm3/prefill/THREE_WAY_LOGITS.md`, `POOL_REFUTED_DIVERGENCE_IS_POST_PREFILL.md`,
`CACHE_IDENTICAL_CONTRADICTION.md`, `ROUND21_PROBE_FAILURES_AND_LESSON.md`).
**So the honest summary is: decode won outright; prefill won on the clock and lost on
the model.** Every clean strict-bucket **exact-build** cohort loses prefill, and the true spread is
**+64.7 to +183.7 ms** (ratios 0.8884–0.9559) across the five such cohorts in
`analysis/minicpm3/prefill/FINAL_SPEED_VERDICT.md`.
The only cohort where oNPU is ahead is the fp16 lever's. On soak-v6's five normal-mode pairs the
deficit is **+59.7 ms** after the batched-pack lever took the exact baseline to 1466.1 ms; across
the five strict-bucket cohorts the paired spread is **+64.7…+183.7 ms**.

### C. Weights are not like-for-like by scheme — only LFM is auditable

`~/rkllm/benchmark.md` RK3588 section: **all 21 LLM rows are `w8a8`** (zero exceptions,
`optimization_level=0`). Our oNPU side runs a **Q8_0 GGUF from a third-party republisher for every
model** (`analysis/minicpm3/prefill/BENCHMARK_MODEL_INVENTORY.md`, committed `d74a725`). Both are
"8-bit weights", but the schemes differ in **five** dimensions:

| dimension | oNPU | RKLLM |
|---|---|---|
| container | **GGUF Q8_0** | **`.rkllm`** |
| weight quantisation | block-wise **Q8_0 on disk (~8.5 bits/w)**; **runtime re-packed int8 + one fp32 row scale = 8.008 bits/w** | per-channel, **8 bits** |
| activations | **per-token INT8, applied at runtime** | **8-bit, converter-baked** |
| calibration | **none** (runtime per-token max) | converter `normal` algorithm |
| attention datapath | **exact FP32 CPU** (or fp16 NPU with the lever) | **FP16 CNA on the NPU** |
| source checkpoint | a **GGUF republisher's repack** | the converter's input |

**We hold a w8a8 rival artifact for only 3 of 21 models**, and only **LFM** is fully auditable
(self-converted by us from the official `LiquidAI` GGUF, toolkit 1.3.1, recorded receipt). ChatGLM3 and
MiniCPM3 are **downloaded from third parties with no or unknown provenance**. The other 18 rows have
**no artifact at all**, so no w8a8-vs-w8a8 claim is possible for them.

⇒ **Only the LFM2.5-VL row is *auditable*** (we built its rival ourselves, so its provenance is
checkable). LFM and ChatGLM3 are real same-window wins **for these specific artifacts**; MiniCPM3's
decode win is likewise same-cohort, while its prefill win is build-gated and withheld. What differs
is evidence grade and build gate, not the timing result. None of them is a w8a8-vs-w8a8 claim — do
not upgrade those rows to competitor-parity grade.

### D. What would make the rest fair, and the one lever that is already free

1. **Ingest the `.rkllm` artifact directly** (same INT8 weights + scales in both engines). This needs
   **no conversion and no new disk** — MiniCPM3's w8a8 `.rkllm` (4.51 GB) is already on this box, and
   the 3-artifact set covers exactly the 3 models we can currently claim. It also collapses the
   fairness problem to zero: same bytes, so any delta is attributable to the **engine and its host
   path**, not to a different weight artifact.
2. **No standard GGUF *runtime* w8a8 contract exists.** GGUF can *store* int8 weights (native type id
   **24**) plus per-row scales and arbitrary KV metadata, so the container is not the obstacle. What it
   has no notion of is a **per-token activation quantiser driven by converter-calibrated activation
   scales** — llama.cpp quantises activations at runtime with its own policy, so the rival's baked
   8-bit activation scales have nowhere to live in the execution path. A `GGUF→w8a8` "convert" is
   therefore not available, and inventing a new GGUF quant type would break llama.cpp/tooling
   compatibility.
3. **Conversion remains expensive for the other models:** `convert_gguf.py` rejects our Q8_0
   (`Not support GGMLQuantizationType: MOSTLY_Q8_0`) and needs an **F16/F32 GGUF intermediate**; LFM's
   QEMU build took **2 h 08 m** at 450M, a 4B model is worse, and a full 21-model audited sweep is
    **~40–60 h of box time**. **Disk is currently the binding constraint: `/` has about 12 GB free of
    233 GB (95 % used, rechecked 2026-11-14; receipt `analysis/audit-20261114/df-h-20261114.txt`)**,
    so an intermediate F16 file should not be assumed to fit; recheck free space before conversion.
4. **The one free, format-neutral claim: decode is a weight-streaming problem** (~6.0 GB of INT8
   weights per token against a 33.79 GB/s DRAM ceiling). Q8_0's **8.5 bits/w is an on-disk figure only**:
   oNPU re-packs to int8 with a 4-byte fp32 scale per row, which measures **8.008 bits/w on both
   models** (`packed_weight_bytes` 5,991,563,264 on ChatGLM3-6B and 3,992,289,280 on MiniCPM3-4B;
   the earlier 7.99/7.98 were truncated) — i.e. **equal to w8a8's 8.0, not 6 % more**, so there is
   **no** extra-bytes credit: equal traffic, and the tok/s delta is attributable to the **engine and
   host path**, with **zero conversions required**.
5. **Fixing the rival harness unblocks the quality gate.** `rkllm/rkllm.json` emits **no
   `generated_ids` at all**, so "tokens ref to rkllm" was never checkable. Recording ids in the rival
   runner is small, independent work and it is a prerequisite for every quality claim above.

**Note on the FP16 lever's future:** the 2026-11-10 rejection was certified against **our own fp32 reference**
built on an **uncalibrated Q8_0** checkpoint. RKLLM's own attention datapath **is FP16 CNA on the NPU**
by design. Once the `.rkllm` w8a8 artifact is ingested (item 1), the correct quality gate becomes
"does this model match **RKLLM's own** token stream" rather than "does it match our fp32 build" — so
the fairness work and the prefill win are **the same piece of work**, and that is the only route by
which the measured prefill speed advantage becomes legitimate. Treat this as a **hypothesis to verify**,
not a settled result.

Anything in this file that says "oNPU is faster than RKLLM" without naming the model, the phase, the
attention path and the cohort window is **superseded by this section**.

## MiniCPM3-4B prefill: FP16 attention lever measured faster on 2026-11-10 — the then-recorded rejection is SUPERSEDED (historical section)

**STATUS (2026-11-13): this section records the 2026-11-10 verdict and is retained only as the
measurement trail. Its "inherent systematic FP16-rounding" root cause is SUPERSEDED** by the
2026-11-12 measurements — fp16-vs-exact **prefill** logits max │Δ│ 0.0064 / top-1 128/128, attention
pool and 62/62 `cache_k` bit-identical, JIT=0 ids == JIT=1 ids ⇒ the divergence is **post-prefill and
its cause is UNIDENTIFIED** (`analysis/minicpm3/prefill/ROUND21_PROBE_FAILURES_AND_LESSON.md`).
The current answer is at the top of this file: **WIN 1.0701× (cohort-224828), build-gated on
`ONPU_ATTN_FP16_NPU=1`, default-OFF and not shipped.** The lever was never "cut" as useless — it is
withheld pending an explanation of its output divergence. The shipped exact-FP32 attention path is
indeed unchanged, and the bit-exact host-side work at the end of this section remains the route for
that build.

**What was measured (speed, holder only — these are not shipped numbers).** The vendor's actual
mechanism (proven by register capture: RKLLM runs MLA attention QK+PV as FP16 CNA matmuls on the
NPU with softmax on CPU) was reimplemented graph-level: two grouped FP16 expansion matmuls
(k_nope/v from the latent cache), QK (40 groups, m=128, n=128, k=96), PV (k=128, n=64) as
version-9/10 row-major FP16 grouped plans, plus the exact-order CPU softmax (pool-parallel,
byte-identical to serial) in between. On the reference prompt: TTFT **1289.2 / 1305.4 / 1319.7 ms**
(median **1305.4**) vs in-session RKLLM **1440.1 / 1462.5 / 1579.1** (median 1462.5) and the oNPU
baseline 1697.3 ms; decode unchanged 6.02 tok/s; prefill submits 932 -> 1180, label sum 1738.1 ->
1282.8 ms, softmax pack 338.3 -> 87.3 ms. The competitor-parity prompt measured TTFT 1333.2 ms.
Patch set: `analysis/minicpm3/prefill/attn-npu/wiring/merged/MANIFEST.md` (12 files, hash-locked).

**Why it is rejected — competitor parity fails on quality.** Same prompt (`r1_wikitext`, first 128
tokens of a wikitext span, 128-token greedy continuation): the FP16 build produced **4 distinct
tokens / 128, max run 123, a period-1 attractor** (`[1496, 59320, 72, 72, 72, 73440, 73440, ...]`,
decoding to `" . . .`), while local RKLLM W8A8 produced **36 distinct / 128, max run 2** and
coherent English prose on the same prompt. `r2_wikitext` reproduces the identical degenerate head
and run (prompt-independent), and the reference prompt shows the same failure mode. Both engines
start from the same tokens, so the divergence is the engine's numerical path, not the prompt.

**Root cause recorded on 2026-11-10 as "inherent systematic FP16-rounding accumulation — no
wiring/plan bug remains". That verdict is SUPERSEDED (see the top of this file): the 2026-11-12
measurements put fp16-vs-exact **prefill** logits at max │Δ│ 0.0064 / top-1 128/128 with the
attention pool and 62/62 `cache_k` bit-identical, so the divergence is **post-prefill** and its
cause is **UNIDENTIFIED**. The evidence chain below is retained as the 2026-11-10 measurement
record, not as the current explanation.** The
complete evidence chain (three independent reproductions; artifacts listed below):
- device plans/packs are correct on real data: QK `scores == qa @ deblock(ka)^T` rel 1e-7..6e-7,
  softmax pack bit-identical to the shipped order (2.44e-4 vs float32 exact), PV `ctx == prob @
  deblock(va)^T` rel 1e-7..2e-7, `ka`/`deblock(va)`/`exp_lhs` layout checks max|d|=0, expansions
  vs checkpoint-dequantized weights 1.2e-7;
- operands reaching the hook are fp16-class against the checkpoint (q_nope 2.1e-3, q_rope 4.0e-3,
  c_kv 1.0e-2, k_rope 8.0e-3, LongRoPE short factors included) — the fused-query split and padding
  hand over the intended tensors;
- explicit emulation of the chain's rounding points predicts block-0 context error **2.7e-4 rel**
  (the earlier 5.8e-3 figure was a contaminated offline reference and is withdrawn);
- flag-OFF on the patched tree is **bit-identical to the FP32 reference** on all 16 teacher-forced
  rows — tree, teacher path and determinism are clean;
- teacher-forced same-prefix gate: step-0 logit delta 2.50 vs the injected N(0,1.9e-3) envelope
  2.22 (1.13x, noise-consistent after envelope normalisation), but the multi-step drift is GREY
  (mean dNLL 2.84 nats, mean KL 2.11, d_max 13.23) — a systematic accumulation, not an iid noise
  field;
- FP32 + injected N(0,1.9e-3) free-run control keeps **64/64 reference ids** (iid noise alone does
  not cause the attractor);
- a CPU-emulated version of the same intended FP16 chain (same rounding points, no NPU plans) also
  degenerates (different trajectory), so the lossiness is in the numerical basis, not in NPU plan
  execution.

**Decision (recorded):** close/revert the FP16 attention lever; keep the exact-FP32 attention as
the shipped path (MiniCPM3 prefill then measured 1683.9/1685.1 ms; it has since improved to
**1477.5 ms**, which is **+50.2 ms (3.5 %)** behind local RKLLM in a fresh paired cohort — see the
target table above. The older "−13 %" framing used a recorded RKLLM number from a different cohort.)
The lever's measured speed win stays documented as a CUT/provable-negative, so it is not retried.
Double-fp16 (hi/lo fp16) expansion operands are the only remaining precision idea (~+54 ms NPU
prefill for the largest single rounding source, with P/v fp16 irreducible in the CNA path) and were
assessed as a low-ceiling follow-up, not pursued.

**Bit-exact prefill round 3 (2026-11-11 early): FFN residual fold lands, −43.7 ms more.**
The five-lever config was extended with the **FFN block-output residual fold** (registering the
per-K-group dequantizers of the SwiGLU-pack down route so the block residual folds into one fused
kernel, plus a row-major layout descriptor for the wide grouped split-linear route used by other
models). Same-tree interleaved A/B in one window, ids 64/64 = reference in **both** arms:
fold ON **1597.1 ms** vs fold OFF **1640.8 ms** = **−43.7 ms** (label sum −42 ms:
`rockchip_dequantize` 44.2→14.6, `E_28toks2A256029` 35.7→12.4, the new fused kernel 34.3).
Window-adjusted best config ≈ **1509 ms** (five-lever soak median 1552.6 − 43.7). Bundle:
`analysis/minicpm3/prefill/ffn-fold/` (arm JSONs + logs + README; tree `/home/orangepi/tg-exp-h1`).
Two levers were tested and closed in the same round: the **NPU MLA-projection prefill** patch
(`ONPU_MLA_NPU_PROJECTION_PREFILL`, merged and CPU-tested, `rfproj/`) measured **net-neutral**
(1568.5 vs 1565.1 control) because the grouped FP16 matmul is task-bound (40 tasks/call,
111.6 ms for 124 calls) and its pack materialised 95 ms — and it **changed the ids**, so it is a
numerics lever, not usable in the bit-exact set (`analysis/minicpm3/prefill/npu-proj-hw/`).

**Route forward (bit-exact, no numerics change):** quantize-reuse −11 ms, row-fold/value-row-major
~−35 ms, row-paired attention kernel −95 ms (`analysis/minicpm3/prefill/attn3/`), plus the host-side
targets in `analysis/minicpm3/prefill/` (f16→f32 residual-cast fold ~39 ms, E_* layout reshapes
~55 ms, SwiGLU pack/quantize fusion). Those would take the shipped prefill from ~1685 ms toward
~1556 ms and, with the host-side items, toward the RKLLM 1462 ms target without changing the
numerical basis.

**Bit-exact prefill progress (2026-11-10 late, first round after the CUT):** three default-OFF
bit-exact levers are now implemented, unit-tested and hardware-qualified together —
`ONPU_INT8_ROW_FOLD=1` (row-window quantize of the shared dense activation buffer, removes the
`E_64_40_16_4` 64-row slice copies), `ONPU_MLA_VALUE_ROWMAJOR=1` (CPU MLA value projection writes
the token-major layout directly, dropping the transpose view + its materialisation) and
`ONPU_MLA_ATTN_ROWS=2` (row-paired fused MLA qk+softmax+pv prefill kernel, removes the 33 % pool
imbalance). Measured on hardware (warm-cache probe, 64 tokens, clocks pinned): clean-tree flags-off
baseline **1773.2 / 1736.8 ms** → qualified tree **1576.8 / 1581.8 / 1601.7 ms** (three replicates;
near-window pair −135.1 ms, median of medians −173 ms, cross-window pairs flagged; the earlier
merged-tree baseline arm 1691.7 vs 1576.8 is the same delta in a faster window), **`generated_ids` bit-identical to the recorded reference on every trial**, decode
algorithm/submit count unchanged (**312 submissions per decode step**, 19,656 / 63). Session-to-session variance is ±10 % (RKLLM's
own prefill moved 1447→1580 ms median between two same-session cohorts), so a paired 55 °C soak is
the qualification step, not a single-window A/B. Round 2 added the structural q_a/kv_a quantize share
(`ONPU_PREFILL_QUANT_SHARE`; 124 quantize launches + 124 uploads removed, provably bit-exact,
hardware effect within noise): `analysis/minicpm3/prefill/bit-exact-b2/`.
**Paired 55 °C soak v4 — SEVEN bit-exact levers, pre-registered, DECISIVE: oNPU is 6.5 % SLOWER.**
Fresh pre-registered 9-pair ABBA cohort (`soak4-prefill-paired-20261111-065048`, registration
committed before the first arm, single-owner gate logged per arm, every oNPU trial ids 64/64,
all 9 pairs accepted): oNPU TTFT **1498.9–1504.7 ms** (median **1500.7**, 0.4 % spread) vs local
RKLLM **1406.0–1449.4 ms** (median **1410.8**). Paired Δ median **+91.1 ms**, ratio **1.0650**,
sign test **0/9** (exact binomial p = 0.0039), bootstrap 95 % CI **[+66.6, +92.8]** ⇒
pre-registered verdict **LOSE**. This is the campaign's first decisive prefill cohort: the seven
bit-exact levers cut oNPU prefill **1773.2 → 1500.7 ms (−272 ms)** but the deficit to RKLLM is now
**+91 ms and it is not closed**. Evidence: `analysis/minicpm3/prefill/
soak4-prefill-paired-20261111-065048/` (+ `kpair-hw/`, `ffn-fold/`, `l1-proj-kpair/`).
Remaining measured headroom: the MLA projection kernel (1903 µs/call vs a 144 ms/124-call roofline
⇒ ~92 ms) is the only ≥50 ms host lever left; the attention kernel's structural options are
measured negatives.

**Soak v2 (superseded) — five bit-exact levers, inconclusive.**
Fresh pre-registered cohort (`soak2-prefill-paired-20261111-014615`, 5 ABBA pairs, all accepted,
every oNPU trial ids 64/64): oNPU TTFT **1543.2 / 1552.0 / 1552.6 / 1554.2 / 1565.7 ms** (median
**1552.6**, very stable) vs local RKLLM **1417.0 / 1479.6 / 1529.2 / 1533.3 / 2109.1 ms** (median
**1529.2**, wildly variable — 49 % spread). Paired Δ median **+32.5 ms** (ratio 1.0212), sign test
1/5, bootstrap 95 % CI [−556.5, +126.3] ⇒ pre-registered **INCONCLUSIVE/no win**. Post-hoc
sensitivity excluding the RKLLM outlier pair (2109 ms): median Δ +53.5 ms. Clock breakdown: oNPU ran
at 1 GHz in pairs 1–3 (Δ −556.5 / +22.8 / +32.5) and at the 800 MHz NPU step in pairs 4–5
(Δ +126.3 / +74.5); RKLLM measured 800 MHz in every pair. **Net: the five levers moved oNPU from
1573.4 → 1552.6 ms (−20.8 ms) and the gap from +148.8 → +32.5 ms, but the bit-exact path is still
~2–4 % behind and no claim is made.** Evidence: `analysis/minicpm3/prefill/
soak2-prefill-paired-20261111-014615/` (+ `bit-exact-b3/b4`).

**Soak v1 (paired 55 °C, 3-lever b1 config).** oNPU TTFT **1569.95–1575.26 ms (median 1573.40)** vs local
RKLLM W8A8 **1415.52–1704.64 ms (median 1425.10)**. Paired Δ median **+148.83 ms** (ratio **1.1044**);
**4/5 pairs slower** by +104.70…+156.13 ms, one pair −134.23 ms. Sign test 1/5 (p=0.375); bootstrap 95 %
CI of median Δ **[−134.23, +156.13]** includes 0, so the pre-registered rule returns
**INCONCLUSIVE/no win**. The b1 prefill config is therefore **not faster than RKLLM in this paired
window; no parity/win claim is made.** Post-hoc sensitivity excluding the one slow RKLLM pair (pair 1;
its RKLLM arm 1704.6 ms vs 1415.5–1470.6 for the rest; identical thermal/clock state, no protocol
criterion violated): all four remaining pairs slower, median Δ +151.63 ms (ratio 1.1068) — sensitivity
only, not acceptance. Clock caveat recorded: RKLLM measured NPU 800 MHz in all 5 pairs and oNPU in 1 of
5 (oNPU mostly ran at 1 GHz and was still slower), so the direction is robust against the NPU-clock
caveat. Evidence: `analysis/minicpm3/prefill/soak-prefill-paired-20261110-222655/`. Next: close
~100–150 ms bit-exactly (qk 8-unit blocking, softmax max-pass, residual/projection/pack folds) and
re-soak a fresh pre-registered cohort. Bundle + arm evidence:
`analysis/minicpm3/prefill/bit-exact-b1/` (diffs, files, SHA256SUMS, `BE-OFF/BE-CLEAN2/BE-FINAL/
BE-ALL2` arm reports). Remaining gap to RKLLM 1461.6 ms ≈ **115 ms**, all host-side: fused MLA
attention 466 ms, MLA projection 259, swiglu pack 77, quantize 58, dequantize 40, residual adds
36+22, copies/rmsnorm ~80 — with two staged but not-yet-bit-exact folds (block-output residual fuse
~−60…90; structural q_a/kv_a quantize share ~−20) plus further attention/projection tuning.

Key artifacts: `analysis/minicpm3/prefill/attn-npu/wiring/gate/debug/FINAL_VERDICT_task26.md`
(sha `9975c958...`), `.../debug/OFFLINE_BLOCK0_ANALYSIS.md` §5, `.../debug-dump/artifacts/
FINAL_STAGE_ANSWER.md` (sha `3402e770...`), `.../verify/QUALIFICATION.md` §10-§12 and
`QUALITY_STATUS_20261110.md` (`FIX_GATE_v2_1_AMENDMENT.md` §12), the parity protocol at
`analysis/minicpm3/prefill/attn-npu/verify/parity/PARITY_PROTOCOL.md`, and
`wiring/merged/MANIFEST.md` (status now CLOSED/CUT).

## MiniCPM3-4B decode now WINS too — November 10, 2026 (latest)

**All tracked models are now faster than local RKLLM in decode.** The MLA host
path was the last big block (27.2 ms/token), and both of its dot kernels were
re-reading their shared operand once per head: qk re-read the packed K block for
each of 40 heads, pv re-read the latent cache row per head. The new opt-in
`ONPU_MLA_HEAD_BLOCK=4` path (`ROCKCHIP_MLA_HEAD_BLOCK` kernels) loads the shared
K block / cache row once for four heads, with 16 (qk) / 8 (pv) explicit
accumulators that keep every output's ascending-c / ascending-key order — so it
is bit-exact by construction. Measured on the model: qk 8.09 -> 7.46, pv
8.07 -> **4.11**, CPU total 29.67 -> **25.12 ms/token** (pv is load-bound and
nearly halves; qk is closer to the FMA roofline).

Soak `soak-minicpm3-hb-v1` (55 °C cold start, n=3 pairs, 3 trials, 64 tokens,
every arm started at 55 °C, all 64 ids bit-exact, gate checker PASS):

| pair | oNPU tok/s | RKLLM tok/s | ratio |
|---|---:|---:|---:|
| 1 | 6.0195 | 5.6330 | 1.0686 |
| 2 | 5.9810 | 5.8690 | 1.0191 |
| 3 | 6.0529 | 5.8260 | 1.0389 |
| **median** | **6.0195 (166.1 ms)** | **5.8260 (171.6 ms)** | **1.0389 (+3.89%)** |

spread 1.0191–1.0686 (sd 0.0249; RKLLM's lowest run 5.633 is its own drift — against
its usual 5.79–5.83 the ratio is ~+4%), decode gap **−5.5 ms/token**, **312
submissions per decode step** (19,656 / 63; from 438). Prefill: the attention fusions (`ONPU_MLA_QK_SOFTMAX=1`
and `ONPU_MLA_FUSED_ATTN=1`, both bit-exact — the latter gated on the 64 generated
ids matching the recorded reference) cut TTFT 1850.5 → 1799.5 → ~1706 ms;
trajectory 2407 → 1706 ms, still ~−14% behind the recorded RKLLM 1461.6 ms. Trajectory: recorded 5.3807 tok/s (Nov-6) -> 5.87 at 1 GHz (parity) ->
**6.02 (win)**.

The current phase-and-cohort-tagged table is in **"READ THIS FIRST" §A**; this section retains the
measurement trail and the soak table above.


What remains: **MiniCPM3-4B prefill on the shipped build**, where the exact-FP32 answer is still
LOSE; the fp16 lever wins on the clock but is withheld for its unexplained output divergence.
`cohort-224828` (2026-11-12: **the gates actually recorded in the artifacts are** 0/15 throttled trials
(all NPU-pinned 1 GHz before AND after), DDR 2112 MHz, and comparator medians 5.4 ms apart (5.455 exact).
The prewarm/44 °C figures are **not** in that cohort's JSON — `onpu.json` has `temp_before_c = null`
for all 8 trials, the rival records 48.1 °C at start rising to 74.9–80.4 °C, and `run.log` shows
**post-run** echoes of 73 °C/73 °C/70 °C. The run completed, so the script's launch gates (≤60 °C,
DDR 2112 MHz, NPU 1 GHz) passed, but no per-arm launch temperature and no prewarm rate were retained.
Validity therefore rests on the clock record, which is complete, not on a 44 °C thermal gate that was
never written down) measured oNPU **1304.3 ms** (sd 1.5;
trials 1307.6/1304.1/1304.2/1306.1/1304.3) vs local RKLLM **1395.7 ms** pooled (`rk_before` 1397.748,
`rk_before2` 1392.293) ⇒ **1.0701× faster, ahead by 91.4 ms**; decode in the same cohort is
**6.160 vs 5.923 tok/s = 1.0400×**. It requires `ONPU_ATTN_FP16_NPU=1`, and that build's output
currently diverges (**4 distinct ids/64**, period-2, longest run 2), cause **unidentified** — so the
number is measured and gated, not shippable yet. Separately, the **shipped exact-FP32 build** still
loses prefill: soak-v5 oNPU **1477.5** vs **1427.3 ms** (median difference +50.2; paired median delta
**+54.7**, sign 0/7) and soak-v6 oNPU **1466.1** vs **1403.0 ms** (median difference +63.2; paired
median delta **+55.8**, sign 2/7; **+59.7**, sign 0/5 on its five normal-mode pairs), a paired spread
of **+64.7…+183.7 ms** across five strict-bucket cohorts. **soak-v4 9/9 and soak-v5 7/7 ⇒ 16/16
usable pairs favour RKLLM on that build; soak-v6 is not part of that count** — it contributed 5
usable pairs (0/5) and 2 pairs the protocol must discard (one launched at 59 °C, one rival in its
slow mode). Do not present the exact-build
loss as the MiniCPM3 prefill verdict, and do not mix one cohort's oNPU with another's rival.

**Soak v6 (2026-11-12, pre-registered `7bc4941` before data) tested the batched-pack lever and produced
two separate results, which must not be conflated:**
- **The lever is POSITIVE.** oNPU's own median fell **1477.5 → 1466.1 ms = −11.4 ms** — a one-engine,
  same-tree, same-window statistic, larger than the −5.91 the 4-arm ABBA predicted, with byte-equality
  independently proven (623,616-byte payload identical, scales identical). It stays in the tree.
- **The phase is still a LOSS.** The formal pre-registered rule returned **INCONCLUSIVE** (median Δ
  +55.8, sign 2/7, p=0.453, CI **[−61.6, +67.6]**) — but *only because the competitor flipped modes
  inside this window*: RKLLM's seven arms were `1548.6, 1403.0, 1398.5, 1399.5, 1570.9, 1406.4, 1400.0`,
  i.e. five in a ~1400 cluster and two **~150 ms slower**, sd **77.5** against oNPU's **18.1**. On the
  five pairs where RKLLM behaved normally, oNPU loses by **+59.7 ms** with **sign 0/5**. The CI spans
  zero because the rival was unstable, not because oNPU caught up.
- **Apparatus defect recorded:** my pre-registered lever rule required the *median pair delta* to fall
  ≥ 4.0 ms, but that statistic moves when the **rival** drifts (**−24.3 ms** between v5 and v6). A lever test
  and a phase test must be pre-registered as **two separate rules on two separate statistics**.
- **Honest remaining deficit: ≈ +60 ms** against a normal-mode competitor — *worse* than soak-v5's
  +54.7 because the competitor got faster, not because oNPU regressed. The earlier "NPU-floor" claim was **corrected**: the recorded
budget came from a non-native 32-second profile, and on the current stack the
native prefill NPU phase is only ~462 ms and is host-bound (CPU MLA
qk+softmax 346 + pv 292 + projection 256 + other host ~430 + copies; NPU tiling
empirically at a local optimum — a bit-exact 128-row K-split variant measured
150 ms *slower*).

**New bit-exact levers landed after the historical record (2026-11-11 session):** the FFN-style
`ONPU_SWIGLU_BATCHED_PACK` + `ONPU_SWIGLU_CHANNEL_SCRATCH` pair activates a fully implemented but
**never-executed** batched-exp2 pack path (it was gated on a flag combination the shipped env never
set: `sdk_batch4` needs `channel_scratch`). ABBA on hardware measured **−5.91 ms** (sign 2/2) with the
`rockchip_int8_swiglu_pack` label itself moving **76.30/76.65 → 71.55/72.27 ms (−4.57)**, matching the
predicted mechanism. Byte-equality proven separately: with the path live (0 → 5 `exp2_batch4` calls)
the **623,616-byte payload is byte-identical and scales identical**. Evidence:
`analysis/minicpm3/prefill/batched-pack-ab/` (README + BITEXACT_PROOF.md).

**Measured memory floor (do not re-chase):** the `E_*`/`r_toks` elementwise+layout kernels total
**102.94 ms** (1677 calls) and the largest already run at **24–28 GB/s = 102–117 % of the measured
single-thread copy ceiling** on this box, so they are **memory-bound and irreducible by kernel
tuning**; only eliminating data movement helps, and both fold attempts (`ONPU_MLA_ATTN_DIRECT_VALUE`,
`E_40960_4`) measured **0 ms**.

empirically at a local optimum — a bit-exact 128-row K-split variant measured
150 ms *slower*). The attention fusion (`ONPU_MLA_QK_SOFTMAX=1` then `ONPU_MLA_FUSED_ATTN=1`,
bit-exact) cut TTFT 1850 → 1799.5 → ~1706 ms (trajectory from the recorded
2407 ms); the ranked residual plan is in
`analysis/minicpm3/prefill/PREFILL_DECOMPOSITION_CURRENT.md` (fuse pv into the
same kernel, E_* layout folding ~140 ms, padded-score-stride ~-50 ms).

Artifacts: `analysis/session3/minicpm3-hb-soak/` (soak.json + log),
`analysis/minicpm3/mla-head-block/` (patch + measured table).

## MiniCPM3-4B: decode reaches PARITY — November 10, 2026 (historical; prefill status is now WIN 1.0701x, see the top of this file)

After the session levers (submit merging 438 -> 312 ioctls/token, fast replay
validation, the five MiniCPM3 host fusions + normative-width routing, and the
MLA-projection retile), MiniCPM3 decode is at **parity with local RKLLM**:
soak-minicpm3-v1 (55 °C cold start, n=3 pairs, 5 trials, 64 tokens, W8A8, all 64
`generated_ids` bit-exact on every trial, gate checker PASS): oNPU **5.7024 tok/s
/ 175.37 ms** vs RKLLM **5.7880 / 172.77 ms** — paired median ratio **0.9979
(-0.21%)**, pairs 0.9849 / 0.9979 / 0.9988 (sd 0.0078). Within clock buckets oNPU
is ahead in both: **1 GHz +0.10%** (n=4 vs 3) and **800 MHz +1.90%** (n=11 vs 12);
the mixed-clock median is dragged down because oNPU's arm spends more trials in
the throttled bucket (oNPU does more CPU host work per token).

Trajectory: the recorded Nov-6 baseline was 5.3807 tok/s (2407 ms TTFT cohort);
the current stack with the same recipe measures 5.65-5.72, and the full lever set
**5.87 tok/s at 1 GHz (+9.1% vs recorded)**. Decode is no longer the deficit.

**Prefill is the honest remaining gap: -29.4%** (oNPU/RKLLM TTFT ratio 0.7059 in
the same soak; 2300-2413 ms vs 1461.6). The budget proves host-only work cannot
close it: measured NPU prefill phase 1486.3 ms alone >= RKLLM's whole 1461.6 ms,
so the only route is SDK-style M128/A16-C4 tiling (qualified for
k in {512,896,1024,1536,2048}; MiniCPM3 needs 2560/4096/2304) — multi-week
register work, not a quick win. See `analysis/minicpm3/prefill/PREFILL_BUDGET.md`
§6 for the accepted NO-GO. A safe prefill margin exists meanwhile
(`ONPU_MLA_PROJ_BLOCKED=1`: projection kernel -35.5%, projected TTFT -165..-180
ms; default OFF, bit-exact).

Artifacts: `analysis/minicpm3/` (recipe, decode decomposition, copy census, jit,
prefill, host-fuse drop), `analysis/session3/minicpm3-soak/`, tree snapshot
`patches/tg-exp-stream-minicpm3-20261110/`.

## ChatGLM3-6B decode now wins; one model remains — November 10, 2026

**Status: 2 of the 3 tracked RKLLM target models are qualified in every phase
they are measured in. The remaining target is MiniCPM3-4B (both phases).**

Soak-v18 (55 °C cold start, n=3 pairs, 5 trials, 64 output tokens, W8A8, every
arm started at exactly 55 °C, independent gate checker PASS): oNPU
**5.1212 tok/s / 195.3 ms/token** vs local RKLLM **5.0630 / 197.5 ms** — paired
median ratio **1.0115 (+1.15%)**, all three pairs ahead (1.0109 / 1.0115 /
1.0129), sd 0.0010; soak-v17 read **+1.72%** (its pair 1 was rejected only by the
>2 °C start-gap gate yet read +1.43%). All 64 `generated_ids` are bit-identical
to the reference on every trial and every device. This converts the earlier
parity result (soak-v15 +0.03% / soak-v16 −0.19%) into a qualified win; the full
path is 4.7711 → 5.1212 tok/s (+7.3%).

The decisive lever was the **driver's per-submit IOMMU domain switch**, not host
code: a blocking submit whose `iommu_domain_id` differs from the previous one
detaches and re-attaches the IOMMU domain, and the old two-pass weight prepare
alternated a layer's four submits across the three weight domains (recorded
execution order `[0,1,0,0,1,1]` per layer = 111 switches/token; dmesg's ring
buffer was full of switch lines). Block-major placement
(`ONPU_BLOCK_DOMAIN_ORDER=1`) collapsed it to 4 switches/token and cut the NPU
phase 192.37 → 189.94 ms. Submit merging (171 → 113 ioctls; the fixed ~34.6 µs
cost is per ioctl, not per task), a prepared INT8 QKV kernel, a fused FFN/down
host chain and fast replay validation complete the stack. Details:
[progress.md](progress.md) §0.3–0.4f; commits and the review branch:
[analysis/session3/GIT-COMMITS.md](analysis/session3/GIT-COMMITS.md).

The current per-build, per-cohort table is in **"READ THIS FIRST" §A**. The same-window ChatGLM3
numbers behind it are soak-v18's per-pair TTFTs **1123.5 / 1129.6 / 1115.9 ms** against
**1352.1 / 1348.5 / 1356.5 ms** (0.8226–0.8377×, median 0.831×, ~1.20× faster), with decode
medians **5.1212 vs 5.0630 tok/s** (paired median 1.0115). The older `1261.5 ms` / `1372.5 ms`
pair is a Nov-6 two-window composite and is not a current claim.

Fairness rule: a win claim requires a same-cohort pair and, on our side, `generated_ids` identical
to the recorded reference across every measured trial. The rival emits no ids, so no cross-engine
token-parity claim is made. The MiniCPM3 checkpoint-identity caveat stated below still applies.

## Three-model continuation update — November 7, 2026

MiniCPM3's pinned HF toolkit-1.3.1 W8A8/normal/opt-0 conversion attempt exited **137**. The kernel OOM log confirms a global OOM kill of QEMU while loading the model; its receipt remains `complete:false`, and no output artifact or provenance was produced. No memory-safe/native conversion route is established yet. No MiniCPM timing from this artifact exists, and the old toolkit-1.3.0 export is not a fair opt-0 substitute.

The serialized ChatGLM decode controls are complete: local RKLLM A/B measured **4.981 / 5.042 tok/s** (10 requests each, all 63 decode steps), and oNPU measured **4.5325 tok/s** (10 requests). The oNPU rate trails those arms by **9.0% / 10.1%**; its TTFT was 1259.4 ms versus 1373.5 / 1367.6 ms for RKLLM. All arms reported NPU at 1 GHz; RKLLM also reported DDR 2112 MHz and CPU4/6 at 2.256 GHz. The two RKLLM process medians differ by 1.2%, narrowing the earlier process-drift uncertainty. RKLLM did not save token IDs, so there is no cross-engine token-equality claim. Full receipts and hashes: [corrected cohort record](docs/benchmark-rkllm-target-chatglm-priority-20261107.json).

The H13 model arm did **not** produce a timing: the first setup lacked `rockchip_swiglu_ksplit.py`; after dependency repair, NPU allocation failed with `OSError: [Errno 14] Bad address` before inference. A CPU-only run in `/tmp/opencode/tg-ffn-tail` passed (**24 passed, 7 skipped, 8 subtests**), but its test-file hashes differ from the earlier 22-pass receipt; preserve these as separate source epochs until reconciled. The oNPU service remains running (PID 2481701, API idle); no further NPU test was started because exclusive device ownership is not established. The service was not stopped.

The capture scope is bounded: CPU hot-entry snapshots contain GPR/control and SIMD register state plus selected ISA disassembly; NPU evidence contains ordered submitted command words and task/GEM mappings, not NPU ISA or live MMIO. Historical dated rows below remain as run-time snapshots; the status in this continuation supersedes their older “running” or “pending” wording.

<!-- latest-target-numbers-20261106 -->
## Latest target numbers and corrections — November 6, 2026

This section supersedes earlier estimates in the file where they disagree.

| Model (128 in / 64 out / ctx 512, max clocks; **oNPU Q8_0 vs rival w8a8**) | Published claim | Clean local RKLLM | Local oNPU measurements (TTFT / decode) | Verdict |
|---|---:|---:|---:|---|
| LFM2.5-VL 450M | 102.74 ms / 62.16 tok/s | 103.70 ms / **54.58** | **70.13 ms / 67.59** (production profile) | oNPU wins both (1.48x / 1.24x) |
| ChatGLM3-6B | 1352.94 ms / 4.98 | 1372.5 ms / 5.013 | **1261.5 ms** / 4.536 | **HISTORICAL (Nov-6, superseded by 1.204× / 1.0115×):** prefill 1.09x, decode 0.905x |
| MiniCPM3-4B | 1408.49 ms / 5.94 | 1461.6 ms / 5.785 | clean 2407.2 / 5.381; q-split 2300.4 / 5.309; cool 2412.5 / 5.342 | neither |

Do not quote the ChatGLM3 row above; it is a two-window composite of Nov-6 arms. The current
same-window rows are in **"READ THIS FIRST" §A**.

MiniCPM rows are separate recipes/cohorts, not one composite: q-split has the lowest measured TTFT, while the clean baseline has the highest decode rate. The existing local RKLLM row uses toolkit 1.3.0 with optimization level unstated, so it is not an exact reproduction of the published opt-0 export. The pinned-HF toolkit-1.3.1 W8A8/normal/opt-0 conversion attempt failed with exit 137: the host-global OOM killer terminated QEMU during model loading. Its receipt is incomplete and there is no artifact/provenance; no matched timing exists. The oNPU input is the Q8_0 GGUF at `mradermacher/MiniCPM3-4B-GGUF` revision `cfa7256f…`; its model card names `openbmb/MiniCPM3-4B` but does not pin the source-weight revision, so exact checkpoint identity is not established.

Corrections to earlier text:

1. **ChatGLM CPU attention was measured at CPU6 ~408 MHz**, not max clock. The 28.2 ms attention and 12.4 ms SwiGLU figures are low-clock numbers; at 2.256 GHz the whole max-clock CPU+copies residue is **~14.2 ms**. The earlier "bound" that compared 28 ms against a max-clock total is withdrawn.
2. **ChatGLM NPU-only is 206.3 ms** (NPU+copies) at 29.3 GB/s vs RKLLM's entire token 199.5 ms at 30.0 GB/s. Per-core N tiling matching RKLLM (QKV 3x1536; 4096-wide 1376/1344/1376; FFN 3x~9120) and retiling the 2816/1536 tails predicts **6-11 ms**, i.e. 5.05-5.18 tok/s combined with CPU/NPU overlap. This is a live fair path, not an impossible one.
3. **MiniCPM kernel sum is 174.22 ms vs RKLLM 174.73 ms** — the MLA/matmul math is already at parity. The final harness is **185.86 ms**, i.e. **11.6 ms outside its own labels**, so the gap is host/submission/serialization, not MLA math. CPU MLA is 27.17 ms (qk 9.48, pv 9.49, softmax 0.89, projection 7.32).
4. **Submission anatomy (ChatGLM):** 227 submissions/token are all INT8 matmuls, each paired 1:1 with a quantize, upload, D2H copy and dequantize. 30 quantizes are duplicates (gate/up second tile, head tiles). Grouping the three 4096-deep down parts via the existing `ONPU_INT8_GROUPED_SPLIT` path and reusing payloads reaches **169 submissions/token**, matching RKLLM. Predicted gain 4-8 ms (safe) to 12-15 ms (unqualified full-depth down).
5. **LFM conversion pipeline — audited, claim discrepancy still unresolved:** toolkit **1.3.1** (`release-v1.3.1`, 2026-09-29) was used for the local text-decoder export (`load_huggingface(dtype=float16)` → `build(w8a8, normal, optimization_level=0, ctx512)` → `export_rkllm`). The official benchmark at upstream revision [`f739053`](https://github.com/airockchip/rknn-llm/blob/f7390530443bf84f0394255a449d7cbe81e69d1c/benchmark.md) says models use **optimization_level=0**; the separate multimodal example's opt1 setting is not evidence for the published benchmark's LFM export. The local **opt0** run reports **432.2 MB** runtime memory vs published **436.94 MB**, so the earlier `.rkllm` file-size comparison (500.3 MB) is not like-for-like and the **+14.5% decode explanation is withdrawn**. Local opt0 reproduces prefill closely (**103.70 vs 102.74 ms**) but measures **54.58 vs 62.16 decode tok/s** (12.2% lower). This is a discrepancy, not proof the published claim is wrong: the exact published export/calibration provenance is not established. A separate text-only opt1 export has **completed** (artifact SHA256 `4bde3cfcc090710dd4322d4a46bbd739440fc711857d0432a1fb31729856081f`), but it is an explicitly **non-equivalent diagnostic**, not a fair reproduction or replacement for the opt0 comparison. The selected oNPU profile still beats the measured local opt0 run on both phases (**70.13 ms / 67.59 tok/s vs 103.70 / 54.58**); do not re-convert or re-benchmark LFM unless its execution path changes.
6. **Measurement status:** ABBA paired blocks (A-B-B-A, 6 runs/engine) were contaminated in A2/B2 by overlapping sha256 reads; only the clean A1/B1 pair is used (1.083x prefill / 0.903x decode). A fresh ABBA is required for any promoted change.
7. **Fairness rule:** no speculative draft model and no lower precision will be used; those are not like-for-like and were explicitly rejected.
8. **ChatGLM cache-cleaning flag rejected:** `noclean` (`--cache-cleaning` off) measured **4.4525 tok/s** decode and 1337.5 ms prefill vs 4.536 / 1261.5 baseline. Cache maintenance is not the gap; keep `--cache-cleaning`.
9. **Flag sweep invalidated by an owner race:** the `async`/`wfe`/`borrow`/`domains1`/`tile24384` cohorts overlapped a concurrent ABBA (a watcher started between queue children; `domains1` failed with `Rockchip NPU is owned by another worker`). Their numbers (4.28 / 4.53 / 4.18 / fail / 3.90) are **not results** and must not be cited. Only `noclean` above is clean.
10. **Grouped decode-down measured — rejected:** `ONPU_GROUPED_DECODE_DOWN=1` groups the three K=4096 down parts into one submission plus the 1536 tail. The clean ABBA confirmed **227 → 171 submissions/token** and **64/64 token IDs**, but decode was **4.5183 vs 4.5209** tok/s pooled (0.9994x) and prefill 1.0022x. Removing 56 of 227 submissions/token does not move decode, so it is not submission-bound. This closes the last equal-precision ChatGLM decode lever; keep the flag default-off.
11. **MiniCPM q-assembly split accepted:** removing the 288-wide `q_nope.cat(q_rope)` and passing two pointers to the CPU QK kernel (legacy control `ONPU_MLA_LEGACY_Q=1`) measured six requests per arm across A1/A2 and B1/B2. Pooled medians were TTFT **2444.110 → 2300.373 ms**, prefill proxy **52.3768 → 55.6453 tok/s (1.0625x)**, and decode **5.2216 → 5.3089 tok/s (1.0167x)**; all **12/12 64-ID sequences match**. NPU endpoint snapshots were 800→800 MHz in 9/12 requests and 1000→800 MHz in 3/12; no continuous 1 GHz operation is established. The launcher sets the A/B mode, which is not recorded in each JSON receipt. The split path is now the default; the legacy path remains available for A/B. MiniCPM still trails local RKLLM in both phases.
12. **ChatGLM attention/o_proj pipelining (H29) rejected:** exact overlap is impossible because the activation scale is per full row (`largest/127`), so a head group cannot be quantized until all heads exist; per-group scales change arithmetic. The runtime cannot overlap anyway: `ops_rockchip.py:245` submits `PC|BLOCK|PINGPONG` with `fence_fd=-1`, and the running kernel has `CONFIG_ROCKCHIP_RKNPU_FENCE` unset, so `FENCE_OUT` fails and `NONBLOCK` has no completion primitive. Even an ideal zero-overhead overlap is **210.5 ms / 4.75 tok/s**, above RKLLM 199.5 ms. This closes the last structural CPU-overlap path; the residual is the DRAM floor (192.6 ms) plus 14.2 ms serialized CPU, and a win needs a changed precision/algorithm basis.
13. **ChatGLM greedy RKLLM 10-request remeasure is inconclusive as a local decode baseline:** with identical model/token/runner/runtime hashes and 3 warmups + 10 measured runs, the first process median was **4.7225 tok/s** (8/10 at 1 GHz; 1 GHz-only median 4.7740; last two at 800 MHz), while the later drift-control process was **5.0555 tok/s** (10/10 at 1 GHz). Both emitted 63 decode steps; CPU clocks, prompt and binaries matched. The process medians differ by **7.05%**, so do not replace the earlier clean 5.013 result or claim a fair local win from the slower block. The matched oNPU 10-request block was stable at **4.5416 tok/s** (4.5320–4.5465), with 10/10 outputs matching each other and 64/64 matching the earlier clean run. Depending on which RKLLM block is used, oNPU is 3.8–10.2% slower; a balanced independent-process comparison is still needed. The 10-request official runner median was 4.9965, but it emitted only **16 decode steps/request**, so it checks the claim path and is not the 64-output fair comparator. Raw per-arm reports and hashes: `/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs/remeasure-chatglm-10x/`; analysis: `/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/results/remeasure-chatglm-10x.json`.
14. **ChatGLM small flag cohorts did not close decode:** clean 3-run medians were `wfe` 4.5499, `borrow` 4.5619, `domains3_2g` 4.5521, and `async` 4.5569 tok/s versus the 4.5362 baseline; cooled baseline/CPU-affinity-0–7 were 4.5528/4.5533. These sub-1% single-block changes are not a qualified win. The no-shared-projections cohort failed preparation (`Configured Rockchip weight domains are full`), so it has no timing result.
15. **H13 full-width ChatGLM FFN chain: CPU gate passed on rerun; timing pending:** the isolated worktree `/tmp/opencode/tg-ffn-tail` gates a 27,392-wide decode joint behind `ONPU_DECODE_FULL_FFN_TILE`; the intended static layout is `(0,8192),(8192,960),(9152,8192),(17344,960),(18304,8192),(26496,896)` = 6 tasks / 3 cores / 2 chained tasks per core. The first H13 CPU retry failed two assertions (preserved at `/tmp/opencode/chatglm-h13-cpu-retry.log`); a later CPU-only rerun passed 22 tests, skipped 7, and passed 8 subtests (receipt 0). The earlier failure's cause is unknown. A new serialized model cohort is running; its timing remains pending output and condition validation. Its expected 2.7–3.6 ms remains a hypothesis, not a result. [Failure log](/tmp/opencode/chatglm-h13-cpu-retry.log).
16. **MiniCPM MLA CPU pool is already active in the accepted q-split cohort:** its report records 62 MLA attention blocks, `cpu_prefill_pool=true`, `cpu_mla_decode_pool=true`, and native prefill execution. Do not repeat an enable-pool experiment. The next substantial untested candidate is the planned dense NPU MLA QK/PV path; predicted savings are speculative and exact IDs/full outputs must gate any model timing.


## RKLLM target reproduction at stock clocks — MiniCPM3 first, November 6, 2026

The published RKLLM table is a **maximum-clock** claim. At this board's stock DDR frequency (528 MHz instead of the official 2,112 MHz), the verified MiniCPM3-4B RK3588 w8a8 export does **not** reproduce 1408.49 ms / 5.94 tok/s:

| MiniCPM3-4B, 128 in / 64 out / context 512 | Prefill TTFT | Prefill proxy | Decode | Conditions |
|---|---:|---:|---:|---|
| Published RKLLM claim | 1408.49 ms | 90.88 tok/s | 5.94 tok/s | max CPU/NPU/DDR clocks |
| Local RKLLM, official sampler | **9181.5 ms** | **13.94 tok/s** | **2.611 tok/s** | DDR 528 MHz, NPU 1 GHz, stock governors |
| Local RKLLM, greedy 64-token | **9359.6 ms** | **13.68 tok/s** | **2.653 tok/s** | same |
| Local oNPU, active-MLA API row | **3503.6 ms** | **36.53 tok/s** | **5.417 tok/s** | same stock DDR cohort |

The published RKLLM numbers are maximum-clock claims, not stock-board measurements. At stock DDR (528 MHz) MiniCPM3-4B does not come close: **9181.5 ms prefill / 2.611 decode tok/s** (official) or **9359.6 ms / 2.653** (greedy), against the existing stock oNPU row of 3503.6 ms / 5.417. That stock comparison is why oNPU appeared to win this model by 2.6×; it is not the claim's condition.

With the vendor max-clock script and a quiet machine, the local third-party 3-core W8A8 export measures **1461.6 ms / 87.59 tok/s / 5.785 decode over 63 steps** (official sampler) and **1479.6 ms / 86.53 / 5.723** (greedy) against the published **1408.49 / 90.88 / 5.94**—close (3.8% on TTFT and 2.6% on decode), but the export is toolkit 1.3.0 with optimization level unstated, so this does not prove reproduction of the published opt-0 artifact. The clean oNPU backend measures **2407.2 ms / 53.17 tok/s prefill proxy / 5.381 decode**; the separate accepted q-split cohort measures **2300.4 ms / 55.65 / 5.309**, still slower than local RKLLM in both phases. A cooler rerun (47 °C start) measured **2412.5 ms / 53.06 / 5.342**; its NPU endpoint snapshots were 1000→800 MHz for one measured request and 800→800 for two. These snapshots do not establish continuous 1 GHz operation or isolate thermal effects. Moving the MLA projections to grouped NPU INT8 is structurally unsupported here (query/value width 256 cannot split three ways), and the FP16 grouped path runs far slower (37–42 s first token, 1.3–3.4 tok/s), so it was abandoned. [Clean evidence and thermal window](docs/benchmark-rkllm-target-clean-maxclock-20261106.json).

## Target-model RKLLM CPU/NPU captures — November 6, 2026

The skill-mandated target captures were run with the audited bounded capture kit (`capture.gdb` sha `345ecc1c…`, driver `9df3109c…`). CPU evidence includes phase samples, 16 bounded ISA-disassembly ranges per model (8 per phase), and 24 selected hot-entry records per model (8 prefill, 16 decode). Each hot-entry record contains `x0`–`x30`, `sp`, `pc`, `FPCR/FPSR`, all SIMD `v0`–`v31`, bounded readable pointer-byte views, and nearby instructions. This is a complete register-bank snapshot only at those selected entries—not a continuous trace, every kernel, or recoverable vendor source. NPU evidence is ordered command/register words and GEM/task mappings read through `mmap(PROT_READ)`; it is **not** NPU ISA disassembly or a live MMIO register dump. The capture helper itself only opens/maps GEMs, while the owned RKLLM inferior submits the workload. GDB breakpoints make these diagnostic runs, not timing evidence. The inferior exited 0, with 3 prefill + 3 decode windows per model. Both NPU manifests remain `complete:false` because their JSON writers raised `TypeError(JSONEncoder.__init__() got an unexpected keyword argument 'flush')` after capture; the six bounded capture files and nine task records per model are retained, but the manifest failure is not silently marked complete.

| Evidence | ChatGLM3-6B | MiniCPM3-4B |
|---|---|---|
| Local RKLLM execution | completed (1.1.4 export on runtime 1.3.1, W8A8, 3 cores) | completed (1.3.0 export on 1.3.1, W8A8, 3 cores) |
| RKLLM CPU analysis | fresh capture: phase samples, 8 bounded disassembly ranges/phase, 24 hot-entry records including GPR/control + all `v0`–`v31`, pointer views and nearby instructions | fresh capture, same design |
| RKLLM NPU analysis | bounded GEM/task mappings and ordered command words; manifest `complete:false` after writer error | same; manifest `complete:false` after writer error |
| Comparison with oNPU | **103/108 words identical** for m=1,n=1536,k=4096; only `CONV_CON1` bit 29 differs | RKLLM `CBUF_CON0=0xb1` on every captured single-row task; oNPU emits 0x75 at k=2560 |

Captured decode geometries: ChatGLM `n=1536/1376/1344/8128+992, k=4096`; MiniCPM `n=96/256/1280, k=2560/768`. Every captured RKLLM task used `CBUF_CON0=0xb1`. RKLLM's hot CPU decode functions are a hand-vectorized **FP16 dot** (`fmla v*.8h`, count 160) and a **softmax-class kernel** (log2e/ln2/−12.0), plus an INT8 activation quantizer over 4608/768/3840-wide rows—so RKLLM also performs CPU attention and quantization. These bounded observations help identify equivalent work; they do not establish complete CPU/NPU execution equivalence or end-to-end parity.

Copying RKLLM's `0xb1` into oNPU's k=2560/768 decode was measured and **rejected**: MiniCPM decode **4.46 vs 5.342 tok/s** (revert 5.318), because oNPU submits full N with `cores=3` while RKLLM's `0xb1` applies to per-core N. The integer goldens for the captured geometries (n=96/256/1280 at k=2560/768) pass and are retained as tests. [Capture evidence](docs/benchmark-rkllm-target-captures-20261106.json).

## LFM2.5-VL 450M: conversion, claim check and the first both-phase oNPU win — November 6, 2026

The LFM conversion is finally complete: the HF `LiquidAI/LFM2.5-VL-450M` text decoder was converted with toolkit 1.3.1, `w8a8`, `normal`, `optimization_level=0`, 3 cores, context 512, one calibration prompt. The artifact is **478 MB**, sha256 `4bde3cfc…56081f`. The QEMU build took about **2 h 08 m** of wall time.

With the machine quiet at max clocks, the clean cohorts measure:

| LFM2.5-VL 450M, 128 in / 64 out / ctx 512 | Prefill | Prefill proxy | Decode |
|---|---:|---:|---:|
| Published RKLLM claim | 102.74 ms | 1245.86 tok/s | 62.16 tok/s |
| Clean local RKLLM official | 103.70 ms | 1237.09 tok/s | 54.58 tok/s |
| Clean local RKLLM greedy | 110.99 ms | 1153.3 tok/s | 53.41 tok/s |
| Local oNPU, default CLI recipe | 120.15 ms | 1065.32 tok/s | 63.99 tok/s |
| **Local oNPU, production LFM profile** | **70.13 ms** | **1824.8 tok/s** | **67.59 tok/s** |

The production profile (the exact environment and model options from `onpu/rockchip_options.py`: static prefill, `ONPU_INT8_SDK_PREFILL=1`, scalar decode loop, Q8 CPU embedding, upload aliases, SwiGLU static layout/K-split/C4 prefetch, decode pool) is worth **1.71× prefill and 5.6% decode** over the default CLI recipe. Against the clean local RKLLM it wins **prefill by 1.58× and decode by 1.27×**; against the published claim it wins **prefill by 1.46× and decode by 1.09×**. This is the first of the three targets where oNPU wins both phases. [Evidence](docs/benchmark-rkllm-target-lfm-clean-20261106.json).



## ChatGLM3 max-clock RKLLM reproduction — November 6, 2026

The **clean** max-clock cohort reproduces the published claim. This run was taken with the machine quiet (the stale LFM converter container paused, both serving sessions unloaded, no other benchmark running) and with a cool-down gate that started every cohort below 70 °C. The thermal log shows the NPU at **1 GHz for 100% of samples** and DDR at **2112 MHz** throughout the ChatGLM cohorts.

| ChatGLM3-6B, 128 in / 64 out / context 512 | Prefill | Prefill proxy | Decode |
|---|---:|---:|---:|
| Published RKLLM claim | 1352.94 ms | 94.61 tok/s | 4.98 tok/s |
| Clean RKLLM official sampler | 1376.0 ms | 93.04 tok/s | 5.006 tok/s over 16 EOS steps |
| Clean RKLLM greedy 64-token | **1372.5 ms** | **93.28 tok/s** | **5.013 tok/s over 63 steps** |
| Clean oNPU backend | **1261.5 ms** | **101.47 tok/s** | **4.536 tok/s over 63 steps** |

The local greedy result is within **1.4% on prefill and 0.7% on decode** of the published claim, so the claim is accurate for this artifact, runtime and clock state. The earlier 1948 ms / 4.877 result (1.44× slower) was measured while a stale LFM QEMU converter and a memory-starved session restore were competing for CPU; that cohort is withdrawn as contaminated. The official sampler still hits EOS after 16 steps, so only the greedy run is a 64-token decode comparator.

Against the local RKLLM, oNPU wins **prefill by 1.09×** (1261.5 vs 1372.5 ms) and now also beats the published prefill claim by **7.3%**. oNPU is **9.5% slower on decode** (4.536 vs 5.013). The decode gap is now understood rather than mysterious: the model is **5.99 GB of NPU-resident INT8 weights read exactly once per token**, every large matmul already runs at **24–31 GB/s** against a measured 3-core stream ceiling of **29.95 GB/s**, and RKLLM sits essentially at that DRAM ceiling. oNPU's remaining excess is serialized CPU work (attention ≈28 ms, SwiGLU pack ≈12 ms per token). Attempts to parallelize decode attention (`ONPU_CPU_DECODE_POOL=1`) measured 4.516 tok/s, i.e. no gain, and the production ChatGLM profile correctly leaves it off. [Clean evidence, thermal window and clock audit](docs/benchmark-rkllm-target-clean-maxclock-20261106.json).

## ChatGLM3 corrected public API — November 6

Ten unprofiled requests at128input/64output/context512 measured **2090.06ms first-token latency, 61.24 first-token prefill-proxy tok/s, and 3.70 decode tok/s**. First-visible-text latency is separately 2358.81ms; the initial generated token emits no text.

All26 recorded checks pass, including identical64-token cached and uncached replies, streaming, cancellation/recovery, repeated448/64 requests,511/1 edge and overflow rejection. The profile uses wide raw SwiGLU and phase-consistent4096-wide RMSNorm; it remains below publishedRKLLM94.61prefill/4.98decode. Independent pretrained/RKLLM quality and modelmaximum remain open. The parent hardware batch is still running the shared-worker comparison before restoration. [API evidence](docs/benchmark-chatglm-public-api-20261106.json).


**Metric correction, November 6:** ordinary API decode now uses generated-token timestamps, while `ttft_ms` retains first-visible-text latency and `first_token_ms` is reported separately. Earlier API decode rates used the first-visible-text interval and can be overstated when initial tokens emit no text. Historical values are retained with their original source epochs; they are not requalified by this correction. New ChatGLM API measurements are pending. [Failure and metric evidence](docs/benchmark-chatglm-api-metric-correction-20261106.json).


## ChatGLM3 public wide-SwiGLU backend — November 6

The guarded production backend completed ten unprofiled128/64/context-512 requests: **2034.51 ms TTFT,62.91 prefill-proxy tok/s and3.71 decode tok/s**. All32 full-vocabulary vectors match the saved private raw-packing candidate byte-for-byte. This uses `ONPU_WIDE_RAW_SWIGLU=1` with fused SwiGLU, preserves the original decode path, and contains no private kernel override.

RKLLM’s published target remains94.61prefill/4.98decode, so both gaps remain. API qualification and independent model quality are pending; this backend evidence does not replace a serving qualification. [Public-source results and hashes](docs/benchmark-chatglm-public-wide-20261106.json).


## Fresh local RKLLM baseline and CPU/NPU captures — November 6

Ran the existing Qwen3-0.6B W8A8 export with RKLLM1.3.1,128 input tokens and64 requested output tokens. Run1 is retained as warmup. Runs2/3 report SDK prefill344.51/375.75tok/s and decode16.91/16.52tok/s (63 decode steps), with TTFT372.36/341.54ms. SDK pure-prefill rates differ from the input/TTFT proxy. These stock-board local results are not the published maximum-frequency reference and do not replace any target-model row.

Separate diagnostic runs completed24 CPU register/operand snapshots (including SIMD),16 bounded ISA disassemblies and6 NPU submission captures: three cores for one K1024/N2048 projection in each phase. The captured prefill tile uses64 rows and bank0xa2; decode uses1 row and bank0xb1. CPU hot ranges include both FP16 FMA and widened FP32 FMA. These are representative shared-runtime observations, not captures of LFM,ChatGLM orMiniCPM3; no matching local exports were found for those models. Instrumented timings are excluded from performance comparisons. [Raw baseline/capture manifests and interpretation](docs/benchmark-rkllm-fresh-captures-20261106.json).


## ChatGLM3 raw SwiGLU packing — first model pair, November 6

Keeping raw INT32 gate/up results through SwiGLU and split-down input packing removes large float intermediates. The private candidate reuses both packed gate/up weight tiles; decode is unchanged.

| Mode | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| Vector-sigmoid control | 2584.95 | 49.52 | 3.698 |
| Raw-packing candidate | **2046.03** | **62.56** | 3.703 |
| Published RKLLM | 1352.94 | 94.61 | 4.98 |

Prefill improves 26.3% in this pair. All twelve generated 64-token sequences match, and both phases use native replay. Native prefill direct inputs fall 479→171, consistent with fewer transfers. This is a backend 128/64/context-512 experiment, not a selected API-row replacement. Replication, full-logit and API checks remain pending; the shared owner restored original sessions and fresh replies after the separate MiniCPM3 calibration timed out. [Raw evidence](docs/benchmark-chatglm-raw-pack-model-20261106.json).


## ChatGLM3 standalone vector sigmoid — preliminary model pair, November 6

Vectorizing only the existing materialized sigmoid improves the first matched backend pair. This is distinct from the previously rejected sigmoid/gate/up fusion. Stock settings, 128 uncached input tokens, 64 actual outputs and context 512; three warmups and three measurements per process.

| Mode | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| Fresh control | 2790.53 | 45.87 | 3.69 |
| Standalone vector sigmoid | **2615.85** | **48.93** | **3.73** |
| Published RKLLM | 1352.94 | 94.61 | 4.98 |

Prefill throughput improves 6.68% in this pair; all twelve warmup/measured 64-token sequences match exactly and both phases use native replay. CPU screening passes 84 byte-exact cases, including random float bits and exponent boundaries. The reverse pair also improves prefill: 2785.86→2597.92 ms (45.95→49.27 tok/s), with decode 3.709→3.697 tok/s. All 24 warmup/measured sequences across the four processes match. Both prefill pairs improve (6.68% and 7.23%); full-model logit checks and API qualification remain pending. No production/default or selected-row promotion. The candidate remains slower than RKLLM. [Raw model evidence](docs/benchmark-chatglm-vector-sigmoid-model-20261106.json) · [CPU checks](docs/benchmark-chatglm-vector-sigmoid-cpu-20261106.json).


## ChatGLM3-6B grouped split down projection — November 5, 2026

The grouped INT8 PC-chain down projection is **bit-exact** and a small but reproducible prefill win in a two-pair ABBA. The candidate stacks the three leading 4096-depth weight slices into one grouped PC chain and keeps the 1408 tail separate; a precompiled custom row-major dequantizer preserves the reference `(value*a)*w` rounding before the cross-group adds.

| ChatGLM3-6B, 128 in / 64 out / context 512 | TTFT, pair A / pair B | Prefill proxy | Decode |
|---|---:|---:|---:|
| Fresh control | 2811.0 / 2740.9 ms | 46.11 tok/s | 3.710 tok/s |
| Grouped split down projection | **2775.5 / 2679.7 ms** | **46.93 tok/s** | 3.717 tok/s |
| Published RKLLM reference | 1352.94 ms | 94.61 tok/s | 4.98 tok/s |

Pooled prefill improves **+1.77%**, pair A **+1.26%** and pair B **+2.23%**; decode changes +0.19% although the decode path is unchanged. All four 64-token generated ID arrays match. Prefill submissions fall **479 → 339** (exactly five fewer per layer for 28 layers) and captured CPU programs **1830 → 1466**, proving the grouped path executed rather than only being prepared. The cost is about **1.41 GB** of extra resident NPU weight memory. Keep `ONPU_INT8_GROUPED_SPLIT` default-off; it is not a selected-row replacement and remains far below RKLLM. The isolated 128×13696→4096 component is **1.88×** faster (96.63 → 51.28 ms). [ABBA](docs/benchmark-chatglm-grouped-split-abba-20261105.json) · [Component](docs/benchmark-chatglm-grouped-split-custom-dequant-micro-20261105.json) · [Exactness diagnostic](docs/benchmark-chatglm-grouped-split-diag-20261105.json).

A decode extension of the same grouped chain is rejected for speed. Allowing `rows=1` cuts decode submissions **14,301 → 10,773** and CPU programs **992 → 796** with exact IDs, but decode remains **3.7055 → 3.7073 tok/s** (+0.05%, within noise). Decode is weight-streaming bound, not submission bound, so the shipped path stays prefill-only. [Decode attempt](docs/benchmark-chatglm-grouped-decode-20261105.json).

## ChatGLM3-6B K-split rejection — November 5, 2026

The exact INT8 K-split candidate does **not** improve ChatGLM3. It keeps the original full-depth quantization scales, splits each K=4096 weight into two K=2048 NPU tasks, sums INT32 partials before dequantization, and adds the scalar decode loop. Generated 64-token IDs match the control exactly, but the measured request is slower:

| ChatGLM3-6B, 128 in / 64 out / context 512 | TTFT | Prefill proxy | Decode |
|---|---:|---:|---:|
| Fresh control | 2750 ms | 46.5 tok/s | 3.708 tok/s |
| K-split + scalar decode | 2792 ms | 45.8 tok/s | 3.619 tok/s |
| Published RKLLM reference | 1352.94 ms | 94.61 tok/s | 4.98 tok/s |

Prefill changes **−1.51%** and decode **−2.39%**. Decode NPU submissions rise from 14,301 to 26,838 because the two K tasks are submitted per projection. The control itself is below the historical 55.69/4.32 row because the governor held CPU4 at 1.2–1.8 GHz and CPU6/7 at 408–600 MHz during measurement; that is a separate clock-cohort caveat, not a causal claim. Reject this candidate and keep the selected row unchanged. [Raw reports, exact IDs, clocks and source evidence](docs/benchmark-chatglm-ksplit-reject-20261105.json).

The same run's decode profile (the prefill JIT did not enter native replay under `ONPU_REPLAY_PROFILE=1`) attributes the profiled 265 ms/token to NPU weight streaming: `1×24576×4096` 77.8 ms, `1×4096×4096` 65.7 ms, CPU attention 28.2 ms, `1×4608×4096` 16.9 ms and `1×2816×4096` 11.6 ms. This is a bandwidth/latency profile, not a new speed row; prefill still needs a native or task-level profile.

## Latest verified API results — November 5, 2026

Both models lead the published RKLLM rates in all ten measured requests. Pairs below are **RKLLM / oNPU**; bold marks the better measured value. These are exclusive runs with 128 uncached input tokens, 64 actual output tokens and context 512, with no board tuning. The original GPU model was temporarily unloaded with user authorization.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | ---: | ---: | ---: | ---: | :---: |
| Gemma4 | E2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 599.06 / **479.08** | 11.12 / **11.37** | — / — |
| DeepSeekOCR | 3B(A570M) | W8A8 / INT8 dense and expert projections + FP32 helpers | 128 | 64 | 701.21 / **617.63** | 31.60 / **37.24** | — / — |

| Model | Prefill proxy (tok/s), RKLLM / oNPU |
|---|---:|
| Gemma4 E2B | 213.67 / **267.18** |
| DeepSeekOCR 3B(A570M) | 182.54 / **207.24** |

Gemma4 passes 21 serving checks after the integration; its earlier resident-GPU cohort is retained separately. DeepSeekOCR passes 25 checks, including exact agreement with the backend on identical BOS-corrected input, three cached follow-ups, streaming, cancellation/recovery, sampled generation, 448/64 and 511/1 context cases, and overflow rejection. Its cached replies take 78–86 ms. All eleven expert blocks execute on the NPU. [Gemma4 API evidence](docs/benchmark-gemma4-api-current-20261105.json) · [DeepSeekOCR API evidence](docs/benchmark-deepseek-api-current-20261105.json).

DeepSeekOCR's arithmetic-changing path passes the predeclared 2% perplexity criterion on **2,048 fresh English targets from 64 disjoint prefixes**. Relative to the decoded-GGUF reference, the PPL ratio is **1.002935**, with a one-sided 95% upper bound of **1.008282**; against independent llama.cpp it is **1.004585**, upper **1.009623**. The legacy fixed-32 logit-distance gate still fails and is preserved unchanged. This qualifies the reported text-likelihood screen, not image/OCR, HF-FP16 or matched-RKLLM quality. [Quality protocol, all references and limits](docs/benchmark-deepseek-independent-quality-20261105.json).

The first API attempt used an incorrect response oracle: the legacy benchmark's leading whitespace token was mistaken for BOS. A fresh backend run on the API's exact input matches all ten earlier replies; that failed raw run remains incomplete, and a fresh full API run passed. [Oracle correction](docs/benchmark-deepseek-api-oracle-correction-20261105.json).

The main API was reloaded with current code, and both original models, settings and selection were restored with fresh replies. Validation: 573 app tests and 30 subtests passed (three skips), backend mypy passed 295 files, and backend plus app code/test lint passed. **18/21 dated candidates now lead both published timing rates.** Model-maximum context, full VLM quality and simultaneous generation remain unqualified.

## Update — November 4, 2026

The selected table includes the new Gemma4 packed lookup API cohort: **16/21 dated candidates lead both published rates; five timing gaps remain**. Gemma4 improves to 199.22 prefill / 11.40 decode tok/s; its prefill remains below RKLLM. The latest LFM GPU-packing experiments are exact but slower than the current CPU path (best GPU 2.262 ms versus CPU 1.471 ms including ownership synchronization). They are rejected and are not new model timings. Both experiment leases restored the original sessions and verified two fresh replies. [Latest primitive results](docs/benchmark-lfm450-gpu-pack-primitive-20261104.json).

The bounded SDK INT8 register test is now complete: changing only `FEATURE_GRAINS` 2→4 on one M128×N3072×K1024 core passes eight independent integer/canary checks and thirteen mixed cached-FP16 checks, but median latency increases from 1.24554 to 1.24919 ms (30 ABBA blocks, 60 calls per mode). Reject this field change; no model trial or public port follows. The owner restored both original sessions and verified two fresh replies. [Raw result and scope](docs/benchmark-lfm450-sdk-grain4-primitive-20261104.json).

The private row-major CPU scratch-layout variant also fails the speed screen: all 48 payload/scale comparisons pass, but hot latency is 0.59714 versus 0.58785 ms (1.58% slower), and pre-call cache-sweep latency is effectively tied at 1.21725 versus 1.21682 ms. Timings ran after serving restoration, using ordinary CPU RAM. Reject without a model trial; no public source or selected timing changes. [CPU screen](docs/benchmark-lfm450-row-major-scratch-20261104.json).

## Gemma4 CPU screens closed — November 4, 2026

The fresh five-flag profile still attributes about 98.3 ms of prefill to fused GELU packing. Two CPU-only candidates pass 64 numerical cases each but fail their speed screens. Denominator saturation improves the outlier-heavy fixture by only 4–6% and regresses the lower-magnitude fixture by about 13%. Interleaving quantization across the four scratch rows is effectively tied with the current loop. Both are rejected before any model run or production port. [All cases and retained timings](docs/benchmark-gemma4-closed-cpu-screens-20261104.json) · [Fresh phase profile](docs/benchmark-gemma4-side-querynorm-profile-20261104.json).

## Gemma4 small gate and query normalization: public API — November 4, 2026

Ten measured HTTP requests and all 19 serving checks pass at 128 input tokens, 64 output tokens and context 512. Native readiness proves 245 row transforms and 35 small-gate kernels, preserving 55 SDK projections, 35 fused aliases and both packed lookup fast paths. Decode retains the baseline execution path.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms), RKLLM / oNPU | Tokens/s, RKLLM / oNPU | memory(MB) |
| :--- | :---: | :---: | ---: | ---: | ---: | ---: | :---: |
| Gemma4 | E2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **599.06** / 642.49 | 11.12 / **11.40** | — / — |

Prefill proxy is **213.67** / 199.22 tok/s. API TTFT improves 6.15% against the preceding worker cohort; this is a separate-worker comparison. All ten decode rates exceed 11.12 tok/s, with a 2.48% median lead. Prefill still needs 43.43 ms less latency. Independent RKLLM quality and model-maximum context remain unqualified. Earlier API replies and the 448-input + 64-output boundary reply match; streaming, cancellation and recovery pass.

The first cached follow-up takes 363.97 ms versus 636.32 ms uncached, with identical tokens. This regresses from the preceding cohort's 183.67 ms. Only the first cached follow-up was measured; its cause and steady-state latency remain open. The app suite passes 530 tests and 30 subtests, with three skips; lint is clean. Original GPU residency is preserved, and final restoration is recorded with the batch evidence. [API measurements and cached regression](docs/benchmark-gemma4-side-querynorm-api-20261104.json) · [Executed sources](docs/benchmark-gemma4-side-querynorm-api-source-20261104.json).

## Gemma4 small gate and query normalization — November 4, 2026

One fresh reverse pair passes the3%TTFT/2%decode gates. The candidate uses the existing vector GELU kernel for the checked128×256auxiliary gate and the existing row dispatcher for four exact query-normalization sources. NPU commands and the qualified tile/packing recipe are fixed.

| Backend cohort | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| Fresh public tile/pack control | 650.97 | 196.63 | 10.650 |
| Private small-gate/query-norm candidate | **599.38** | **213.55** | 10.633 |
| Published RKLLM | 599.06 | 213.67 | 11.12 |

TTFT improves7.92%;decodechanges−0.16%. The candidate is0.32msabove the published target, effectivelytiedwithinvariation,notaverifiedwin. This is onepair,notcompleteABBA. All64savedfull-vocabularyvectors are independently rechecked bit-exact; allgeneratedsequences match. Prefillproves245rowtransforms/35smallgatekernels versus210/0control, with55SDK/35packs/35aliases/35attention8preserved;decode unchanged.

The public port is default-off through `ONPU_CPU_SMALL_GELU_PREFILL=1` and `ONPU_CPU_QUERY_NORM_ROWS=1`; it passes58CPUtests(1skip),mypy295files,lint,and29new-testrechecks including overlap fallbacks. The freshpublic-onlymodelnowpasses:608.93msTTFT/210.21prefill/10.58decode,32fullvectorsandallIDsbitexact. APIqualificationisinprogress;selectedAPIremains186.97/11.40. The precedingbatchrestoredoriginalswithtwofreshreplies;newpublic/API/profileleaseisactive. [Publicmodel](docs/benchmark-gemma4-side-querynorm-public-model-20261104.json). [All trials, numerical artifacts and port evidence](docs/benchmark-gemma4-side-querynorm-model-20261104.json).

## Gemma4 CPU packing and attention: public API — November 4, 2026

The public recipe passes ten measured requests and all19servingchecks atcontext512. Readiness proves35batched packs,35prefetch packs and35attention8kernels in prefill andnone in decode, alongside55SDK/210rows/35aliases andbothpackedlookupfastpaths.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms), RKLLM / oNPU | Tokens/s, RKLLM / oNPU | memory(MB) |
| :--- | :---: | :---: | ---: | ---: | ---: | ---: | :---: |
| Gemma4 | E2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **599.06** / 684.59 | 11.12 / **11.40** | — / — |

Prefill proxy is **213.67** / 186.97 tok/s. TTFT decreases2.25%from the preceding API cohort; separate-worker variation remains, while the private paired backend result independently supports the recipe. Allten measureddecode rates exceed11.12, with2.55%medianlead. Prefillstillneeds85.53mslesslatency; independentquality/modelmaximumareunqualified. PriorAPI and448+64boundaryreplies match, andcachedfollow-up/streaming/cancellation/recovery pass. App525tests/3skips/30subtests andlintpass. OriginalGPUresidentidle; the owner retained oneleaseforthefollowuppair,thenrestoredoriginalsessions/settings/selectionwithtwofreshreplies. [Full API evidence](docs/benchmark-gemma4-cpu-tiles-api-20261104.json) · [Executed sources](docs/benchmark-gemma4-cpu-tiles-api-source-20261104.json).

## Gemma4 CPU packing and attention: private paired result — November 4, 2026

Four fresh processes complete ABBA, with six measured128/64/context512requests each. Both pairs pass3%TTFT/2%decode gates: TTFT reductions5.68% and7.47%, decode changes−0.13%/+0.14%. All128full-vocabulary vectors and generated sequences are exact.

| Backend cohort | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| Public packed-lookup controls | 664.19 | 192.72 | 10.608 |
| Private combined CPU recipe | **632.93** | **202.23** | 10.611 |
| Published RKLLM | 599.06 | 213.67 | 11.12 |

The recipe combines SDK tanh packing with C4prefetch16/shared four-vector exp2/bounded quantization and eight-query attention tiles. Original NPU commands,55SDKcalls,210rowtransforms and35FFN aliases remain intact. Candidate prefill proves35batched packs,35prefetch packs and35attention8kernels; decode has none. This is a combined-recipe backend gain, still below both published rates in this backend harness. Selected API remains182.77prefill/11.42decode; those API rates cannot be mixed with these backend rates.

The public port is opt-in through `ONPU_SWIGLU_BATCHED_PACK=1`, `ONPU_SWIGLU_C4_PREFETCH=16` and `ONPU_CPU_PREFILL_WIDE_TILE=1`, restricted to checked layouts/shapes. Public CPU checks pass42tests(4skips),mypy295files,lint and24independent packet/scale cases. The fresh public-only model now passes:625.71msTTFT/204.57prefill/10.63decode,32full-vocabularyvectors and allIDs exact,all native counts retained. The guarded API profile is now under isolated HTTP qualification;selectedAPIremains182.77/11.42. The preceding ABBA batch restored originals with two fresh replies;the new public/API lease remains active. [Public model](docs/benchmark-gemma4-cpu-tiles-public-model-20261104.json) · [All trials, exactness, paired gates and port evidence](docs/benchmark-gemma4-cpu-tiles-model-20261104.json).

## Gemma4 packed-recipe phase profile — November 4, 2026

A separate native diagnostic run completes two measured requests after three warmups, with generated token IDs matching the public packed backend. Counters exclude warmup. Per prefill request: fused GELU pack122.54ms, SDK projections100.23ms, CPUattention89.76ms and the main down-projectiongroup88.94ms. Decode is dominated by the wide output/projectiongroup37.19ms perstep. These are instrumented execution groups, not new speed results or independent gains to add together.

The prepared attention query/channel variants pass128exact CPU cases. A private four-vector exp2/bounded-quantization extension for SDK tanh packing passes48packet/scale cases against the independent oracle. Component timings are now complete: attention8-query/channel2 is about8%faster, predicting only~1%requestgain. Shared exp2 alone regresseshidden6144; combined C4prefetch16+sharedexp2/boundedquant improves packing5.82→4.33ms(hidden6144) and9.60→6.36ms(hidden12288). A fresh combined-recipe ABBA now tests the model; production sources and selectedAPI182.77/11.42remain unchanged. [All CPU cases and trials](docs/benchmark-gemma4-cpu-tiles-packing-20261104.json). Source review rules out a proposed sliding-window guard change because the public wrapper already canonicalizes windows covering the allocated context. [Current phase evidence](docs/benchmark-gemma4-packed-profile-20261104.json).

## Gemma4 packed lookup: public API — November 4, 2026

The revised public main/side packed lookup profile passes ten measured requests and all 19 serving checks at context 512. Both helpers execute without fallback, with two native lookups per phase; SDK55, row210 and all35 fused FFN aliases remain proved.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms), RKLLM / oNPU | Tokens/s, RKLLM / oNPU | memory(MB) |
| :--- | :---: | :---: | ---: | ---: | ---: | ---: | :---: |
| Gemma4 | E2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **599.06** / 700.33 | 11.12 / **11.42** | — / — |

Prefill proxy: **213.67** / 182.77 tok/s. TTFT is **8.41% lower** than the preceding API cohort; this is a separate-worker comparison. All ten decode measurements exceed 11.12 tok/s, with a 2.72% median lead. Prefill still needs 101.27 ms less latency. Independent RKLLM quality and model-maximum context remain unqualified.

Previous API replies and the 448-input + 64-output boundary reply match exactly. Cached first reply is162.55ms versus727.31ms uncached; streaming, cancellation and recovery pass. Public backend separately matches all32×262144saved logits. GPU residency is preserved; simultaneous generation is unqualified. Both original sessions, options, settings and selection are restored, with two fresh replies; no board settings changed. [API measurements and native proof](docs/benchmark-gemma4-packed-api-20261104.json) · [Executed sources](docs/benchmark-gemma4-packed-api-source-20261104.json).

## Gemma4 packed embedding follow-up — November 4, 2026

The latest completed private combined-lookup backend screen uses exact packed lookups for both embedding tables. These figures are separate from the selected API cohort:

| Gemma4 E2B cohort | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| Published RKLLM | 599.06 | 213.67 | 11.12 |
| Previous SDK-fusion API | 764.61 | 167.41 | **11.23** |
| Fresh SDK-fusion backend control | 776.32 | 164.88 | 10.375 |
| Private combined-lookup backend candidate | 674.78 | 189.69 | 10.627 |
| Revised public combined-lookup backend | 696.52 | 183.77 | 10.617 |

The candidate reduces TTFT by **13.08%** against its fresh backend control. All 32 × 262,144 saved logits and generated sequences match. This is one reverse pair, not a complete ABBA comparison or API qualification; prefill still trails RKLLM. The API decode lead is small and needs repetition. Independent RKLLM quality and model-maximum context remain unqualified.

Actual-checkpoint CPU tests match row and scaled bits across segment boundaries and active lengths 1/17/127/128. Main lookup reduces 128-row CPU time from 12.38 to 0.74 ms. Sixteen separate side-chunk wrappers are rejected as slower; one whole-table lookup reduces side lookup from 20.94 to 2.48 ms.

The opt-in public `--cpu-q8-side-embedding` implementation adds explicit positive-zero canonicalization and source-weight, geometry and training fallback guards. It passes 10 CPU tests (1 skipped), mypy over 295 files, lint, four actual-checkpoint row cases and signed-zero/nonfinite/extreme-quant/invalid-ID oracles. The fresh public full-model test now passes: six measured requests give 696.52 ms TTFT / 183.77 prefill / 10.617 decode, with the fixed 32-vector hash, all token IDs, SDK/row/fusion proofs and both lookup fast paths without fallback. This is a separate source cohort; API qualification has since passed in the packed-lookup API cohort above. [Public backend report](docs/benchmark-gemma4-packed-public-model-20261104.json). Both original sessions were restored with two fresh replies after the completed batch. [Measurements, semantic correction and public-port evidence](docs/benchmark-gemma4-whole-embedding-20261104.json).

## Gemma4 SDK fusion: public API — November 4, 2026

The public flag and its guarded API profile both qualify. The fresh backend model matches all 32×262144 reference logits; the fresh HTTP worker completes ten measured 128/64/context512 requests and all 19 serving checks.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms), RKLLM / oNPU | Tokens/s, RKLLM / oNPU | memory(MB) |
| :--- | :---: | :---: | ---: | ---: | ---: | ---: | :---: |
| Gemma4 | E2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **599.06** / 764.61 | 11.12 / **11.23** | — / — |

Prefill proxy is **213.67** / 167.41 tok/s. The API's median TTFT is 16.88% below the preceding 919.91 ms cohort, with identical deterministic replies; the paired backend ABBA separately establishes the recipe's repeatable gain. All ten measured decode requests exceed the published 11.12 tok/s reference in this worker, but the approximately 1% margin and independent output-quality qualification remain open. Prefill still needs 165.55 ms less latency to match the reference.

Cached first reply is 162.85 ms versus 760.74 ms uncached, with identical tokens. Streaming, cancellation/recovery and 448-input plus 64-output replies pass, and the boundary reply matches the earlier API exactly. Native proof confirms 35 fused SDK blocks, 55 SDK projections, 210 row transforms, and 35 four-row packed-output aliases in prefill, with baseline decode. Context512, one worker and GPU residency only are qualified; model maximum and simultaneous generation remain open. Original sessions are restored with two fresh replies; the existing controller is preserved, and a new app process loads this profile. [Public model evidence](docs/benchmark-gemma4-sdk-gelu-public-model-20261104.json) · [Full API evidence](docs/benchmark-gemma4-sdk-gelu-api-20261104.json).

## Gemma4 SDK-preserving FFN fusion — November 4, 2026

The new combined recipe preserves the fast SDK projections while fusing dequantization, tanh-GELU and down-input packing. Four fresh backend processes complete ABBA order, with six measured128/64/context512requests each.

| Mode | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
| :--- | ---: | ---: | ---: |
| Current public SDK + rows | 891.13 | 143.64 | 10.379 |
| Combined private fusion | **768.86** | **166.48** | 10.375 |
| Published RKLLM | 599.06 | 213.67 | 11.12 |

The two pairs reduce TTFT by16.73% and13.65%; decode changes−0.34% and+0.26%, passing the fixed gates. All128full-vocabulary vectors and36generated sequences are exact. Candidates prove55SDKprojections,35fused packs/output aliases and35packs in teacher prefill; decode remains on the baseline. CPU48packet checks and NPU16operator/20FP16health checks also pass. This is a combined-recipe result, not attribution to one flag, and remains below RKLLM. The backend path is now ported behind the default-off `--fused-gelu-sdk-prefill` flag (with `--fused-gelu-ffn`). Both public CPU sources and ELF binaries match the private prototype exactly; 41 CPU tests, 3 skips and 45 subtests pass, as do mypy over 295 files and lint. The subsequent public-model/API qualification is complete and is reported in the SDK-fusion API section above; it measures 167.41 prefill / 11.23 decode tok/s. Original sessions are restored with two fresh replies. [Complete model and operator evidence](docs/benchmark-gemma4-sdk-gelu-model-20261104.json).

## Gemma4 earlier row-preparation API — November 4, 2026

The new checkpoint-guarded profile completes ten ordinary HTTP requests and all 19 serving checks at context 512. It uses the public SDK and row-preparation paths, with native execution proved before READY.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms), RKLLM / oNPU | Tokens/s, RKLLM / oNPU | memory(MB) |
| :--- | :---: | :---: | ---: | ---: | ---: | ---: | :---: |
| Gemma4 | E2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **599.06** / 919.91 | 11.12 / **11.20** | — / — |

Prefill proxy: **213.67** / 139.14 tok/s. Nine of ten decode requests exceed the published reference, but the 0.74% median margin is within observed variation and is not a certified win. Prefill remains slower. The first cached reply is 170.75 ms versus 945.81 ms uncached, with identical tokens. Streaming, cancellation/recovery and the 448-input plus 64-output boundary pass. The 4.75 GiB admission budget has a separate 2 GiB reserve and requires the exact hash, geometry and recipe. Original GPU residency is preserved; simultaneous generation, independent quality and model maximum remain unqualified. Original sessions are restored with two fresh replies; the existing controller is preserved and a new app process loads this profile. [Full API, execution-proof and memory evidence](docs/benchmark-gemma4-api-20261104.json).

## Gemma4 public row preparation: paired result — November 4, 2026

Four fresh public-backend processes complete ABBA order, with 24 measured 128-input/64-output requests at context 512. The existing `--cpu-exact-rows` flag is the only difference; SDK prefill and all other runtime settings are fixed.

| Mode | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
| :--- | ---: | ---: | ---: |
| SDK control | 998.55 | 128.19 | 10.366 |
| Public row preparation | **897.13** | **142.68** | 10.361 |
| Published RKLLM | 599.06 | 213.67 | 11.12 |

TTFT improves 7.47% and 11.25% in the two pairs; decode changes −0.26% and +0.07%, passing the predeclared gates. All 128 full-vocabulary vectors (32 per process) and 36 generated sequences, including warmups, match exactly. Both candidate serving and teacher prefill prove 210 rewritten calls; controls and decode prove zero. Bold compares the two oNPU modes; RKLLM remains faster in both phases. API, independent quality and model-maximum qualification remain open. Original sessions are restored with two fresh replies. [Complete public ABBA evidence](docs/benchmark-gemma4-public-rows-abba-20261104.json).

## Gemma4 normalization row preparation — November 4, 2026

The SDK-plus-row candidate measures **899.16 ms TTFT / 142.36 prefill-proxy tok/s / 10.37 decode tok/s** across six 128-input/64-output requests at context 512. All 32×262144 logits and generated sequences match exactly. Both serving prefill and the full-logit teacher prove 210 rewritten calls, with no decode rewrites. The earlier SDK cohort measured 997.53 ms; this 9.86% difference is a separate-cohort screen, with fresh paired qualification still pending. It remains below RKLLM's 213.67 prefill / 11.12 decode tok/s.

The seven reviewed source hashes and fixtures are now ported to the existing opt-in `--cpu-exact-rows` path. All seven public binaries match the measured prototype byte-for-byte. CPU checks pass: 59 tests, 2 skips and 45 subtests; mypy checks 295 source files and lint passes. The full-model timings retain their prototype source epoch; fresh public-path model/API timings, independent quality and model-maximum context remain open. Original sessions are restored with two fresh replies. [CPU evidence](docs/benchmark-gemma4-norm-rows-cpu-20261104.json) · [Model, port and validation evidence](docs/benchmark-gemma4-norm-rows-model-20261104.json).

## Gemma4 explicit-scale GQA CPU screen — rejected, November 4, 2026

Reusing K/V loads across eight query heads at Gemma4's score scale1.0 passes24bit-exact cases, including partial rows and poisoned future cache entries. Isolated128-row CPU timing is slower:2.027→2.182ms at head width256 and3.752→4.096ms at512. Reject before a model trial; no attention default changes. [Exactness and paired component timings](docs/benchmark-gemma4-gqa-scale1-20261104.json).

## Gemma4 SDK prefill selection — November 4, 2026

Selecting the existing qualified SDK path for55prefill projections reduces median TTFT from1075.97to997.53ms (**7.29%lower**) in a fresh candidate/control pair under one lease. Prefill proxy is118.96→128.32tok/s; decode is10.325→10.374tok/s. Each mode has six measured128/64/context512requests after three warmups. All32×262144logits and generated sequences are exact; SDKcalls are55in candidate prefill,0in control anddecode.

This is one pair,not a completeABBA/confidence qualification. It remains belowRKLLM213.67prefill/11.12decode; ordinaryAPI/independentquality/modelmaximum remainopen and selecteddatedrows stayunchanged. Original sessions are restored with two fresh replies. [Raw pair,source and numerical evidence](docs/benchmark-gemma4-sdk-runtime-20261104.json) · [Updated native profile](docs/benchmark-gemma4-runtime-profile-20261104.json).

## Gemma4 combined runtime recipe — November 4, 2026

The current backend recipe completes six measured128/64/context512requests at **1140.22ms TTFT /112.26prefill-proxy tok/s /10.38decode tok/s**. All32×262144logits and generated sequences match the established control exactly. Native execution proves111prefill/87decode output borrows, static-prefill variables[], and scalar decode with no Tensor input roots. The recipe enables existing guarded transfer/CPU-token/static-prefill/scalar-loop options.

The earlier current-source control measured1163.01ms/7.97decode; cohorts and observed CPU frequencies differ, so the apparent30%decode increase is not a controlled causal estimate. The candidate remains below published RKLLM213.67prefill/11.12decode and does not replace the dated selected146.53/9.58row or combine its prefill with another cohort's decode. Paired measurement,ordinary API,independent quality and model maximum remain open. Original sessions are restored with two fresh replies. [Full numerical,placement,clock and timing evidence](docs/benchmark-gemma4-runtime-recipe-20261104.json).

## Gemma4 GPU INT8 output-head screen — rejected, November 4, 2026

A signed INT8/INT32 GPU GEMV at245760×1536 passes four full-output integer checks (random,zero,alternatingextremes,all127). Resident-buffer median is19.35ms; including CPUinput/output is31.56ms. This exceeds the separate NPUhead primitive's roughly13ms, so reject this GPUplacement implementation. These are synthetic component cohorts, not a matched engine/model comparison. Both serving sessions remain ready with options/selection preserved; no NPU lease was needed. [GPU evidence](docs/benchmark-gemma4-gpu-int8-head-20261104.json).

## Gemma4 narrow output-head chain primitive — November 4, 2026

At the separately qualified8128-columns-per-core width, ten original INT8 tiles can run as one three-core PC chain. Eight changed-input integer/canary checks and thirteen mixed cached-FP16 checks pass. Median total primitive time is14.479ms for ten ordinary Python runtime calls versus12.147ms for one chain (16.11%lower). This control includes Python overhead, unlike native model replay; a C-to-C submission comparison is required before estimating model benefit. No full-model/quality/API win or production change. Original sessions are restored with two fresh replies. [Primitive evidence and limits](docs/benchmark-gemma4-head-narrow-chain-primitive-20261104.json). The follow-up C-to-C comparison passes all checks and measures13.125→12.056ms (8.14%lower,1.07msabsolute), below the predeclared10%primitive threshold for integration. Keep the chain private; this does not close the model gap. A prior C-wrapper compilation failure is retained separately. [Native comparison](docs/benchmark-gemma4-head-native-chain-20261104.json).

## Gemma4 control INT8→FP16 diagnostic — November 4, 2026

A control-only test saves the first failing transition: FP16 is exact before INT8; the original M1/N24576/K1536 INT8 tile is integer-exact, but the next cached M1/N192/K512 FP16 output differs in all192words (maximum absolute error0.0078125). Full actual/reference arrays are saved. Its symptom resembles the documented per-core8192 mixed-precision hazard atK1024; this extends the observation toK1536, without establishing a cause or an INT8-only Gemma4 model failure. No chain or timing executes; raw report remains failed. Original sessions are restored with two fresh replies. [Saved arrays and interpretation](docs/benchmark-gemma4-int8-fp16-transition-20261104.json). A separate smaller-width qualification (totalN24384,8128/core,K1536) passes ten integer tiles and all eleven saved FP16 transitions. This is a primitive compatibility result, not a timing or model win. [Narrow transition](docs/benchmark-gemma4-narrow-transition-20261104.json).

## Gemma4 output-head chain primitive — stopped, November 4, 2026

CPU preflight verifies30original INT8 bodies and bounded PC links. Hardware stops after the ten-call unmodified control: its INT32 output/canary passes, but the following cached-FP16 health check fails. The chained candidate never executes and no timing result exists. Preserve the failed/incomplete report and stop further chain work pending control-transition diagnosis; no runtime/default or selected row changes. Original sessions are restored with two fresh replies. [Failure scope](docs/benchmark-gemma4-head-chain-primitive-20261104.json).

## Gemma4 raw GELU fusion — rejected, November 4, 2026

Broader fusion passes32exact CPU packet/scale cases and cuts the linked ordinary-RAM CPU chain by46.78%at width6144 and65.46%at12288. In the complete model, however, candidate median TTFT is1184.82ms versus1163.01ms for the preceding control (1.88%slower); decode is7.992 versus7.973tok/s. All32×262144logits and generated sequences match exactly, with35raw GELU calls proved in both phases. The first control was reused across leases; the unstarted reverse pair is skipped for futility. Reject production promotion and retain all measured losses. Original sessions are restored with two fresh replies. [CPU evidence](docs/benchmark-gemma4-raw-gelu-cpu-20261104.json) · [Model evidence](docs/benchmark-gemma4-raw-gelu-model-20261104.json).

## Gemma4 GELU full-model screen — rejected, November 4, 2026

The first fresh-process control/candidate pair completes twelve measured128/64/context512 requests. Median TTFT falls only1.11% (1163.01→1150.11ms), below the predeclared3%minimum in each pair; decode is7.973/7.995tok/s. All32×262144full-vocabulary vectors and every generated sequence are bit-exact. Candidate prefill proves35pooled GELU calls; decode kernels are unchanged. Stop the unstarted reverse pair for futility and reject standalone promotion. Original sessions are restored with two fresh replies. This is no RKLLM win and leaves selected rows unchanged. [Model and numerical evidence](docs/benchmark-gemma4-gelu-model-20261104.json).

## Gemma4 current native profile — November 4, 2026

A current-source diagnostic completes three warmups and two measured 128/64 requests at context512, exporting the generated CPU kernels. Unlike the old selected cohort, CPU pooling and prefill workers are active. Native prefill costs per measured request include GELU 210.96 ms, CPU attention 132.94 ms, quantization 118.47 ms and the 12288×1536 NPU projection family 187.49 ms. These are instrumented diagnostic costs; selected performance rows remain unchanged. Persistent-worker reuse alone saves 2–5% in CPU components. Combining it with the existing guarded exact exp2 shortcut passes 40 bit-exact cases and reduces full128-row ordinary-RAM GELU from 1.112→0.663 ms (depth6144) and 2.183→1.331 ms (depth12288), about39–40%. This is a private component candidate; full-model numerical/performance and serving qualification remain pending. [CPU candidate](docs/benchmark-gemma4-gelu-cpu-20261104.json). Both original sessions are restored and two fresh replies verified. [Profile and source inventory](docs/benchmark-gemma4-current-profile-20261104.json).

## Latest selected model timings — November 4, 2026

Pairs are **RKLLM / oNPU**; bold marks the better measured median. These are dated measured candidates at 128 uncached input tokens, 64 actual output tokens and context 512. Selected median rates lead both references on **18/21 models**. They do not establish matched RKLLM quality or current-source performance for every row. Gemma3n uses the new cached-ready API3 cohort (9/10 prefill and 10/10 decode requests lead); other measured source epochs are retained. Gemma4 and DeepSeekOCR use the current November 5 API cohorts; all ten requests per model lead both published rates. DeepSeekOCR passes the separately reported text-likelihood screens while its legacy logit-distance gate remains failed. Memory is omitted where a comparable measurement is unavailable.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | ---: | ---: | ---: | ---: | :---: |
| Qwen2 | 0.5B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 145.90 / **141.62** | 41.58 / **48.78** | — / — |
| MiniCPM4 | 0.5B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 135.29 / **130.07** | 45.34 / **57.56** | — / — |
| Qwen3 | 0.6B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 199.09 / **184.83** | 32.91 / **40.48** | — / — |
| TinyLLAMA | 1.1B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 243.93 / **235.18** | 24.43 / **27.04** | — / — |
| Qwen2.5 | 1.5B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 378.31 / **355.97** | 16.69 / **17.42** | — / — |
| RWKV7 | 1.5B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 634.34 / **563.90** | 13.82 / **15.12** | — / — |
| InternLM2 | 1.8B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 380.14 / **339.19** | 15.45 / **16.16** | — / — |
| Gemma2 | 2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 598.41 / **543.21** | 10.37 / **10.68** | — / — |
| Gemma3n | 2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 1124.51 / **1051.50** | 9.91 / **10.64** | — / — |
| TeleChat2 | 3B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 618.48 / **536.70** | 10.18 / **10.45** | — / — |
| Phi3 | 3.8B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 1017.28 / **748.45** | 7.45 / **7.68** | — / — |
| MiniCPM3 | 4B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **1408.49** / 3503.60 | **5.94** / 5.42 | — / — |
| ChatGLM3 | 6B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **1352.94** / 2298.50 | **4.98** / 4.32 | — / — |
| Qwen3-VL | 2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 383.62 / **361.86** | 14.98 / **16.08** | — / — |
| DeepSeekOCR | 3B(A570M) | W8A8 / INT8 dense and expert projections + FP32 helpers | 128 | 64 | 701.21 / **617.63** | 31.60 / **37.24** | — / — |
| Qwen3.5 | 0.8B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 587.74 / **427.96** | 27.05 / **30.94** | — / — |
| Qwen3.5 | 2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 776.95 / **544.88** | 13.59 / **14.39** | — / — |
| Qwen3.5 | 4B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 2068.88 / **1263.09** | 6.22 / **6.48** | — / — |
| Gemma4 | E2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 599.06 / **479.08** | 11.12 / **11.37** | — / — |
| LFM2.5-VL | 450M | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **102.74** / 105.85 | 62.16 / **69.68** | — / — |
| Spark-X2.5 | 1.7B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 386.23 / **351.24** | 15.61 / **15.81** | — / — |

Prefill proxy is `128000 / median TTFT(ms)`; VLM rows below measure the text decoder.

| Model | Size | Prefill proxy(tok/s), RKLLM / oNPU |
| :--- | :---: | ---: |
| Qwen2 | 0.5B | 877.31 / **903.82** |
| MiniCPM4 | 0.5B | 946.12 / **984.11** |
| Qwen3 | 0.6B | 642.93 / **692.53** |
| TinyLLAMA | 1.1B | 524.74 / **544.27** |
| Qwen2.5 | 1.5B | 338.35 / **359.58** |
| RWKV7 | 1.5B | 201.78 / **226.99** |
| InternLM2 | 1.8B | 336.72 / **377.37** |
| Gemma2 | 2B | 213.90 / **235.64** |
| Gemma3n | 2B | 113.83 / **121.73** |
| TeleChat2 | 3B | 206.96 / **238.50** |
| Phi3 | 3.8B | 125.83 / **171.02** |
| MiniCPM3 | 4B | **90.88** / 36.53 |
| ChatGLM3 | 6B | **94.61** / 55.69 |
| Qwen3-VL | 2B | 333.66 / **353.73** |
| DeepSeekOCR | 3B(A570M) | 182.54 / **207.24** |
| Qwen3.5 | 0.8B | 217.78 / **299.09** |
| Qwen3.5 | 2B | 164.75 / **234.91** |
| Qwen3.5 | 4B | 61.87 / **101.34** |
| Gemma4 | E2B | 213.67 / **267.18** |
| LFM2.5-VL | 450M | **1245.86** / 1209.23 |
| Spark-X2.5 | 1.7B | 331.41 / **364.43** |

Remaining selected timing gaps: LFM2.5-VL prefill, MiniCPM3 and ChatGLM3. Spark-X2.6 variants and LFM3 remain additional pending work. Independent quality and model-maximum contexts remain open; MiniCPM3 has a failed independent quality screen. [Per-model source cohorts and qualification](docs/benchmark-model-status.json) · [Remaining-gap evidence](docs/benchmark-remaining-gap-index-20261105.json).

## Hugging Face download ranking — November 5, 2026

The selected rows above, reordered by Hugging Face downloads in descending order. `Downloads` is the public API's trailing-30-day count; `All-time` is cumulative. Checkpoints are the catalog candidates in `docs/benchmark-catalog.json`; downloaded variants may differ from the measured checkpoint. This ranking is informational and does not replace the measured ordering above. Pairs remain **RKLLM / oNPU**; bold marks the better measured median.

| # | Model | Size | Hugging Face checkpoint | Downloads (30d) | All-time | TTFT (ms) | Decode (tok/s) | Prefill (tok/s) |
|--:|:---|:---:|:---|---:|---:|---:|---:|---:|
| 1 | Qwen3 | 0.6B | `Qwen/Qwen3-0.6B` | 22,322,522 | 259,221,832 | 199.09 / **184.83** | 32.91 / **40.48** | 642.93 / **692.53** |
| 2 | Qwen3.5 | 4B | `Qwen/Qwen3.5-4B` | 5,899,832 | 56,643,633 | 2068.88 / **1263.09** | 6.22 / **6.48** | 61.87 / **101.34** |
| 3 | Qwen2.5 | 1.5B | `Qwen/Qwen2.5-1.5B-Instruct` | 4,681,341 | 226,953,532 | 378.31 / **355.97** | 16.69 / **17.42** | 338.35 / **359.58** |
| 4 | Qwen3.5 | 0.8B | `Qwen/Qwen3.5-0.8B` | 3,670,721 | 23,386,919 | 587.74 / **427.96** | 27.05 / **30.94** | 217.78 / **299.09** |
| 5 | Qwen3.5 | 2B | `Qwen/Qwen3.5-2B` | 3,388,358 | 21,582,850 | 776.95 / **544.88** | 13.59 / **14.39** | 164.75 / **234.91** |
| 6 | Gemma4 | E2B | `google/gemma-4-E2B-it` | 3,238,301 | 23,520,622 | 599.06 / **479.08** | 11.12 / **11.37** | 213.67 / **267.18** |
| 7 | DeepSeekOCR | 3B(A570M) | `deepseek-ai/DeepSeek-OCR` | 2,013,148 | 38,411,253 | 701.21 / **617.63** | 31.60 / **37.24** | 182.54 / **207.24** |
| 8 | Qwen3-VL | 2B | `Qwen/Qwen3-VL-2B-Instruct` | 1,281,218 | 219,730,055 | 383.62 / **361.86** | 14.98 / **16.08** | 333.66 / **353.73** |
| 9 | TinyLLAMA | 1.1B | `TinyLlama/TinyLlama-1.1B-Chat-v1.0` | 946,492 | 51,282,461 | 243.93 / **235.18** | 24.43 / **27.04** | 524.74 / **544.27** |
| 10 | Phi3 | 3.8B | `microsoft/Phi-3-mini-4k-instruct` | 324,402 | 31,891,587 | 1017.28 / **748.45** | 7.45 / **7.68** | 125.83 / **171.02** |
| 11 | Qwen2 | 0.5B | `Qwen/Qwen2-0.5B-Instruct` | 246,749 | 9,043,698 | 145.90 / **141.62** | 41.58 / **48.78** | 877.31 / **903.82** |
| 12 | Gemma2 | 2B | `google/gemma-2-2b-it` | 135,085 | 12,192,679 | 598.41 / **543.21** | 10.37 / **10.68** | 213.90 / **235.64** |
| 13 | LFM2.5-VL | 450M | `LiquidAI/LFM2.5-VL-450M` | 49,133 | 1,106,006 | **102.74** / 105.85 | 62.16 / **69.68** | **1245.86** / 1209.23 |
| 14 | ChatGLM3 | 6B | `THUDM/chatglm3-6b` | 37,820 | 6,339,351 | **1352.94** / 2298.50 | **4.98** / 4.32 | **94.61** / 55.69 |
| 15 | Gemma3n | 2B | `google/gemma-3n-E2B-it` | 36,481 | 3,986,814 | 1124.51 / **1051.50** | 9.91 / **10.64** | 113.83 / **121.73** |
| 16 | MiniCPM3 | 4B | `openbmb/MiniCPM3-4B` | 10,669 | 598,730 | **1408.49** / 3503.60 | **5.94** / 5.42 | **90.88** / 36.53 |
| 17 | MiniCPM4 | 0.5B | `openbmb/MiniCPM4-0.5B` | 8,353 | 338,857 | 135.29 / **130.07** | 45.34 / **57.56** | 946.12 / **984.11** |
| 18 | InternLM2 | 1.8B | `internlm/internlm2-chat-1_8b` | 6,350 | 355,932 | 380.14 / **339.19** | 15.45 / **16.16** | 336.72 / **377.37** |
| 19 | Spark-X2.5 | 1.7B | `XHToken/Spark-X2.5-1.7B` | 2,447 | 13,350 | 386.23 / **351.24** | 15.61 / **15.81** | 331.41 / **364.43** |
| 20 | TeleChat2 | 3B | `Tele-AI/TeleChat2-3B` | 823 | 248,254 | 618.48 / **536.70** | 10.18 / **10.45** | 206.96 / **238.50** |
| 21 | RWKV7 | 1.5B | `RWKV/RWKV7-Goose-World3-1.5B-HF` | 279 | 7,011 | 634.34 / **563.90** | 13.82 / **15.12** | 201.78 / **226.99** |

Counts were queried from `https://huggingface.co/api/models/<repo>?expand[]=downloads&expand[]=downloadsAllTime` on 2026-11-05.

## LFM2.5-VL 450M current baseline and rejected decode-wait pair — November 3, 2026

A fresh stock API baseline completes 10 requests and 18 checks at context 512: median **1071.78 prefill-proxy / 69.95 decode tok/s**. It does not replace the selected dated 1209.23 / 69.68 row.

| Paired mode | Prefill proxy (tok/s) | Decode (tok/s) | Status |
| :--- | ---: | ---: | :--- |
| Control | 1096.65 | 69.689 | 10 requests completed |
| Decode-wait candidate | 1099.85 | 69.720 | Timing candidate rejected |
| Published RKLLM | 1245.86 | 62.16 | Reference |

All eight warmups, 20 measured requests and two 64×65536 output checks completed; both modes are bit-exact and their argmax tokens match the API text. The saved report nevertheless ends invalid with HTTP 500 on a later one-token cached check: its diagnostic guard expected a decode wait event although no decode loop ran. Independent block analysis shows about 0.3% TTFT change and near-zero decode difference, with the five-block bootstrap interval spanning −10.57% to +14.08%; reject and preserve the raw failure. This is not a numerical failure or a model win.

The separate CPU interleaved-quantization prototype passes 48 exact packet/scale cases; hot timing changes 0.59734→0.58919 ms and the pre-call cache-sweep timing 1.24190→1.23300 ms. These small ordinary-CPU-RAM component results are rejected before hardware/model timing; they are not DMA-mapped and do not establish a model benefit. A prior synthetic width-3072 GPU FFN helper result does not establish behavior of the current width-4608 CPU packer. The follow-up native phase profile is now recorded below; selected LFM rows remain unchanged. [Baseline, rejected pair, exact arrays, CPU screen and restoration](docs/benchmark-lfm450-current-investigation-20261103.json).

## LFM2.5-VL current phase profile — November 3, 2026

A fresh instrumented context-512 diagnostic (3 warmups, 3 measured 128/64 requests) has median 103.666 ms TTFT, 1234.73 prefill-proxy tok/s and 69.491 decode tok/s. Native C prefill spans 99.071–115.853 ms across requests; Python-inclusive native-call overhead is about 0.305–0.465 ms. The dominant measured native prefill families are the 9216×1024 SDK gate (16.38–20.27 ms), CPU SwiGLU packing (15.20–17.11 ms), and 1024×2048 projection (12.62–15.06 ms). Timers are inclusive and overlap, so do not add them. This is diagnostic evidence, not an unprofiled candidate or a replacement for the selected dated row.

A private CPU flat-pointwise prototype passes 16 exact checks across four generated C sources, including finite, zero, nonfinite and overlap-fallback cases. Isolated ordinary-RAM component timings after restoration are F16 conversion 0.03175→0.02900 ms, add2 0.07173→0.03978 ms, add4 0.10196→0.05287 ms, and copy 0.02778→0.02147 ms. Inventory counts imply about 1.34 ms of component savings, not a model-level result; these buffers are not DMA-mapped and no public code changed. [Profile, source pins and CPU evidence](docs/benchmark-lfm450-current-phase-profile-20261103.json).

## LFM2.5-VL flat CPU pointwise model screen — rejected, November 3, 2026

In a same-resident 20-block ABBA screen (40 requests per mode), parallel pointwise loops changed median TTFT from 114.398 to 110.423 ms (3.475% lower) and decode from 69.533 to 69.326 tok/s (0.297% lower). The 100,000-resample block bootstrap 95% CI for mean relative TTFT saving is −3.023% to +7.621%, so the predeclared positive-CI gate fails and the candidate is not promoted. Both prefill medians remain below published RKLLM 1245.86 tok/s; both decode medians exceed 62.16 tok/s.

All 93 checks pass, including full 64×65536 logit arrays bit-exact between modes, 64 distinct vectors per mode, decoded argmax agreement, cache/448-token boundary, and cancellation/recovery. Every candidate request used the parallel selector for all 39 source calls with no fallback; control used all serial calls. No NPU command, arithmetic, decode wait or coherency behavior changed. Keep this private and disabled; the selected dated row and fresh stock baseline remain unchanged. [Raw paired results, analysis, exact arrays and restoration](docs/benchmark-lfm450-flat-pointwise-screen-20261103.json).

## LFM2.5-VL GPU packing primitive — rejected, November 4, 2026

The M128/hidden4608 pack kernel is bit-exact on six changed inputs, five downstream INT32 cases and 13 cached-FP16 health checks per run. With corrected DMA-BUF `HOST_NO_ACCESS` handling, CPU takes 1.429 ms and GPU 2.363 ms total; an LWS sweep at 32/64/128/256 remains slower, with the best GPU case 2.262 ms versus 1.471 ms CPU. Ownership synchronization and output readback are included in total timing. The earlier no-`HOST_NO_ACCESS` import run is retained separately. Allocations were cacheable in all cases; no cacheability change explains the results.

This is a packing primitive only. Generated GPU sources were reconstructed from the pinned template and verified against runtime hashes; generated CPU C files with earlier dynamic pool addresses were overwritten, so the report does not claim every C artifact was retained. Reject model integration; no public port, default or selected-row change. [Exactness, timings, source hashes and artifact caveat](docs/benchmark-lfm450-gpu-pack-primitive-20261104.json).

## Latest public backend result: Gemma3n — November 3, 2026

The public-only context-512 backend recipe completed ten measured requests after three warmups. All 32×262144 full-vocabulary vectors and all 13 generated 64-token sequences (including warmups) match the reference SHA. Every measured request beats the published rates in both phases. Pairs below are RKLLM/oNPU. This is a backend-model published-reference comparison; the separate API v3 cohort below fixes the v2 cached-continuation cold path, but UI/deployment qualification and independent RKLLM-quality qualification remain open.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT (ms) | Tokens/s | memory (MB) |
| :--- | :--- | :--- | ---: | ---: | ---: | ---: | ---: |
| Gemma3n | 2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 1124.51 / **1056.73** | 9.91 / **10.56** | — / — |

Prefill proxy (128000 / median TTFT): 113.83 / **121.13** tok/s, RKLLM/oNPU. The candidate uses the original embedding (packed Q8 off), exact row transforms, static row block 8, 20 dense tanh-GELU packs and 20 aliases per phase, one sparse lookup in decode, and 208 decode event-wait scopes. NPU-resident packed weights after prepare are 2,441,674,752 bytes; peak process RSS is 6,114,250,752 bytes. These measure different memory scopes and do not establish a memory winner. The owner is terminal/restored with two fresh original replies; GPU residency, original options/settings/selection and stock host settings are preserved. The checkpoint-specific backend profile key is registered; the separate API v3 functional cohort is reported below, but no UI/deployment qualification or selected-row promotion is made. [Full model report](docs/benchmark-gemma3n-production-model-20261103.json) · [CPU port validation and ELF equivalence](docs/benchmark-gemma3n-production-port-20261103.json).

## Gemma3n production API v2 history — cached cold-path failure

This v2 source epoch completed two production API workers: 20 measured uncached requests and 38 functional checks. Its slow first cached continuation is preserved as a failure and is superseded by the v3 cached-ready test below; do not pool source epochs. The outputs match across workers; the 448-token prompt plus 64-token reply boundary, streaming, cancellation and recovery checks pass. All 20 requests exceed the published prefill and decode rates.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT (ms) | Tokens/s | memory (MB) |
| :--- | :--- | :--- | ---: | ---: | ---: | ---: | ---: |
| Gemma3n | 2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 1124.51 / **1030.14** | 9.91 / **10.62** | — / — |

Prefill proxy (128000 / pooled median TTFT): 113.83 / **124.26** tok/s, RKLLM/oNPU. Worker A measures 123.93 / 10.632 prefill/decode tok/s; Worker B measures 125.00 / 10.619. However, the first cached one-token continuation takes 15.35 s and 16.16 s despite reusing 127 of 128 prompt tokens; uncached one-token controls take about 1.05 s. The current investigation points to an unwarmed `greedy_rollout` Tensor-input path; warm it and require a positive cached native trace before serving promotion. API profile registration exists, but no UI/default promotion is made. Independent quality and model-maximum context remain unqualified. Both API owners restored original sessions with two fresh replies; v1 metadata and RAM-admission failures remain recorded. [API reports, failures, memory correction and source hashes](docs/benchmark-gemma3n-api-results-20261103.json) · [Integration and preflight details](docs/benchmark-gemma3n-api-integration-20261103.json).

## Gemma3n production API v3 — cached prefix ready, deployment qualification pending

API v3 runs one fresh context-512 text worker with temperature 0. Its ten measured uncached requests all produce 64 tokens and match the prior API worker responses; 19 functional checks pass, including the 448+64 boundary, streaming, cancellation/recovery, and exact cached native execution. V3 is a new source epoch and its timings are not pooled with v2.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT (ms) | Tokens/s | memory (MB) |
| :--- | :--- | :--- | ---: | ---: | ---: | ---: | ---: |
| Gemma3n | 2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 1124.51 / **1051.50** | 9.91 / **10.64** | — / — |

Prefill proxy (128000 / median TTFT): 113.83 / **121.73** tok/s, RKLLM/oNPU. Nine of ten prefill requests and all ten decode requests exceed the published rates; the first measured prefill request is below reference. The formerly cold cached one-token continuation now takes 151 ms with 127/128 prompt tokens cached and exact native-prefix readiness (four warm calls, three native runs); the uncached one-token prompt takes 1076 ms. V2’s 15–16 second cached-followup result remains in its distinct source epoch and is not combined with v3.

This is functional context-512 API evidence, not independent RKLLM quality, model-maximum, visual, or main-8091 deployment qualification. The v3 owner is restoring; no default, UI qualification, or selected main-table row is promoted. [V3 API report, source hashes and restored-v1/v2 history](docs/benchmark-gemma3n-api-cached-ready-20261103.json).

## Gemma3n decode event-wait comparison — November 3, 2026

In one same-resident process, enabling `ONPU_DECODE_HOST_WFE` yields median decode of 10.252 tok/s versus 9.409 control (+8.954%); TTFT improves 1.389%. All five ABBA block gains are positive, with a 95% block-bootstrap interval of +5.285% to +9.950%. Both lookup-selector paths match the 32×262144 teacher and all 23 generated 64-token sequences. This is a single-process result, not API qualification or a general RKLLM win.

| Mode | Requests | Prefill proxy (tok/s) | Decode (tok/s) | Median TTFT (ms) | Wait scopes |
| :--- | ---: | ---: | ---: | ---: | ---: |
| Control | 10 | 114.651 | 9.409 | 1116.43 | 0 |
| Event-wait candidate | 10 | 116.266 | 10.252 | 1100.92 | 160 |
| Published RKLLM | — | 113.83 | 9.91 | 1124.51 | — |

The candidate selector took its selected fast path on every measured request; wait policy restored after each request. Three-worker mean CPU time changes 20.978→19.576 s, but event-wait can still consume CPU time, so this does not identify power, scheduler, or throttling cause. Raw NPU clock was 1000000000 Hz before and 800000000 Hz after the first measured request, then 800000000 Hz before/after the remaining 19; stock adaptive governors remained in place. The owner is terminal/restored with two fresh replies; original sessions, settings and selection were preserved. No UI/API qualification or selected-row change. [Full evidence and raw clocks](docs/benchmark-gemma3n-event-wait-20261103.json).


## Gemma3n production CPU ports — CPU validation complete

The optional public exact-row, sparse-lookup and dense tanh-GELU/upload paths are implemented behind default-off controls. CPU validation reports **186 passed, 8 skipped, 45 subtests**, with mypy (295 files) and Ruff passing. All 12 public ELF outputs match their qualified private counterparts exactly. These CPU checks validate behavior and generated binaries; full-model evidence is reported separately above, and API qualification remains pending.




## Gemma3n same-resident sparse-lookup comparison — November 3, 2026

A single process alternated the original sparse embedding lookup and the exact-layout CPU generated-C lookup while keeping model weights resident. Both modes match the original 32×262144 teacher SHA and all 23 generated 64-token sequences (three warmups plus 20 measured requests). The five-block ABBA analysis passes its within-process gates: median decode gain 3.657%, TTFT regression −3.278%, and 95% block-bootstrap interval +0.623% to +9.274%. One of five blocks loses 2.380%, and this does not establish process-level repeatability.

| Mode | Requests | Prefill proxy (tok/s) | Decode (tok/s) | Median TTFT (ms) |
| :--- | ---: | ---: | ---: | ---: |
| Original lookup | 10 | 104.23 | 8.729 | 1228.05 |
| Exact-layout lookup | 10 | 107.76 | 9.048 | 1187.79 |
| Published RKLLM | — | 113.83 | 9.91 | 1124.51 |

Both candidate medians remain below the published rates. Selector counters prove 63 selected-path hits and zero alternate-path hits on every measured request. The NPU clock was 1000000000 Hz before and after all 20 measured requests. The post-measurement CPU/NPU temperatures were 81.307/74.846 °C; this snapshot does not prove thermal throttling. The owner is terminal/restored with two fresh original replies; original sessions, settings, selection and stock host settings are preserved. No API or default promotion. [Reports, block analysis, source hashes, clock readings, and CPU evidence](docs/benchmark-gemma3n-sparse-lookup-20261103.json).

The component CPU check remains separate: 49 exact real-GGUF/layout/extreme-scale cases and 1.355→0.118 ms, measured during NPU serving restoration. It is not isolated timing evidence or a model claim. Packed embedding remains off and the high-level embedding/downstream graph stays unchanged. The completed `ONPU_DECODE_HOST_WFE` comparison is summarized above; it remains single-process evidence without UI/API qualification.


## Gemma3n prefill-only fusion — rejected after one pair, November 3, 2026

Control A and candidate A each completed three measured requests. All 64 full-vocabulary vectors and 12 generated sequences match the original teacher. Candidate TTFT improves 3.63% (1128.82→1087.87 ms), while decode changes −0.2811% (9.808→9.781 tok/s), missing the required 3% decode gain. The futility stop skipped candidate B and control B; this is not ABBA or a promoted result.

| Process | Prefill proxy (tok/s) | Decode (tok/s) | Median TTFT (ms) |
| :--- | ---: | ---: | ---: |
| Control A | 113.39 | 9.808 | 1128.82 |
| Candidate A | 117.66 | 9.781 | 1087.87 |

Native counts show the intended phase split: prefill retains 20 dense tanh packs, 10 standalone GELUs, and 20 producer aliases; decode uses 0/30/0. The private policy remains rejected. The owner is terminal/restored with two fresh original replies, preserving original GPU/NPU sessions, settings and selection. [Reports, hashes, gates, and CPU evidence](docs/benchmark-gemma3n-prefill-only-fusion-20261103.json).

The CPU sparse-lookup component passes 49 exact real-GGUF/layout/extreme-scale checks. Its generated C output is 1 MiB and retains the mostly-zero row layout; packed embedding remains off. Its 1.355→0.118 ms component timing overlapped NPU serving restoration and is not isolated timing evidence. The completed same-resident alternating-mode comparison passes its within-process gates but does not establish process-level repeatability or a published-reference win; the owner is restoring. [Full same-resident comparison and scope](docs/benchmark-gemma3n-sparse-lookup-20261103.json).


## Gemma3n exact row-partition model cohort — November 3, 2026

The four-process control/candidate/candidate/control cohort passes exact numerical checks: all 128 full-vocabulary vectors and 24 generated sequences match the reference. The original-embedding teacher SHA is `17795cab…0a16`. Candidate A improves TTFT 16.29% but regresses decode 3.99%, failing the 2% limit; candidate B improves TTFT 12.62% and decode 0.67%. The cohort therefore fails the unchanged paired gate.

| Process | Prefill proxy (tok/s) | Decode (tok/s) | Median TTFT (ms) |
| :--- | ---: | ---: | ---: |
| Control A | 104.78 | 10.213 | 1221.62 |
| Candidate A | 125.16 | 9.805 | 1022.65 |
| Candidate B | 116.78 | 9.829 | 1096.10 |
| Control B | 102.04 | 9.764 | 1254.45 |
| Pooled controls, six requests | 102.90 | **10.050** | 1243.96 |
| Pooled candidates, six requests | **120.86** | 9.817 | 1059.09 |
| Published RKLLM | 113.83 | 9.91 | 1124.51 |

All six candidate requests exceed the published prefill proxy; two of six exceed the published decode rate. The candidate’s pooled prefill median leads the reference while decode does not. This is not a full-model acceptance, current API qualification, independent quality qualification, or maximum-context claim. The owner is terminal/restored with two fresh original replies; GPU residency, original options/settings/selection and stock host settings are preserved. Selected model rows and app defaults remain unchanged. [Four reports, paired gates, source hashes, and restoration state](docs/benchmark-gemma3n-exact-rows-20261103.json).


## Completed experiment: Gemma3n whole-payload upload — November 3, 2026

The opt-in transfer path passes16changed-input NPU cases and19cachedFP16 mixed-state checks exactly. Corrected metadata verifies the exact output0 buffer key, rather than merely a call index. Native replay confirms20direct tanh producer aliases in each candidate model phase, versus0in the control; input aliases change392→412prefill and362→382decode. All64full-vocabulary regression vectors and12generated sequences from the completed pair are exact.

| Backend process | Prefill proxy (tok/s) | Decode (tok/s) | Median TTFT (ms) |
| :--- | ---: | ---: | ---: |
| Dense-fusion control | 103.77 | 10.097 | 1233.49 |
| Whole-payload candidate | 106.65 | 9.898 | 1200.15 |
| Published RKLLM | 113.83 | 9.91 | 1124.51 |

TTFT improves2.70%, below the declared3%minimum in each process pair. The second pair is skipped for futility, so this is not complete ABBA and the candidate is not promoted. Its rates still miss RKLLM prefill and narrowly miss decode; rounding must not turn that into a win. The original counter-error report remains failed; corrected operator/model evidence is separate. The owner is terminal/restored with two fresh original replies, preserving GPU residency and stock settings. A subsequent CPU-only explicit-scale GQA probe preserves six output cases but is7.61%slower and is rejected. [All checks, trials, private policy and final restoration](docs/benchmark-gemma3n-tanh-upload-20261103.json).

The dated selected Qwen rows retain their original measurements and qualification limits. No preferred model row or app default is replaced by these experimental timings.

## Gemma3n optimized diagnostic profile and CPU row partition — November 3, 2026

A completed full-model diagnostic profile retains the original embedding and exactly matches the reference 32×262144 teacher SHA. It is explicitly ineligible for timing comparisons. Native prefill costs are highest in static GEMM (110.43 ms), attention (107.06 ms), quantization (91.53 ms), tanh-GELU packing (81.87 ms), pointwise `E_32_512_4_4` (64.97 ms), and reduction `r_128_512_4` (61.98 ms). The profile median is 1167.18 ms first token / 10.21 decode tok/s; these are diagnostic measurements, not candidate results.

CPU outer-row partition probes pass 40 exact cases across ten generated sources and four exact cases for the additional E source. Representative isolated timings include reduction 0.234→0.074 ms and pointwise E 0.101→0.034 ms. These component results motivate a guarded source-specific prototype; they make no model-level speed claim. The v3 prototype received a comment-marker edit after its exactness check, so its current source hash is not represented as the checked source. A separate frozen v4 reruns all 44 exact cases on the marker-bearing source and passes startup plus successful/rejecting report fixtures. Its unprofiled paired model comparison is now running; no result is selected. The rejected whole-payload candidate remains below the 3% per-pair TTFT gate. Selected rows and app defaults are unchanged. [Profile and CPU evidence](docs/benchmark-gemma3n-optimized-profile-20261103.json).

## Latest selected Qwen results — November 3, 2026

All seven selected Qwen cohorts lead the published RKLLM median rates in both phases. This table combines the six November 2 cohorts with the newer November 3 Qwen3.5 4B production API cohort. The older seven-model table below preserves its original source epoch; its 4B row is superseded here. This update independently recalculates saved measurements and adds no new timings.

Pairs are **RKLLM / oNPU**; bold marks the better measured value. Each request uses 128 uncached input tokens, 64 actual output tokens and context 512. `Tokens/s` means decode. oNPU uses INT8 projections with floating-point helpers, stock adaptive governors and no sudo tuning; RKLLM publishes maximum CPU/NPU frequencies. This is a published-reference comparison, not matched local quality qualification.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Qwen2 | 0.5B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 145.90 / **141.62** | 41.58 / **48.78** | — / — |
| Qwen3 | 0.6B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 199.09 / **184.83** | 32.91 / **40.48** | — / — |
| Qwen2.5 | 1.5B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 378.31 / **355.97** | 16.69 / **17.42** | — / — |
| Qwen3-VL (text only) | 2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 383.62 / **361.86** | 14.98 / **16.08** | — / — |
| Qwen3.5 | 0.8B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 587.74 / **427.96** | 27.05 / **30.94** | — / — |
| Qwen3.5 | 2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 776.95 / **544.88** | 13.59 / **14.39** | — / — |
| Qwen3.5 | 4B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 2068.88 / **1263.09** | 6.22 / **6.48** | — / — |

| Model | Prefill proxy (tok/s), RKLLM / oNPU | Requests leading, prefill / decode |
| :--- | ---: | :---: |
| Qwen2 0.5B | 877.31 / **903.82** | 6/10 / 10/10 |
| Qwen3 0.6B | 642.93 / **692.53** | 10/10 / 10/10 |
| Qwen2.5 1.5B | 338.35 / **359.58** | 9/10 / 9/10 |
| Qwen3-VL 2B (text only) | 333.66 / **353.73** | 10/10 / 10/10 |
| Qwen3.5 0.8B | 217.78 / **299.09** | 10/10 / 10/10 |
| Qwen3.5 2B | 164.75 / **234.91** | 10/10 / 10/10 |
| Qwen3.5 4B | 61.87 / **101.34** | 20/20 / 20/20 |

Prefill proxy is 128,000 divided by median TTFT in milliseconds. The selected cohorts contain 80 measured requests and 144 serving checks. Qwen2 prefill remains a narrow, variable lead; Qwen2.5 has one request below each reference rate. Current source files have changed since these cohorts, so these dated results do not certify current-checkout speed. Independent output quality, model-maximum contexts and Qwen3-VL images remain unqualified. [Recalculated medians, raw-report hashes and current-source differences](docs/benchmark-qwen-latest-audit-20261103.json).

## Gemma3n dense GELU producer reuse — November 3, 2026

The existing producer now has a tested private adapter for20nonsparse blocks in prefill/decode, leaving10sparse blocks unchanged. The reused control and two candidate processes preserve96full-vocabulary vectors and all18generated sequences exactly. CPU packet/scales pass16cases; the linked CPU fragment improves43.43%. Full-model acceptance still fails: first-pair TTFT improves4.37%, but decode regresses2.40%, exceeding the declared2%limit. The final reverse control is skipped for futility; this is not complete ABBA, and the control precedes an intervening original-model restoration.

| Backend process | Prefill proxy (tok/s) | Decode (tok/s) | Median TTFT (ms) |
| :--- | ---: | ---: | ---: |
| Reused control | 99.10 | 10.369 | 1291.60 |
| Dense-fusion candidate A | 103.63 | 10.121 | 1235.15 |
| Dense-fusion candidate B | 102.42 | 9.883 | 1249.77 |
| Published RKLLM | 113.83 | 9.91 | 1124.51 |

No FFN or app default is promoted. The first attempt's control report remains unchanged: its inference/numerical work succeeded, while a missing metadata counter failed validation. The corrected writer's independent source/label audit reuses that control without repeating inference. Both owners are restored with two fresh replies, preserving original settings/selection, GPU residency and stock settings. Next investigate the lost100prefill/40decode input aliases without weakening any safety guard. [All trials, gates, metadata failure, aliases and restoration](docs/benchmark-gemma3n-dense-gelu-20261103.json).

## Gemma3n original-embedding correction and optional static8 — November 3, 2026

Restoring the original embedding recovers the exact reference vectors in the prepared-model ablation. Both the four-row and eight-row static GEMM modes pass32full-vocabulary vectors; the packed-embedding mode fails. The tested eight-row CPU implementation is now an optional backend capability (`ONPU_STATIC_GEMM_ROWS=8`, set before process startup); the four-row default source/ELF is unchanged. The128-row2048×2048 component improves16.376→13.188ms. Production eight-row source/ELF matches the prototype;17CPU tests/1skip, mypy294 andlint pass. This is not an API speed claim.

The corrected complete-recipe cohort retains the original embedding and uses the production kernel. All128vectors and24generated sequences are exact, but the consistency gate fails: paired TTFT savings6.14% and1.34% versus a required3% in each pair. Decode changes−1.15% and+0.95% are within the regression limit.

| Backend cohort | Prefill proxy (tok/s) | Decode (tok/s) | Median TTFT (ms) |
| :--- | ---: | ---: | ---: |
| Control, six measured requests | 92.15 | 9.742 | 1389.09 |
| Corrected recipe, six measured requests | 98.20 | 9.814 | 1303.53 |
| Published RKLLM | 113.83 | 9.91 | 1124.51 |

No app default or preferred row is promoted. Original sessions/settings/selection and two fresh replies are restored. A separate dense-GELU candidate reuses the existing projection/activation/quantization packer on20nonsparse blocks;16CPU packet/scale cases pass, and a linked CPU chain improves12.573→7.113ms. That full-model test is complete: numerical checks pass, but decode fails the performance gate described above; the10sparse blocks retain their original path. [Corrected trials and gates](docs/benchmark-gemma3n-original-embedding-20261103.json) · [Static8 numerical/source evidence](docs/benchmark-gemma3n-row8-20261103.json).

## Gemma3n combined fast recipe — provisional, November 3, 2026

The complete recipe's four timing portions show TTFT savings of 7.98% and 10.83% in the two process pairs, with decode gains of 4.13% and 4.98%. The treatment combines existing guarded borrowing/invalidation, static first-chunk prefill, packed main embedding, scalar decode, asynchronous helper wake, and the eight-row static GEMM prototype; the effect is not attributed to one flag.

| Backend timing cohort | Prefill proxy (tok/s) | Decode (tok/s) | Median TTFT (ms) |
| :--- | ---: | ---: | ---: |
| Legacy control, six measured requests | 91.38 | 10.093 | 1400.78 |
| Combined candidate, six measured requests | 100.56 | 10.553 | 1272.87 |
| Published RKLLM | 113.83 | 9.91 | 1124.51 |

These timings are rejected for production promotion. Both candidate timing processes remain incomplete/exit1 after the teacher's static-prefix JIT shape error. The corrected numerical-only version exports the vectors, but all32 differ and only28/32 top1 choices match; maximum absolute logit difference is4.95. It fails the unchanged exact-preservation gate. All24 original generated sequences match the historical IDs, which does not override this failure. No production/API default or preferred row is promoted. Completed ablations retain the same mismatch with static specialization disabled; restoring the original embedding recovers the reference. The original numerical threshold remains unchanged. Both owners restored originals and two fresh replies; the failed qualification remains recorded. [Raw timings, failures, full-vector differences and restoration](docs/benchmark-gemma3n-fast-recipe-20261103.json).

## Gemma3n GELU dispatch screen — November 3, 2026

The private GELU worker-pool candidate passes exact full-model regression but misses its predeclared performance gate. Control/candidate backend rates are **89.52 / 90.54 prefill proxy tok/s** and **9.909 / 9.887 decode tok/s**; median TTFT is **1429.79 / 1413.77 ms**. Prefill latency saves 1.12%, below the required 3% in each process pair. The queued second pair was stopped for futility; it was not measured and this is not a complete ABBA cohort. Both completed processes retain three warmups, three unprofiled 128-input/64-output/context512 trials, all 32 full-vocabulary vectors and exact historical token sequences. No production port or RKLLM win is claimed.

CPU follow-ups also reject a combined shared-helper chain (20 exact comparisons, 4.21% slower) and attention output layout (seven exact cases, 0.315% faster). A separate eight-row static GEMM candidate preserves eight output/tail cases and reduces the 128-row 2048×2048 component from 16.376 to 13.188 ms; this is CPU-only evidence, not a model result. Original sessions/settings/selection and two fresh replies are restored; GPU and stock settings are preserved. [All trials, stopped work, CPU screens and final restoration](docs/benchmark-gemma3n-gelu-dispatch-20261103.json).

## Gemma3n host helpers — November 3, 2026

The completed host-helper screen preserves all four 32×262144 full-vocabulary arrays and historical generated sequences exactly. The unprofiled combined candidate enables pooled softcap, one-row vector GELU, and existing token/attention/guard helpers. It is a single control/candidate process comparison, so it does not establish repeatability or attribute the combined gain to one helper.

| Backend cohort | Prefill proxy (tok/s) | Decode (tok/s) |
| :--- | ---: | ---: |
| Current pooled-static control | 84.36 | 9.317 |
| Host-helper candidate | 88.84 | 9.696 |
| Published RKLLM | 113.83 | 9.91 |

Both candidate rates remain below the reference. Separate diagnostic profiles show lower static-GEMM and other CPU costs with pooled dispatch, but CPU frequency snapshots differ; those profiles cannot isolate the cause of the whole-model gain. Twenty CPU bit-exact cases and the softcap production/prototype ELF comparison pass. The original sessions/settings/selection are restored with two fresh replies, preserving GPU residency and stock settings. No preferred API result is replaced. The next dispatch-only GELU experiment is a separate source cohort. [All completed reports, exactness, clocks and restoration](docs/benchmark-gemma3n-host-kernels-20261103.json).

## Gemma3n static-GEMM dispatch — November 3, 2026

The private dispatch-only comparison passes its predeclared paired gates. Decode improves **39.84% and 41.56%** in the two process pairs; prefill changes are −0.60% and +1.54% latency, within the 3% regression limit. All 128 full-vocabulary regression vectors across four processes and all 24 generated sequences are exact. Both candidate graphs prove six pooled static kernels per phase; controls prove zero pooled callbacks.

| Backend cohort | Prefill proxy (tok/s) | Decode (tok/s) | Status |
|---|---:|---:|---|
| Current control, 2 processes / 6 measurements | 82.57 | 6.804 | Below reference |
| Pooled static dispatch, 2 processes / 6 measurements | 82.34 | 9.612 | Improved decode; below reference |
| Published RKLLM | 113.83 | 9.91 | Target |

This is an observed dispatch-policy improvement under stock adaptive governors, not proof that static compute alone causes the whole gain. Before/after CPU-frequency snapshots differ while NPU/DDR stay fixed; the older diagnostic assigns only 10.99 ms per step to static GEMM. A separate paired native profile is required to locate cross-kernel effects. Prefill remains below target. **No RKLLM win or ordinary API qualification is claimed, and selected dated table metrics stay unchanged.**

The optional existing-pool backend port preserves the original C compute body and default/unpooled path. Production ELF bytes match the measured private kernels at one and 128 rows. Six CPU output/tail cases and three scope-policy cases pass; existing five static model tests and the new inside/outside-pool regression pass; mypy294/lint pass. The first new test run missed a Device import; it was fixed without changing its numerical assertions. Original sessions/settings/selection and two fresh replies are restored;GPU and stock settings preserved. No sudo,commit or push. [All trials,epochs,gates,limits and restoration](docs/benchmark-gemma3n-static-pool-20261103.json).


## Gemma3n current-source baseline and decode profile — November 3, 2026

The current unchanged legacy recipe measures **86.50 prefill-proxy / 6.785 decode tok/s**, below the published 113.83 / 9.91. This is a fresh unprofiled 128-input/64-output/context512 baseline with three warmups and three measured requests. Its six generated sequences match the older saved result; baseline/diagnostic 32-row full-vocabulary teacher artifacts match exactly. The older selected 117.27 / 8.57 cohort retains its October 26 source epoch and is not relabeled as current. No RKLLM win or API/quality qualification is claimed.

A separate full-decode native profile attributes 93.10 ms per step to NPU calls including submit/wait, 43.39 ms to CPU work and 2.35 ms to copies/cache maintenance. Six CPU static GEMMs use 10.99 ms, CPU attention 6.36 ms, final softcap 5.84 ms and mixed generic activation/copy fragments named E_1024_4 use 7.64 ms. These are diagnostics, not timing candidates. Shape labels alone do not identify individual sub-operators; generated C is retained.

A private dispatch-only static-GEMM prototype preserves six full output/tail cases bit-for-bit. In a pinned CPU pool scope, a 2048×2048 one-row kernel changes from 1.080 to 0.274 ms. Its busy/parked selection policy passes three cases. The completed whole-model control/candidate/candidate/control test improves decode39.84% and41.56%, keeps prefill within its regression bound, and preserves full logits/IDs exactly; it does not establish RKLLM/API qualification. The separate eight-case CPU vector-GELU decode probe was subsequently included in the host-helper screen above. Existing K≤2048 CBUF probes found no consistent gain and are not repeated.

The baseline/profile and separate dispatch A/B owners are restored with two fresh replies each; GPU and stock settings were preserved. This baseline predates the later optional CPU ports. No sudo tuning, commit or push. [Baseline, actual generated sources, phase costs and CPU probes](docs/benchmark-gemma3n-current-profile-20261103.json).


## TeleChat2 3B — quality-screen-passing production API, November 3, 2026

The fixed-sign block128 Hadamard recipe now passes the unchanged limited original-reference quality screen and both published speed targets through ordinary app workers. Static weights are transformed during preparation; matching activation transforms are fused into CPU quantization and FFN packing. Original INT8 matrix shapes, K4096/K2048 down groups and coherency/lifetime guards are retained. No NPU register or board-setting change is used.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| TeleChat2 | 3B | W8A8 / INT8 projections + FP32 helpers + H128 | 128 | 64 | 618.48 / **536.70** | 10.18 / **10.45** | 2788.39 / — |

Numbers are RKLLM/oNPU. Prefill proxy is 206.96 / **238.50 tok/s**. Two fresh ordinary workers retain all 20 requests and 38 serving checks; **20/20 requests lead both published rates**. Process medians are 236.89/10.438 and 239.05/10.456 prefill/decode tok/s. Rates use worker telemetry from completed HTTP requests. Local governors remain stock/adaptive, with the original GPU resident; RKLLM publishes maximum-frequency results. This is a published-reference comparison, not matched local RKLLM attribution.

The same 1,024 held-out targets pass: mean ΔNLL **0.002922** (+0.29% perplexity), bootstrap upper **0.012010**, worst case **0.042436**, against limits 0.02 / 0.04 / 0.20. Reference is the preserved original-F16 CPU adapter and the existing limited validation screen. Broad output-quality equivalence, image tasks and model-maximum context remain unqualified. Fixed signs were not selected on held-out targets.

Streaming, cancellation/recovery, cached-versus-uncached one-token answers and 448+64=context512 all pass. Keep the limitations: the first cached follow-up compiles a new shape (1896.45 / 1909.91 ms across workers), while its text exactly matches the uncached answer. Boundary TTFT is 2443.82 / 2471.74 ms and decode 9.931 / 9.967 tok/s; those 448-input results are functional checks, not comparisons with the 128-input reference.

The new recipe is restricted to the exact F16 checkpoint/context512, with a hashed calibration package (97 groups / 169 projections), 5 GiB prepared working-set admission and a separate 2 GiB system reserve. Readiness proves rotated native prefill/decode, all 24 FFN producers/down biases, no weight preparation in requests and no fallback. Source epochs distinguish the private quality prototype and production API; CPU packet/weight oracles and compiled ELF equivalence connect them.

Backend CPU regressions: 101 passed / 5 skipped; app: 490 passed / 3 skipped and 30 subtests; mypy checks 294 files and both repository linters pass. The hardware primitive retains 18 numerical checks and 19 cached FP16 health checks. Original sessions, settings and selection are restored with two fresh replies; the original GPU/controller are preserved. Fresh app processes load the new profile. No sudo tuning, commit or push. Fifteen of 21 main models now have dated median leads in both phases; the six remaining gaps and broader qualification stay open. [All trials, quality, sources, limits and restoration](docs/benchmark-telechat-hadamard-20261103.json) · [Production source map](docs/benchmark-telechat-hadamard-source-20261103.json).


## TeleChat2 grouped down projections — November 3, 2026

The next private recipe keeps G2 attention/gate/head quantization fixed and splits each down projection into four independently quantized K1536 groups. The fused producer emits one complete grouped packet; partial outputs are dequantized before FP32 summation, then bias is added once. The existing grouped PC runtime is reused.

| Candidate | Backend prefill proxy (tok/s) | Backend decode (tok/s) | PPL increase vs original reference | Decision |
|---|---:|---:|---:|---|
| G2 attention/gate/head + G4 down | 228.52 | 10.339 | +4.43% | Reject: quality fails |

Although this single backend process exceeds published 206.96 / 10.18 rates, mean ΔNLL **0.04332** and bootstrap upper **0.06642** fail the unchanged 0.02 / 0.04 limits. Worst-case ΔNLL is 0.12174, within 0.20. All 1,024 targets and the exact repeat complete. Quality is worse on this fixed screen than G2's +3.33%; reject further group refinement without a new mechanism. **No production default or selected benchmark number changes.**

New CPU gates pass 10 down payload/scale/complete-packet cases, six complete FFN-method oracles and four down weight/tail/reprepare cases; the prior 45 packet/sum, 10 gate/up and eight QKV cases also pass. Hardware passes six shapes, 18 changed-input numerical checks and 19 cached FP16 health checks. Both phases prove 24 grouped down calls and packet producers, with native execution and no fallback. Original services/settings/selection and two fresh replies are restored; GPU/stock settings preserved. No sudo, commit or push.

A separate CPU-only screen of signed block-Hadamard rotations, motivated by [QuaRot](https://arxiv.org/html/2404.00456v2), reduces synthetic outlier-case projection error to 0.207× baseline geometrically across 12/12 cases. The maximum unquantized relative identity error is 1.69e-07. Four ordinary Gaussian cases have mixed results, including regressions. This is not real-model quality, end-to-end speed or a complete QuaRot implementation. The next step is a fused CPU transform/quantization prototype and overhead/error gates before another model run; fixed signs must not be selected against held-out targets. [Raw results, sources, gates and restoration](docs/benchmark-telechat-grouped-down-20261103.json).


## TeleChat2 two-group INT8 screen — November 3, 2026

A private two-group frontend independently quantizes each K1536 slice of K3072 projections, dequantizes each partial with its own activation/weight scales and sums in FP32. FFN activation packing and QKV preparation consume grouped raw results directly. The existing down projections retain their K4096/K2048 groups. This is an arithmetic change, not a production port.

| Candidate | Backend prefill proxy (tok/s) | Backend decode (tok/s) | PPL increase vs original reference | Decision |
|---|---:|---:|---:|---|
| G2 / K1536 attention, gate/up and head | 237.49 | 10.299 | +3.33% | Reject: quality gates fail |

Both rates exceed the published 206.96 / 10.18 targets in this single backend process, but mean ΔNLL **0.03273** and bootstrap upper **0.05064** fail the unchanged 0.02 / 0.04 limits. Worst-case ΔNLL is 0.08938, within its 0.20 limit. All 1,024 fixed targets and the exact repeat complete; this modestly improves the previous full-calibration 3.51% PPL increase to 3.33%, without qualifying the recipe. **Selected TeleChat metrics remain unchanged.**

Preflights pass 45 CPU packet/scale/sum cases, 10 fused FFN cases, eight QKV query/cache cases and four weight/tail/reprepare cases. Six actual frontend shapes pass 18 changed-input numerical checks and 19 cached FP16 health checks. The full model proves 83 grouped matrix calls, 24 grouped FFN producers and 24 grouped QKV preparations per prefill graph, with native execution and no fallback; decode uses grouped matrices and FFN.

The first model attempt failed before timing because prepared QKV still assumed one raw group; it remains failed in its original source epoch. The corrected adapter has independent CPU comparisons. Both owners restored the original sessions/settings/selection and two fresh replies, preserving the GPU and stock settings. No sudo, commit or push. Next: independently group the remaining down projections, retaining these quality gates before API promotion. [All trials, quality, failures, sources and restoration](docs/benchmark-telechat-grouped-int8-20261103.json).


## Qwen3.5 4B — production head preparation, November 3, 2026

The production backend now partitions two reviewed convolution/SiLU/normalization programs across four existing CPU workers, preserving each output's arithmetic. The paired prototype backend TTFT gains are **20.42% and 19.93%**; decode changes +0.28% and −0.09%. All 128 full-vocabulary regression vectors across four processes and all 24 generated sequences are exact. CPU component medians fall from about 8.1 to 2.05 ms. Preparing coefficients alone was rejected because its component savings were small.

Two fresh ordinary API workers measure **101.34 prefill-proxy tok/s** and **6.48 decode tok/s**, with median TTFT **1263.09 ms**, across 20 requests and 36 checks. Each request has 128 uncached input tokens, 64 actual output tokens and context 512. Rates use the worker timing telemetry returned by completed HTTP requests. Local governors remain adaptive, without sudo tuning, and the original GPU model stays resident. This supersedes the selected 4B November 2 result. The other six dated Qwen rows retain their measured source epochs.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Qwen3.5 | 4B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 2068.88 / **1263.09** | 6.22 / **6.48** | 4575.78 / — |

Numbers are RKLLM/oNPU. Prefill proxy is 61.87 / **101.34 tok/s**. Per-request leads are 20/20 for prefill and 20/20 for decode. These compare against the published reference, which uses maximum CPU/NPU frequencies; independent output-quality equivalence remains unqualified. The unchanged arithmetic passes regression checks against the existing oNPU recipe.

Streaming, the cached-follow-up policy, cancellation/recovery and the 448+64 boundary pass. Model-maximum context remains open. The earlier Qwen3-VL result covers text only. All seven latest dated Qwen median rows lead both published rates, with those qualification limits.

All 78 CPU tests pass, mypy checks 293 files, and repository lint passes. Production ELF bytes match the measured prototype. Original services, settings and selection are restored with two fresh replies; the GPU and host settings are preserved. No commit or push.

[All trials, gates, source epochs and restoration](docs/benchmark-qwen-inner-heads-20261103.json) · [Production source map](docs/benchmark-qwen-inner-heads-source-20261103.json).


## TeleChat2 reference calibration quality — November 3, 2026

The completed unquantized CPU calibration observes169projections in97groups from the same eight separate128-token synthetic prompts, alpha0.5, with zero NPU submissions. Its best candidate reduces the original-F16-reference perplexity increase from7.05% to3.51%, but it still fails the unchanged mean-NLL and confidence-bound gates. No recipe is promoted; selected comparison rows remain unchanged.

These are rejected backend candidates, not qualified HTTP/API wins. Each completes16×64natural targets, repeat-logit checks and matching source-before/source-after hashes. All three preserve the existing1024targets and gates; the new case-bootstrap seed/count/method are explicitly declared because the historical comparator did not save them.

| CPU reference calibration variant | Prefill proxy(tok/s) | Decode(tok/s) | PPL increase vs original | Quality screen |
|---|---:|---:|---:|---|
| Full97groups | 278.56 | 10.502 | +3.51% | Reject |
| Exclude8-rowheadscale | 274.15 | 10.613 | +3.61% | Reject |
| Defaultskip-down73groups | 266.65 | 10.597 | +5.22% | Reject |

Omitting the under-observed head scale does not improve quality; the standard skip-down policy is worse with this calibration source. The eight-target auxiliary unquantized Tinygrad CPU check repeats exactly and matches all adapter top-token choices, but its NLLs differ; that sample does not replace the full independent quality screen.

The installed RKNN runtime rejects FP16-activation/INT8-weight matmul(type5), so that path is not adopted. Existing grouped INT8 PC chains pass24integer/canary checks and25cachedFP16health checks. Splitting K3072 into4×K768 keeps weight bytes unchanged: isolated decode matmuls slow2–4%; prefill matmuls slow42–105%. Host quantization/dequantization and model quality were not measured by that primitive. Smaller-group quantization remains a new accuracy/throughput hypothesis requiring complete model qualification.

Both hardware batches restore original services with two fresh replies each, preserving the original GPU and stock host settings. No commit or push. [Raw calibration, all quality losses, comparator contract, CPU attribution and grouped-command timings](docs/benchmark-telechat-reference-quality-20261103.json).

## SDK output qualification and TeleChat calibration — November 3, 2026

No selected model timing changes in this batch: the main table still has 14/21 dated median leads in both phases. LFM remains1209.23prefill/69.68decode tok/s versus1245.86/62.16; independent quality and model maximum remain open.

At M128/N3072/K1024, SDK INT8→INT32 and FP16→FP16 controls each match all393216outputs. INT8→FP32 with normal weights aborts at `set_io_mem_B`; prepacked native INT8 weights fix this binding path and all393216FP32outputs match. Three observational GDB captures each preserve one ordered108-word task. Working INT8→FP32 uses DPU format`0xa0000000`, scale`0x4000`, shift`14`; this does not establish a direct FP16 output recipe.

The three-core A16/C4 INT32/FP32 primitive comparison passes6changed-input/guard checks and7cachedFP16health checks. Device medians are0.8699/0.8677ms—effectively tied, with4bytes/value on both paths. Two direct INT8→FP16 prototypes time out and remain rejected. The installed SDK rejects INT8×INT4→FP16 type15 at create (`-5`). No output-format flag is deployed and no model win is claimed from these tests.

TeleChat’s faster calibrated candidate remains quality-rejected. A new CPU-only calibration mode now reads checkpoint embedding rows directly and uses bounded FP32 BLAS projections, avoiding the slow vocabulary-wide reference reduction. Tests cover signed-zero/invalid-index behavior, mapped weights, chunk tails, projection dtype/bias rounding and hook/allocator cleanup. Sixteen tests plus12subtests, mypy293files and repository lint pass. The fixed-alpha0.5, same-eight-prompt reference calibration is running under a1.25GiBcap with2GiBglobal reserve; it is not a quality result. The failed slow/OOM/signed-zero setup attempts are retained.

Original GPU/NPU services are restored with two fresh replies; no board tuning, commit or push. [Raw controls, register captures, failures, numerical checks and live calibration](docs/benchmark-sdk-output-qualification-20261103.json).

## LFM450 cold-input investigation — November 3, 2026

The selected production result remains **1209.23 prefill / 69.68 decode tok/s**, versus RKLLM **1245.86 / 62.16**. This screen qualifies no new default. Across the full main table, 14/21 dated model medians lead in both phases; independent quality and model maximum remain open.

The completed native diagnostic explains why the prior raw short-convolution fusion is unhelpful: control/fused CPU totals are 44.06/43.96 ms, copy/cache totals 7.87/10.53 ms and NPU-call totals 57.32/59.68 ms. Eight requests prove native execution and retain per-call timers plus physical buffer ranges. A later one-output diagnostic assertion failed after those requests; the raw failed status is retained and saved counters were independently verified. These instrumented timings do not enter the speed table.

A controlled cold-input component test invalidates the mapped raw input before each call and times after invalidation. Original pipeline / old fusion / four-row fusion: **0.7286 / 0.7596 / 0.7249 ms**. The row-tiled kernel preserves 120 output/cache byte comparisons but provides no useful gain over the original pipeline. The prior hot-input component gain is insufficient evidence for serving performance.

A separate unprofiled prefill-only event-wait test reuses exactly one native graph and buffers. Control/candidate TTFT is **107.77** / 108.64 ms, prefill proxy **1187.71** / 1178.24 tok/s, decode **69.93** / 69.70 tok/s. Only one of four blocks improves; all 64 full-vocabulary vectors and 29 serving checks pass. Reject this change too. The installed SDK type9 output probe creates a context but aborts before its completed-run record; narrower NPU output remains unqualified, not disproven in hardware.

Original services, settings and selection are restored with two fresh replies and the GPU preserved. No host tuning, commit or push. [Profiles, cold-cache trial data, exact checks, SDK failure and restoration](docs/benchmark-lfm450-cold-profile-20261103.json).

## Qwen margin follow-up — November 3, 2026

All seven dated Qwen API medians still lead the published RKLLM rates in prefill and decode; raw report hashes, medians and 70 requests/126 checks were independently reverified. These retain their November 2 source epoch. Qwen2 prefill and Qwen3.5 4B decode remain narrow leads, and independent output quality and model-maximum context are unqualified.

Two new Qwen2 candidates were rejected. SDK input-alias recognition removed no further copies (103 input aliases and 73 output aliases in both captures). The corrected paired HTTP control/candidate TTFT is **130.15** / 140.54 ms, prefill proxy **983.49** / 910.79 tok/s, decode **48.82** / 48.68 tok/s; all four candidate blocks lose, while all 29 serving checks and historical replies pass. This private comparison does not replace the production table. A smaller GQA attention PV tile preserves all 56 numerical cases but loses the linked CPU comparison, **0.5583** / 0.5863 ms. Neither candidate is enabled.

The current Qwen3.5 4B native profile proves one prefill and 63 decode steps per measured request, with no fallback. Decode spends **89.91%** of native time in NPU matmul calls including submit/wait, **9.70%** in CPU kernels and **0.39%** in copies/cache synchronization. Per decode step these groups average **138.66 / 14.95 / 0.61 ms**. These are diagnostic timings, excluded from the speed table. Target weight DMA, task/submission behavior and the dominant matrix shapes before another CPU microkernel attempt.

The invalid first alias comparison and failed initial profiler hook remain recorded. Replay CPU tests (47 + 45 subtests), 56 CPU numerical cases, mypy (293 files) and repository lint pass. Original services, settings and selection were restored with two fresh replies and the GPU preserved; no sudo tuning, commit or push. [Raw cohorts, source epochs, failures, profile and restoration](docs/benchmark-qwen-margin-screen-20261103.json).

<!-- lfm450-raw-shortconv-screen-20261103 -->
## LFM2.5-VL 450M: raw short-convolution fusion not promoted, November 3

A private raw-gate CPU fusion preserves120output/cache byte comparisons and all32full-vocabulary/1024natural-target model hashes. It uses the existing projection matmul/weights/scales and falls back forpartial/decode inputs. Linked actualCPUfragment medians are0.753→0.134ms onheap input and0.708→0.176ms onliveNPU-mapped input. These exclude projection NPUmatmul and do not establish a model speedup.

ActualAPI withfourfullwarmups perarm and16balanced requests loses:TTFT100.37→108.63ms (8.2%higher). All29servingchecks andnative-run/10-versus0fusedcall proofs pass. No default is changed. A read-only diagnostic falsifies the initial projection-download hypothesis: the raw shortconvinputs are borrowed; ten512KiB FFNdownloads instead lose borrowing when scratch is later reused byCPUquantizers under the existingCOPY-onlypolicy. That policy remains unchanged. ActualCOPYtime attribution is the next step, not an assumption that the copycount explains the whole loss.

The original signed-zero CPUfailure, first-entry ABI preflight issue and traced-cache realization failure are retained. The fixed model and both control/candidate traces remain separate epochs. Originalmodels/options/settings/selection andtwofreshreplies restore withGPUprocesspreserved andstocksettings unchanged. Production remains the dated1209.23prefill/69.68decode cohort. [EveryCPU/model/API result,failedsetup,ISAanalysis andborrowdiagnostic](docs/benchmark-lfm450-raw-shortconv-screen-20261103.json).
<!-- end lfm450-raw-shortconv-screen-20261103 -->


<!-- lfm450-sdk-tail-screen-20261103 -->
## LFM2.5-VL 450M: SDK-tail consistency gate remains open, November 3

The production K512 emitter matches every ordered word of the retained352/320-core SDK captures. It passes14full INT32/guard checks and15interleaved FP16health checks. Device medians are0.3733ms ordinary and0.2547ms SDK (31.8%faster), excluding CPU packing/dequantization. The optional packet changes only the K512 segment toA16; both K2048segments and every quantization scale remain unchanged. Four full-model processes preserve32full-vocabulary vectors and all1024natural target hashes.

The actualAPI uses independent captures, fourfull warmups perarm and16balanced requests at200msidle. Both native paths execute before measurement; every timedrequest advances its native counter and proves16ordinary orSDKtail calls. Median TTFT improves110.20→105.31ms (4.44%), but only2/4blocks improve, missing the predeclared3/4gate. All29servingchecks pass; no app default is promoted. Selected production remains the separate1209.23prefill/69.68decode cohort above.

Original services/options/settings/selection and two fresh replies are restored, preserving the originalGPU andstocksettings. CPU70tests/11subtests, mypy293andlintpass; onehardware-onlyskip. IndependentRKLLMquality,modelmaximum,images andconcurrentgeneration remain open. [All primitive/model/API samples,sourceepochs andrestoration](docs/benchmark-lfm450-sdk-tail-screen-20261103.json).

A separate CPU follow-up rejects grouped two-output down-dequantization:20byte comparisons pass, but linked C timing is unchanged with ordinary layout and32.9%slower withSDK layout. No runtime/app source is promoted. [Numerical results,actual kernel-chain timing and source](docs/benchmark-lfm450-grouped-dequant-rejected-20261103.json).
<!-- end lfm450-sdk-tail-screen-20261103 -->


<!-- lfm450-upload-policy-20261103 -->
## LFM2.5-VL 450M: input aliases with driver synchronization, November 3

The exact checkpoint/context-512 profile keeps accepted input aliases while retaining driver synchronization for large allocations. Small-buffer native cleaning stays enabled, including83decode sites. Existing backend defaults and original producer whitelist are preserved; the new optional switch controls the large-arena exception separately.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms), RKLLM / oNPU | Tokens/s, RKLLM / oNPU | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | ---: | ---: | :---: |
| LFM2.5-VL (text decoder) | 450M | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **102.74** / 105.85 | 62.16 / **69.68** | — / — |

Prefill proxy, RKLLM / oNPU: **1245.86** / 1209.23tok/s. Two fresh production workers pass20measurements/36checks. Process medians are1250.66/69.86and1123.53/69.62prefill/decode. Only the first narrowly leads reference prefill; pooled prefill remains below target. Stockadaptive governors,200msidle and originalGPUresidency; no sudo orboardtuning.

The paired alias-only API comparison reduces TTFT122.70→112.48ms (8.33%),3/4positiveblocks, with slightly higherdecode. Every measuredrequest advances its selected native counter and proves25/67aliases with zero large-arena native-clean sites. This is a separate cohort; its control's first timedrequest was its first native execution after ordinary warmups.

The full native-clean recipe is rejected:102.26→119.53ms TTFT despite exact logits. Metadata shows67uploads inside a5.44MBallocation, with whole-allocation size as the common native guard miss. Driver calls already receive the bounded offset/size; whole-arena kernel flushing is not established. The selected policy avoids that slower native path.

Actual-port saved32full-vocabulary vectors and all1024natural-target hashes match exactly. A post-numerical assertion expected42direct provenance records; actual26is correct. Its failed exit remains; an independent receipt verifies savedNPZ bytes, natural hashes and0/67/83execution counts without rerunning inference. Both owned batches restore originals/options/settings/selection and two fresh replies, preservingGPUprocess. Backend83CPUtests/56subtests, app486tests/30subtests, mypy293andlintpass; threehardware-only/backend and threeapp skips.

Independent RKLLMquality, model maximum, images and concurrent generation remain open. [Every result, rejected path, metadata failure, independent qualification and restoration](docs/benchmark-lfm450-upload-policy-20261103.json).
<!-- end lfm450-upload-policy-20261103 -->


<!-- lfm450-ksplit-20261103 -->
## LFM2.5-VL 450M: K-split production API, November 3

The exact checkpoint/context-512 profile now uses the guarded128-row K-split down projection and qualified batched CPU producer. Both halves keep the original4096-channel scale; INT32 partials are added before FP32 conversion/dequantization. The original weights remain for decode/partial fallback. Extra prepared weights total64MiB.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms), RKLLM / oNPU | Tokens/s, RKLLM / oNPU | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | ---: | ---: | :---: |
| LFM2.5-VL (text decoder) | 450M | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **102.74** / 111.76 | 62.16 / **69.96** | — / — |

Prefill proxy, RKLLM / oNPU: **1245.86** / 1145.34tok/s. Two fresh production workers pass20measurements/36functionalchecks. Separate balanced actualAPI control/candidate TTFT is111.48/99.60ms (10.65%lower), with3/4positiveblocks and less than1%decode regression. Every measured arm proves its intended32NPU calls. The two earlier independent overlay workers measure1127.39/69.93and1064.77/69.58prefill/decode; all are retained rather than replaced by the paired result.

Four private backend processes give control127.45/128.84ms and candidate103.33/104.52ms. Both candidates and the actual generic backend port preserve32full-vocabulary vectors and all1024natural target vector hashes. The primitive improves0.806→0.590ms with14full INT32/guard checks and29interleaved FP16health checks; that timer excludes packing/reduction/dequantization. The model candidate also changes its CPU producer, so the complete-request gain is not attributed solely to NPU tiling.

The first paired diagnostic failed on an uncaptured control warmup; it remains failed and contributes no timing. The corrected cohort requires native proof on every measured request. Owner restores originals/options/settings/selection and two fresh replies, preserving the GPU and stock settings. No sudo orboardtuning. Independent RKLLM quality, model maximum, image processing and concurrent generation remain open; the all-model goal is not complete. [All trials, source epochs, failed setup and restoration](docs/benchmark-lfm450-ksplit-20261103.json).
<!-- end lfm450-ksplit-20261103 -->


<!-- lfm450-static-default-20261102 -->
## LFM2.5-VL 450M: static first chunks, November 2

The exact-checkpoint context-512 profile enables static greedy first chunks for ordinary attention/short-convolution blocks. Serial recurrent scans and other blocks retain the dynamic route. Partial/cached requests, sampling, decode and completed-state ownership retain their contracts. Both the private prototype and actual port preserve32full-vocabulary vectors and all1024natural-target vector hashes exactly.

A balanced same-worker API comparison reduces median TTFT **126.62→114.58ms (9.51%)**, with3/4blocks positive and essentially unchanged decode. All27servingchecks pass. Independent overlay workers measure999.60/69.92and1057.99/68.87prefill/decode; those slower absolute results remain recorded. Current production-default measurements below are a separate cohort.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms), RKLLM / oNPU | Tokens/s, RKLLM / oNPU | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | ---: | ---: | :---: |
| LFM2.5-VL (text decoder) | 450M | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **102.74** / 110.85 | 62.16 / **69.86** | — / — |

Prefill proxy, RKLLM / oNPU: **1245.86** / 1154.69 tok/s. Two fresh production-default workers pass20measurements/36functionalchecks, with200msidle and original GPU residency. The idle diagnostic measures82.26mswithoutidle versus130.29msafter200msidle with identical prompt IDs; the warm raw-backend number does not replace API throughput. No sudo or board tuning.

Both owners restore original sessions, options, settings, selection and two fresh replies. Model maximum, independent RKLLM quality, image processing and concurrent generation remain open. The all-model goal is not complete. [Every worker, paired trial, numerical/source gate and restoration](docs/benchmark-lfm450-static-default-20261102.json).
<!-- end lfm450-static-default-20261102 -->


<!-- spark-shared-default-api-20261102 -->
## Spark-X2.5: qualified shared-worker default, November 2

The production context-512 profile now uses shared CPU workers for the checked head-gated erf graph. Two fresh default workers pass 20 measured uncached 128-input/64-output requests and 42 serving checks. Each parent starts with shared workers disabled; the selected child profile enables them. Historical API responses match, and all saved backend regression logits are bit-exact. Original sessions, settings and selection were restored with two fresh replies, preserving the original GPU process and stock settings.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms), RKLLM / oNPU | Tokens/s, RKLLM / oNPU | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | ---: | ---: | :---: |
| Spark-X2.5 | 1.7B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 386.23 / **351.24** | 15.61 / **15.81** | — / — |

Prefill proxy: RKLLM 331.41 / oNPU **364.43 tok/s**. Both default process medians lead both published rates. The narrow decode lead is a median comparison, not a guarantee for every request. Two earlier overlay workers also lead; their source epoch is retained separately. Four backend processes give control prefill medians of 306.26/311.71 and shared-worker medians of 399.41/403.79 tok/s, with all 32 full-vocabulary regression vectors exact in every process. API and backend measurement boundaries remain distinct.

The first cached follow-up still includes a new capture and is slow; three repeats per worker are recorded separately. Context boundaries, streaming and cancellation/recovery pass. Independent original/RKLLM quality, model maximum and concurrent generation remain open. The GPU was resident but idle during measurement. Packing aliases and streaming remain experimental and are not enabled by this profile.

Validation: 465 app tests, three skips and 30 subtests; 27 shared-pool CPU tests; replay/provenance checks; mypy on 293 files; Ruff. [Workers, trials, checks, source epochs and restoration](docs/benchmark-spark-shared-default-api-20261102.json). The earlier [factorial experiments](docs/benchmark-spark-native-pack-factorial-20261102.json) retain all unstable and rejected results.
<!-- end spark-shared-default-api-20261102 -->


<!-- spark-stream-ffn-investigation-20261102 -->
## Spark-X2.5: streaming verified numerically, November 2

Both connected experiments pass nine changed-input, tail, zero and extreme cases. Gate outputs, packed bytes, scales, INT32 results and final FP32 results match exactly. Selected-column integer oracles, 29 mixed FP16 health checks, output guards and cancellation/recovery also pass. The timers include final FP32 dequantization, but input quantization and upload happen beforehand. These are quantized-input FFN core timings, not complete inference or API throughput.

| Core experiment | Serial 128 rows (ms) | Serial halves (ms) | Overlapped halves (ms) | Net time reduction |
|---|---:|---:|---:|---:|
| Driver cache synchronization | 21.19 | 20.04 | 17.94 | 15.30%; 10/12 positive blocks |
| Native cache helpers | 19.00 | 19.71 | 17.60 | 7.38%; 11/12 positive blocks; below the 10% gate |

These experiments ran in different source and clock cohorts. Their absolute difference cannot be attributed solely to cache policy. Separate comparisons with existing native replay measured 17.87 vs 17.99 ms (v1), and 20.09 vs 18.08 ms (v2). The prototype omits input work, so neither establishes a complete FFN win. In v2, native cache helpers were configured on both sides, but eligibility differed: the existing capture recorded six native invalidation sites and zero native cleaning sites. The reason for those cleaning-guard misses is still unknown.

Replay also lacks complete-write recognition for SDK quantization and erf packing. A **default-off** capture-time experiment, `ONPU_REPLAY_EXTRA_PACK_ALIAS=1`, adds their eligibility while retaining extent, future-reader, lifetime, overlap and cache checks. CPU tests initialize outputs with opposing poison patterns and verify every packet and scale bit, including partial, padded and nonfinite cases. This experiment is not hardware-qualified or enabled by the app. Validation: six focused CPU tests and two subtests; 15 additional decode/generation CPU tests; mypy on 293 files; full-repository Ruff.

The existing shared quantizer is exact in six CPU cases and reduces component time from 0.367 to 0.338 ms (8.02%). No model gain is claimed. Next, compare complete FP32-input native FFN captures with the packing-alias flag off/on, using the same physical weights, and record actual aliases and cache-guard metadata.

All four hardware cases exited successfully. Original sessions, settings and selection were restored with two fresh replies and the original GPU process preserved. **Selected API remains 279.19 prefill / 15.80 decode tok/s**, versus RKLLM 331.41 / 15.61. Prefill parity, cached latency, independent quality and maximum context remain open. [Trials, numerical checks, sources and restoration](docs/benchmark-spark-stream-ffn-20261102.json).
<!-- end spark-stream-ffn-investigation-20261102 -->


<!-- spark-half-sdk-production-20261102 -->
## Spark-X2.5 — qualified 64-row NPU command port, November 2

The production backend now accepts explicit SDK shapesM64/N12288/K2048 andM64/N1024/K2048, using the actual captured one-task-per-core commands. This is a command-path port for the proposed two-half FFN pipeline; streaming and full-model gains are not yet qualified. Existing model arithmetic and selected API results are retained in their measured source epochs.

| M / N / K | Ordinary matrix-call median(ms) | SDK matrix-call median(ms) | Time reduction |
|---|---:|---:|---:|
| 64 / 12288 / 2048 | 1.659 | **1.175** | 29.1% |
| 64 / 1024 / 2048 | 0.582 | **0.465** | 20.2% |

Each of the literal and production cohorts passes28fullINT32 checks and29alternatingFP16health checks with guarded outputs; the production run has no prototype override. Four SDK one-core captures pass their independent integer oracles, and324ordered command words match the selected three per-core widths. CPU A16/C4 split/merge prerequisites pass six active-row boundaries, including64/65and127/128. These primitive numbers exclude packing and output dequantization and are not LLM throughput.

Validation:11CPU tests,1hardware-onlyskip,3subtests, mypy293files andfullrepositoryRuff. All six hardware cases exited0. Original services/settings/selection and two fresh replies were restored, preserving the original40kGPU process and stock board settings. Actual API remains279.19prefill/15.80decode versus RKLLM331.41/15.61; prefill parity, cached latency, quality and model maximum remain open. [Capture, production results, sources and restoration](docs/benchmark-spark-half-sdk-20261102.json).
<!-- end spark-half-sdk-production-20261102 -->


<!-- spark-closed-screens-20261102 -->
## Spark-X2.5 — closed component screens, November 2

No new full-model timing is claimed. GPU HOST-import erf packing passes all8exact packet/scale cases but is slower:10.55ms CPU versus17.47ms GPU, including completion. Dynamic4/16-row scheduling is16.77%/5.37% slower. The interpolated FP32factor table is31.45% slower despite low2.15e−7normalized activation error. The tanh approximation saves only5.41%, below its declared20%CPU gate; neither approximation proceeds to modelquality testing. Keeping WFE workers active changes four-callback time by only−0.04%. Prefetch16 saves4.37% in the component, insufficient to close the full-request gap. All trials are retained and no variant is promoted.

The diagnostic CPU split does not establish parking as a bottleneck: median elapsed3.84ms versus maximum worker-thread CPU2.67ms includes host/scheduling differences, and the paired hot-dispatch result is negligible. The next larger hypothesis is CPU/NPU overlap on separate64-row halves. Its CPU prerequisites already pass six boundary cases (1/17/64/65/127/128active): exact input A16 partitioning, output C4 packed bytes and scales. This is not an overlap, coherency or speed qualification. Selected API remains279.19prefill/15.80decode; prefill parity and cached-first-request latency remain open. [All component trials and prerequisites](docs/benchmark-spark-closed-screens-20261102.json).
<!-- end spark-closed-screens-20261102 -->


<!-- spark-sdk-api-20261102 -->
## Spark-X2.5 — first functional candidate API, November 2, 2026

The isolated SDK/head-gate/scalar-decoder profile passes10uncached128-input/64-output requests and18serving checks atcontext512. All repeated responses match,225projections executeonNPU and28erf-GELU/head-gate/attention blocks are verified. The original40kGPU remains resident. Stock adaptive settings and the2GiBreserve are preserved; minimum available RAM is3.96GiB. Both owners restored original sessions/settings/selection with two fresh replies. The first guard-only failure is retained.

Pairs are **RKLLM / oNPU candidate**, tok/s: prefill **331.41** /279.19, decode15.61 / **15.80**. API TTFT is458.47ms versus386.23ms. This is one process and a narrow decode median lead; prefill parity remains open. The candidate is an isolated overlay, **not the production default**. The main table now selects this actual API result; the old222.69/14.65backend result remains history and is not a matched causal baseline.

Cached follow-up is functionally correct but its first request takes2623.52ms with127input tokens reused and1output token. Only this first cached request was measured; steady cached latency and the role of compilation are unknown. Streaming, cancellation/recovery and448+64contextboundary checks pass. Independent quality, model maximum and concurrent generation remain unqualified. Next separate first-capture latency from repeated cached cost and inspect the one-token prefill path before considering warmed scalar first-token replay.

Validation:462app tests,3skips,30subtests;34focused options tests; mypy293files; fullbackend andchangedapp Ruff. The app adds erf-GELU/head-gate capabilities and checks both SDKtiles12288+1024; no backend arithmetic/kernel/default was changed. [All trials, checks, source epoch, failures and restoration](docs/benchmark-spark-sdk-api-20261102.json).
<!-- end spark-sdk-api-20261102 -->


<!-- spark-fast-exp-screen-20261102 -->
## Spark-X2.5 — corrected GELU screen and API candidate, November 2

**The earlier positive GELU component screen used generic exp2, while the full-model recipe uses fast exp2. Its gain does not establish an improvement to that recipe.** New CPU pairs set both actual fast-exp2 flags before backend imports. All eight adversarial packet/scale cases stay bit-exact in each cohort, but wave-only, scratch-only and combined scratch/batched-exp candidates regress10.52%,1.82% and6.63% respectively. All are rejected; no kernel is ported.

The existing SDK/head-gate/scalar-decoder recipe was subsequently tested through an isolated Spark API profile; the completed candidate report above records279.19/15.80tok/s. It previously passed full-model exactness and measured275.67prefill/15.72decode, versus published331.41/15.61. It remains below the prefill target. The app now has checked erf-GELU/head-gate capability plumbing; production profile selection is unchanged pending actual serving qualification. [Corrected CPU evidence](docs/benchmark-spark-fast-exp-screen-20261102.json).
<!-- end spark-fast-exp-screen-20261102 -->


<!-- spark-cpu-tiling-20261102 -->
## Spark-X2.5 CPU tiling screen, November 2, 2026

These are CPU-only component results, not new full-model throughput. All attention variants are bit-exact in six cases covering active rows1/17/65/127/128, cached starts0/3/128 and poisoned future/inactive rows. Twelve balanced timing rounds use the actual8-query-head/2-KV-head/dim256 geometry. The two-row case revalidates the earlier paired-query result; it is not a newly discovered optimization.

| CPU attention layout | Control median(ms) | Candidate median(ms) | Component time reduction |
|---|---:|---:|---:|
| Eight query rows, channel tile2 | 1.979 | 1.870 | 5.48% |
| Two rows × four grouped heads, channel tile2 | 1.892 | 1.748 | 7.61% |
| Four rows × four grouped heads, channel tile2 | 1.949 | 2.030 | −4.18%; rejected |

The separate exact erf-GELU row-wave screen measures4.472→4.104ms with generic exp2. A subsequent actual-fast-exp2 pair regresses10.52%, so the earlier gain and any projected full-model saving from it are superseded. Attention remains a component-only result, and the roughly78ms full-prefill gap remains open. No prototype is promoted and selected model timings stay unchanged. No NPU batch or service reconfiguration was needed. [Raw cases, all timings and source artifacts](docs/benchmark-spark-cpu-tiling-20261102.json).
<!-- end spark-cpu-tiling-20261102 -->


<!-- spark-partial-qkv-rejected-20261102 -->
## Spark-X2.5 — exact QKV fusion rejected; current profile, November 2, 2026

The private QKV prototype is **not promoted**. After correcting its initial geometry assertion, ordinary/SDK CPU oracles pass for actual64/256 rotary widths, the trained block's logits/cache are exact, and the full model executes28 prepared-QKV kernels with both32×131,072 vectors bit-exact. However, sixteen balanced complete requests measure control/candidate prefill **282.48/272.56tok/s (−3.52%)**, with three of four blocks slower; decode15.80/15.82 is effectively unchanged. Numerical correctness did not produce a useful speedup.

One separate diagnostic profile of the current WFE1/SDK1/GQA1/head-gate/static/scalar32 recipe identifies CPU erf-GELU packing94.08ms, CPU grouped attention62.07ms, and the largest SDK gate/up matmul58.85ms in prefill. These instrumented times are not throughput measurements. The generic-exp2 CPU row-wave screen passes exactness, but the subsequent actual-fast-exp2 pair is slower and rejects the prototype. All four owner attempts, including the initial failed assertion, are retained. Original services/settings/selection are restored with two fresh replies. [All trials, exactness, current profile and source artifacts](docs/benchmark-spark-partial-qkv-rejected-20261102.json).
<!-- end spark-partial-qkv-rejected-20261102 -->


<!-- spark-event-wait-paired-20261102 -->
## Spark-X2.5 — event-wait model pair, November 2, 2026

The existing newer backend recipe passes a single-resident wait-policy test: control/candidate decode **14.52/15.72tok/s (+8.26%)**, TTFT468.84/464.35ms (−0.96%) and prefill273.09/275.67tok/s. All four block decode gains are positive (4.36%,7.46%,9.66%,8.44%); all sixteen generated sequences and both32-vector full-vocabulary sets are exact. Mode0/1 is observed and restored0, with setup inside request latency. No arithmetic, OS or register recipe changes.

Decode's model median narrowly exceeds the published15.61 target; prefill remains below331.41. This is not an API qualification or promotion. The original services/settings/selection were restored with two fresh replies. A private partial-RoPE QKV prototype now has eight CPU oracle cases exact across ordinary/SDK layouts, including dynamic positions/tails and full cache bytes; its one-trained-block NPU check is running. No production kernel/default changed. [All wait trials, scopes, sources and exactness](docs/benchmark-spark-event-wait-paired-20261102.json).
<!-- end spark-event-wait-paired-20261102 -->


<!-- rwkv-event-wait-default-api-20261102 -->
## RWKV7 — qualified event-wait default API, November 2, 2026

The exact RWKV7-1.5B/context512 recipe now enables existing user-space event waiting. Two fresh default workers pass20 measured uncached128-input/64-output requests and36 serving checks, with historical replies unchanged. Each parent starts with WFE0; the checked profile overrides its actual child to WFE1, with placement confirmed. Original services/settings/selection are restored with two fresh replies; original server8091 and GPU PID are preserved. Fresh app processes use the new profile.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms), RKLLM /oNPU | Tokens/s, RKLLM /oNPU | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | ---: | ---: | :---: |
| RWKV7 | 1.5B | W8A8 /INT8 projections+FP32 helpers | 128 | 64 | 634.34 / **563.90** | 13.82 / **15.12** | 1486.19 / — |

Prefill proxy: RKLLM201.78 /oNPU **226.99tok/s**. Both default process medians lead in both phases. Two preceding environment-qualified workers also lead (229.90/15.19 and226.65/15.11); their earlier source epoch is retained separately. The only runtime-source difference is the tested profile default, not a kernel/math change.

The single-resident paired model comparison isolates the C wait policy: decode+12.55%, all four blocks positive, TTFT−0.63%, and all192 full-vocabulary vectors under both modes exact. API results confirm serving in separate clock/thermal cohorts; they do not attribute the entire cross-cohort API delta to WFE. Stock adaptive governors and the2GiB reserve are preserved; no sudo/voltage/IRQ/governor change. Validation:460 app tests,3skips,30subtests; mypy293 files; backend and changed-app Ruff. Independent original/RKLLM quality, model maximum and concurrent generation remain open. The prior latest stock195.43/13.40 and rejected narrow-CBUF results remain historical. [Every worker, trial, check and source epoch](docs/benchmark-rwkv-event-wait-api-20261102.json).
<!-- end rwkv-event-wait-default-api-20261102 -->


<!-- rwkv-event-wait-paired-20261102 -->
## RWKV7 — paired event-wait model result, November 2, 2026

The single-resident event-wait candidate passes its predeclared model gate: decode **13.31→14.98 tok/s (+12.55%)**, TTFT618.14→614.25ms (−0.63%), and prefill proxy207.07→208.38tok/s. All four block decode gains are positive (11.09%,12.10%,34.32%,21.42%). All192 full-vocabulary vectors under both modes and every generated sequence are bit-exact. The C wait mode is observed as0/1 through inference and restored afterward.

Both arms hold ordinary AttentionPool ownership across each request and leave the shared decode bridge inactive; this boundary differs from the actual API. These are unprofiled paired model measurements, not an API promotion. Original services/settings/selection were restored with two fresh replies. Two fresh API workers are now qualifying the same existing WFE setting; production defaults remain unchanged and selected latest stock API stays195.43/13.40tok/s. Broader quality/model maximum remain open. [Every request, CPU time, clocks, thermals, exactness and source cohort](docs/benchmark-rwkv-event-wait-paired-20261102.json).
<!-- end rwkv-event-wait-paired-20261102 -->


<!-- rwkv-narrow-cbuf-20261102 -->
## RWKV7 — latest stock API and narrow-CBUF comparison, November 2, 2026

The narrow-CBUF option is **not promoted**. Four fresh API workers in control/candidate/candidate/control order pass all72 serving checks and40 measured128-input/64-output/context512 requests. Both backend variants preserve192 full-vocabulary vectors exactly and prove48 matching native NPU plans per greedy/teacher capture, with actual bank values0x48/0xb1. Their outputs do not establish comparable RKLLM quality.

| Recipe | TTFT(ms) | Prefill proxy(tok/s) | Decode(tok/s) |
| :--- | ---: | ---: | ---: |
| RKLLM W8A8 reference | **634.34** | **201.78** | **13.82** |
| Latest stock oNPU API | 654.97 | 195.43 | 13.40 |
| Unpromoted narrow-CBUF API | 684.63 | 186.96 | 13.47 |

Pooled decode changes+0.47%; TTFT changes+4.53%. Both published-rate targets are missed. Prefill geometry is unchanged, so its slowdown is not attributed to CBUF. Temperatures reach85.9°C; recorded CPU maximum-frequency caps fall as low as408/600MHz in some requests. These are observed operating conditions, not privileged tuning changes or a proven sole cause. The earlier203.58/13.62 cohort remains historical; the selected latest stock row is now195.43/13.40. Production code/defaults are unchanged. Original services/settings/selection are restored with two fresh replies;321 source hashes match. [All trials, environments, command-bank proofs, clocks and checks](docs/benchmark-rwkv-narrow-cbuf-20261102.json).
<!-- end rwkv-narrow-cbuf-20261102 -->


<!-- minicpm3-baseline-quality-20261102 -->
## MiniCPM3 — unchanged-recipe quality control, November 2, 2026

The unchanged absorbed-MLA INT8 recipe matches **all 32 saved full-vocabulary regression vectors bit-for-bit**, then fails the independent same-Q8-checkpoint CPU reference screen on 16 disjoint WikiText-2 windows /1,024 targets. Mean NLL delta is **+0.071466**, pooled perplexity ratio **1.074082** (7.41% higher), case-bootstrap95 upper +0.103619, and worst case +0.258780. The declared limits are log(1.02), log(1.02) and0.1; all three fail.

The expanded candidate's measured mean gap is smaller (PPL ratio1.053664), but its paired case-bootstrap95 interval against baseline is [-0.053666, 0.014573] NLL and includes zero. Both fail the CPU-reference target; the whole quality gap cannot be attributed to expansion. Investigate the shared quantized projection path before another arithmetic-changing speed promotion.

Every NLL and the bootstrap were independently recomputed from finite saved logits. Original services/settings/selection are restored with two fresh replies;321 runtime sources and selected API **36.53 prefill /5.42 decode tok/s** are unchanged. This is a limited implementation reference, not original FP16 HF/RKLLM quality certification. [Raw vectors, gates, source pins and control comparison](docs/benchmark-minicpm3-baseline-quality-20261102.json).
<!-- end minicpm3-baseline-quality-20261102 -->


<!-- minicpm3-wfe-active-api-20261102 -->
## MiniCPM3 — qualified active decode-pool API recipe, November 2, 2026

Two fresh API workers enable the prepared CPU MLA decode pool under the WFE1 context-512 recipe. Across 20 measured uncached 128-input/64-output requests, median TTFT is **3503.60 ms**, prefill proxy **36.53 tok/s**, and decode **5.42 tok/s**. The prior active-pool-off API cohort was 3581.48 ms / 35.74 / 5.03; the new cohort changes decode by +7.77% and TTFT by -2.17%.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms), RKLLM / API | Tokens/s, RKLLM / API | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| MiniCPM3 | 4B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **1408.49** / 3503.60 | **5.94** / 5.42 | 4384.02 / — |

Prefill proxy: RKLLM **90.88** / API 36.53 tok/s. Both workers beat the prior 5.027 tok/s decode median, pooled decode gain is at least 3%, pooled TTFT regression is at most 3%, and the owner preserved the 2 GiB reserve and restored original services/settings with two fresh replies. All 40 serving checks and four native paths per worker pass; each native path records 124 projection-pool calls with a nonzero endpoint. Both API rates remain below RKLLM.

The separate paired model run compares active pool on/off with WFE1 in both arms: decode gain 4.44%, all four blocks positive, exact 32 full-vocabulary logit vectors and 22-ID outputs, and exactly 7,812 added dispatches. That is the causal pool evidence; the API comparison is a separate-cohort serving confirmation and does not attribute the entire API delta to the pool. The earlier busy-wait pool rejection remains retained. Validation: 460 app tests (3 skipped), 34 initial plus 23 expanded backend tests, mypy 293 files and backend/scoped-app Ruff. Independent quality, model maximum and broad repeatability remain open. The exact MiniCPM3 source recipe enables active decode dispatch; the backend option remains off for other callers.

[Two API reports, trials, checks and source map](docs/benchmark-minicpm3-wfe-active-api-20261102.json) · [Paired active-pool model evidence](docs/benchmark-minicpm3-wfe-active-decode-20261102.json) · [Retained busy-wait rejection](docs/benchmark-minicpm3-active-decode-20261102.json).

<!-- end minicpm3-wfe-active-api-20261102 -->

<!-- minicpm3-expanded-attention-model-20261102 -->
## MiniCPM3 — expanded-attention model investigation, November 2, 2026

The staged candidate measured **74.23 prefill-proxy / 5.64 decode tok/s**, with TTFT 1724.27 ms (three measured requests after three warmups, 128 input / 64 output / context 512). Its raw report remains `complete=false`: timing finished, then the teacher-input JIT check failed because its input view differed from capture. The separate corrected numerical run completed; its 32-target local screen **fails**. Scores and thresholds are retained in the report. This screen reuses a repeated-prefix local fixture; independent held-out quality remains open.

Prefill expands K/V on the NPU, then uses narrower CPU QK/PV kernels; decode retains the compressed latent cache and existing pooled projections. This changes arithmetic and is not an arithmetic-preserving optimization. Candidate timing and the selected API use different cohorts and boundaries, so their difference is not a causal speedup claim. RKLLM targets remain 90.88 prefill / 5.94 decode tok/s; both candidate medians remain below them. The candidate is rejected by the local quality screen and is not promoted.

All sixteen attempts, including metadata, allocation-cycle and memory-reserve failures, remain recorded. Original services/settings/selection were restored with two fresh replies. The selected API remains **36.53 / 5.42 tok/s** and its 321-file source epoch is unchanged. [Results, all attempts and source artifacts](docs/benchmark-minicpm3-expanded-attention-model-20261102.json).
<!-- end minicpm3-expanded-attention-model-20261102 -->

<!-- minicpm3-residual-followup-active-20261102 -->
### MiniCPM3 — precision, compact buffers and independent quality follow-up

Independent 1,024-target NLL screen fails: mean NLL delta 0.052274, pooled PPL ratio 1.053664, case-bootstrap95 upper 0.078826, worst case 0.191540. Local32 RMS/TV still fail (0.15286/0.06811), despite local PPL ratio0.99070 passing. No serving recipe is promoted. Selected API remains **36.53 prefill /5.42 decode tok/s**, below RKLLM90.88/5.94.

The compact first-prefill CPU QK+softmax+PV chain measures6.135→4.972ms (about19% lower component time), with four guarded cases exactly preserving all active scores/probabilities/outputs. Actual NPU block arrays are byte-for-byte identical to the wider two-component variant. The complete first-block diagnostic preserves ordinary symbolic output exactly and has expanded-static RMS1.39e-7; all cache bytes match. Dynamic-head scheduling passes twelve numerical groups; its speed is unqualified.

The independent same-Q8-checkpoint llama.cpp CPU reference covers16 disjoint WikiText-2 test windows/1,024 targets (NLL2.3654802,PPL10.6491513); all raw logits, target IDs, NLL recomputations and artifact hashes verify. This is an implementation reference, not original FP16 HF/RKLLM quality certification. All owner cases, including failed diagnostic captures, are retained. The wide-FFN CBUF primitive passes exact INT32 results, output guards and twelve FP16 health checks, but primitive time improves only about2%, below the declared25% target. It is not promoted; no full-model speed gain is claimed. Original services/settings/selection are restored with two fresh replies;321 production sources and selected benchmark rows are unchanged. [Results, thresholds, every case and sources](docs/benchmark-minicpm3-precision-layout-quality-20261102.json).
<!-- end minicpm3-residual-followup-active-20261102 -->


<!-- minicpm3-expanded-kv-evidence-20261102 -->
## MiniCPM3 — expanded-K/V prefill investigation, November 2, 2026

The FP16xFP16→FP32 M128/K256/N5120 SDK primitive passes normal, native and changed-seed layouts, exact output checks and INT8 health before/after. Native run+sync is 1.20+0.06 ms on one core; CPU packing is excluded. Passive capture records one submit/one selected active task (the submit declares three task slots) and exact output, with the ordered decoded register writes retained in the linked raw capture artifact.

The trained-operator screen uses block-0 K_B/V_B tables (full K/V table SHA 04b83ab561111a7e14038bc7ba0f25802d665fcca7fc2287821980c4eda7e853) with six changed synthetic latent inputs. The FP16-input F64 oracle maximum absolute error is 2.98e-07; original-FP32 comparison RMS spans 0.000000–0.000214. Complete operator medians are 23.14 ms CPU-absorbed versus 4.46 ms NPU-expanded. Immutable weight preparation is excluded from those numbers. CPU uses ordinary TinyJit; NPU uses native C replay, so these are different formulations and dispatch boundaries.

These are primitive and component results, not model logits, quality or speed evidence: trained weights cover block 0 only, inputs are synthetic, and no production default changed. The next full-model gate is prefill-only expanded K/V with compressed latent-cache M1 decode retained, predeclared distribution/NLL checks for the arithmetic-changing path, an independent held-out quality screen and original-GPU/2 GiB-reserve restoration.

[Three owner-validated reports, source pins and unmodified register capture](docs/benchmark-minicpm3-expanded-kv-20261102.json) · [Source artifact map](docs/benchmark-minicpm3-expanded-kv-source-20261102.json).

<!-- end minicpm3-expanded-kv-evidence-20261102 -->


<!-- minicpm3-llama-cpu-ref-20261102 -->
## MiniCPM3 — llama.cpp CPU reference, November 2, 2026

The installed binary successfully runs the exact Q8_0 checkpoint with four threads on CPUs4–7, zero GPU layers, depth0, three repetitions and repacking disabled. These are standalone synthetic throughput tests, with different timing boundaries and allocation from the oNPU API; they are not API TTFT or output-quality comparisons.

| Engine / workload | Throughput (tok/s), mean ± sample standard deviation |
| :--- | ---: |
| llama.cpp CPU, pp128 | 10.32 ± 0.14 |
| llama.cpp CPU, tg64 | 2.11 ± 0.59 |

The binary reports **b92761a**, while checkout HEAD is **0893ec9**. Matching b92761a git objects and the actual CPU-library disassembly are retained: the Q8 dot contains SDOT, and the F16 dot contains FMLA and half-to-float conversion. These are different operand/reduction contracts from oNPU's prepared FP16 tables; no direct port or hot-kernel timing is claimed. The matching MiniCPM3 graph expands latent K/V before generic attention, providing a concrete phase-specific prefill strategy to evaluate. Repacking was disabled for memory headroom, so this is not a best-configuration llama.cpp claim. Minimum available RAM remained 6.69 GiB, with the original GPU resident; original services were restored with fresh replies.

[Raw output, exact binary/source identities, ISA and limitations](docs/benchmark-minicpm3-llama-cpu-ref-20261102.json).

<!-- end minicpm3-llama-cpu-ref-20261102 -->


<!-- minicpm3-wfe-api-20261102 -->
## Historical MiniCPM3 — WFE-only API recipe before projection pooling, November 2, 2026

The exact context-512 recipe now enables host-pool event wait (observed mode 1 across 62 shared-pool blocks); decode-specific wait remains off. Two fresh HTTP workers pass 20 measured requests, 40 serving checks and four native execution-path proofs per worker. Pooled median TTFT is **3581.48 ms**, prefill proxy **35.74 tok/s**, and decode **5.03 tok/s**. The previous API cohort measured 3719.64 ms / 34.41 / 4.44; pooled decode change is +13.23% and TTFT change is -3.71%.

| Model | Scope | TTFT(ms), prior API / WFE API | Prefill proxy (tok/s), prior API / WFE API | Decode (tok/s), prior API / WFE API |
| :--- | :--- | ---: | ---: | ---: |
| MiniCPM3/4B | 128 uncached input / 64 output / context 512 | 3719.64 / 3581.48 | 34.41 / 35.74 | 4.44 / 5.03 |

Both API processes exceed the previous 4.439 decode median; pooled decode gain is at least 3%, and pooled TTFT regression is at most 3%. Those reports matched their recorded 321-file source epoch before/after the runs, preserve the original GPU, and pass the 2 GiB reserve. The owner restored original services/settings and recorded two fresh replies. A separate paired model-level WFE comparison has exact full logits and all 22 generated sequences; because the API runs are separate cohorts, their rate delta is not attributed entirely to WFE. Both API rates remain below RKLLM (90.88 prefill / 5.94 decode); independent quality and model maximum remain open. The validation record retains 454 app tests (3 skipped), 29 backend worker/lifecycle tests, mypy over 293 files and backend/scoped-app Ruff.

[Two API reports, trials, serving checks and source epoch](docs/benchmark-minicpm3-wfe-api-20261102.json) · [321 runtime source hashes](docs/benchmark-minicpm3-wfe-api-20261102-source.json) · [Paired model-level WFE proof](docs/benchmark-minicpm3-wfe-20261102.json).

<!-- end minicpm3-wfe-api-20261102 -->

<!-- qwen-selected-api-summary-20261102 -->
## Qwen family — measured API results, November 2, 2026

Seven fresh API cohorts were run from one pinned 321-file source epoch. Subsequent runtime changes are tracked separately; these Qwen timings retain their measured source epoch. The [independent audit](docs/benchmark-qwen-evidence-audit-20261102.json) lists the nine runtime files that now differ and verifies all report hashes and medians; it adds no new timing. Each uses 128 uncached input tokens, 64 actual output tokens and context 512, with stock adaptive governors, no sudo tuning and the original GPU model resident. Qwen3-VL covers text only. The Qwen3 case uses the v1 staged recipe; the other six use v2. The Qwen2 v1 attempt failed its pre-timing placement assertion and is retained separately; it contributes no timing.

Pairs below are **RKLLM / oNPU**. Bold identifies the faster median in each pair; `Tokens/s` means decode. The process runs provide one fresh process per model; they do not establish broad process repeatability. Independent original/RKLLM quality, model-maximum context and the all-model goal remain open.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Qwen2 | 0.5B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 145.90 / **141.62** | 41.58 / **48.78** | — / — |
| Qwen3 | 0.6B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 199.09 / **184.83** | 32.91 / **40.48** | — / — |
| Qwen2.5 | 1.5B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 378.31 / **355.97** | 16.69 / **17.42** | — / — |
| Qwen3-VL (text only) | 2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 383.62 / **361.86** | 14.98 / **16.08** | — / — |
| Qwen3.5 | 0.8B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 587.74 / **427.96** | 27.05 / **30.94** | — / — |
| Qwen3.5 | 2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 776.95 / **544.88** | 13.59 / **14.39** | — / — |
| Qwen3.5 | 4B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 2068.88 / **1689.74** | 6.22 / **6.29** | — / — |

Memory is omitted from this summary; individual raw studies retain their own memory data and accounting limits.

| Model | Prefill proxy (tok/s), RKLLM / oNPU | Selected evidence |
| :--- | ---: | :--- |
| Qwen2 0.5B | 877.31 / **903.82** | [Current-source run record](docs/benchmark-qwen-current-api-20261102.json) |
| Qwen3 0.6B | 642.93 / **692.53** | [Current-source run record](docs/benchmark-qwen-current-api-20261102.json) |
| Qwen2.5 1.5B | 338.35 / **359.58** | [Current-source run record](docs/benchmark-qwen-current-api-20261102.json) |
| Qwen3-VL (text only) 2B | 333.66 / **353.73** | [Current-source run record](docs/benchmark-qwen-current-api-20261102.json) |
| Qwen3.5 0.8B | 217.78 / **299.09** | [Current-source run record](docs/benchmark-qwen-current-api-20261102.json) |
| Qwen3.5 2B | 164.75 / **234.91** | [Current-source run record](docs/benchmark-qwen-current-api-20261102.json) |
| Qwen3.5 4B | 61.87 / **75.75** | [Current-source run record](docs/benchmark-qwen-current-api-20261102.json) |

Median prefill and decode both exceed the recorded RKLLM rates for 7/7 models. The narrowest leads are Qwen2 prefill (+3.02%, 6/10 requests leading) and Qwen3.5 4B decode (+1.18%, 7/10 leading); Qwen2.5 leads 9/10 requests in each phase. Per-request wins and ranges are recorded in the result JSON; the full set does not establish an every-request lead. All seven reports retain 10 measured requests and 18 serving checks, and their source-before/source-after hashes match the same 321-file measured epoch. The original owner restored its saved services/settings and recorded two fresh replies. Quality, maximum-context qualification and the all-model goal remain open.
[Seven API reports, per-trial ranges, owner restoration and source manifest](docs/benchmark-qwen-current-api-20261102.json) · [Pinned 321-file source map](docs/benchmark-qwen-current-api-20261102-source.json)
<!-- end qwen-selected-api-summary-20261102 -->

<!-- minicpm3-worker-profile-20261102 -->
## Historical MiniCPM3 — worker attribution and wait-policy comparison before API qualification, November 2, 2026

The corrected trace is valid, all four 64-token outputs match, and original models/settings are restored with fresh replies. It contains 446 scheduler/sensor samples (actual median gap 36.38 ms, maximum 61.23 ms) plus exact per-group counters. Instrumentation runs only in the staged process; production runtime files are unchanged.

Equal ten-head query partitions take about **319/320 ms CPU time on CPUs4/5 versus 617/617 ms on CPUs6/7** across 62 layers. Wall time is close to CPU time, so the difference is mostly executing work rather than a long runqueue delay. Value projection differs less: about 200/200 versus 244/244 ms. Request-boundary clocks alone had hidden that per-stage difference.

During decode, each worker on CPUs5–7 is on-CPU for roughly **12.93 seconds across a 13.1-second sample span**, while the main thread uses about 4.36 seconds. This includes busy-waiting. CPU frequency limits fall during the trace; NPU samples stay at 800 MHz. Those observations support a waiting-policy test, not a causal claim that a clock change alone fixes inference. The sampler itself uses roughly 26–30% of one little core; these are diagnostic data, not selected throughput.

The existing event-wait comparison is complete: control/candidate decode is **4.062 / 4.875 tok/s (20.02% higher)**, with median block gain 17.13%. Prefill TTFT regresses 1.85%, within the predeclared 3% limit. All declared gates pass, full logits and 22 generated sequences are exact, and the 2 GiB reserve is preserved. This is a model-level paired result, not an API promotion. Production runtime and selected API remain **34.41/4.44 tok/s**, below RKLLM 90.88/5.94. Original services are restored with two fresh replies after the shared Qwen batch. [Completed policy test and remaining API work](docs/benchmark-minicpm3-wfe-20261102.json).

<!-- end minicpm3-worker-profile-20261102 -->


<!-- minicpm3-active-decode-20261102 -->
## MiniCPM3 — optional active decode projection workers, November 2, 2026

The active CPU projection prototype is **rejected**. Its 61.85% component gain did not carry into complete inference. Across all sixteen balanced measured requests, control/candidate decode is **4.045 / 4.038 tok/s (-0.16%)**. Block effects are +9.94%, −0.25%, −5.69% and −2.77%: only one is positive, and the median is -1.51%. It fails every declared decode gate. Shared-prefill TTFT changes only 0.43%.

All 32×73,448 logits and every generated ID are exact. Per-request source proofs confirm zero callback addresses for serial decode and 124 active callback addresses for the candidate; the teacher path also proves all 124 active projections. This was a real tested branch, not an unused flag.

The optional production code and its test are removed, with a concise reproduction patch retained. All **321 qualified API runtime files are restored byte-for-byte**. Retirement checks pass 19 CPU tests (one skipped), mypy over 293 files and lint. Original services/settings/selection are restored with two fresh replies. Selected API remains **34.41 prefill / 4.44 decode tok/s**, below RKLLM 90.88/5.94.

Next is worker compute/wait and CPU-stage attribution under the actual model workload before another microkernel. Source review confirms parked dispatch already transiently pins the caller to CPU4 and the wake helper targets CPU0; those are not unimplemented fixes. [All trials, gates, exactness, retired patch and restoration](docs/benchmark-minicpm3-active-decode-20261102.json).

<!-- end minicpm3-active-decode-20261102 -->


<!-- minicpm3-two-api-20261102 -->
## Historical MiniCPM3 — initial context-512 API recipe, November 2, 2026

Both fresh HTTP workers pass all forty serving checks. Across twenty measured uncached 128-input/64-output requests, median TTFT is **3719.64 ms**, prefill proxy **34.41 tok/s**, and decode **4.44 tok/s**. MiniCPM3 still misses RKLLM in both phases; this is not an RKLLM-quality-qualified win.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms), RK / API | Tokens/s, RK / API | memory(MB), RK / API |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| MiniCPM3 | 4B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **1408.49** / 3719.64 | **5.94** / 4.44 | 4384.02 / — |

Prefill proxy is **90.88** / 34.41 tok/s. Each worker uses three warmups, ten measurements and 200 ms idle, stock governors and the original GPU resident. Worker medians are 34.46/4.47 and 34.07/4.39 tok/s. All twenty greedy responses are identical. Native readiness verifies all four greedy/sampled paths; cached requests, streaming, cancellation/recovery, sampling, the 448+64 boundary and overflow rejection pass.

The CPU table change saves 155 MiB, with all 124 packed tables and 32 full-vocabulary vectors exact. The narrowly gated 4.75 GiB working-set estimate keeps the 2 GiB reserve; minimum observed available RAM across the parent/probe samples is 2.27 GiB. Original sessions/options/settings/selection are restored after both batches, with two fresh replies each. Existing server 8091 was preserved; fresh app processes use the qualified source recipe. Independent quality, model maximum and concurrent GPU/NPU generation remain unqualified.

The second-worker port precheck failure is retained; the valid first worker was reused rather than rerun. Both workers use the same runtime hashes and fixtures. This API cohort replaces the historical 32.45/4.85 backend selection; its slower decode figure has a different API/cohort boundary and is not relabeled as a causal regression. [All twenty trials, forty checks, source epochs and restoration](docs/benchmark-minicpm3-two-api-20261102.json) · [Executed sources](docs/benchmark-minicpm3-two-api-source-20261102.json).

<!-- end minicpm3-two-api-20261102 -->


<!-- minicpm3-first-api-20261102 -->
## MiniCPM3 — first complete HTTP worker, November 2, 2026

One fresh API worker passes all **20 serving checks** and ten measured 128-input/64-output/context-512 requests. Median TTFT is **3,714.34 ms**, prefill proxy **34.46 tok/s**, and decode **4.47 tok/s**. Both phases remain below RKLLM 90.88/5.94. The ten greedy responses are identical; original/RKLLM quality and model maximum remain unqualified.

All four greedy/sampled native paths are verified before ready. Cached follow-up reuses 127 tokens; uncached requests, streaming, cancellation/recovery, sampling, the 448+64 boundary and overflow rejection pass. Minimum available RAM is **2.28 GiB** with the original GPU resident and no board tuning. Original sessions/settings/selection are restored with two fresh replies.

The second worker stopped before loading because its plain socket bind rejected TCP TIME_WAIT on the just-closed API port. The valid first worker is retained. A second-worker-only retry now uses SO_REUSEADDR; CPU preflight reproduces the failure, fixes reuse and still rejects a real listener. Same runtime sources, fixtures and request protocol are preserved. Independent-worker replication is pending, so the selected timing row is not yet replaced.

The next decode candidate now has component evidence: with 62 independent query/value weight tables, active projection workers reduce combined direct-C time from **19.87 to 7.58 ms (61.85%)**. Parked workers take 8.11 ms. All output bytes match across ordinary/zero/nonfinite/large inputs, including 1,984 cross-variant layer comparisons. This probe ran only after the prior hardware owner restored services, before the retry began. No production kernel has changed; complete-model and API measurements must establish any gain. [All API results, failed second startup, retry and CPU probe](docs/benchmark-minicpm3-first-api-20261102.json).

<!-- end minicpm3-first-api-20261102 -->


<!-- minicpm3-pack-once-20261102 -->
## MiniCPM3 — redundant MLA table storage removed, November 2, 2026

The new explicit `cpu_mla_pack_once` backend option packs directly from validated lazy CPU MLA weights. It keeps ordinary contiguous preparation as the default and rejects unsupported combinations. The CLI exposes the option, and the exact API recipe requires backend support and its actual placement marker.

On the complete trained checkpoint, all **124 packed FP16 tables match byte-for-byte**. Logical CPU table allocation falls from **310 MiB to 155 MiB**, saving **155 MiB**. This is CPU preparation evidence; whole-board peak memory and inference still need qualification. Backend CPU checks pass 48 tests (two skipped), app checks pass 453 (three skipped), mypy checks 293 files and backend/scoped-app lint passes. A CPU-only guard now correctly permits the PYTHON host interpreter as well as CPU/NPY; accelerator rejection and all numerical checks remain intact.

Full-model validation now passes: all 32×73,448 logits and every generated ID are exact. With the original GPU resident, minimum available RAM is **2.33 GiB**, and the measured working-set increase is **4.71 GiB**. The narrowly gated estimate is therefore 4.75 GiB, with the **2 GiB reserve unchanged**; 90 admission/profile/runtime checks pass. Fresh API v3 workers are queued in the same owner lease. This qualifies memory and numerics, not API throughput or RKLLM parity. [All table hashes, source epoch, checks and live job paths](docs/benchmark-minicpm3-pack-once-20261102.json).

<!-- end minicpm3-pack-once-20261102 -->


<!-- minicpm3-api-integration-20261102 -->
## MiniCPM3 — API integration and exact SDK capture, November 2, 2026

The exact context-512 MLA recipe is now implemented for API qualification: mapped/shared weights, CPU MLA attention and projections, fused softmax, raw SwiGLU, safe 24,384-column head tiles, fixed 128-row prefill and scalar decode. Readiness requires the expected warmed greedy and sampled native captures; admission preserves 2 GiB before and after unloading. CPU checks pass 452 app tests (three skipped), 84 final profile tests, mypy over 293 backend files, backend lint and scoped app lint. Whole-app lint still reports 32 pre-existing findings in historical probe copies and older tests; those measured artifacts are unchanged.

The supported single-core SDK capture is now valid: all 12,800 integer outputs are exact, and two tasks cover 8,128+4,672 columns. The source-pinned ordered register dump is retained. Tinygrad currently uses three output tiles of 4,288/4,288/4,224; descriptor differences alone are not speed evidence, and no registers have been changed.

The first API harness attempt failed before model loading because the systemd unit did not inherit ONPU_CASE. Both failures are retained, with original services restored and fresh replies. The fresh v2 wrapper passes actual systemd child-environment checks, but admission refused its first model load under the 5 GiB working-set estimate plus 2 GiB reserve. The second worker stayed unopened; both original services are restored with fresh replies. A CPU-only test on the real first block finds byte-exact packed tables while reducing logical allocations from 5 MiB to 2.5 MiB. That projects to 155 MiB across 62 blocks; full-model memory and numerics must verify the change before revising admission. **No API timing or new RKLLM win is qualified yet.** [Implementation checks, capture, failed attempt and live qualification paths](docs/benchmark-minicpm3-api-integration-20261102.json).

<!-- end minicpm3-api-integration-20261102 -->


<!-- minicpm3-raw-swiglu-paired-20261102 -->
## MiniCPM3 — resident comparison qualifies raw SwiGLU prefill, November 2, 2026

The resident comparison clears its predeclared gate. With both captures in one process, raw SwiGLU reduces median TTFT from **4,256.70 to 3,842.12 ms (9.74%)**. All four balanced blocks favor raw prefill by 8.07–15.38%. This supersedes the earlier separate-process result as evidence for the optimization's prefill benefit; both histories remain preserved.

| Metric | Control | Raw SwiGLU candidate |
| :--- | ---: | ---: |
| TTFT (ms) | 4,256.70 | **3,842.12** |
| Prefill proxy (tok/s) | 30.08 | **33.32** |
| Decode (tok/s) | 4.203 | 4.442 |

Decode passes the nonregression gate, but the pooled +5.70% difference is not a robust causal decode-speed claim: block effects are −0.20%, −0.05%, +7.38% and +0.45%. This is one continuous resident process with three warmups per arm, eight measured requests per arm in four ABBA/BAAB blocks, 200 ms between requests, 128 input/64 output/context 512, stock O2 and original GPU residency. It does not establish independent-process repeatability or API performance.

All 22×64 generated IDs match. Each measured request proves the intended native branch: zero raw packs per phase for control, 62 for candidate, timers disabled and no GPU calls. Prior source-pinned 32 full-vocabulary vectors for both arithmetic paths are reused. The 2 GiB reserve remains intact; minimum available RAM is 2.15 GiB. Original services/options/settings/selection are restored with two fresh replies.

The following exact-shape SDK capture failed before NPU submission: RKNN 2.3.2 rejects core mask 7 for M=1/N=12,800/K=2,560. No command or speed evidence is claimed from it. Keep this failed case separate from the valid model comparison; a supported single-core capture is the next bounded observation.

Next is an exact MiniCPM3 API recipe and serving qualification before default promotion. The selected historical backend row stays **32.45/4.85 tok/s** pending that work; this cohort's candidate figures above remain separately labeled. Both phases still miss RKLLM 90.88/5.94. [All measurements, gates, native proofs, failed SDK capture and restoration](docs/benchmark-minicpm3-raw-swiglu-paired-20261102.json) · [Executed sources](docs/benchmark-minicpm3-raw-swiglu-paired-source-20261102.json).

<!-- end minicpm3-raw-swiglu-paired-20261102 -->


<!-- minicpm3-raw-swiglu-profile-20261102 -->
## MiniCPM3 — raw SwiGLU phase attribution, November 2, 2026

The compiled raw pack uses the persistent pool in all 62 prefill layers, with no per-call thread creation. It costs **89.23 ms** in native prefill. The new diagnostic totals 3,439.71 ms (CPU 2,786.22, NPU 576.36, copies 77.13), compared with 3,980.95 ms in the separate retained control profile. Sigmoid and intermediate packing costs disappear, but CPU projections rise from 697.25 to 881.68 ms and the query-layout kernel from 270.13 to 327.87 ms. These separate instrumented processes show changing stage costs, not a causal speed result.

Decode remains NPU dominated: 9,200.96 of 12,691.87 ms across 63 steps. Wide FFN NPU work alone costs 4,197.16 ms; raw CPU packing costs 226.30 ms. The standalone CPU packing comparison used ordinary TinyJit dispatch, while complete inference uses native C replay. Those timing boundaries differ; the 81.6%/69.7% component gains cannot be treated as model-stage savings.

All four 64-token outputs match. Actual raw-pack and fused-softmax counts are 62 in prefill and 3,906 in decode. Sources match the control epoch, stock settings and the 2 GiB reserve are preserved, and original services/settings/selection are restored with two fresh replies. This is a diagnostic O0 dispatcher with O2 arithmetic helpers, not a new selected throughput cohort. MiniCPM3 stays **32.45 prefill / 4.85 decode tok/s**, below RKLLM 90.88/5.94.

Next is a staged resident-model comparison with independent captures: three warmups per arm, four balanced ABBA/BAAB blocks (eight measured requests per arm), and 200 ms between requests. Require at least 5% lower median TTFT, positive prefill in at least three blocks and at most 1% decode regression before further qualification. The unchanged memory reserve may refuse dual captures; no fallback that weakens the reserve is authorized. CPU preflight verifies independent captures and positive/negative validation; earlier type/host-backend preflight failures remain recorded. [Profile, source dispatch and next-stage receipts](docs/benchmark-minicpm3-raw-swiglu-profile-20261102.json).

<!-- end minicpm3-raw-swiglu-profile-20261102 -->


<!-- minicpm3-raw-swiglu-rejected-20261102 -->
## MiniCPM3 — raw SwiGLU not promoted, November 2, 2026

The existing fused raw SwiGLU path is exact on the trained model, but this batch does not establish a useful complete-request gain. All three unprofiled requests per arm give control/candidate TTFT **3,960.36 / 3,852.89 ms** (2.71% lower), prefill proxy **32.32 / 33.22 tok/s**, and decode **4.929 / 4.899 tok/s** (0.60% lower). Separate processes and the observed request spread do not establish a reliable small prefill improvement. No default or selected timing is changed; MiniCPM3 remains **32.45 prefill / 4.85 decode tok/s**, below RKLLM 90.88/5.94.

All 32×73,448 logits and every generated token remain byte-exact. The candidate executes 62 raw pack kernels in each phase. Prefill captured calls fall from 7,092 to 5,852, and decode from 4,056 to 3,870; NPU submission counts are unchanged. Removing calls alone does not prove a speedup.

CPU packing components had improved by 81.6% in prefill and 69.7% in decode. The CPU wrapper incorrectly rejected host-only NPY buffers after completing its timings; that failed report is preserved, with separate verification of the completed measurements and NumPy host allocator. The first launch also lacked PYTHONPATH; retain its log. All 49 CPU tests pass (three NPU tests skipped), mypy checks 293 files and Ruff passes. The new CPU regression test covers the actual hidden-6,400, 12,288+512 up tiles and 4,096+2,304 down splits, including inactive rows and nonfinite values.

Both arms use stock O2, three warmups, three measured 128-input/64-output/context-512 requests and original GPU residency. Minimum available RAM is 2.16/2.23 GiB. Original services/options/settings/selection are restored with two fresh replies. Next is candidate phase attribution and actual pack-worker verification, to explain why the isolated gain did not carry to the model before choosing another change. [All trials, exactness, CPU failures, checks and restoration](docs/benchmark-minicpm3-raw-swiglu-rejected-20261102.json) · [Executed sources](docs/benchmark-minicpm3-raw-swiglu-source-20261102.json).

<!-- end minicpm3-raw-swiglu-rejected-20261102 -->


<!-- minicpm3-projection-tiles-rejected-20261102 -->
## MiniCPM3 — projection tile screens rejected, November 2, 2026

Wider CPU projection tiles preserve every tested output byte but miss the predeclared 20% aggregate-prefill component gate. With fixed production shapes, the best column-only tile reduces the median paired query/value total by 16.45% (7.308→6.106 ms). Sharing weights across eight rows reaches 18.95% (7.728→6.263 ms); decode gains are below 1%. None is ported. Selected complete-model speed remains **32.45 prefill / 4.85 decode tok/s**.

The two fixed-shape screens pass 704 and 1,408 full-buffer comparisons, including tails, poisoned inactive input, NaN/Inf, signed zero and large finite inputs. An earlier 704-comparison screen left dimensions dynamic; its timings are retained but excluded from the production decision. All source/ELF artifacts and trials are preserved. No NPU/GPU device was opened by these screens, and the original services/options/settings remain ready and restored.

Next is the existing fused SwiGLU path: first qualify exact packed payloads/scales for hidden 6,400 and down splits 4,096+2,304, then complete-model numerics and unprofiled performance if that passes. It targets the separately profiled sigmoid/copy/quantization work; no improvement is claimed yet. [All screens, rejection gates and sources](docs/benchmark-minicpm3-projection-tiles-rejected-20261102.json).

<!-- end minicpm3-projection-tiles-rejected-20261102 -->


<!-- minicpm3-post-softmax-profile-20261102 -->
## MiniCPM3 — current fused-softmax profile, November 2, 2026

A fresh instrumented request now profiles the retained fused-softmax path. Native prefill is 3,980.95 ms: CPU 3,218.90 ms (80.9%), NPU 628.50 ms and copies 133.55 ms. Largest CPU costs are prepared projections 697.25 ms, QK 526.69 ms, PV 450.15 ms, sigmoid gate 344.98 ms and fused softmax 180.44 ms. This replaces the older pre-softmax diagnostic as the basis for choosing kernels; it adds no selected speed result.

Across 63 decode steps, native execution is 12,522.24 ms: NPU 9,035.03 ms (72.2%), CPU 3,429.34 ms and copies 57.87 ms. The wide FFN NPU matmul alone costs 4,184.55 ms; CPU projections cost 1,344.57 ms. Prefill and decode therefore need different optimization targets.

All four 64-token generations match the saved regression IDs. Fused softmax runs 62 times in prefill and 3,906 times in decode. Runtime source hashes are unchanged. The diagnostic dispatcher uses the established O0 compilation workaround; arithmetic helpers remain O2. Minimum available RAM is 2.30 GiB, and original services/options/settings/selection are restored with two fresh replies. Selected MiniCPM3 remains **32.45 prefill / 4.85 decode tok/s**, below RKLLM 90.88/5.94; API, independent quality and model maximum remain open.

Next is a CPU-only projection-column screen against the actual captured 40-head layouts. Even a 20% projection gain predicts only about 3.5% native-prefill saving; full-model measurement remains required before promotion. [Profile, source/compile receipts and restoration](docs/benchmark-minicpm3-post-softmax-profile-20261102.json) · [Executed sources](docs/benchmark-minicpm3-post-softmax-source-20261102.json).

<!-- end minicpm3-post-softmax-profile-20261102 -->




## MiniCPM3 PV head reuse — rejected, November 2, 2026

The exact four-head/two-row PV kernel passes the full-model logit and token checks, but does not demonstrate a useful end-to-end gain. Across all three unprofiled requests per arm, control versus candidate TTFT is 3763.44 versus 3757.49 ms: only 0.16% lower. Decode is 4.922 versus 4.978 tok/s, a 1.13% lead within limited process/run evidence. Actual head-reuse counts are verified at 62 calls in each phase; it was not an unused path.

The CPU component screen had reduced PV time by 27.9% in prefill and 45.7% in decode, with all 288 variant comparisons exact. That result did not carry into a material complete-request improvement. The experimental flag and C kernel are removed, and the verified fused-softmax runtime is restored byte-for-byte. CPU tests, mypy and Ruff pass after removal. Selected MiniCPM3 remains **32.45 prefill / 4.85 decode tok/s**; RKLLM parity, API, independent quality and model maximum remain open.

Original sessions/settings/selection are restored with two fresh replies, with no board tuning. Next is a post-softmax phase profile before another kernel change. [All trials, exactness, retirement and restoration](docs/benchmark-minicpm3-pv-head-rejected-20261102.json) · [Measured and restored source epochs](docs/benchmark-minicpm3-pv-head-rejected-source-20261102.json).


## MiniCPM3 4B — exact fused softmax backend, November 2, 2026

The opt-in fused softmax reduces measured TTFT by **29.9%** and raises decode by **5.1%** against the current pooled-prefill/serial-projection-decode control. Candidate medians are **32.45 prefill-proxy / 4.85 decode tok/s**, TTFT 3944.68 ms. MiniCPM3 still trails RKLLM in both phases.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms), RK / backend | Tokens/s, RK / backend | memory(MB), RK / backend |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| MiniCPM3 | 4B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **1408.49** / 3944.68 | **5.94** / 4.85 | 4384.02 / — |

Prefill proxy is **90.88** / 32.45 tok/s. The current control measures 5629.94 ms / 22.74 prefill / 4.62 decode. Each arm is one process with three full warmups and three measured uncached 128-input/64-output requests at context 512, stock Clang O2 and adaptive governors, with original GPU residency. All samples are retained; separate processes do not establish a causal paired API gain.

Both arms retain all 32×73,448 saved logit values and every generated ID byte-exact. The new kernel runs in all 62 layers during prefill and decode. Zero-tail lineage reuses QK scores, normalized probabilities and latent context without extra padding copies. The CPU checks pass 35 tests; mypy checks 293 files and lint passes. The unchanged 2 GiB reserve remains enforced; minimum available RAM is 2.05 GiB. Both original sessions/settings/selection are restored with two fresh replies.

`ONPU_MLA_FUSED_SOFTMAX=1` remains opt-in. No app default, independent original/RKLLM quality or model-maximum qualification is claimed. This updates the preferred backend candidate from the older 15.72/4.61 row; API qualification and the full RKLLM-parity goal remain open. [All trials, full-vector checks and restoration](docs/benchmark-minicpm3-softmax-model-20261102.json) · [Measured source epoch](docs/benchmark-minicpm3-softmax-model-source-20261102.json).


## Historical MiniCPM3 diagnostic before softmax integration — November 2, 2026

The current diagnostic attributes **82.4%** of native prefill time to CPU work: 4,584.71 ms CPU, 801.71 ms NPU and 174.30 ms copies. Largest costs are MLA PV 817 ms, prepared projections 683 ms, sigmoid 559 ms, QK 558 ms and softmax/layout kernels. The projection-pool option now keeps single-row decode serial; the trace verifies 124 pooled projection calls in prefill and zero pooled projection calls in decode. All four 64-token outputs match the saved reference.

This is an instrumented diagnostic, not a new speed row. O2 and O1 replay compilation both triggered the unchanged 2 GiB reserve guard; both failed runs remain recorded. A diagnostic-only O0 dispatcher completed with 2.31 GiB minimum available RAM. Arithmetic kernels stayed at O2; stock board settings and original GPU residency were preserved. At that stage, the selected MiniCPM3 row was 15.72 prefill / 4.61 decode tok/s. The later exact backend qualification above replaces that selection; RKLLM parity remains unmet.

The next candidate fuses generic softmax max/exp/sum/divide while preserving each head's sequential reduction order. Both CPU screens pass **144 exact full-buffer cases** against the captured generic C kernels, including exceptional values and dynamic row/position boundaries. With the actual endpoints, direct-C prefill medians are 10.113 ms original, 6.858 ms serial and **3.781 ms pooled**. Decode is 0.290 ms original, 0.061 ms serial and **0.017 ms with the active pool**. The first screen parked decode workers and measured 0.089 ms pooled; that slower result remains recorded. Kernel and reference objects are identical across screens. These were component gains only at that stage. The full-model numerical and backend checks are now recorded above; API qualification remains pending.

All original sessions, settings and selection are restored with two fresh replies. The later MLA-only source change has its own epoch; earlier Qwen2 API figures retain their measured sources. [Raw profiles, all failures, CPU cases and restoration](docs/benchmark-minicpm3-profile-softmax-20261102.json) · [Executed sources and matching CPU objects](docs/benchmark-minicpm3-profile-softmax-source-20261102.json).


## Qwen2 0.5B — K-split production API, November 1, 2026

Both fresh HTTP worker medians beat the published prefill and decode rates. Across all 20 requests, median TTFT is **134.57 ms**, prefill proxy **951.20 tok/s**, and decode **48.89 tok/s**. This supersedes the earlier selected Qwen2 874.01/48.64 cohort. The two worker medians are 988.37/48.93 and 922.97/48.82 tok/s. All 36 serving checks pass.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms), RK / API | Tokens/s, RK / API | memory(MB), RK / API |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Qwen2 | 0.5B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 145.90 / **134.57** | 41.58 / **48.89** | 669.56 / — |

Prefill proxy is 877.31 / **951.20 tok/s**. 16/20 prefill requests and 20/20 decode requests lead reference; every-request guarantees and broader repeatability remain open. These are greedy, uncached, context-512 requests after three warmups per process, with 200 ms idle, stock adaptive governors and the original GPU resident. RKLLM reports maximum CPU/NPU-frequency conditions.

The guarded recipe retains each original 4,096-channel quantization scale, runs two 2,048-channel down products, and adds INT32 partials before FP32 dequantization. Its current batched CPU packer removes the old prototype's overhead. All 32×151,936 local logit values and generated IDs remain byte-exact. The separate 40-request same-worker comparison improves TTFT by 4.20% (144.81→138.73 ms); the later API cohort is distinct. Partial/dynamic chunks and decode retain the original path. The worker verifies a warmed native capture containing all 48 split tasks before ready.

Tests pass: 26 backend CPU, 37 app CPU, mypy over 292 files, and lint. The additional packed weights use 84 MiB; minimum available RAM with the original GPU resident is 5.20 GiB. Both original sessions, settings and selection are restored with two fresh replies. The existing 8091 parent was preserved; a fresh app process uses the new defaults. Independent original/RKLLM quality and model-maximum context remain unqualified. The six other Qwen rows retain their dated median leads.

[All trials, numerical/serving checks and restoration](docs/benchmark-qwen2-ksplit-production-20261101.json) · [Executed source epochs](docs/benchmark-qwen2-ksplit-source-20261101.json).


## Historical Qwen2 request-level investigation before the port — November 1, 2026

Before the production port above, an unprofiled HTTP control completed 24 uncached 128-input/64-output requests at context 512 in one process. Twelve requests with no added idle measure **885.50 prefill-proxy / 48.85 decode tok/s**; twelve with 200 ms idle measure **905.67 / 48.86**, against RKLLM 877.31 / 41.58. These are descriptive control medians, with individual TTFT ranging from 128 to 181 ms. No new optimization or consistent process-level win is claimed, and the then-selected production cohort stayed unchanged. The later qualification above supersedes that selection. Prefill is the median of per-request input-tokens/TTFT rates.

A separate 24-request instrumented trace puts most latency inside native execution, with about 4–6 ms outside it. The fastest six requests have 130.67 ms median TTFT versus 170.68 ms for the slowest six. Gate/up matmul rises from 20.10 to 32.24 ms and down matmul from 19.33 to 26.88 ms. Reported DDR first reaches the sampled high-frequency threshold around 49.55 versus 120.31 ms in those groups. This is an association; clock settings were unchanged. Startup clock sampling covers the first 350 ms and first text in every request; native counters cover full prefill and decode.

The CPU-only candidate at that stage addressed a concrete omission in the old K-split prototype: its private activation packer predates production's batched exponential guards and bounded conversion. The revised packer passes 13 CPU tests and all eight exact packet cases, retaining the original 4,096-channel scale. Direct-C medians are 0.786 ms old K-split, **0.593 ms new K-split**, and 0.686 ms current production packing. This passes the component gate only. Full-model numerical, unprofiled request and serving qualification were still required at that stage; the completed qualification is recorded above.

Both original services, options and settings are restored with two fresh replies. The initial missing-assets startup failure is retained; app startup is now checked before any original model is unloaded. [All raw runs, clock/counter analysis, source epochs and CPU screen](docs/benchmark-qwen2-idle-native-20261101.json) · [Executed source manifest](docs/benchmark-qwen2-idle-native-source-20261101.json).


## Historical Qwen2 normalization follow-up — November 1, 2026

The exact normalization packet prototype is **rejected**. Sixteen-byte conversion and stores improved its CPU component by about 22–25%, but all 40 balanced real-worker requests gave 144.582 ms control versus 144.594 ms candidate TTFT, with 48.834 versus 48.827 decode tok/s. The early 20-request lead did not survive the full comparison. All 32×151,936 local regression logits and generated outputs match. The failed paired gate prevented fresh HTTP cases from launching, so no new API timing is claimed.

The prototype was removed and the prior normalization source restored byte-for-byte. Selected Qwen2 API remains 874.01 prefill / 48.64 decode tok/s versus RKLLM 877.31 / 41.58: **prefill remains open**. The six other Qwen rows retain their dated measured median leads. Broad quality, consistency and model-maximum contexts remain unqualified. Original services, options and settings are restored with two fresh replies; no sudo or board tuning was used.

[All trials, failures, numerical checks and restoration](docs/benchmark-qwen2-norm-pack16-rejected-20261101.json) · [Executed prototype source manifest](docs/benchmark-qwen2-norm-pack16-source-20261101.json).


## Historical RWKV7 — vector decay and row pooling, November 1, 2026

The CPU path now vectorizes the exact two-exponential decay expression and parallelizes twelve further independent copy/reduction programs. Per-element and per-row arithmetic order is retained; overlap uses the original serial implementation. CPU screens pass 24 vector and 72 row-program numerical cases plus overlap checks. Wider scan panels and request-level pool scope failed their performance gates and were rejected.

Two fresh production HTTP workers, 20 measured requests and 36 serving checks, use 128 uncached inputs / 64 actual outputs / context 512 with 200 ms idle and stock adaptive governors. Original GPU residency is preserved. The earlier API cohort was 174.94 prefill / 13.47 decode tok/s; retain its separate source epoch and all trials.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms), RK / API | Tokens/s, RK / API | memory(MB), RK / API |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| RWKV7 | 1.5B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 634.34 / **628.76** | **13.82** / 13.62 | 1486.19 / — |

Prefill proxy is 201.78 / **203.58** tok/s. Requests leading reference: 12/20 prefill, 1/20 decode. The pooled prefill median leads; worker medians are 206.39 and 201.49 tok/s, so the second narrowly misses 201.78. Both decode medians remain below 13.82. Local 192 full-vocabulary vectors remain byte-exact; this is not independent original/RKLLM quality certification. Streaming, cancellation/recovery and the 448+64 boundary pass. Model maximum and broader quality/repeatability remain open. Both original services/settings are restored with fresh replies; no sudo or board tuning is used. A fresh worker uses the updated backend; other table rows retain their dated sources.

[All runs, source epochs and restoration](docs/benchmark-rwkv7-vector-row-20261101.json) · [Executed sources](docs/benchmark-rwkv7-vector-row-source-20261101.json).

A subsequent small-projection CPU SDOT route was rejected: all 192 regression vectors matched and 190 parallel CPU GEMVs replaced 190 NPU jobs, but backend decode was 14.83 versus 15.19 tok/s control. The unsuccessful route was removed; the API numbers above retain their exact source epoch. [Rejection and reproduction evidence](docs/benchmark-rwkv7-small-decode-rejected-20261101.json).

## Historical Qwen production qualification before K-split — November 1, 2026

The Qwen2 recipe batches four exact exponential guards and uses bounded nearest-even INT8 conversion. A same-worker ABBA screen improved prefill proxy from 835.00 to 885.65 tok/s; the separate-process backend loss is retained. The Qwen3.5 4B head uses 24,384-column tiles: the previous 8,192-column/core state corrupted a subsequent FP16 health operation before the proposed CBUF change ran. The replacement head and actual remainder pass 28 integer/canary checks and 29 cached FP16 checks.

These are fresh unprofiled production HTTP measurements, 128 uncached inputs / 64 actual outputs / context 512, three warmups and ten requests per process, 200 ms idle, stock adaptive governors and original GPU residency. They are published-reference comparisons; RKLLM reports maximum CPU/NPU frequencies.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms), RK / API | Tokens/s, RK / API | memory(MB), RK / API |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Qwen2 | 0.5B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **145.90** / 146.45 | 41.58 / **48.64** | 669.56 / — |
| Qwen3.5 | 4B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 2068.88 / **1588.10** | 6.22 / **6.45** | 4575.78 / — |

| Model | Prefill proxy(tok/s), RK / API | Requests leading both rates |
| :--- | ---: | ---: |
| Qwen2 0.5B | **877.31** / 874.01 | 10/20 |
| Qwen3.5 4B | 61.87 / **80.60** | 10/10 |

All local 32 full-vocabulary regression vectors and historical API response checks pass. Streaming, cached follow-ups, cancellation/recovery and the 448+64 boundary pass. Qwen2's current pooled prefill remains below the target; it is not a win. Independent original/RKLLM quality, model maximum and consistent wins beyond these process cohorts remain unqualified. Original services/settings are restored with two fresh replies; the existing 8091 parent was preserved, so fresh app processes use the new defaults. Qwen2 API hashes predate the later 4B-only admission change; its numerical backend is unchanged. Every cohort retains its actual source hashes.

[Production results and restoration](docs/benchmark-qwen-batched-pack-production-20261101.json) · [Executed sources](docs/benchmark-qwen-batched-pack-source-20261101.json) · [All rejected/paired investigations](docs/benchmark-qwen2-grouped-pack-20261101.json).

## Gemma2 2B — current HTTP API qualification, November 1, 2026

Both independent HTTP worker medians lead the published rates. All 20 measured requests pooled give **235.64 prefill-proxy / 10.68 decode tok/s**, TTFT **543.21 ms**. All 20 prefill requests and 17 decode requests lead reference; each worker passes 18 serving checks. This is 128 uncached input / 64 actual output / context 512, greedy decoding, three warmups and ten measurements per process, fixed 200 ms idle, stock adaptive governors, and original GPU residency.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms), RK / API | Tokens/s, RK / API | memory(MB), RK / API |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Gemma2 | 2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 598.41 / **543.21** | 10.37 / **10.68** | 2779.22 / — |

Prefill proxy is 213.90 / **235.64 tok/s**. Worker medians are 235.64/10.71 and 236.47/10.46 tok/s. These are scoped measured leads, not every-request guarantees or matched local RKLLM-quality certification.

The unchanged arithmetic passes an independent same-checkpoint llama.cpp CPU screen: 1,024 natural targets, NLL delta −0.05808, case-bootstrap 95% interval [−0.11445,−0.01523], maximum case +0.07476. Broad quality and model-maximum context remain unqualified. Separate CPU-only build 0893ec9 tests pass an 8-token smoke and synthetic **pp128 27.26 / tg64 4.27 tok/s**; these internal CPU boundaries differ from API TTFT.

The exact Gemma2 profile enables event waits only during scalar decode, keeping prefill waiting unchanged. A hot resident ABBA diagnostic preserves identical output tokens and verifies the C wait-policy transitions; decode improves 8.410→9.820 tok/s under thermal limits. That diagnostic is separate from these fresh unprofiled HTTP measurements. During heavy continuous work, CPU6/7 were limited as low as 816 MHz and the NPU reported an 800 MHz maximum, with temperatures around 85–86°C and fan PWM 255. No governor, IRQ, voltage or driver setting was changed.

Two earlier HTTP attempts were refused before inference. The exact checkpoint/size/parameter/context/recipe now receives a measured 4.5 GiB admission estimate, with the global 2 GiB reserve intact; minimum available RAM in the successful APIs is 3.81 GiB. Tests pass: 33 profile/budget, 99 runtime/library/admission, six CPU wait/lifecycle, plus lint. Source R301/A15 is pinned separately from older rows. Both original sessions/settings are restored with fresh replies; existing server 8091 was preserved, so a fresh app startup uses the new defaults.

[All quality, CPU, policy, API and retained failure evidence](docs/benchmark-gemma2-quality-wait-20261101.json) · [Executed source manifest](docs/benchmark-gemma2-event-wait-source-20261101.json).

TeleChat2's skip-down and full 97-group calibrated candidates fail the unchanged original-quality limits (+0.03866 and +0.06811 mean NLL). Neither private prototype is promoted. [Evidence](docs/benchmark-telechat2-current-20261101.json).

## Qwen3.5 0.8B and 2B — direct CPU decode, November 1, 2026

The guarded single-row recurrent kernel is now enabled in the exact Qwen3.5 0.8B/2B context-512 source recipes, alongside the existing 4B recipe. Both actual HTTP workers pass all 18 serving checks: three warmups, ten measured uncached 128-input/64-output requests, fixed 200 ms idle, streaming, cancellation/recovery and the 448+64 boundary. **All 20 measured requests beat both published rates.** Original GPU residency and stock adaptive governors are preserved; no sudo or board tuning is used.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms), RK / API | Tokens/s, RK / API | memory(MB), RK / API |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Qwen3.5 | 0.8B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 587.74 / **438.16** | 27.05 / **30.26** | 1039.66 / — |
| Qwen3.5 | 2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 776.95 / **520.35** | 13.59 / **14.31** | 2121.91 / — |

Prefill proxy is **292.13 tok/s** versus 217.78 for 0.8B, and **245.99 tok/s** versus 164.75 for 2B. These are new API cohorts, not a causal prefill improvement: only decode changes. The separate within-process backend ABBA tests improve decode by 4.85% and 1.63%, respectively, over 12 complete generations per model. All 32×248,320 saved full-logit values and all generated IDs remain byte-exact. CPU tests pass (35 backend, 30 app); mypy checks 290 files, and lint passes.

These two API rows use R301/A15 source hashes. Older Qwen rows retain their dated sources. Existing server 8091 was preserved; start a fresh app process to use the new source defaults. Original sessions/settings are restored, with fresh replies from both original models. Independent original/RKLLM quality, independent-process repeatability and model-maximum contexts remain unqualified; these scoped performance leads do not complete those goals.

[API, paired backend and numerical evidence](docs/benchmark-qwen35-small-direct-20261101.json) · [Executed source manifest](docs/benchmark-qwen35-small-direct-source-20261101.json).

Qwen2 prefill consistency remains open: its retained five-process API aggregate is 893.32/48.83 tok/s, but only three process medians beat prefill. The new four-row GQA and GPU packers lose; a faster isolated K2048 down task also loses complete-model TTFT (112.87 versus 106.15 ms). None is promoted. [All retained trials and rejected hypotheses](docs/benchmark-qwen2-current-layout-investigation-20261101.json).

## Phi3 calibrated API — November 1, 2026

The exact Q8_0 checkpoint/context-512 recipe uses 97 calibration groups across 193 projections. All ten uncached 128-input/64-output API requests lead both published targets: median **171.02 prefill-proxy / 7.682 decode tok/s**, TTFT **748.45 ms**. The worker passes 18 checks covering streaming, cached follow-up, the 448+64 boundary, and cancellation/recovery. The original GPU remains resident. This is the current source on isolated API8092; existing server 8091 was preserved. Start a fresh app process to use the new source recipe.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Phi3 | 3.8B | w8a8 / calibrated INT8† | 128 | 64 | 1017.28 / **748.45** | 7.45 / **7.68** | 3758.34 / — |

Fixed-alpha 0.5 scales were collected from eight separate synthetic 128-token prompts, with FFN down unscaled. The unchanged 1,024-target original-Q8_0 CPU screen passes: NLL delta +0.01611190, PPL +1.624%, case-bootstrap 95% interval [-0.00214830,+0.03788581], maximum case +0.13232. This is a limited original-checkpoint screen, not a matched RKLLM-quality comparison or maximum-context qualification. The separate backend result is 192.10/7.788 tok/s and must not replace the API measurement.

The packaged runtime asset preserves all 297,984 measured float32 values. Checkpoint, asset hash, coverage, and exact context/modes are guarded; unsupported requests retain FP16 instead of uncalibrated INT8. A measured 6 GiB admission budget applies only to this exact recipe; global RAM guards remain. Minimum available RAM during the successful API run was 2.65 GiB. Original sessions/settings are restored with two fresh replies.

[All trials, quality and retained failures](docs/benchmark-phi3-scaled-20261101.json) · [Source epochs and runtime asset](docs/benchmark-phi3-scaled-source-20261101.json).

## Historical Phi3 unscaled backend candidate — November 1, 2026

The modern generic recipe measures **198.18 prefill-proxy / 7.807 decode tok/s**, with all 32×32,064 local logit values and 64 generated IDs unchanged. This is an unprofiled backend measurement at 128 input / 64 actual output / context 512, not an API result. This unscaled candidate is superseded by the calibrated API result above; **its quality screen failed and the unscaled recipe is not enabled as a default**.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Phi3 | 3.8B | w8a8 / INT8† (quality screen failed) | 128 | 64 | 1017.28 / **645.87** | 7.45 / **7.81** | 3758.34 / 6539.96* |

The 1,024-target original-checkpoint screen gives NLL 2.17686250 versus 2.12285684: +0.05400566 nats/token, PPL +5.55%, case-bootstrap 95% interval [+0.03742,+0.07351]. It exceeds the predeclared mean and interval limits; those limits are unchanged. Thirteen completed original-reference contexts were retained after a timeout; the remaining three and two exact cross-process repeats complete the reference without rewriting the failure.

Separate CPU-only llama.cpp 0893ec9 synthetic references: **pp128 10.87 / tg64 3.19 tok/s**. These are separate internal tests, not first-answer TTFT or one 128+64 conversation. The new `--device CPU` calibration route passes 11 CPU tests and 12 subtests, but has not yet produced Phi3 scales. Next is separate-prompt input-channel calibration, keeping down projections unscaled, followed by unchanged quality gates and fresh performance/API checks. All original sessions/settings are restored with two fresh replies; six cases passed and three launcher/timeout failures remain recorded.

[Full study, all trials and quality failure](docs/benchmark-phi3-current-20261101.json) · [Executed source cohort](docs/benchmark-phi3-current-source-20261101.json).


## Historical Gemma2 backend preparation before safe-head/API qualification

The fast raw-token backend candidate measures 509.63 ms TTFT, **251.16 prefill-proxy tok/s**, and 9.95 decode tok/s against RKLLM 598.41 ms / 213.90 / **10.37**. It retains all 32×256,000 current-control logit values exactly. This is three measured 128-input/64-output requests after three warmups at context 512; it is not an API or independent-quality result. Decode still misses reference, and this candidate is not promoted to the app.

| Backend case | TTFT(ms) | Prefill proxy(tok/s) | Decode(tok/s) |
|---|---:|---:|---:|
| Retained options, measured source cohort | 831.31 | 153.97 | 9.93 |
| Generic fast path, measured source cohort | **509.63** | **251.16** | 9.95 |
| Published RKLLM | 598.41 | 213.90 | **10.37** |

The fast path selects shared workers for plain GELU graphs, static prefill, packed Q8 embedding, CPU token buffers, native borrowing, and scalar replay. Both cases retain mapped/file-backed weights and shared packed projections; CPU allocation-cache suppression during configuration leaves minimum available RAM of 4.49 GB and 4.57 GB respectively (rounded), while the original GPU remains resident. Existing current-code flags are evaluated together; no per-flag causal gain is claimed.

**This earlier preparation was blocked by a transition defect:** the retained M1/K2304/N24576 task gives exact integer output, but the next cached FP16 health call fails. The failing logical task has 8,192 columns per core. The new bank setting had not run at that shape; it must not be blamed for the retained-path failure. The experiment stops and original sessions are restored with two fresh replies. The later safe-head tiles and current API above complete that qualification; the unsafe 8,192/core failure remains retained.

CPU tests also exposed and fixed cold scalar tracing outside the shared-worker context and duplicate pool entry. The CPU soft-cap kernel is byte-exact in 20 component cases and 3.8× faster in its direct serial-versus-pool test; that is not a model speed claim. The source map changed after the backend timings, so those later fixes await full-model remeasurement. Backend tests pass (46 plus five subtests), mypy passes for 289 files and whole-backend Ruff passes. Independent Gemma2 quality, serving and model-maximum context remain open. [Measurements, source epochs, failed transition and restoration](docs/benchmark-gemma2-preparation-20261101.json) · [Measured and working source maps](docs/benchmark-gemma2-preparation-source-20261101.json).

<!-- end Gemma2 preparation -->

## LFM2.5-VL 450M text decoder — A16/C4 prefill port, November 1, 2026

The actual app recipe now measures 1,094.87 prefill-proxy / **69.85 decode tok/s**, TTFT 116.91 ms, for 128 uncached input / 64 actual output / context 512. **Decode beats RKLLM; API prefill still misses its 1,245.86 tok/s target.** All 18 serving checks pass, including streaming, cancellation/recovery and the 448+64 context boundary. All ten decode requests lead; no prefill request leads. This is one process with three warmups, ten measured requests and fixed 200 ms idle, not a consistent all-phase win.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms), RK / API | Tokens/s, RK / API | memory(MB), RK / API |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| LFM2.5-VL | 450M | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **102.74** / 116.91 | 62.16 / **69.85** | 436.94 / — |

Prefill proxy is **1,245.86** / 1,094.87 tok/s. Bold compares measured medians, not certified RKLLM-quality wins. The **llama.cpp CPU reference** for this same checkpoint is pp128 **376.85** / tg64 **63.49 tok/s** (separate synthetic boundary); it is a descriptive reference, not a matched oNPU comparison. The GGUF is the text decoder; images, vision encoder/connector and model-maximum context are excluded. Local adaptive governors and original GPU residency were preserved; RKLLM publishes maximum CPU/NPU-frequency results.

The port prepares ten small convolution coefficient tensors once in their original dtype, then enables the qualified M128/N9216/K1024 A16-input/C4-output gate/up schedule. Its primitive improves 2.429→1.002 ms with 14 exact INT32 checks and 15 interleaved FP16 health checks. The actual port retains all 32×65,536 regression values and every full-logit hash over 1,024 natural targets. A sandboxed Jinja extension fixes LFM's generation-block template; six attention and ten convolution blocks are verified, and static prefill stays disabled for recurrent state.

The independent same-checkpoint llama.cpp CPU quality screen passes its declared limited bounds: NLL 4.06172 versus 4.07337, delta −0.01165, 95% context-bootstrap interval [−0.03233, +0.00816], worst-context delta +0.05070, top-1 agreement 92.87%. This does not certify RKLLM-quality equivalence or model maximum. A separate CPU-only llama-bench reference gives pp128 376.85 and tg64 63.49 tok/s; these synthetic tests have different boundaries from API TTFT.

The raw fixed-ID backend records 1,639.43 prefill / 70.06 decode tok/s at 78.08 ms TTFT, with a different prompt and first-token boundary. It does not replace the slower API row. Earlier API controls measured 920.53/70.02 and 875.11/69.74. A resident paired request-spacing test, before the SDK port, gives 947.71 prefill at zero added idle versus 883.17 at 200 ms; both miss reference. A separate full-request cProfile/native trace shows only ~0.1 ms between first model token and first text, with most time inside native execution. Instrumented timing is not a speed candidate.

Twelve of fourteen owner cases finish valid. The two retained failures were harness assertions on omitted optional metadata after models reached ready, before inference; the corrected harness passes. Original sessions/settings are restored and both models answer fresh requests. That LFM run uses **300 backend + 14 app files**, with its recorded hashes; older Qwen/MiniCPM4 rows retain their own measured source cohorts. [All trials, quality, CPU reference, failed attempts and restoration](docs/benchmark-lfm450-sdk-20261101.json) · [Executed sources](docs/benchmark-lfm450-sdk-source-20261101.json).

The down-projection follow-up validates literal SDK layouts but finds no useful complete-request improvement to promote. The K4096 literal plan loses slightly; K512 improves only its isolated task. A derived single-row-task experiment fails its integer oracle and is rejected; known-good FP16 health and original-model restoration pass afterward. CPU reciprocal/packing/fusion screens and all failures remain recorded. [Down-projection investigation](docs/benchmark-lfm450-down-20261101.json).

<!-- end LFM SDK port -->

## Historical pinned Qwen-family API baseline — November 1, 2026

The Qwen3.5/4B row uses a new 314-file R300/A14 source cohort; the other six rows retain their dated R300/A13 API cohorts and were not remeasured in this source epoch. Each uses worker-reported metrics for 128 prompt / 64 output / context 512; Qwen3-VL is text-only. Bold marks the better median, not a quality-qualified win.

| Model | Model Size | TTFT(ms) RK / API | Prefill proxy(tok/s) RK / API | Decode(tok/s) RK / API | Requests above both rates |
|---|---:|---:|---:|---:|---:|
| Qwen2 | 0.5B | 145.90 / **143.29** | 877.31 / **893.32** | 41.58 / **48.83** | 27/50 |
| Qwen3 | 0.6B | 199.09 / **181.90** | 642.93 / **703.69** | 32.91 / **40.68** | 8/10 |
| Qwen2.5 | 1.5B | 378.31 / **349.85** | 338.35 / **365.87** | 16.69 / **17.44** | 10/10 |
| Qwen3-VL (text only) | 2B | 383.62 / **356.35** | 333.66 / **359.20** | 14.98 / **16.29** | 10/10 |
| Qwen3.5 | 0.8B | 587.74 / **438.16** | 217.78 / **292.13** | 27.05 / **30.26** | 10/10 |
| Qwen3.5 | 2B | 776.95 / **520.35** | 164.75 / **245.99** | 13.59 / **14.31** | 10/10 |
| Qwen3.5 | 4B | 2068.88 / **1631.58** | 61.87 / **78.45** | 6.22 / **6.43** | 9/10 |

All seven selected medians exceed both references, but this is descriptive, not a consistent or quality-certified win. Qwen2 now includes all **five** compatible ordinary/default processes: **893.32 prefill-proxy / 48.83 decode tok/s**, TTFT 143.286 ms, with 27/50 requests above both rates. The two latest independent processes measured 867.88/48.70 and 895.17/48.84; both passed 18 serving checks. Process prefill medians span 836.19–929.39 tok/s and the five-process bootstrap interval still crosses 877.31. The first process inherited its compiler default without a per-executable snapshot; four later processes explicitly used PARALLEL=8. No new kernel or causal speedup is established. Qwen3.5/4B direct-decode v2 measures 1631.58 ms TTFT, 78.45 prefill-proxy tok/s and 6.43 decode tok/s in the 128-input/64-output/context-512 API. The separate 12-trial paired backend comparison changes decode by +3.0% for candidate versus control; it does not establish API causality. Independent NLL and model-maximum context remain unqualified. The other six rows retain their original current-source cohorts. Those source maps match the frozen R300/A13 cohort. Independent quality and model-maximum context remain unqualified.

The latest margin investigation rejects three CPU packing candidates: all 24 packet/scale cases each are exact, but component medians improve only about 1–5%, below the 10% screen gate. No candidate was promoted. A down-projection bank proposal fails CPU descriptor preflight because M64/K4096 already uses eight data/four weight banks; preserve that failed attempt, which opened no device. Both fresh Qwen2 API cases completed, and the original sessions/settings were restored with two fresh replies. [New trials, all-five-process aggregate, rejected screens and restoration](docs/benchmark-qwen-margin-investigation-20261101.json).

The separate `PARALLEL=8/0/0/8` screen rejects the serial setting: controls measured 917.04/48.855 and 929.39/48.811 versus 902.59/48.676 and 869.06/48.203 for serial runs. Production default remains unchanged; no consistent or causal speed gain is established.

The earlier seven-model source/API restoration completed with eight of eight compiler/API owner cases valid and two fresh replies. Prior owner-exit and capture-accessor failures remain preserved as separate historical attempts. [Final seven-model API receipt](docs/benchmark-qwen-final-api-20261101.json) · [R300/A13 source manifest](docs/benchmark-qwen-final-api-source-20261101.json) · [Previous R300/A12 baseline](docs/benchmark-qwen-current-api-20261101.json).

### Related diagnostic experiments (not promoted)

- Qwen2 down-rowchain NPU primitive: 14 INT32 and 16 FP16 exact checks pass, but median device-call time rises from 0.3665 ms to 0.4427 ms; reject.
- Qwen2 C4 rowbatch CPU: 24 exact cases measure 0.8699 ms for row4+prefetch16; row8/16/32 are slower at 0.9215/1.0288/1.1073 ms. No rowbatch change was ported. A separate zero-added-idle API cohort measures 863.72 prefill-proxy / 48.80 decode tok/s, but does not replace the fixed-200 ms production row. The original production-port Qwen2 process is 836.19 / 48.86, so its prefill still misses 877.31; the table row above is the subsequent five-process pooled summary. The earlier prototype cohort’s 930/16.28/6.28 tuple remains separately dated and is not selected here.
- The full-model 16-channel C4 prototype has 24 prefetch hints and exact 32×151,936 teacher data at 114.70 ms TTFT; its control report has `complete=0` after an exporter failure. Do not treat those distinct-process reports as a paired win. The production API result above is a separate current-source run.
- Native-profile diagnostics are not timing candidates: native prefix sums were 165.58 and 144.79 ms versus TTFT 168.99 and 148.26 ms, leaving about 3.4–3.5 ms outside the native prefix. The profile does not suggest a large missing HTTP phase; most profiled time is inside CPU/NPU native work, without isolating a causal bottleneck.
- Qwen3-VL SDK prefill: control TTFT 357.18 ms versus 554.91 ms prepared (55.3% slower). The raw `complete` fields are invalid booleans (`[]` for control, 28 labels for prepared); preserve those reports without reclassifying them as valid.
- Earlier Qwen3.5-4B and VL wait overlays launched from the wrong working directory and selected the stock package, so those attempts did not test their candidates. Their copied-pycache and guard failures remain recorded. The corrected launches subsequently verified the actual bounded 4B policy and VL decode-wait setting; both were ported and tested through the current API as reported above.

[Down-rowchain primitive](</home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/qwen2-down-rowchain-20261101-v2/results/primitive.json>) · [C4 rowbatch CPU checks](</home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/qwen2-c4-rowbatch-cpu-20261101-v1/results/cpu.json>) · [C4 production backend](</home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/qwen2-c4-prefetch-production-20261101-v1/results/actual-port.json>) · [C4 prototype](</home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/qwen2-c4-prefetch-model-20261101-v2/results/prefetch16.json>) · [C4 failed control](</home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/qwen2-c4-prefetch-model-20261101-v1/results/control.json>) · [Zero-idle cohort](</home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/qwen2-production-zero-idle-20261101-v1/results/qwen2-zero-idle.json>) · [Native profile](</home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/qwen2-production-native-profile-20261101-v1/results/profile.json>) · [VL SDK reports](</home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/qwen-vl-sdk-20261101-v1/results/>).

## MiniCPM4 — pinned API baseline, November 1, 2026

Two independent current-source API processes each passed 18 serving checks, including 10 measured 128-input/64-output requests at context 512. Pooled over all 20 requests, TTFT is **130.07 ms**, prefill proxy **984.11 tok/s**, and decode **57.56 tok/s** against RKLLM 135.29 ms / 946.12 / 45.34. The API source maps match the unchanged 313-file R300/A13 snapshot before and after. Local governors were unchanged, with no board-setting changes. The result is a two-process descriptive estimate; only 13/20 requests beat the prefill reference, and this result is not attributed to a new kernel. No production code or model recipe changed.

| Model | Size | Dtype | Input | Output | TTFT(ms), RKLLM / API | Prefill proxy(tok/s), RKLLM / API | Decode(tok/s), RKLLM / API | Peak memory(MB) |
|---|---:|---|---:|---:|---:|---:|---:|---:|
| MiniCPM4 | 0.5B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 135.29 / **130.07** | 946.12 / **984.11** | 45.34 / **57.56** | 534.82 / — |

Process medians (all 10 requests retained):

| Process | TTFT range (ms) | Prefill proxy range (tok/s) | Decode range (tok/s) | Median TTFT / prefill / decode |
|---|---:|---:|---:|---:|
| Control A | 114.95–169.39 | 755.66–1113.52 | 54.66–57.82 | 127.52 / 1003.74 / 57.65 |
| Control B | 118.02–169.04 | 757.21–1084.53 | 56.41–57.74 | 132.82 / 963.70 / 57.33 |

An independent same-checkpoint quality screen scores 1,024 natural-text targets over 16 contexts. Mean NLL is 2.63605 for llama.cpp CPU and 2.64051 for oNPU; delta +0.00447 (PPL +0.448%), 95% context-bootstrap interval [−0.00657, +0.01561], max case +0.05534, top-1 agreement 94.92%. It passes the declared configuration-scoped screen (mean delta ≤0.02, CI upper ≤0.04, max case ≤0.20); overall quality remains unqualified and this does not certify against RKLLM. Model-maximum context and all-model requalification also remain pending.

Separate CPU-only component checks are not promoted: channel scratch measures 0.74765 ms versus 0.74479 baseline; adding prefetch16 measures 0.68468 ms (about 8.1% lower, below the 10% gate). The copied-input norm/quant probe has 32 exact cases; the linked SDK probe improves 0.07946→0.07187 ms (about 9.6%, below the 15% gate). No prototype was enabled in model inference. The quality stage also records an optional merges-metadata preflight failure; no model inference failed. A separate llama.cpp CPU-only benchmark reports pp128 289.87 and tg64 47.24 tok/s; these are synthetic tests with different boundaries, not a direct comparison with oNPU API timing.

The current backend report reproduces all 32×73,448 teacher values exactly against the prior local oracle. All six lease cases completed successfully; the owner restored the original sessions and obtained two fresh replies (exit 0). [Complete API trials, per-process ranges, quality, component screens and restoration](docs/benchmark-minicpm4-current-20261101.json) · [313-file R300/A13 source record](docs/benchmark-minicpm4-current-source-20261101.json).

<!-- end current MiniCPM4 API baseline -->

## Spark-X2.5 1.7B — resident paired decode comparison

The existing narrow-allocation option improves decode in one resident model: **14.47 to 14.90 tok/s**, median paired-block ratio **1.0255×**. All five ABBA blocks favor it. This resolves the direction of the earlier component/process disagreement under this controlled protocol; it does not erase the earlier loss or establish RKLLM parity.

| Resident mode | TTFT(ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| Control | 467.12 | 274.02 | 14.47 |
| Narrow allocation | 457.67 | 279.68 | 14.90 |
| Published RKLLM | 386.23 | 331.41 | 15.61 |

Twenty requests use 128 uncached input / 64 actual output / context 512, identical weights/buffers/command addresses, five ABBA blocks and fixed 200 ms idle. Bank writes and sync are recorded outside request time as fixed experimental setup. This is not a deployed per-request routing result. Both medians still trail RKLLM; app rows/defaults remain unchanged. The paired-ratio 95% bootstrap interval is 1.0006–1.0333 over five blocks from one process, not 20 independent process replications.

All 20 sequences match and every original command byte is restored. Native execution and command allocation are checked after each request; original GPU residency and board settings are preserved. The prior exact 1,024-position regression remains separate. A new CPU-only prepared-QKV check at 8/2/256 passes exact Q/K/V and untouched-cache comparisons in four cases; full-model selection/performance remains pending and partial RoPE remains excluded. Original sessions/settings are restored with two fresh replies. [All trials, fixed protocol, source hashes, command checks and restoration](docs/benchmark-spark-narrow-paired-20261101.json).

<!-- spark-narrow-paired-nov01 -->

## Spark-X2.5 1.7B — quality screen and narrow decode qualification

The unselected narrow-decode candidate records **297.65 prefill / 14.83 decode tok/s**, TTFT 430.04 ms, for 128 uncached input / 64 actual output / context 512. This is a raw-token backend cohort; selected app rows/defaults are unchanged. All measured trials remain linked below. Prefill parity, independent quality certification, stock API and model-maximum context remain unfinished.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Spark-X2.5 | 1.7B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **386.23** / 430.04 | **15.61** / 14.83 | 1830.32 / — |

Cells are published RKLLM / oNPU; prefill proxy is 331.41 / 297.65 tok/s. RKLLM publishes maximum CPU/NPU clocks. Local governors are unchanged; original GPU residency is preserved. Bolding compares medians, not a certified or consistent win.

| Experiment | Control prefill / decode (tok/s) | Candidate prefill / decode (tok/s) | Decision |
|---|---:|---:|---|
| FP16 NPU attention | 306.19 / 14.46 | 300.74 / 14.32 | Reject speed and quality gates |
| Existing K4096 narrow allocation | 311.12 / 15.72 | 297.65 / 14.83 | Numerical pass; whole-request screen loses |

The new real-text screen scores 16 disjoint 128-prefix/64-continuation windows, totaling 1,024 targets. Mean NLL: independent llama.cpp CPU 5.65377, exact oNPU control 5.67298, FP16-attention candidate 5.71655. Candidate-minus-control is +0.04357 nats/token (PPL +4.45%). It fails the predeclared gate. Confidence intervals are wide with 16 contexts; corpus/pretraining overlap is disclosed. This is independent quality evidence, not RKLLM quality certification.

The exact K4096 narrow option changes per-core widths 704/640 from eight data/four weight banks to one data/eleven weight banks. Its primitive improves 0.393 to 0.336 ms, passes 14 INT32 and 16 mixed FP16 checks, and preserves all 16 real-text logit-sequence hashes covering 1,024 positions plus the 32-vector regression. A separate K2048 SDK-matching bank patch loses on the large shapes and is rejected. Erf reciprocal reuse saves only 6.2% of its CPU component, below the declared 10% gate, and is also rejected. No rejected arithmetic-changing prototype is ported.

Both owner sessions restore original models/settings and obtain fresh replies. One owner retains exit code 1 from a pre-launch source-pin rejection after its four valid completed cases; an earlier narrow test's CPU reshape error also remains a failed attempt. [Every trial, quality contract/source, capture, failure and restoration](docs/benchmark-spark-quality-decode-20261101.json).

<!-- spark-quality-decode-nov01 -->

## Spark-X2.5 1.7B — opt-in CPU head gating

The actual head-gate port records **297.64 prefill / 15.48 decode tok/s**, TTFT 430.06 ms. Both latest medians remain below their published throughput targets. This is raw-token backend timing for 128 input / 64 actual output / context 512; the selected app row and defaults are unchanged.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Spark-X2.5 | 1.7B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **386.23** / 430.06 | **15.61** / 15.48 | 1830.32 / — |

Cells are published RKLLM / oNPU. Prefill proxy: **331.41** / 297.64 tok/s. Governors are unchanged and the original GPU remains resident; RKLLM publishes maximum CPU/NPU frequency results. Distinct source/process cohorts and all measured trials remain below.

| Local cohort | TTFT(ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| Prototype control | 453.48 | 282.26 | 15.71 |
| Prototype denominator | 415.98 | 307.70 | 15.69 |
| Actual control | 465.53 | 274.95 | 15.76 |
| Actual denominator | 430.06 | 297.64 | 15.48 |

All 24 sequences and 32 × 131,072 local logit values match. Fifty CPU tests, mypy and whole-tree Ruff pass. The optimization is explicit and preserves original graphs for unevaluated CPU expressions; a one-ULP matmul counterexample motivated that guard. Head-gating native prefill costs are 43.69 ms before and 7.84 ms after in separate diagnostic runs, with source-hash labels, actual CPU ELF objects and disassembly. The actual decoder retains its original gating source and operation labels, so no decode improvement is claimed.

A synthetic CPU control already hoisted the denominator and was slower with the change (0.447 to 0.504 ms); the actual flattened-source linked test improves 1.005 to 0.262 ms. Both results are retained. Independent quality, maximum context and stock API qualification remain open. Six owned cases finish, original sessions/settings are restored and both original models answer fresh requests. [All trials, numerical scope, compiler/ISA evidence and restoration](docs/benchmark-spark-head-gate-20261031.json).

<!-- spark-head-gate-oct31 -->

## Spark-X2.5 1.7B — SDK schedule and erf-GELU batching ported

The current opt-in backend records **285.80 prefill / 15.85 decode tok/s**, TTFT 447.86 ms. **Prefill still trails RKLLM's 331.41 tok/s.** These are raw-token backend measurements at 128 input / 64 actual output / context 512, not stock API timings. The app profile is unchanged; independent quality and model-maximum context remain unqualified.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Spark-X2.5 | 1.7B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **386.23** / 447.86 | 15.61 / **15.85** | 1830.32 / — |

Cells are published RKLLM / oNPU. Prefill proxy: **331.41** / 285.80 tok/s. Bolding compares medians only: one of three measured decode requests is below reference. RKLLM publishes maximum CPU/NPU frequencies; local governors are unchanged and the original GPU stays resident.

| Local backend cohort | TTFT(ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| Control before row-batching port | 471.63 | 271.40 | 15.77 |
| Actual SDK schedule, one-row erf packing | 468.59 | 273.16 | 15.65 |
| SDK four-row prototype | 454.72 | 281.49 | 15.74 |
| Actual SDK schedule and four-row port | 447.86 | 285.80 | 15.85 |

Each process has three warmups and three measured requests; retain the distinct source snapshots and process variation. All 24 sequences and 32 × 131,072 local logit values match. Passive SDK captures show two 64-row tasks per core with four data/eight weight CBUF banks. The wide primitive improves about 18%, while the small tail loses. With C4 inputs, four-row CPU packing improves 3.99 to 3.31 ms; scratch-layout changes add less than 1% and are not selected.

The actual opt-in code passes 50 CPU tests, with two hardware-only skips, mypy across 289 files and whole-tree Ruff. Hardware checks cover 56 full INT32 matrices and 64 mixed INT8/FP16 transitions; golden tests match all 864 captured words. Two earlier exporter failures remain failed reports, separately audited; corrected actual implementation cohorts complete successfully. All original sessions/settings are restored with fresh replies. [Every cohort, source pin, failed export, oracle and restoration](docs/benchmark-spark-sdk-prefill-20261031.json).

<!-- spark-sdk-prefill-oct31 -->

## Spark-X2.5 1.7B — current backend investigation

The generic runtime candidate improves the current-source control, but **prefill still trails RKLLM**. These are raw-token backend measurements, not a deployed API result. Each local process uses three warmups and three measured 128-input/64-output requests at context 512, INT8 projections with FP32 host helpers. Governors are unchanged and the original GPU remains resident; RKLLM publishes maximum-clock results.

| Recipe | TTFT(ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| Published RKLLM W8A8 | 386.23 | 331.41 | 15.61 |
| Current-source fused erf-GELU control | 582.85 | 219.61 | 11.09 |
| Generic token/static/embedding/native candidate | 487.28 | 262.68 | 15.77 |
| Candidate plus grouped-query CPU attention | 474.52 | 269.74 | 15.65 |

All 18 local sequences match, and all 32 × 131,072 historical logit values are bit-exact. Small decode leads are not a consistent-win claim: the grouped-query candidate includes a measured decode request below reference. No serving profile is enabled and the selected main-table row remains unchanged.

The independent llama.cpp CPU reference measures **76.60 prompt-eval / 13.06 decode tok/s** using the same checkpoint and exact prompt IDs. Its prompt-eval boundary excludes TTFT overhead. A separate full-vector diagnostic has 28/32 top-token agreement with oNPU and mean KL 0.087; forced-prefix NLL is 2.779 versus 2.904. The continuations differ, and this forced-prefix test is not held-out quality qualification.

Native profiling identifies erf-GELU packing (99.89 ms), K2048 gate/up projection tiles (73.79 ms), attention (64.77 ms), and a mixed CPU elementwise group (56.92 ms) as major prefill costs. The mixed group includes additions, conversion and head gating. A bit-exact head-gate prototype loses its CPU screen; erf row batching saves only about 4% for two rows and loses for four. Neither is promoted. Six owned cases finish, original sessions/settings are restored, and both original models answer fresh requests. [All trials, source pins, CPU screens, independent reference and restoration](docs/benchmark-spark-generic-runtime-20261031.json).

<!-- spark-generic-runtime-oct31 -->

## Spark-X2.5 1.7B — prepared head-QKV prototype rejected

The prepared QKV-without-normalization variant reduces SDK prefill labels from 84 to 63 using 21 prepared calls, but loses decode: control measured **307.85 prefill / 16.13 decode tok/s**, while prepared measured **307.12 / 14.91**. The 3-run medians are not a model-speed win, so the prototype is not ported.

Both cohorts retain three warmups and all three measured trials. Generated IDs match, both match 32 full-vocabulary teacher vectors and the prior 1,024-position logits bitwise. CPU-only raw-QKV and wrapper integration checks pass exact Q/K/V/cache comparisons; partial RoPE remains excluded. These are local regression checks, not independent quality qualification or NPU path evidence. The worker lease restored original sessions/settings and collected two fresh replies. [Raw reports, all trials, CPU checks and restoration receipt](docs/benchmark-spark-head-qkv-20261101.json).

<!-- spark-head-qkv-nov01 -->

## Historical: Qwen2 October 31 stock API result
This two-worker October 31 cohort is superseded by the current API baseline above; comparisons across cohorts are unpaired.


Two fresh workers measure **899.14 prefill / 48.77 decode tok/s**, TTFT **142.36 ms**, for 128 uncached input / 64 actual output / context 512. Both process medians lead the published RKLLM figures. All 20 measured requests and 36 functional checks are retained; 11/20 prefill and 20/20 decode requests lead. This is a bounded published-reference median comparison, not a consistent or independent-quality win. Local adaptive governors are unchanged; RKLLM publishes maximum-clock numbers.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Qwen2 | 0.5B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 145.90 / **142.36** | 41.58 / **48.77** | 669.56 / — |

Prefill proxy: 877.31 / **899.14** tok/s. Worker medians are 881.49 and 919.63 prefill tok/s. Greedy generation skips an unused temperature-tensor allocation; sampling keeps its original contract. All 32 full-vocabulary vectors and six 64-token sequences match; 28 focused generation tests, mypy and Ruff pass. The matched-protocol baseline is 813.78 prefill tok/s, but process/clock variation prevents assigning the full timing difference to this small edit. Requests use fixed 200 ms idle and buffered evidence export; older cohorts remain below.

Both original sessions/options/settings are restored with two fresh replies; the GPU stayed resident. Model-maximum context and independent RKLLM quality remain unqualified. [All trials, slower baselines, code/source hashes and serving checks](docs/benchmark-qwen2-lazy-temperature-20261031.json) · [Native/Python/clock diagnostics](docs/benchmark-qwen2-stock-profile-20261031.json).

<!-- end Qwen2 lazy temperature qualification -->

## Historical Qwen2 — native replay and NPU command-chain investigation

Before lazy-temperature qualification, the selected stock API result was **855.23 prefill / 48.72 decode tok/s**. None of the native-chain/cache/layout proposals in this historical section was enabled. Cells below compare local controls/candidates; worker trials use 128 uncached input / 64 actual output / context 512.

| Experiment | Control | Candidate | Decision |
|---|---:|---:|---|
| Residual ADD/normalization fusion, worker TTFT(ms) | 148.21 | 148.95 | Reject |
| Three prepared down matrices, native submit-only(ms) | 1.211 | 0.863 | Component gain; excludes packing/transfers |
| Trained-model down chain, backend TTFT(ms) | 112.09 | 110.34 | Exact outputs; serving gap remains |
| Original versus down chain, worker TTFT(ms) | 152.60 | 150.73 | Small median gain; target unmet |
| Native TO inside larger arenas, worker TTFT(ms) | 150.32 | 153.19 | Reject |
| Native versus driver FROM, worker TTFT(ms) | 151.31 | 158.79 | Reject |
| SDK C4 versus row-major gate/up, worker TTFT(ms) | 155.14 | 159.74 | Reject |

The NPU chain reduces prefill submissions 151 to 103 across 24 blocks, with original matrix bodies and nine tasks per triplet. All 36 INT32 oracle checks and 32 full-vocabulary vectors match exactly. Its balanced worker measures 849.20 versus 838.81 prefill tok/s, so it does not establish an RKLLM win. Each worker experiment retains all 20 measured requests with identical visible responses. Cache tests verify stable registered binding sets and the selected executable; all 32 request starts are on CPU4. FP16x8 SiLU also loses its CPU gate despite confirmed ARM half-vector instructions, so no model-quality claim or default change is made.

The historical `E_28672_4` timing group includes additions and a conversion as well as copies. All four leases restore original sessions/options/settings and obtain two fresh replies; the original GPU stays resident. Independent RKLLM quality/model-maximum context remain unqualified. [Every trial, source cohort, numerical archive, CPU screen and restoration](docs/benchmark-qwen2-native-chain-investigation-20261031.json).

<!-- qwen2-native-chain-investigation-oct31 -->

## Qwen2 — October 31 channel-major scratch qualification

Two fresh stock-app HTTP workers measure **855.23 prefill / 48.72 decode tok/s**, TTFT **149.67 ms**. The published prefill target remains unmet. All 20 requests and 36 functional checks are retained. Workload: 128 uncached input / 64 actual output / context 512, three warmups per worker. No sudo or board-setting changes; RKLLM publishes maximum-frequency numbers. This is a published-reference speed comparison; independent output-quality and model-maximum context remain unqualified.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Qwen2 | 0.5B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **145.90** / 149.67 | 41.58 / **48.72** | 669.56 / — |

Cells are RKLLM / oNPU. Prefill proxy: **877.31** / 855.23 tok/s. Worker prefill medians are 839.04 and 882.98 tok/s; this variation exceeds the small paired-worker gain.

Channel-major vector scratch preserves the original activation/quantization arithmetic. CPU fixtures and all 32 full-vocabulary regression vectors match exactly; backend TTFT is 119.72/control, 113.11/prototype and 111.13/production ms. The paired-worker gain is smaller: 147.60/146.24 ms. Extra efficiency-core workers and smaller row batches lost and remain disabled. Both original sessions/settings are restored with two fresh replies, and the original GPU stayed resident. [All trials, rejected candidates, source hashes and restoration](docs/benchmark-qwen2-channel-scratch-20261031.json).

<!-- end Qwen2 channel scratch qualification -->

## InternLM2 — October 31 current-app serving qualification

Two independent HTTP workers, three warmups and ten measured requests each, report **377.37 prefill / 16.16 decode tok/s**. Every measured request exceeds both published references. Cells are RKLLM/oNPU; bold marks the better median. Requests use 128 uncached input and 64 actual output tokens at context 512. Local adaptive governors remain unchanged, without sudo; RKLLM publishes maximum-frequency results. Independent quality remains unqualified.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :---------- | :--------: | :---: | :----: | :--------: | :------: | :------: | :--------: |
| InternLM2 | 1.8B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 380.14 / **339.19** | 15.45 / **16.16** | 1775.56 / — |

Prefill proxy: 336.72 / **377.37** tok/s. Worker medians are 382.52/16.51 and 370.07/15.85 prefill/decode tok/s. All 36 serving checks pass, including cache, streaming, cancellation/recovery and 448+64. Both original sessions are restored with fresh replies; the original 40k GPU model stayed resident. [All 20 requests, source cohort and restoration](docs/benchmark-internlm2-generic-runtime-20261031.json).

The app selects shared projection weights, persistent CPU workers, static SwiGLU layout, prepared QKV without normalization, exact fast exp2 scaling, direct token inputs, Q8 embedding, native cache maintenance and scalar decode. The source-compatible control/fast backend comparison is 258.40/15.54 versus 454.94/16.86 tok/s; all 32 full-vocabulary vectors and twelve 64-token sequences match. This uses the existing generic backend; no model-specific kernel or new register geometry was needed. Model-maximum context and independent RKLLM output-quality equivalence remain unqualified.

<!-- end InternLM2 current-app qualification -->

## Historical Qwen2 — submission, cache locality and matrix follow-up

Before the channel-scratch follow-up, the selected Qwen2 API row was **844.36 prefill / 48.23 decode tok/s**. None of the submission/locality/tiling proposals in this section was enabled; the later scratch-layout result appears above.

Four diagnostic requests put only 0.92–1.36ms outside the driver's execution interval across 151submissions. That interval includes register programming and IRQ handling, so the measurement does not bound all host overhead. Two direct-view proposals fail full-model scheduling and remain unpromoted. Guarded copy coalescing preserves numerical fixtures but loses both worker comparisons, including one using identical graph and physical buffers.

| Experimental component | Original ms | Candidate ms | Scope |
|---|---:|---:|---|
| GQA, copy and quantization | 0.650 | 0.610 | CPU-only row-local fusion; not model timing |
| K4096 to two K2048 projections, with dequantization | 1.107 | 0.952 | Prepared integer payloads; same original scales |
| SDK A16/C4 version, with dequantization | 1.103 | 1.159 | Captured two-task SDK layout; rejected |

A combined direct-packing/INT32-reduction/shared-worker prototype passes 13 CPU tests, 32 full-vocabulary vectors and all six 64-token sequences. Its actual-worker comparison is **831.02 control / 817.46 candidate prefill tok/s**, so it is not promoted. New matrix geometry and faster CPU components do not establish a complete-request win. [Every trial, failed schedule, source record and boundary interpretation](docs/benchmark-qwen2-submit-locality-20261031.json).

<!-- end Qwen2 submission-locality follow-up -->

## Historical: Qwen2 October 31 current-source HTTP refresh
This October 31 refresh is retained as history; the November 1 API baseline above supersedes it for current Qwen2.


Qwen2 remains the only measured Qwen prefill gap. Two fresh workers using the unchanged production recipe report **844.36 prefill / 48.23 decode tok/s** across 20 requests. Their prefill medians are 856.68 and 844.36 tok/s; 8/20 prefill and 20/20 decode requests exceed the published reference. Local governors remain adaptive, without sudo; RKLLM publishes maximum-frequency results. This refresh supersedes earlier selected Qwen2 timing rows, including the faster historical 901.11 cohort.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :---------- | :--------: | :---: | :----: | :--------: | :------: | :------: | :--------: |
| Qwen2 | 0.5B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **145.90** / 151.59 | 41.58 / **48.23** | 669.56 / — |

Prefill proxy: **877.31** / 844.36 tok/s, RKLLM/oNPU. All 36 serving checks pass, the current-source 32-vector regression is exact, and both original sessions are restored with fresh replies. Independent quality and model-maximum contexts remain unqualified. [All 20 requests and source cohort](docs/benchmark-qwen2-current-api-refresh-20261031.json).

An exact unsigned-magnitude maximum improved the CPU activation/packing screen by 6–7%, but its paired worker median was 889.08 versus 922.85 prefill tok/s for the control. The experiment is not promoted. Loop unrolling also lost. No production code changed in this refresh. [CPU fixtures, full-model vectors, all paired trials and failed harness attempt](docs/benchmark-qwen2-maxbits-20261031.json).

<!-- end Qwen2 latest current-source refresh -->

## MiniCPM4 — October 31 SDK gate/up qualification

Two independent workers, three warmups and ten measured requests each:128 uncached input /64 actual output, context 512. Cells are published RKLLM / oNPU; bold marks the better median. Local adaptive governors were unchanged, without sudo; publisher figures use maximum frequencies. Independent quality remains unqualified.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| MiniCPM4 | 0.5B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **135.29** / 143.88 | 45.34 / **57.59** | 534.82 / — |

Prefill proxy: **946.12** / 889.60 tok/s, with 7/20 requests above reference; decode 20/20. Worker prefill medians are 971.90 and 868.27 tok/s. At least one pooled median still misses the published target.

The app selects the captured A16/C4 gate/up geometry. Ordered command goldens and full/tail packing tests preserve the existing arithmetic; live addresses are generated from owned buffers. All32 full-vocabulary vectors and64-token backend sequences match the control. Each API cohort passes18 functional checks, including cache, partial/boundary prompts, streaming, cancellation and recovery. Original GPU/NPU sessions and settings are restored with fresh replies. Independent RKLLM quality and model-maximum contexts remain unqualified. [All trials, source cohorts and controls](docs/benchmark-minicpm4-sdk-api-20261031.json).

<!-- end current MiniCPM4 SDK qualification -->


## Serving diagnosis and MiniCPM4 SDK candidate

A separate Qwen2 HTTP sweep buffered report writes and fixed request-idle intervals. Prefill medians were864.80tok/s with no added gap,826.99at200ms, and829.39at1s. These are separate protocols, not replacements for the selected858.73row. Instrumented native counters attribute most latency to native work; the four sampled requests associate later DDR ramp-up with higher NPU time. No clock-setting experiment or new win is claimed. [All requests, phase counters and frequency timelines](docs/benchmark-qwen2-serving-diagnosis-20261031.json).

MiniCPM4's missing M128/K1024 gate/up core shapes were captured and derived. The native A16/C4 command matches all108ordered words for both widths. Fourteen fresh-input integer checks pass; the primitive median is1.44ms versus1.89ms for the ordinary layout, about24%faster. This is not a full-model/API result and no default changed. The full-model experiment is prepared. [Capture, integer oracle and every timing block](docs/benchmark-minicpm4-sdk-gateup-20261031.json).

<!-- end serving diagnosis and MiniCPM4 candidate -->


## Qwen2 — rejected packed-attention follow-up

The exact packed key/value proposal improved the CPU primitive by about15% and the same-worker prefill median from851.90 to891.16tok/s. That gain did not survive the two fresh HTTP workers:845.34 and853.38prefill tok/s. The pooled experimental result is851.24prefill /48.67decode tok/s. All36serving checks and the32-vector regression pass, but the prefill target remains877.31.

The experimental runtime, app selection and tests were rolled back. The selected production result remains **858.73 prefill /48.75 decode tok/s**. The experimental cohort and every loss remain recorded. Native ELF disassembly also confirms the stock kernel already emits FMA; explicit FMA was slower. [All component/model/API trials, ISA evidence and rollback proof](docs/benchmark-qwen2-packed-attention-20261031.json).

<!-- end rejected Qwen2 packed attention -->


## Qwen2 — October 31 fused normalization/quantization API result

Two fresh workers, three warmups and ten measured requests each;128 uncached input /64 actual output tokens, context 512. Cells are published RKLLM / oNPU. Local adaptive governors were unchanged; the reference uses maximum frequencies.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Qwen2 | 0.5B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **145.90** / 149.06 | 41.58 / **48.75** | 669.56 / — |

Prefill proxy: **877.31** / 858.73 tok/s. Only 6/20 prefill requests exceed reference; all20decode requests do. The two process prefill medians are856.17 and859.71tok/s. Prefill remains about2.1% below target.

The app now fuses RMSNorm and row quantization for this static first-chunk geometry. All32 full-vocabulary vectors and64-token sequences match the existing arithmetic. Both API cohorts pass18functional checks, including cached/partial prompts, streaming, cancellation/recovery and448+64. The within-worker screen favors fusion by about2%, but block variation is larger; the older848.58tok/s cohort is retained. This is a validated candidate, not a certified RKLLM prefill win. Both original sessions are restored with fresh replies. Independent quality and model-maximum contexts remain unqualified. [Every trial, source cohort and check](docs/benchmark-qwen2-norm-quant-20261031.json).

<!-- end current Qwen2 norm/quant API result -->


## Qwen2 — October 31 additional prefill experiments

Qwen2's selected two-worker HTTP result remains **848.58 prefill / 48.85 decode tok/s**, versus published RKLLM 877.31 / 41.58. Backend-only and patched-worker experiments below are diagnostic comparisons and do not replace that API cohort.

| Proposal | Backend TTFT: control / candidate (ms) | Balanced worker prefill: control / candidate (tok/s) | Decision |
|---|---:|---:|---|
| Broader output-copy borrowing | 114.07 / 119.72 | — | Reject |
| Parallel cache maintenance | 114.82 / 118.66 | — | Reject |
| Parallel pointwise kernels | 123.84 / 116.39 | 873.96 / 873.48 | Reject |
| Eight-row SwiGLU packing | 119.70 / 111.42 | 909.99 / 876.10 | Reject |

All four backend proposals preserve the 32 full-vocabulary vectors and fixed-count output sequences. Balanced worker tests retain all 20 measured requests per experiment in ABBA order. Decode event waits remain enabled: their separate balanced test beats polling in both phases. Two-row CPU attention reuse also passed seven exact cases per tile, but its primitive results were slower or within about 1%; it was not promoted. No production runtime changes from these proposals were retained. [Raw reports, every block, numerical checks and restoration](docs/benchmark-qwen2-prefill-followup-20261031.json).

<!-- end Qwen2 additional prefill experiments -->


## MiniCPM4 — October 31 generic runtime qualification

Two independent workers, three warmups and ten measured requests each:128 uncached input /64 actual output, context 512. Cells are published RKLLM / oNPU; bold marks the better median. Local adaptive governors were unchanged, without sudo; publisher figures use maximum frequencies. Independent quality remains unqualified.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| MiniCPM4 | 0.5B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **135.29** / 148.60 | 45.34 / **57.45** | 534.82 / — |

Prefill proxy: **946.12** / 861.35 tok/s, with 1/20 requests above reference; decode 20/20. Worker prefill medians are 834.83 and 872.51 tok/s. At least one pooled median still misses the published target.

The app reuses existing static first-chunk capture, packed embedding, native scalar generation, exact activation scaling, shared FFN upload and decode event waits. All32 full-vocabulary vectors and64-token backend sequences match the control. Each API cohort passes18 functional checks, including cache, partial/boundary prompts, streaming, cancellation and recovery. Original GPU/NPU sessions and settings are restored with fresh replies. Independent RKLLM quality and model-maximum contexts remain unqualified. [All trials, source cohorts and controls](docs/benchmark-minicpm4-generic-runtime-20261031.json).

<!-- end current MiniCPM4 runtime qualification -->


## TinyLLAMA — October 31 generic runtime qualification

Two independent workers, three warmups and ten measured requests each:128 uncached input /64 actual output, context 512. Cells are published RKLLM / oNPU; bold marks the better median. Local adaptive governors were unchanged, without sudo; publisher figures use maximum frequencies. Independent quality remains unqualified.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| TinyLLAMA | 1.1B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 243.93 / **235.18** | 24.43 / **27.04** | 1093.66 / — |

Prefill proxy: 524.74 / **544.27** tok/s, with 13/20 requests above reference; decode 20/20. Worker prefill medians are 549.92 and 534.61 tok/s. Both pooled medians lead the published targets.

The app reuses existing static first-chunk capture, packed embedding, native scalar generation, exact activation scaling, shared FFN upload and decode event waits. All32 full-vocabulary vectors and64-token backend sequences match the control. Each API cohort passes18 functional checks, including cache, partial/boundary prompts, streaming, cancellation and recovery. Original GPU/NPU sessions and settings are restored with fresh replies. Independent RKLLM quality and model-maximum contexts remain unqualified. [All trials, source cohorts and controls](docs/benchmark-tinyllama-generic-runtime-20261031.json).

<!-- end current TinyLLAMA runtime qualification -->


## Historical: Qwen2/Qwen2.5/Qwen3 — October 31 API follow-up
These October 31 API rows are retained as history; the November 1 current-source measurements appear above.


Cells are published RKLLM / oNPU; bold marks the better median. Workload:128 uncached input /64 actual output, context 512. Local adaptive governors, no sudo or board-setting changes; RKLLM publishes maximum-frequency figures. Each model retains its own measured source cohort. Qwen2 now uses two independent worker processes with ten measured requests each; other rows retain ten-request cohorts. Independent quality remains unqualified.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Qwen2 | 0.5B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | **145.90** / 150.84 | 41.58 / **48.85** | 669.56 / — |
| Qwen2.5 | 1.5B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 378.31 / **352.89** | 16.69 / **17.61** | 1689.21 / — |
| Qwen3 | 0.6B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 199.09 / **187.15** | 32.91 / **40.76** | 791.11 / — |

| Model | Prefill proxy tok/s, RKLLM / oNPU | Prefill / decode requests above reference |
|---|---:|---:|
| Qwen2/0.5B | **877.31** / 848.58 | 4/20 · 20/20 |
| Qwen2.5/1.5B | 338.35 / **362.72** | 10/10 · 10/10 |
| Qwen3/0.6B | 642.93 / **683.95** | 7/10 · 10/10 |

Prefill proxy is input divided by first-text TTFT; `Tokens/s` is decode. At least one pooled median still misses a published target. Qwen2 worker prefill medians are 837.30 and 848.58 tok/s; all measured trials are retained. The static first-chunk path preserves full logits, while asynchronous IRQ-helper requests remove low-priority thread acknowledgements from first-answer latency. Each API cohort passes18 functional checks, including cached/partial prompts, streaming, cancellation/recovery and448+64. Both original sessions are restored with fresh replies. Independent RKLLM quality and model-maximum contexts remain unqualified. [Latest rows and source cohorts](docs/benchmark-qwen-classic-latest-20261031.json) · [Qwen2 trials and rejected experiments](docs/benchmark-qwen2-static-irq-20261031.json).

<!-- end current classic Qwen qualification -->


## Historical: Remaining Qwen models — October 31 API serving qualification
These October 31 measurements are historical and are superseded by the November 1 API rows above where a current report exists.


All four rows lead the published reference in both medians for 128 uncached input / 64 actual output tokens at context 512. These are actual HTTP worker measurements, with no added cooldowns or board-setting changes. Cells are RKLLM / oNPU; bold marks the better median. Independent quality remains unqualified.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Qwen3.5 | 0.8B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 587.74 / **425.92** | 27.05 / **29.47** | 1039.66 / — |
| Qwen3.5 | 2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 776.95 / **527.97** | 13.59 / **14.16** | 2121.91 / — |
| Qwen3-VL | 2B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 383.62 / **364.50** | 14.98 / **15.80** | 1868.98 / — |
| Qwen3.5 | 4B | W8A8 / INT8 projections + FP32 helpers | 128 | 64 | 2068.88 / **1551.08** | 6.22 / **6.32** | 4575.78 / — |

| Model | RKLLM prefill proxy (tok/s) | oNPU prefill proxy (tok/s) | Prefill / decode requests above reference |
|---|---:|---:|---:|
| Qwen3.5/0.8B | 217.78 | **300.53** | 10/10 · 10/10 |
| Qwen3.5/2B | 164.75 | **242.44** | 10/10 · 10/10 |
| Qwen3-VL/2B | 333.66 | **351.16** | 10/10 · 10/10 |
| Qwen3.5/4B | 61.87 | **82.52** | 10/10 · 10/10 |

Each row has ten measured requests and 18 functional checks, including streaming, cache behavior, cancellation/recovery and the 448+64 boundary. 0.8B/VL now use fresh current-runtime cohorts; 2B/4B retain their verified same-runtime results. All 32 full-vocabulary regression vectors match the controls. VL is text only; image processing and model-maximum contexts remain unqualified. Narrow median leads vary between requests. Both original sessions are restored with two fresh replies. [All trials, source scope, controls and restoration](docs/benchmark-qwen-margin-refresh-20261031.json).

<!-- end current Qwen qualification -->

## Qwen3.5 0.8B — October 31 native generation API result

Ten uncached requests use 128 input and 64 actual output tokens at context 512: **306.86 prefill proxy / 27.40 decode tok/s**. All 10 prefill and 8 of 10 decode requests exceed the published rates. All 18 functional checks pass, including streaming, EOS-aware generation, the 448+64 boundary, cancellation/recovery and safe recurrent cache fallback. Both original sessions are restored with fresh replies; the GPU stayed resident. No sudo or board-setting changes.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Qwen3.5 | 0.8B | w8a8 / INT8 projections + FP32 CPU helpers | 128 | 64 | 587.74 / **417.13** | 27.05 / **27.40** | 1039.66 / — |

Cells are RKLLM / oNPU worker timings. Prefill proxy: 217.78 / **306.86 tok/s**. The decode median lead is narrow and varies between requests. Exact local regression, including 32 full-vocabulary vectors from actual scalar replay, passes; independent RKLLM quality and model-maximum context remain unqualified. [Every request, source scope and restoration](docs/benchmark-qwen35-08b-api-loop-v1.json).

## Historical Qwen3.5 0.8B — prior HTTP serving result

Ten uncached requests use 128 prompt and 64 actual output tokens at context 512. All18 functional requests pass, including streaming, the448+64 boundary, cancellation and recovery. A repeated prompt after64decoded tokens is recomputed: the recurrent state cannot rewind. Both original sessions were restored and answered fresh requests; the GPU stayed resident. Table cells are RKLLM / oNPU, using worker metrics rather than HTTP first-text timing.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Qwen3.5 | 0.8B | w8a8 / INT8 projections + FP32 CPU helpers | 128 | 64 | 587.74 / **427.36** | **27.05** / 24.66 | 1039.66 / — |

Prefill proxy:217.78 / **299.52tok/s**. All10prefill requests exceed the published rate; decode remains slower on every request. This is a context 512 serving result with exact local backend regression, not independent RKLLM quality or model-maximum-context qualification. [Every request, source scope and restoration](docs/benchmark-qwen35-08b-api-fast-v3.json).

## Qwen family — October 30 backend follow-up

These are unprofiled 128-input/64-output, context-512 requests with three full warmups and three measured runs. The two Qwen3.5 rows use the actual backend port; Qwen3-VL uses a staged direct-Q8-row lookup. All generated sequences are stable and 32 full-vocabulary teacher vectors match the same-day local controls bit for bit. This is a published-reference speed comparison, not independent RKLLM output-quality qualification or an API/model-maximum-context result. Cells are RKLLM / oNPU; bold marks the better median.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Qwen3.5 | 0.8B | w8a8 / INT8 projections + FP32 CPU helpers | 128 | 64 | 587.74 / **413.17** | **27.05** / 25.31 | 1039.66 / 2071.64* |
| Qwen3.5 | 2B | w8a8 / INT8 projections + FP32 CPU helpers | 128 | 64 | 776.95 / **537.50** | **13.59** / 12.72 | 2121.91 / 4699.95* |
| Qwen3-VL | 2B | w8a8 / INT8 projections + FP32 CPU helpers | 128 | 64 | 383.62 / **339.94** | 14.98 / **15.10** | 1868.98 / 4940.47* |

| Model | RKLLM prefill proxy (tok/s) | oNPU prefill proxy (tok/s) | Prefill / decode reference wins |
|---|---:|---:|---:|
| Qwen3.5/0.8B | 217.78 | **309.80** | 3/3 · 0/3 |
| Qwen3.5/2B | 164.75 | **238.14** | 3/3 · 0/3 |
| Qwen3-VL/2B | 333.66 | **376.54** | 3/3 · 2/3 |

Prefill proxy means input tokens divided by TTFT. `Tokens/s` is decode. *Local memory is lifetime peak RSS in MiB; Rockchip's MB accounting is not established as comparable. No sudo, governor or IRQ changes were used. The GPU model stayed resident; each NPU lease restored both original sessions with fresh replies.

Qwen3.5 decode still trails RKLLM. Qwen3-VL's decode margin is small and this row measures its text decoder, excluding image encoding. The new shared-worker preparation, combined recurrent projections, wider scan value tile and narrow-FFN division contract are implemented in tinygrad. App profile and HTTP qualification are tracked separately. The rejected intermediate arithmetic/layout changes and invalid microbenchmark are preserved and excluded from these rows.

[Raw trials, exact-regression scope, failures and restoration receipts](docs/benchmark-qwen-remaining-20261030.json) · [Remaining work](docs/qwen-remaining-plan.md).

## Qwen2 0.5B — October 30 SDK/GQA API result

Ten uncached API requests use 128 input / 64 actual output tokens, context 512, CPU4–7 and unchanged adaptive governors, without sudo. Cells are published RKLLM / oNPU; bold marks the better reported median. This is a published-reference comparison with different operating conditions, not a local RKLLM rerun. TTFT ends at the worker's first emitted text; prompt preparation is excluded.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Qwen2 | 0.5B | W8A8 / INT8 projections + FP32 CPU helpers | 128 | 64 | 145.90 / **142.06** | 41.58 / **43.98** | 669.56 / — |

| Phase | RKLLM tok/s | oNPU API median tok/s | Reference wins / measured requests |
|---|---:|---:|---|
| Prefill proxy (input / TTFT) | 877.31 | **901.11** | 7/10; range 725.32–968.74. |
| Decode | 41.58 | **43.98** | 10/10; range 42.21–44.12. |

The median prefill lead is 2.7%, while request variation is much larger. **This is a measured median lead, not a consistent every-request win or independent quality certification.** The previous API median was 741.77 tok/s with the same chat fixture; that is an unpaired historical comparison.

The app selects the exact checkpoint/context recipe: SDK blocked gate/up execution with direct SwiGLU consumption, one packed K-group upload, safe simultaneous input/output borrowing, and grouped-query CPU prefill with token-major queries. Quantization boundaries, scales, rounding and per-query FP32 reduction order are retained. Both new backend processes match all seven 64-token sequences and 32 full-vocabulary teacher vectors bitwise. Decode's original graph stays in use.

All 18 API checks passed, including cached one-token continuation, streaming, 448+64 context budget, cancellation and recovery. Both original GPU/NPU sessions were restored with fresh replies; the original GPU remained resident. Model-maximum context and independent RKLLM quality remain unqualified. A post-measurement guard tightens disjointness to cache-line boundaries; it is equivalent for this graph's 64-aligned buffer ranges, and the exact source-hash distinction is recorded in the receipt.

The same-checkpoint upstream llama.cpp CPU reference remains 291.95 CLI prompt-eval / 43.48 decode tok/s; its separate synthetic pp128/tg64 means are 289.37/39.22. Those are different timing boundaries from API input/TTFT. [Current evidence, every trial and source scope](docs/benchmark-qwen2-sdk-gqa-api-v1.json) · [Implementation details](../tinygrad/extra/rockchip/qwen2_prefill.md) · [Earlier llama runs](docs/benchmark-qwen2-dense-software-v1.json).

## Historical Qwen2 0.5B — October 30 prior API result

Five uncached API requests used 128 input / 64 actual output tokens at context 512, CPU4–7, and unchanged adaptive governors. No sudo or board-setting changes. Cells are published RKLLM / oNPU; bold identifies the better reported metric. These are worker first-emitted-text timings, with prompt preparation excluded, and are separate from raw backend first-token timings.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Qwen2 | 0.5B | W8A8 / INT8 projections + FP32 CPU helpers | 128 | 64 | **145.90** / 172.56 | 41.58 / **43.94** | 669.56 / — |

| Phase | RKLLM tok/s | oNPU tok/s | Five-request result |
|---|---:|---:|---|
| Prefill proxy (input / TTFT) | **877.31** | 741.77 | 0/5 beat the reference; range 695.46–803.63. |
| Decode | 41.58 | **43.94** | 5/5 beat the reference; range 43.75–44.03. |

The app now selects prepared QKV, shared persistent host workers, token-major CPU prefill output, exact normal-range exp2, two-row raw SwiGLU, natural K896, native output synchronization/borrowing, and the two-KV-head decode pool for this exact checkpoint/context. Backend tests retain bitwise equality of all seven 64-token sequences and 32 full-vocabulary teacher vectors to the previous local recipe. This is a local arithmetic regression gate, not independent RKLLM quality qualification.

All 13 API checks passed: warmups and measured requests, a cached one-token follow-up, streaming, 448+64 context budget, cancellation and recovery. Original GPU/NPU sessions, options and selection were restored and both answered fresh requests. The original GPU stayed resident. This covers context 512; model-maximum context remains unqualified. **Decode wins the published-reference comparison; prefill still needs improvement.**

| CPU-only llama.cpp reference | CLI prompt-eval tok/s | CLI decode tok/s | Synthetic pp128 / tg64 tok/s |
|---|---:|---:|---:|
| Qwen2 Q8_0, four big cores, ctx512 | 291.95 | 43.48 | 289.37 / 39.22 |

The upstream llama.cpp binary matches checkout `0893ec9`; three CLI requests used the same checkpoint and exact 128 raw backend prompt IDs. CLI prompt evaluation excludes first-answer work. Its separate synthetic pp128/tg64 tests use different timing/context boundaries from the API. CPU kernel inspection informed reuse of the existing exact exp2 shortcut; no approximate llama polynomial was copied into this recipe.

[Current API, raw trials, numerical scope and profiler/llama evidence](docs/benchmark-qwen2-dense-software-v1.json).

## Historical: Qwen2.5 October 30 API result
This October 30 cohort is historical and is superseded by the November 1 current API baseline above.


Five measured API requests used the Qwen2.5 Q8_0 checkpoint at context 512, with 128 prompt and 64 generated tokens. Measurements are worker-reported TTFT and prefill proxy, not separate HTTP transport timings. No sudo or clock changes were used. Table cells are RKLLM / oNPU; bold marks the better reported value.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Qwen2.5 | 1.5B | W8A8 / INT8 projections + FP32 CPU attention | 128 | 64 | 378.31 / **370.74** | 16.69 / **16.76** | 1689.21 / — |

| Engine / measurement | Prefill (tok/s) | Decode (tok/s) |
|---|---:|---:|
| Published RKLLM | 338.35 | 16.69 |
| oNPU API worker, five measured requests | **345.25** | **16.76** |

The controller recorded 13 requests: three warmups, five measured requests, cached-prefix, streaming, a 448-token boundary prompt, cancellation, and post-cancel recovery. Two of five measured requests beat both published rates; one missed the prefill rate and two missed the decode rate. Median decode is only about 0.4% above RKLLM, so this is not a consistent or independently quality-qualified speed win. Measured ranges were 357.18–384.91 ms TTFT, 332.54–358.37 prefill-proxy tok/s, and 16.22–16.95 decode tok/s.

The cached follow-up reused 127 of 128 prompt tokens; the boundary request completed 64 tokens at exactly 512 total. Streaming completed, cancellation returned `Generation stopped`, post-cancel recovery succeeded, and the original sessions were restored with two fresh replies. The worker ran on CPU4–7 at ready and final checks. No replay or scale-bit environment overrides were set: the active source defaults included scalar copy, deduplicated guards, and `ONPU_EXP2_SCALE_BITS=1`; the Qwen profile enabled the existing exp2 fast path. Output quality and model-maximum context remain unqualified.

The exact-scale paired worker screen measured 327.24 / 15.99 tok/s control and 343.64 / 16.09 with scale bits, a 5.0% prefill-proxy and 0.6% decode median increase. It is worker IPC evidence, not a separate API treatment. The current API includes scalar copy, deduplicated guards, and exact scale bits, so it does not isolate the cause of its small decode lead. The rejected split-KV head experiment and wide-prefill prototype are absent from production; neither supplied a clear whole-model decode win.

The llama.cpp CPU reference retained below reports 82.00 CLI prompt-evaluation / 12.75 decode tok/s with a different prompt fixture and timing boundary from this chat-fixture API request. Keep it as a separate descriptive reference. [Exact-scale API receipt](docs/benchmark-qwen25-api-exact-scale-v1.json) · [Exact-scale worker pair](docs/benchmark-qwen25-exact-scale-paired-v1.json) · [Split-KV rejection](docs/benchmark-qwen25-split-kv-v1.json) · [Host-overhead evidence](docs/benchmark-qwen25-host-overhead-v1.json).

### Historical: paired worker and CPU diagnostics — October 30

The ordinary-worker control used the same 128-input/64-output request shape as the published comparison. Cells in the first table are RKLLM / oNPU; bold marks the lower TTFT or higher decode rate. Worker memory was not measured in this comparison.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Qwen2.5 | 1.5B | W8A8 / INT8 projections + FP32 CPU attention | 128 | 64 | 378.31 / **376.43897** | **16.69** / 15.75714 | 1689.21 / — |

| Engine / measurement | Prefill (tok/s) | Decode (tok/s) |
|---|---:|---:|
| Published RKLLM | 338.35 | 16.69 |
| Ordinary oNPU worker control, six measured requests | 340.05 | 15.76 |
| Rejected wide-prefill worker, six measured requests | 310.58 | 15.78 |
| Current llama.cpp CPU, exact 128-ID CLI requests | 82.00 | 12.75 |

The worker's prefill rate is the 128 input tokens divided by worker TTFT, while llama.cpp reports pure prompt evaluation. The llama CLI's exact 128 prompt IDs match the backend reference fixture; the worker uses the chat fixture. These boundaries and prompts differ. The ordinary worker's small median prefill lead over RKLLM is not a repeatable or qualified win; its decode median is about 5.6% behind. The wide-prefill arm was slower on prefill and is rejected. Its original validator failure remains recorded: only the two wide-arm warmups lacked wide-kernel capture; the separate measured-row audit confirms all six measured rows selected the wide kernel. It does not change the raw failure or qualify a win.

The llama.cpp CPU-only build is fresh at `0893ec9` (HEAD), uses the same Q8_0 GGUF, and runs on four big CPU cores. A separate standard `llama-bench` reported 70.759666 pp128 and 10.101472 tg64 tok/s; these synthetic measurements are not the same workload as the worker or CLI request. The paired lease is restored, and the shared restoration receipt records two fresh replies for the original sessions. Those worker screens did not establish a default speed gain; the wide production prototype and related scheduling experiments were removed, with no selectable wide flag remaining. At the time of this worker comparison, HTTP/API v2 at 323.32 / 15.82 was the latest API cohort. The completed API result above is a separate, unpaired cohort and does not establish a causal change.

[Paired worker comparison and measured-row audit](docs/benchmark-qwen25-wide-paired-v1.json) · [Historical wide-model candidate](docs/benchmark-qwen25-wide-model-v1.json) · [Current llama.cpp CPU receipt](docs/benchmark-llama-cpu-current-v2.json) · [Prior API v2 result](docs/benchmark-qwen25-api-fast-prefill-v2.json) · [Shared worker restoration receipt](docs/benchmark-qwen25-idle-phase-v1.json).

### Historical: Qwen2.5 1.5B matched adaptive sweep and upstream CPU reference

Updated October 30; oNPU measurements completed October 29. No sudo, governor, IRQ or voltage changes.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| Qwen2.5 | 1.5B | w8a8 / INT8 projections + FP32 CPU attention | 128 | 64 | 378.31 / **371.51** | 16.69 / **16.80** | 1689.21 / 4688.60* |

| Engine / measurement | Prefill (tok/s) | Decode (tok/s) |
|---|---:|---:|
| Published RKLLM W8A8 | 338.35 (input/TTFT proxy) | 16.69 |
| oNPU candidate, six measured requests | **344.54** (input/TTFT proxy) | **16.80** |
| oNPU matched control, six measured requests | 344.63 (input/TTFT proxy) | 16.70 |
| Main upstream llama.cpp CPU, exact prompt, context 512 | 85.89 (internal prompt-eval) | 14.73 (internal eval,63steps) |
| Main upstream llama.cpp CPU, standard llama-bench | 82.33 (pure pp128) | 12.19 (separate tg64) |

The matched oNPU order was control/candidate/candidate/control, with three full warmups and three measured 128-input/64-output requests per process. All four processes passed exact generated-ID and 32-target full-vocabulary logit regression checks. The candidate adds an exact normal-range exp2 shortcut inspired by llama.cpp's finite-input fast path; it ties control prefill and improves decode by about 0.6%. Both candidate medians are slightly above the published target, while individual trial ranges cross it. This is median parity/slight lead under measured conditions, not a guarantee for every request or independent RKLLM quality qualification.

The main upstream checkout was `b92761a` at `~/rkllama/ggml-org_llama.cpp`. Its CPU-only binaries generated a successful smoke reply, then ran three context 512 CLI requests using the **same 128 prompt IDs**, 64 output tokens and four big CPU cores. The generation text differs between engines; local exact regression is not an independent quality-equivalence test. Standard `llama-bench` uses synthetic pp128/tg64 tests separately, with context derived from each test; its prefill rate excludes the oNPU TTFT boundary and its tg64 does not share the 128-token prompt. Those reference columns are labeled accordingly. Both programs used the same Qwen2.5 Q8_0 GGUF, with no GPU layers in llama.cpp. oNPU used CPU4–7 compute workers plus its existing CPU0 IRQ-wake helper and the NPU; the resident GPU model remained loaded and idle.

*The oNPU memory value is median sampled process lifetime peak RSS in MiB, including preparation/validation. RKLLM's MB accounting differs, so memory figures are not directly comparable. Both original serving sessions were restored and answered fresh requests after the tests.

[Raw trials, source provenance, reference runs and restoration scope](docs/benchmark-qwen25-exp2-abba-v1.json) · [CPU kernel review](docs/llama-cpu-kernel-review.md).

### Historical: Qwen2.5 1.5B API qualification v2 — context 512

This earlier API cohort is retained as historical; the October 30 API result above is the current cohort, and the comparison between them is unpaired.

| Serving path | Input / output / context | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|---:|
| Published RKLLM reference | 128 / 64 / — | **378.31** | **338.35** | **16.69** |
| oNPU API, five measured requests | 128 / 64 / 512 | 395.89 | 323.32 | 15.82 |

The no-sudo API worker completed three warmups and five measured requests, each producing 64 tokens. Measured ranges were 377.47–442.78 ms worker-reported TTFT, 289.08–339.10 prefill-proxy tok/s and 15.48–16.29 decode tok/s. The cached-prefix request, streaming request, 448-token prompt near the 512-token context limit, cancellation and post-cancel recovery checks all passed. All eleven selected worker features were active; the worker reported CPU4–7 both when ready and at the last affinity check. Both original serving sessions were restored and returned fresh replies. The API median is below the published prefill and decode rates and slower on TTFT, so this is a functional serving qualification, not a serving speed win. API output quality and model-maximum context remain unqualified.

The first API attempt is preserved separately because the restarted API parent inherited CPU0–3 from its monitoring controller. That run did not record the target worker's affinity mask directly. The corrected run required and recorded CPU4–7 before measurement and on its final affinity check. [Corrected API results, ranges, request checks and receipts](docs/benchmark-qwen25-api-fast-prefill-v2.json) · [Affinity-confounded v1 diagnostic](docs/benchmark-qwen25-api-affinity-diagnostic-v1.json).

### Historical: earlier exp2 scale experiment before exact-scale qualification

| Process | Median TTFT (ms) | Median prefill proxy (tok/s) | Median decode (tok/s) |
|---|---:|---:|---:|
| Scale screen, first process | 358.99 | 356.56 | 16.85 |
| Repeat process | 382.92 | 334.28 | 16.76 |
| Six-request pooled summary | 362.47 | 353.13* | 16.83 |

The isolated CPU exp2 component was 14.274% faster, with bitwise-equal output across its finite and edge fixtures. This did not establish a whole-model win: the first model process exceeded published prefill, the repeat did not, and the pooled rate is a summary across six requests rather than a matched control/candidate treatment. All six 64-token sequences and all 32 local full-vocabulary teacher rows matched the prior INT8 recipe exactly; this is local regression evidence, not independent FP16/RKLLM quality. Both model owners restored the original sessions, which returned fresh replies. *The pooled prefill proxy is 128 tokens divided by median TTFT; the median of per-request prefill rates is 353.16 tok/s.

At the time of this earlier report, the helper gated normal-range exponent-bit scaling behind `ONPU_EXP2_SCALE_BITS`, default off. The saved model reports record `ONPU_EXP2_FAST_PATH=1` but do not record the scale-bits setting, so they are not a measured `SCALE_BITS=0`/`1` comparison. The subsequent exact-scale worker pair and API follow-up are recorded above. The earlier component/model report remains historical and does not provide an independent output-quality check. [Earlier component and model runs](docs/benchmark-qwen25-exp2-scale-v1.json).


### Latest TinyLLAMA result — adaptive settings, no sudo, October 29

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| TinyLLAMA | 1.1B | w8a8 / INT8 projections + FP32 CPU attention | 128 | 64 | **243.93** / 257.96 | 24.43 / **25.33** | 1093.66 / 3502.47* |

| Model | RKLLM prefill proxy (tok/s) | oNPU prefill proxy (tok/s) |
|---|---:|---:|
| TinyLLAMA 1.1B | **524.74** | 496.20 |

Six measured requests across two separately loaded processes, with three warmups per process, context 512 and unchanged adaptive governors. Process prefill medians: 531.52 and 472.07 tok/s. The recipe uses prepared QKV, shared CPU workers, token-major CPU attention output, eight-query attention tiles, zero-tail storage reuse and native transfer/cache optimizations. All 32 checked full-vocabulary teacher vectors remain bitwise equal to the prior CPU-attention recipe in both processes.

The first process exceeded the published prefill reference, but the repeat did not. The combined prefill median remains below RKLLM; a consistent prefill win is unachieved. Decode exceeds the published reference. Trial ranges overlap the prefill target. Independent RKLLM quality equivalence and API throughput remain pending. *The oNPU memory figure is median process lifetime peak RSS in MiB; RKLLM reports MB with different accounting, so it is not a directly comparable memory measurement. The GPU model stayed resident; both original sessions were restored with fresh replies after the TinyLLaMA development lease. The FP16 NPU-attention experiment failed its numerical gate and is not selected. [Raw trials, provenance and scope](docs/benchmark-tinyllama-adaptive-layout-v1.json).


### Latest Qwen3 result — fixed stock settings, October 29

| Qwen3 0.6B, 128 input / 64 output, context 512 | Published RKLLM | oNPU | oNPU gain |
|---|---:|---:|---:|
| TTFT (ms, lower is better) | 199.09 | **149.50** | 24.9% lower latency |
| Prefill proxy (tok/s) | 642.93 | **856.18** | **33.2%** |
| Decode (tok/s) | 32.91 | **38.58** | **17.2%** |

All 12 measured requests across four separately loaded processes beat both published speed targets. Prefill range: **825.32–862.76 tok/s**; decode range: **37.85–38.76 tok/s**. Each process had three warmups followed by three measured requests. Generated IDs and 32-target full-vocabulary teacher arrays match across all four blocks.

This is a repeatable **published-reference speed win for this workload**, conditional on supported stock CPU/NPU/DDR performance governors, NPU IRQs on CPU6 and CPU6 deep-idle disabled. It uses the existing numerical recipe, not the rejected score-vector kernel. The changes were authorized as temporary; these figures do not describe ordinary adaptive-governor serving. The four blocks have identical settings, so their inherited control/candidate report labels do not denote different treatments.

RKLLM states maximum CPU/NPU clocks; its table does not establish matching DDR/IRQ settings, checkpoint arithmetic or workload contents. Independent RKLLM quality equivalence, model-maximum context and a new API throughput run remain unqualified. Primary timing/numerical validation passed; ancillary CPU-source-export bookkeeping did not, and no new 1,024-target corpus run is claimed. Restoration receipts are recorded in the [complete result record](docs/benchmark-qwen3-stock-tuning-v1.json).

[Official reference](https://github.com/airockchip/rknn-llm/blob/main/benchmark.md), rechecked October 29 · [TinyLLAMA next-step plan](docs/tinyllama-prefill-plan.md).


### Latest Qwen3 prefill check — October 29, score-vector experiment

| Model / current backend | RKLLM prefill proxy (tok/s) | oNPU prefill proxy (tok/s) |
|---|---:|---:|
| Qwen3 0.6B, existing recipe remeasurement | 642.93 | **667.79** |
| Qwen3 0.6B, rejected vector-score candidate | 642.93 | **655.35** |

Six measured 128-input/64-output requests per arm, context 512, balanced control/candidate/candidate/control process order. Bold denotes only the higher measured median against the published reference. The candidate loses to the existing recipe, so it is not promoted. Individual trials cross the reference threshold; this is **not a consistent or matched quality-qualified RKLLM win**. The 1,024-target worker failed before loading due to a missing staged helper import; completed timing/short-teacher checks remain separate valid evidence. Prior 642.22 tok/s results below remain their original cohort, not overwritten. [Raw trial summary](docs/benchmark-qwen3-score-vector-v1.json).

TinyLLAMA next: [prefill plan](docs/tinyllama-prefill-plan.md), starting from the newer focused 358.06 tok/s recipe rather than the older 235.05 sweep.


Updated: 2026-10-29 (Asia/Shanghai). Platform: Orange Pi 5, RK3588S, 16 GB RAM.

Reference: [Rockchip rknn-llm benchmark.md](https://github.com/airockchip/rknn-llm/blob/main/benchmark.md).
The reference table uses maximum CPU/NPU frequencies and W8A8 exports made with `optimization_level=0`.
The allocated context is not stated in the upstream table. Local pilots use context 512 and existing host clock policies.

Performance cells below show **RKLLM / oNPU**. **Bold identifies the better reported number for the same model**,
not a certified win under matched conditions. A dash means a matching local measurement is unavailable.
The main table records GPU-first OpenCL baselines. Dtype cells show reference / local precision;
FP16 GPU operands currently come from Q8_0 GGUF checkpoints. Experimental CPU+NPU results are listed separately.
No row is currently qualified as faster in both prefill and decode at comparable output quality.
The 21 RK3588 baseline rows remain FP16 GPU measurements. New CPU+NPU INT8 measurements are recorded separately in the W8A8 sweep section below.

Qwen3-0.6B now has a separate CPU+NPU fast-profile result: the 64-token backend candidate reports 38.39 decode tok/s versus the published RKLLM 32.91. The API profile's prefill-proxy median is 650.49 versus 642.93 tok/s, but its 627.42–711.39 range crosses the reference and it stops at 59 of 64 requested tokens. This is a promising phase-specific result, not a consistent matched-quality speed win. [Measurements and API evidence](docs/benchmark-qwen3-cpu-token-inputs-v1.json) · [API qualification](docs/benchmark-qwen3-api-fast-prefill-v1.json).

Indexed sweep checked on October 28: [CPU+NPU candidate timings](#onpu-w8a8-sweep-cpunpu-candidates)
cover all 21 reference models plus Spark-X2.6, with 204 valid timing variants.
The latest [Qwen2 four-row prefill comparison](#qwen205b-four-row-swiglu-prefill-v1)
records 24 matched sequences and four bitwise-equal teacher arrays; its
prefill NPU/native-replay qualification passed. Quality and the all-model speed
goal remain unqualified. [Full verification](docs/benchmark-qwen2-row-batch-models-verification-v1.json).

Current preferred validated MiniCPM3 result: **15.72 prefill proxy tok/s and 4.61 decode tok/s**.
The CPU latent-projection candidate preserves all 24 generated sequences and
all four sets of 32 full-vocabulary teacher vectors exactly. Comparable RKLLM
quality remains unqualified. [Results and verification](docs/benchmark-cpu-mla-projections-models-verification-v1.json).

DeepSeekOCR grouped CPU experts passed the exact-bit and local numerical gates. The candidate becomes the preferred timing variant. This is text-only decoder inference; RKLLM and held-out quality remain unqualified. [Verification](docs/benchmark-deepseek-cpu-experts-verification-v1.json).

## Qwen3-0.6B prefill follow-up — October 29

The fast recipe is now selected by the oNPU worker for the verified F16 checkpoint with **Rockchip NPU + CPU**, context **512**, and prefill **Auto/On**. It includes prepared NPU attention, shared CPU workers, packing/view/copy optimizations and ready CPU token inputs. Other checkpoint/context profiles retain their existing behavior.

| Measurement | Input tokens | Actual output tokens | Median TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|---:|---:|
| Published RKLLM W8A8 | 128 | 64 | 199.09 | 642.93 | 32.91 |
| Matched backend control | 128 | 64 | 204.24 | 626.72 | 38.27 |
| Backend with ready CPU token inputs | 128 | 64 | 199.31 | 642.22 | **38.39** |
| oNPU API fast profile | 128 | 59 (64-token budget) | **196.77** | **650.49** | 37.36 |

The API median is 1.18% above the published prefill-proxy target, but its five measured requests range from 627.42 to 711.39 tok/s. **A consistent RKLLM win is not established.** The API measures first emitted text with a different chat prompt; the raw backend measures first generated token. Its naturally stopped 59-token decode rate is not a matched 64-output comparison. Bold marks better reported values, not a matched-engine certification.

The backend candidate preserves all 1,024 held-out full-vocabulary logit vectors bitwise. The app passes uncached generation, a one-token cached-prefix follow-up, streaming, the 448-token prompt + 64-token context boundary, cancellation and recovery. Both original models were restored and answered fresh requests. The one-token JIT input guard was added after the backend batch and is covered by CPU regression and the API test; source cohorts are recorded separately.

[Backend measurements](docs/benchmark-qwen3-cpu-token-inputs-v1.json) · [API qualification and source provenance](docs/benchmark-qwen3-api-fast-prefill-v1.json) · [Earlier transfer optimization](docs/benchmark-qwen3-batch-borrow-v1.json).

## RK3588

This is the original FP16 baseline, retained for comparison. Updated INT8 candidate and API measurements appear in their source-specific sections and summary tables.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :---------- | :--------: | :---: | :----: | :--------: | :------: | :------: | :--------: |
| Qwen2 | 0.5B | w8a8 / FP16 | 128 | 64 | **145.90** / 1280.52 | **41.58** / 10.21 | 669.56 / 2753.29* |
| MiniCPM4 | 0.5B | w8a8 / FP16 | 128 | 64 | **135.29** / 1262.78 | **45.34** / 8.34 | 534.82 / 2554.70* |
| Qwen3 | 0.6B | w8a8 / FP16 | 128 | 64 | **199.09** / 1406.79 | **32.91** / 7.96 | 791.11 / 3568.17* |
| TinyLLAMA | 1.1B | w8a8 / FP16 | 128 | 64 | **243.93** / 2736.21 | **24.43** / 5.87 | 1093.66 / 5798.29* |
| Qwen2.5 | 1.5B | w8a8 / FP16 | 128 | 64 | **378.31** / 4027.07 | **16.69** / 4.71 | 1689.21 / 8713.62* |
| RWKV7 | 1.5B | w8a8 / FP16 | 128 | 64 | **634.34** / 160077.04 | **13.82** / 0.80 | 1486.19 / 6501.57* |
| InternLM2 | 1.8B | w8a8 / FP16 | 128 | 64 | **380.14** / 4176.50 | **15.45** / 4.04 | 1775.56 / 9340.63* |
| Gemma2 | 2B | w8a8 / FP16 | 128 | 64 | **598.41** / 5833.00 | **10.37** / 3.19 | 2779.22 / 10090.47* |
| Gemma3n | 2B | w8a8 / FP16 | 128 | 64 | **1124.51** / 71678.78 | **9.91** / 2.22 | 2702.59 / 12978.16* |
| TeleChat2 | 3B | w8a8 / FP16 | 128 | 64 | **618.48** / 6211.90 | **10.18** / 3.00 | 2788.39 / 13416.96* |
| Phi3 | 3.8B | w8a8 / FP16 | 128 | 64 | **1017.28** / 161489.96 | **7.45** / 2.15 | 3758.34 / 12159.94* |
| MiniCPM3 | 4B | w8a8 / FP16 | 128 | 64 | **1408.49** / 388796.27 | **5.94** / 0.19 | 4384.02 / 12899.05* |
| ChatGLM3 | 6B | w8a8 / FP16 | 128 | 64 | **1352.94** / 300759.88 | **4.98** / 1.51 | 5985.99 / 12611.86* |
| Qwen3-VL | 2B | w8a8 / FP16 | 128 | 64 | **383.62** / 3945.27 | **14.98** / 3.77 | 1868.98 / 7008.97* |
| DeepSeekOCR | 3B(A570M) | w8a8 / FP16 | 128 | 64 | **701.21** / 28090.65 | **31.60** / 3.94 | 3066.66 / 10203.73* |
| Qwen3.5 | 0.8B | w8a8 / FP16 | 128 | 64 | **587.74** / 2735.69 | **27.05** / 4.54 | 1039.66 / 2466.36* |
| Qwen3.5 | 2B | w8a8 / FP16 | 128 | 64 | **776.95** / 7096.23 | **13.59** / 2.40 | 2121.91 / 5208.04* |
| Qwen3.5 | 4B | w8a8 / FP16 | 128 | 64 | **2068.88** / 23436.57 | **6.22** / 0.60 | 4575.78 / 9830.33* |
| Gemma4 | E2B | w8a8 / FP16 | 128 | 64 | **599.06** / 63315.40 | **11.12** / 2.88 | 2498.70 / 12862.52* |
| LFM2.5-VL | 450M | w8a8 / FP16 | 128 | 64 | **102.74** / 14427.52 | **62.16** / 7.18 | 436.94 / 1743.02* |
| Spark-X2.5 | 1.7B | w8a8 / FP16 | 128 | 64 | **386.23** / 4075.64 | **15.61** / 3.91 | 1830.32 / 7123.13* |

\* Local memory is the worker's lifetime peak RSS in MiB, including loading and compilation.
The reference does not specify an equivalent RSS measurement; memory numbers are recorded without declaring a memory winner.
Local timings exclude loading and warmup. Checkpoint and result hashes, device options and allocated contexts are in
[the measured baseline record](docs/benchmark-results.json). Downloads may overlap these initial baselines;
exclusive paired measurements are required for final speed qualification.

All 21 main-table models now have complete measured baselines, plus Spark-X2.6. Each uses three full warmups and three measured 128-input/64-output runs. Full-model output quality and matched RKLLM performance remain unqualified.
The Qwen3.5 rows use `--gpu-recurrent-scan`, actual 128-token prefill chunks and row-major recurrent projections without packed copies.
TTFT is 2.74, 7.10 and 23.44 seconds for 0.8B, 2B and 4B, down from 41.22, 101.53 and 480.83 seconds.
The worker enables this path for the exact checked checkpoint hashes at context 512 or below, with realized weights and GPU-only inference.
The generic RAM admission estimate can still reject larger models before worker startup; that estimate has not been requalified here.
The RWKV7 FP16 GPU baseline uses one-token generic recurrent execution: its measured TTFT is 160.08 seconds (0.80 prefill proxy tok/s), and decode is 0.80 tok/s. Its full-model output quality is not qualified.
Qwen3-VL-2B measures its language decoder with text input only; image encoder/connector performance is not included.
DeepSeekOCR also measures text-only language decoding; its image encoder and connector are excluded.

<!-- onpu-w8a8-sweep:start -->
## oNPU W8A8 sweep: CPU+NPU candidates

These are actual CPU+NPU INT8 projection runs, shown as **published RKLLM / oNPU**.
Candidate timings now cover all 21 main models plus Spark-X2.6; quality and speed qualification remain open. A dash is pending or failed, never an inferred result.
Backend rows use three full warmups and three measured 128-input/64-output requests at context 512, stable measured IDs and positive NPU submissions in both phases. The newer Qwen API rows use three warmups, ten measured requests and18functional checks; their separate backend controls supply full-logit/ID regression evidence. **Bold marks only the better reported number.**
Whole-model INT8 coverage and comparable output quality remain unqualified; no row is a certified RKLLM win.

A subsequent storage-view lifetime correction changes the current runtime. The
recorded timings below remain tied to their captured source cohorts; numerical
and performance requalification after that correction is pending. The fix
passes 144 tests, with 11 skips, plus mypy and Ruff.
[Regression, source and restoration evidence](docs/benchmark-memory-view-cpu-verification-v1.json).

An earlier unmodified Qwen3.5-4B load failed the 2 GiB reserve check before timing, and a later partial probe report failed finalization without timing. The corrected production-port API now has a current 4B result, with 2.35169 GiB minimum available memory; the Oct 31 row is retained as historical. [Current production report](docs/benchmark-qwen-production-api-20261101.json) · [Prior attempt status](docs/benchmark-qwen-current-api-20261101.json).

A controlled Qwen3.5-4B follow-up captured an errno-14 failure for a 20 MiB
INT8 projection buffer (8,192×2,560) while more than 5 GiB remained available.
The running kernel explicitly reported an IOVA allocation failure. The tracked
DMA ranges span almost 4 GiB; intervals between tracked buffers are not proven
free. This is allocation evidence with deferred weight realization, not a new
successful timing row or a cause claim for every failed model. Both original
models were restored and answered fresh requests.
[Controlled allocation and kernel-log evidence](docs/benchmark-w8a8-allocation-context-v3.json).

An October 26 follow-up now completes Qwen3.5-4B with two memory domains and
deferred CPU weight realization. Three full warmups and three measured requests
record **32.20 prefill proxy tok/s** and **4.84 decode tok/s**, below the recorded
RKLLM reference of 61.87 and 6.22. Both phases execute NPU work in the second
domain and use native replay; all six generated ID sequences match each other.
This adds one timing candidate; output quality, full learned-matrix coverage,
and API support for the opt-in configuration remain unqualified.
[Measured run](docs/benchmark-npu-domains-qwen35-4b-v3.json) ·
[Capacity, hardware, cleanup and serving-restoration evidence](docs/benchmark-npu-domains-verification-v1.json).

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :---------- | :--------: | :---: | :----: | :--------: | :------: | :------: | :--------: |
| Qwen2 | 0.5B | w8a8 / INT8† | 128 | 64 | 145.90 / **141.62** | 41.58 / **48.78** | 669.56 / — |
| MiniCPM4 | 0.5B | w8a8 / INT8† | 128 | 64 | 135.29 / **130.07** | 45.34 / **57.56** | 534.82 / — |
| Qwen3 | 0.6B | w8a8 / INT8† | 128 | 64 | 199.09 / **184.83** | 32.91 / **40.48** | 791.11 / — |
| TinyLLAMA | 1.1B | w8a8 / INT8† | 128 | 64 | 243.93 / **235.18** | 24.43 / **27.04** | 1093.66 / — |
| Qwen2.5 | 1.5B | w8a8 / INT8† | 128 | 64 | 378.31 / **355.97** | 16.69 / **17.42** | 1689.21 / — |
| RWKV7 | 1.5B | w8a8 / INT8† | 128 | 64 | 634.34 / **563.90** | 13.82 / **15.12** | 1486.19 / — |
| InternLM2 | 1.8B | w8a8 / INT8† | 128 | 64 | 380.14 / **339.19** | 15.45 / **16.16** | 1775.56 / — |
| Gemma2 | 2B | w8a8 / INT8† | 128 | 64 | 598.41 / **543.21** | 10.37 / **10.68** | 2779.22 / — |
| Gemma3n | 2B | w8a8 / INT8† | 128 | 64 | 1124.51 / **1091.49** | **9.91** / 8.57 | 2702.59 / 5957.46* |
| TeleChat2 | 3B | w8a8 / INT8† | 128 | 64 | **618.48** / 696.42 | **10.18** / 9.81 | 2788.39 / 11106.87* |
| Phi3 | 3.8B | w8a8 / calibrated INT8† | 128 | 64 | 1017.28 / **748.45** | 7.45 / **7.68** | 3758.34 / — |
| MiniCPM3 | 4B | w8a8 / INT8† | 128 | 64 | **1408.49** / 3503.60 | **5.94** / 5.42 | 4384.02 / — |
| ChatGLM3 | 6B | w8a8 / INT8† | 128 | 64 | **1352.94** / 2298.50 | **4.98** / 4.32 | 5985.99 / 12262.25* |
| Qwen3-VL | 2B | w8a8 / INT8† | 128 | 64 | 383.62 / **361.86** | 14.98 / **16.08** | 1868.98 / — |
| DeepSeekOCR | 3B(A570M) | w8a8 / INT8† | 128 | 64 | **701.21** / 1345.75 | **31.60** / 23.29 | 3066.66 / 8856.39* |
| Qwen3.5 | 0.8B | w8a8 / INT8† | 128 | 64 | 587.74 / **427.96** | 27.05 / **30.94** | 1039.66 / — |
| Qwen3.5 | 2B | w8a8 / INT8† | 128 | 64 | 776.95 / **544.88** | 13.59 / **14.39** | 2121.91 / — |
| Qwen3.5 | 4B | w8a8 / INT8† | 128 | 64 | 2068.88 / **1689.74** | 6.22 / **6.29** | 4575.78 / — |
| Gemma4 | E2B | w8a8 / INT8† | 128 | 64 | **599.06** / 873.51 | **11.12** / 9.58 | 2498.70 / 5589.87* |
| LFM2.5-VL | 450M | W8A8 / INT8† | 128 | 64 | **102.74** / 105.85 | 62.16 / **69.68** | 436.94 / — |
| Spark-X2.5 | 1.7B | w8a8 / INT8† | 128 | 64 | 386.23 / **351.24** | 15.61 / **15.81** | 1830.32 / 5808.43* |

Additional candidate with no RKLLM reference row:

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :---------- | :--------: | :---: | :----: | :--------: | :------: | :------: | :--------: |
| Spark-X2.6 | 4B | — / INT8† | 128 | 64 | — / 1506.13 | — / 6.14 | — / 9341.85* |
Spark-X2.6 now has a measured INT8 candidate; no RKLLM reference row is available.

The latest gated-attention follow-up improves Qwen3.5-4B from 32.20 to
**41.74 prefill proxy tok/s**, and from 4.84 to **5.23 decode tok/s**.
Spark-X2.5 improves from 53.17 to **159.37 prefill proxy tok/s**, and from 9.10
to **13.10 decode tok/s**. The CPU kernel now handles output/head gates without
bypassing them. Spark's 512-token window covers its full allocated 512-token
context, so all 28 attention blocks use the same causal kernel. Smaller windows
retain their fallback. Both candidates remain below the recorded RKLLM rates.
All six requests per model have stable outputs within that candidate, but the
outputs differ from the previous oNPU path; comparable quality remains pending.
[Timing, profile, failed-attempt and restoration evidence](docs/benchmark-gated-attention-verification-v1.json).
The latest raw runs sample big cores at 1.8 GHz, NPU at 1 GHz and the memory
controller at 2.112 GHz. A post-run policy snapshot shows big-core minimum and
maximum limits pinned to 1.8 GHz. The reference uses maximum clock settings;
these local settings were not changed.

A later three-domain/deferred-loading sweep adds valid timings for Gemma2,
TeleChat2, Phi3, MiniCPM3, Gemma3n and Gemma4, plus the additional Spark-X2.6.
Every successful row has three full warmups and three measured requests with
stable measured 64-token outputs, native replay and positive NPU work in both
phases. Three domains were configured; actual use was one or two. These are
CPU/NPU candidates, which can be slower than the separate GPU baseline.
That initial ChatGLM3 attempt hit the 2 GiB RAM reserve before timing; the
private file-backed follow-up below supersedes it and preserves the failure. All attempts finished and both original serving
sessions were restored and answered fresh requests.
[Raw runs, validators, memory failure and restoration proof](docs/benchmark-w8a8-missing-domains-verification-v1.json).

The final ChatGLM3-6B gap is now measured using private file-backed packed CPU
weights: **55.69 prefill proxy tok/s** and **4.32 decode tok/s**, below the
recorded RKLLM reference of 94.61 and 4.98. All six requests have identical
64-token outputs. Observed minimum available RAM was about 5.0 GiB; the earlier
loader stopped at its 2 GiB reserve. File-backed pages remain resident as used,
and RSS is not exclusive physical memory. This completes timing coverage, not
whole-model INT8 coverage, comparable quality, API qualification or speed wins.
[Raw run](docs/benchmark-chatglm-mapped-weights-v1.json) ·
[Loader tests, source cohorts, memory and restoration evidence](docs/benchmark-chatglm-mapped-verification-v1.json).

**Recorded main-table models: 21/21.** The earlier sweep rows above and prefill summary below retain their dated cohorts; the latest selected table at the top and the result index supersede them. Qwen2 and Qwen3.5 4B now use the current batched-pack/safe-head production source manifest; other Qwen rows retain their dated measured source hashes. Earlier baselines remain in history. MiniCPM4 retains its measured R300/A13 API cohort; earlier MiniCPM4 cohorts remain in history. Other CPU+NPU candidate rows retain their dated source cohorts. Broader independent-quality, model-maximum-context and all-model requalification remains pending.

† INT8 projections use dynamic per-token activation and per-channel weight scales, INT32 accumulation and FP32 host helpers. VLM decoder timings exclude image processing. Local memory, where present, is lifetime peak RSS in MiB and is not directly comparable with the reference memory metric.

Prefill proxies are `128000 / TTFT(ms)` and include first-token work.

| Model | Model Size | Prefill proxy(tok/s), RKLLM / oNPU INT8 |
| :--- | :---: | ---: |
| Qwen2 | 0.5B | 877.31 / **903.82** |
| MiniCPM4 | 0.5B | 946.12 / **984.11** |
| Qwen3 | 0.6B | 642.93 / **692.53** |
| TinyLLAMA | 1.1B | 524.74 / **544.27** |
| Qwen2.5 | 1.5B | 338.35 / **359.58** |
| RWKV7 | 1.5B | 201.78 / **226.99** |
| InternLM2 | 1.8B | 336.72 / **377.37** |
| Gemma2 | 2B | 213.90 / **235.64** |
| Gemma3n | 2B | 113.83 / **117.27** |
| TeleChat2 | 3B | **206.96** / 183.80 |
| Phi3 | 3.8B | 125.83 / **171.02** |
| MiniCPM3 | 4B | **90.88** / 36.53 |
| ChatGLM3 | 6B | **94.61** / 55.69 |
| Qwen3-VL | 2B | 333.66 / **353.73** |
| DeepSeekOCR | 3B(A570M) | **182.54** / 95.11 |
| Qwen3.5 | 0.8B | 217.78 / **299.09** |
| Qwen3.5 | 2B | 164.75 / **234.91** |
| Qwen3.5 | 4B | 61.87 / **75.75** |
| Gemma4 | E2B | **213.67** / 146.53 |
| LFM2.5-VL | 450M | **1245.86** / 1209.23 |
| Spark-X2.5 | 1.7B | 331.41 / **364.43** |
| Spark-X2.6 | 4B | — / 84.99 |

Pending timing rows: none. Candidate timing coverage is complete; comparable quality and qualified RKLLM wins remain open.
[Per-model runs, variants, ranges, failures and hashes](docs/benchmark-w8a8-results.json).
Vision/connector performance is excluded for text-only VLM decoder cases.

The historical October 26 CPU recurrent-scan follow-up recorded the Qwen3.5 timing variants to Qwen3.5/0.8B: 145.12 prefill proxy tok/s and 21.02 decode tok/s, Qwen3.5/2B: 114.04 prefill proxy tok/s and 11.13 decode tok/s, Qwen3.5/4B: 47.80 prefill proxy tok/s and 5.29 decode tok/s. Each uses the 128/64/512 protocol with three warmups and three measured requests. These candidates also include mapped CPU loading and current CPU attention placement; earlier-run differences do not isolate recurrent-scan unrolling. Output quality and full-model W8A8 coverage remain pending. [Run reports and restoration verification](docs/benchmark-cpu-gdn-models-v1-verification.json).

A diagnostic-only CPU-attention profile measured Gemma4/E2B at 6.46s TTFT without the hook and 4.11s with 35 CPU attention blocks; the attention pilot decoded at 0.36 tok/s. Gemma3n/2B used 30 CPU attention blocks and measured 9.83s TTFT and 0.33 tok/s decode. Each report contains only 8 generated tokens. Both attention candidates were below the 1.5 tok/s gate and honestly skipped the 64-token full sweep; these are not timing candidates. The native profile and selected generated C show whole-weight Q8 unpacking dominates CPU decode time. [Raw diagnostic profiles and source verification](docs/benchmark-gemma-attention-profile-verification-v1.json).

Gemma CPU attention v3 added full W8A8 timing candidates only for rows that completed 64 outputs and passed the candidate gate. Accepted: Gemma4/E2B TTFT 1.43s, prefill proxy 89.59 tok/s, decode 9.03 tok/s, Gemma3n/2B TTFT 6.93s, prefill proxy 18.47 tok/s, decode 6.20 tok/s. The 8-token stock/control and pilot profiles are diagnostics; the V2 token-changing run is rejected. Output quality and full-model coverage remain unqualified. [Run, pilot, rejection and pruning evidence](docs/benchmark-gemma-pruned-verification-v3.json).

Gemma host-kernel v4 reports are accepted only for candidates that completed 64 output tokens under the full 128/64/512 protocol. Accepted: Gemma4/E2B TTFT 0.87s, prefill proxy 146.95 tok/s, decode 9.05 tok/s, Gemma3n/2B TTFT 1.10s, prefill proxy 116.56 tok/s, decode 8.26 tok/s. The CPU GELU hook emitted one kernel per FFN block during 128-token prefill and none during decode. The CBUF command-buffer measurements are primitive-only and are not model speedups. Model output quality and full learned-matrix coverage remain unqualified; no general RKLLM win is claimed. [Full reports, stock-8 gate profiles, CBUF shapes and CPU evidence](docs/benchmark-gemma-host-kernels-verification-v4.json).
<!-- onpu-w8a8-sweep:end -->

Gemma decode v5 completed both full 128/64/512 candidates with three warmups and three measured requests: Gemma4/E2B: 146.53 prefill proxy tok/s, 9.58 decode tok/s; Gemma3n/2B: 117.27 prefill proxy tok/s, 8.57 decode tok/s. All twelve 64-token sequences match v4. Each phase uses the vector CPU softcap; the narrow K=4096 NPU decode case also passed signed-integer native replay regression. Historical comparisons do not isolate the two changes or clock drift. Comparable output quality remains unqualified. [Full reports and restoration verification](docs/benchmark-gemma-decode-verification-v5.json).

The SDK-derived INT8 prefill layout was also measured as a complete projection pipeline, including CPU quantization, transfers, NPU execution and FP32 output conversion. All 126 outputs across nine cases matched the independent reference bit for bit. One original shape improved by 6.9%; two were near parity, and six expanded widths were slower in every paired block. The option remains off by default and these operator measurements change no model timing row. [Full pipeline results and restoration evidence](../tinygrad/extra/rockchip/int8_sdk_prefill.md).

The SDK pipeline v2 repeat adds four-row CPU conversion and preserves 140 bitwise outputs across ten projection cases. Its 64/3072/2048 case is 9.7% faster than the current control; expanded widths and a two-call row split still lose overall. Broader dispatch remains disabled, and no model timing row changes. [V2 samples and profiles](../tinygrad/extra/rockchip/int8_sdk_prefill_v2_results.json).

Gemma2 host-v1 completes the full 128/64/512 comparison: current control 42.34/7.27 prefill-proxy/decode tok/s; capped CPU attention, vector GELU and final-logit softcap candidate 138.74/9.24. Both use three full warmups and three measured requests. Candidate sequences are stable across all six requests but first differ from control at output token 14 (29 of 64 positions differ). Comparable quality remains unqualified. CPU/DMC clocks vary and later candidate NPU samples end at 800 MHz versus 1 GHz for control; no fixed-clock win is claimed. Actual counts are 26 CPU attention calls per phase, 26 GELU calls in prefill and one final softcap per phase. Both normal workers were restored and answered fresh requests. [Full reports and evidence](docs/benchmark-gemma2-host-verification-v1.json).

Gemma2 fixed-prefix quality diagnostic: the throughput benchmark first emits EOS at output 8, before the free-sequence divergence at output 14. Under identical teacher-forced prefixes, the control reproduces all 64 benchmark predictions and the candidate reproduces the first divergence. On 128 held-out natural-text targets across 16 prefixes, sampled perplexity is 28.64 for control and 27.67 for candidate (ratio 0.96620), passing the declared local 1.02 regression limit. Distributions still differ: natural-target argmax agreement is 90.6%, mean probability total variation 0.09149 and maximum logit difference 6.0789. This is a local host-kernel regression check against existing INT8, not FP16 or RKLLM quality parity. A separate direct-logit profile attributes 31.9% of native prefill time and 89.7% of native decode time to NPU matmuls. Timing cells remain unchanged. [Raw-backed quality and profile evidence](docs/benchmark-gemma2-host-quality-v1.json).

Gemma2 natural-depth v1 removes zero padding from 2304 to 2560 input channels. Full 128/64/512 runs measure 140.29/9.79 prefill-proxy/decode tok/s versus 136.94/9.30 for the identically configured padded control. All twelve 64-token sequences match the prior host candidate. Packed weights fall from 2,829,582,336 to 2,614,099,968 bytes (205.5 MiB saved). Independent integer/FP32 checks and vocabulary-tail/partial-row native replay passed. Quality qualification against RKLLM and all-options API qualification remain open; clocks vary. [Full reports and restoration evidence](docs/benchmark-gemma2-natural-verification-v1.json).

Depth 2304 is now enabled by default after the natural-depth qualification above. The measured explicit value 1 and new unset default select the same branch; `ONPU_INT8_NATURAL2304=0` retains the padded control. The proof records the default-only source change and post-promotion CPU/static checks. [Implementation notes](../tinygrad/extra/rockchip/int8_natural2304.md).

Gemma2 fused-GELU v1 combines raw INT8 projection scaling, GELU and independent down-projection-group quantization. Full 128/64/512 runs measure 183.86/9.93 prefill-proxy/decode tok/s versus 140.37/9.93 for the current unfused control. All twelve 64-token sequences match the prior candidate; the native graph executes 26 fused pack kernels during prefill and none during decode. The option remains off by default pending API qualification. RKLLM quality and fixed-clock qualification remain open; timing cells are candidates only. [Full reports, exact payload/native checks and restoration](docs/benchmark-gemma2-gelu-verification-v1.json).

Gemma2 static-layout follow-up resolves raw GELU fragment locations before the channel loops. Complete pack timings improve 6.8% at the full Gemma2 shape with identical payload and scale bits. Full requests measure 179.38/9.93 prefill-proxy/decode tok/s versus 169.93/9.86 for this run's control; all twelve output sequences match the previous candidate. The table now records this latest candidate. Earlier 183.86 tok/s measurements are retained above; adaptive clocks and process state vary, so those rates are not adjusted by the new ratio. The static layout defaults to the measured option within the optional fused-GELU path. RKLLM quality, fixed-clock performance and full serving API qualification remain open. Both original sessions were restored and answered fresh requests. [Full reports, compiled-kernel selection and checks](docs/benchmark-gemma2-gelu-static-verification-v1.json).

RWKV7 native CPU scan v1 permits actual 128-token prefill chunks while preserving FP32 recurrent state. Full requests measure 67.20/12.73 prefill-proxy/decode tok/s versus 9.12/10.25 for the current one-token control. Prompt NPU submissions fall from 46,208 to 409; the candidate executes 24 native scan kernels in each captured phase. Each variant is stable across all six runs, but two output positions differ between them (outputs 23 and 57, token 629 becomes 630). The 20-test CPU suite includes independent matrix equations, complete small-model PyTorch references, cache/reset/generation and pooled state checks. Held-out quality, full learned-matrix coverage, model-maximum context and serving API remain unqualified; adaptive clocks vary. Both normal sessions were restored and answered fresh requests. [Raw reports, checks, differences and restoration](docs/benchmark-rwkv7-scan-verification-v1.json).

RWKV7 native-scan quality follow-up **fails the predeclared local 2% regression limit**: sampled perplexity on 128 held-out targets rises from 8.8876 to 9.1603 (ratio 1.03069, +3.07%). Natural-target argmax agreement is 93.75%, mean probability total variation 0.05772 and maximum absolute logit difference 4.58. The faster row remains an experimental timing candidate, not a quality-qualified result. The direct native decode recurrence matches the existing tinygrad FP32 recurrence bit for bit in a separate trained-geometry primitive check; batching and the surrounding model pipeline need further isolation. Profiling attributes only 12.5% of candidate prefill time to NPU calls; the CPU scan takes 416.5 ms and three large CPU kernels take 338.3, 288.0 and 165.0 ms. NPU calls account for 72.5% of native decode time. These component profiles do not change timing cells. Both normal sessions were restored and answered fresh requests. [Raw-vector comparison, failed gate and profiles](docs/benchmark-rwkv7-scan-quality-v1.json).

RWKV7 single-token isolation retains the native scan while disabling prefix batching. All 192 native logit-vector hashes match the batched native run exactly; the 3.07% local regression persists, so batching alone is not its cause. Generated generic recurrence code shows a different FP32 order for normalized-key projection. An ordered-normalization fix now passes the focused bitwise test, but full-model quality and timing are pending. The earlier quality-failing cohort is retained as historical evidence; the corrected follow-up now supplies the measured row. [Isolation, source identities and restored serving](docs/benchmark-rwkv7-single-quality-v1.json).

RWKV7 ordered-normalization and small-depth v2 supersede the earlier experimental row. Preserving the generic fused FP32 normalized-key reduction order restores exact agreement on all 192 fixed-prefix full logit vectors, including 128 held-out targets: sampled perplexity is 8.8876 on both paths, ratio 1.00000. This passes the unchanged local regression gate against existing INT8, rather than qualifying FP16 or RKLLM output quality. Matched corrected-scan timing control/candidate measure 66.89/66.75 prefill proxy tok/s and 12.65/13.10 decode tok/s. All twelve 64-token timing sequences match. Opt-in physical depths 64/128/256 reduce packed weights by 68.125 MiB; the planner default remains off. The candidate still trails RKLLM 201.78/13.82 tok/s. Both original workers were restored and answered fresh requests; the GPU worker stayed loaded. [Full reports, exact local quality and restoration](docs/benchmark-rwkv7-small-depth-verification-v2.json).

RWKV7 decode-worker follow-up keeps CPU workers awake between single-row scan calls and parks them at the end of each inference call. Matched control/candidate measure 13.05/14.51 decode tok/s and 65.77/65.20 prefill proxy tok/s. The captured scan sources confirm parked prefill in both variants, parked control decode and spinning candidate decode. All twelve 64-token timing sequences match. All 192 fixed-prefix logit dumps match each other and the prior local INT8 cohort byte for byte. The current decode rate exceeds the published RKLLM 13.82 tok/s; prefill remains below 201.78. This is a reported speed comparison with adaptive local clocks, rather than matched RKLLM output-quality or both-phase qualification. `ONPU_RWKV_DECODE_SPIN=1` remains opt-in/default-off. The earlier CPU-only proxy used substantially more CPU time for spinning workers; that is not a full-model power measurement. Both original serving sessions were restored and answered fresh requests; the GPU session stayed loaded. [Raw timings, callback sources, exact local quality and restoration](docs/benchmark-rwkv7-pool-spin-verification-v1.json).

A fresh API worker now selects the pinned RWKV7 INT8 recurrent configuration with 128-row prefill, smaller physical depths and spinning decode workers. Eighteen uncached greedy `/v1/chat/completions` requests (three warmups and three measured requests per workload) reproduce the independent backend reference, including usage, finish reason and NPU submission count. Each prompt has 128 tokens; replies stop naturally or reach their 64-token budget. The following API metrics use first visible text, so they remain separate from the canonical backend row.

| API workload | Prompt tokens | Completion tokens | Prefill proxy tok/s | Decode tok/s |
| :--- | ---: | ---: | ---: | ---: |
| counting_continuation | 128 | 39 | 65.06 | 14.44 |
| long_story | 128 | 64 | 65.94 | 14.30 |
| code | 128 | 64 | 65.23 | 14.03 |

This qualifies the checked local serving configuration at context 512, not maximum context or comparable RKLLM output quality. GPU-first defaults remain in place; both original serving sessions were restored and answered fresh requests. [HTTP responses, references, timings and restoration](docs/benchmark-rwkv7-api-verification-v1.json).

Component profiling identifies CPU work behind the two largest prefill gaps. NPU kernels account for 4.6% of MiniCPM3's recorded native prefill time and 0.3% of DeepSeekOCR's. MiniCPM3 spends 11.93 seconds in the generic per-head query projection, 10.23 seconds in latent QK dots, 4.03 seconds in value projection and 2.02 seconds in weighted-value reduction. Its query projection decodes Q8 weights inside dot products; static weight preparation and MLA attention kernels are direct experiment targets. DeepSeekOCR spends 19.63 seconds in expert gate/up matmuls and 13.17 seconds in expert down matmuls—98.8% of its recorded native prefill time. Those expert matmuls also account for 87.2% of native decode time. These are one-request diagnostic kernel timings after three full warmups, not new throughput rows or quality-qualified wins. The captured CPU sources and bindings support the attribution. Both normal serving models were restored and answered fresh requests. [Profiles, exact sources, output comparisons and restoration](docs/benchmark-mla-moe-profile-verification-v1.json).

MiniCPM3's opt-in CPU MLA table preparation measures 3.94/5.63 prefill proxy tok/s and 2.19/2.89 decode tok/s for matched control/candidate. Preparing 124 contiguous FP16 tables (155 MiB logical size) removes all 124 Q8-reading per-head projection programs in each captured phase; NPU packed weights stay identical. All twelve 64-token sequences match each other and the previous reference. CPU tests preserve decoded weight bits, projection outputs and small-model cached/reset/generation behavior. Full-model logits, held-out perplexity and comparable RKLLM quality remain unqualified. A stale packed-byte validation constant initially stopped the candidate; the unchanged control was independently revalidated against the current profile, and the candidate resumed under the same numerical sources in a separate lease. Original failed validation, corrected audit, raw timings, source evidence and both serving restorations are retained. [Matched results and correction](docs/benchmark-minicpm3-mla-weights-verification-v2.json).

MiniCPM3 CPU MLA attention v1 compares the matched weights-only control with an opt-in QK/PV candidate: 5.63/10.62 prefill proxy tok/s and 2.89/3.86 decode tok/s. Both variants prepare 124 CPU MLA FP16 tables and retain identical packed NPU weights; the candidate adds 62 QK and 62 PV CPU kernels in each phase while keeping generic softmax and the existing small/static fallback. All twelve generated 64-token sequences match across the pair, with CPU checks recorded separately. These are local regression checks, not model-logit, held-out, or RKLLM quality qualification. The candidate improves both measured phases against this control. The optional helper remains off by default. [Reports, CPU receipt and restored-serving evidence](docs/benchmark-minicpm3-mla-attention-verification-v1.json).

A fresh real RKLLM Qwen3-0.6B W8A8 GDB trace now covers the complete bounded 128-input/2-output pass: **2,657 submissions, 3,751 tasks and 367,308 register words**. Prefill contains 896 FP16-family matrix tasks and 896 DPU conversion tasks; decode contains 594 INT8-family matrix tasks and no FP16-family matrix tasks. The capture includes active per-core task ranges and matrix-address buffer bindings. This is register/scheduling evidence, with no debugger throughput or comparable-quality claim; existing model timing cells stay unchanged. Both original serving sessions were restored and answered fresh requests. [Full trace inventory and verification](docs/benchmark-rkllm-full-register-capture-v2.json).

### Grouped NPU MLA projections

The latest completed NPU experiment runs forty distinct head projections in one
submission across three cores. These are **CPU / grouped NPU milliseconds**;
lower is better. They include FP16 input conversion, layout, transfers, native
replay and output assembly, with immutable weights packed before measurement.

| Projection, all 40 heads | 1 row CPU / NPU (ms) | 17 rows CPU / NPU (ms) | 128 rows CPU / NPU (ms) |
|---|---:|---:|---:|
| Query latent, K64/N256 | 0.597 / **0.354** | 7.534 / **1.008** | 34.493 / **7.560** |
| Value, K256/N64 | 0.593 / **0.313** | 7.534 / **0.802** | 36.971 / **7.084** |

The grouped three-core path is 1.69–1.89× faster than CPU at one row and
4.56–5.22× at 128 rows. It wins all eight paired timing blocks for every tested
shape, and grouped outputs match separate NPU calls bit for bit. Clocks were
not fixed. These gains do not establish full-model throughput or RKLLM wins.
[Raw measurements](docs/benchmark-minicpm3-grouped-npu-operator-v1.json) ·
[Source, test and restoration verification](docs/benchmark-minicpm3-grouped-npu-operator-verification-v1.json).

The optional model hook now supports independent prefill/decode selection and
symbolic token counts. Its matched MiniCPM3 128-input/64-output/context-512 run
completed the control's three warmups and three measurements at 10.73 prefill
proxy tok/s and 4.03 decode tok/s. The following fixed-token logit diagnostic
failed with `cycle detected in assign graph`; the candidate was correctly not
run. A small NPU reproducer also fails for fixed-shape full-logit calls with a
fresh cache, while generation-matching symbolic token inputs pass. The trained
comparison still needs that diagnostic change and revalidation, so those control
timings do not replace the validated model row. The candidate combines INT8 dense projections
with FP16 MLA projections; comparable FP16/RKLLM output quality remains
unqualified. The model timing tables retain the completed CPU-MLA result above
until the grouped candidate completes inference and validation.

The v2 repeat fixes the diagnostic input form and validates the control's six
requests plus 32 fixed-token full-vocabulary logit vectors: **10.62 prefill proxy
tok/s and 3.98 decode tok/s**. The candidate prepares all 62 grouped FP16 hooks
but stops during its first warmup with `Rockchip matmul requires finite FP16
activations` in captured decode. No candidate timing request completes. A short
trained diagnostic subsequently found non-finite query output despite finite
inputs and a finite independent reference. Whole-buffer synchronization,
separate FP16 allocations and one-core execution did not resolve it; none is
accepted as a fix. The preferred timing cells remain unchanged.

The subsequent **grouped INT8 MLA v1** run completes three full warmups and
three measured requests per arm with the same 128-input/64-output/context-512
workload. Both variants retain CPU MLA attention and prepared FP16 source tables;
the candidate adds 62 grouped INT8 projection hooks, with 124 grouped programs
in each captured phase. CPU surrounding arithmetic remains FP32.

| MiniCPM3 variant | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) | Local numerical gate |
|---|---:|---:|---:|---|
| Matched CPU-MLA control | 12049.75 | 10.62 | 3.97 | Reference |
| Grouped INT8 candidate | 6450.59 | 19.84 | 4.81 | **Failed; rejected for promotion** |
| Published RKLLM reference | 1408.49 | 90.88 | 5.94 | Comparable quality unqualified |

The candidate is 1.87× faster in prefill and 1.21× faster in decode than this
control, but fails two unchanged local limits over 32 repeated-prompt teacher
targets: relative RMS logit error is **0.16412 versus a 0.01 limit**, and mean
probability total variation is **0.06455 versus a 0.02 limit**. The sampled
perplexity ratio is 0.96179 and passes its 1.02 limit; this does not override
the failed limits. Argmax agreement is 96.875%. This small diagnostic does not
qualify held-out, FP16 or RKLLM output quality. Candidate timing cells therefore
do not replace the preferred row. The INT8 hook remains opt-in. Both normal
serving models were restored with their options and answered fresh requests.
[Raw reports, unchanged thresholds and restored-serving evidence](docs/benchmark-minicpm3-mla-int8-verification-v1.json).

### Grouped INT8 residual v2

A matched 128-input/64-output/context-512 run completes three warmups and three
measured requests per arm. The candidate computes three scaled INT8 products,
`A0W0 + A1W0 + A0W1`, in one grouped submission per projection. Original source
tables remain FP16; CPU attention and surrounding FP32 arithmetic remain.

| MiniCPM3 variant | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| Matched CPU-MLA control | 12027.73 | 10.64 | 3.98 |
| Residual INT8 candidate | 7901.40 | 16.20 | 4.41 |
| Published RKLLM reference | 1408.49 | 90.88 | 5.94 |

The local numerical gate **fails**: relative RMS logit error is
0.159280 (limit 0.01), mean probability total variation is
0.063834 (limit 0.02), and sampled perplexity ratio is
1.028491 (limit 1.02). Argmax agreement is
93.750%. These 32 repeated-prompt teacher targets are a local
regression check, not held-out, FP16 or RKLLM quality qualification. The preferred timing row is retained.

Candidate packed NPU weights are 4,236,083,200 bytes: 3,992,289,280 dense INT8
bytes plus 243,793,920 bytes for grouped residual products. Another 9,523,200
bytes hold CPU dequantization scales; these are outside the NPU weight count.
The option remains experimental and opt-in. Before the trained runs, CPU
checks, NPU changed-input/native-replay tests and complete small-model generation
passed. All candidate timing requests used the original 10 GiB soft and 11 GiB
hard memory limits. During the later non-greedy quality diagnostic, repeated
soft-limit throttling delayed compilation; the soft limit was raised to 10.5 GiB
while the hard limit and global 2 GiB reserve stayed unchanged. Saved timing
trials and medians were verified unchanged. Both original serving models were
restored and answered fresh requests.
[Raw reports, quality vectors, gates and serving evidence](docs/benchmark-minicpm3-mla-int8-residual-verification-v2.json).

A subsequent bitwise-invariant trace of all 124 query/value projections at the
last fixed-teacher decode position finds exact agreement with the independent
scaled INT8 recipe, including independently reconstructed packed weights and
scales. The largest RMS difference from the original CPU projection on identical
inputs is 0.2254%. This single-position check does not establish prefill or
earlier-cache correctness and does not override the failed whole-model gates.
[Actual projection snapshots and independent analysis](docs/benchmark-minicpm3-projection-trace-verification-v1.json).

### Query-only NPU MLA v1

A matched 128-input/64-output/context-512 run completes three warmups and three
measured requests per arm. The candidate computes three scaled INT8 products,
`A0W0 + A1W0 + A0W1`, only for query projections. Value projections keep the
original CPU dot with FP16 source tables and FP32 arithmetic. CPU attention
and other surrounding arithmetic remain FP32.

| MiniCPM3 variant | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| Matched CPU-MLA control | 11918.53 | 10.74 | 4.03 |
| Query-only NPU candidate | 10082.89 | 12.69 | 4.27 |
| Published RKLLM reference | 1408.49 | 90.88 | 5.94 |

The local numerical gate **fails**: relative RMS logit error is
0.164209 (limit 0.01), mean probability total variation is
0.063534 (limit 0.02), and sampled perplexity ratio is
1.021769 (limit 1.02). Argmax agreement is
93.750%. These 32 repeated-prompt teacher targets are a local
regression check, not held-out, FP16 or RKLLM quality qualification. The preferred timing row is retained.

Candidate packed NPU weights are 4,114,186,240 bytes: 3,992,289,280 dense INT8
bytes plus 121,896,960 bytes for query residual products. Another 7,618,560
bytes hold CPU dequantization scales; these are outside the NPU weight count.
The option remains experimental and opt-in. Before the trained runs, CPU
checks, NPU changed-input/native-replay tests and complete small-model generation
passed. The run used 10 GiB soft/11 GiB hard limits and a 2 GiB board reserve. Both original serving models were restored and answered
fresh requests.
[Raw reports, quality vectors, gates and serving evidence](docs/benchmark-minicpm3-mla-query-only-verification-v1.json).

The historical residual raw reports have a stale FP16 suffix in their precision
description. Their `grouped_mla_precision=int8_residual`, integer ABI and checked
packed codes establish INT8 execution. New reports correct the suffix; prior
reports and their hashes are retained.

### CPU MLA causal work v1

A matched 128-input/64-output/context-512 run completes three warmups and three
measured requests per arm. Both arms use CPU MLA query/value projections,
prepared FP16 source tables, FP32 attention and generic softmax. The candidate
skips bounded masked QK outputs and zero-probability PV tails; unsafe inputs
retain the original full calculation. Single-row decode avoids the new scan.

| MiniCPM3 variant | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| Matched CPU-MLA control | 11971.85 | 10.69 | 4.01 |
| Causal-work candidate | 10960.11 | 11.68 | 4.01 |
| Published RKLLM reference | 1408.49 | 90.88 | 5.94 |

The local numerical gate **passes**: relative RMS logit error is
0.000000 (limit 0.01), mean probability total variation is
0.000000 (limit 0.02), and sampled perplexity ratio is
1.000000 (limit 1.02). Argmax agreement is
100.000%. These 32 repeated-prompt teacher targets are a local
regression check, not held-out, FP16 or RKLLM quality qualification. The preferred timing row is retained.

Both arms retain the same 3,992,289,280 packed NPU bytes for dense INT8
projections, 124 CPU FP16 projection tables and 62 QK/PV kernels per phase.
No grouped NPU MLA projection is enabled. Exact bitwise final-logit agreement
is **required and passed**, in addition to the original numerical limits.
The control sets `ONPU_MLA_CAUSAL_WORK=0`, the candidate sets it to `1`.
The run used 10 GiB soft/11 GiB hard limits and a 2 GiB board reserve. Both original serving models were restored and answered fresh
requests. These local checks do not qualify RKLLM or held-out output quality.
[Raw reports, quality vectors, gates and serving evidence](docs/benchmark-minicpm3-cpu-mla-causal-verification-v1.json).

### DeepSeekOCR grouped CPU experts v1

Both arms use identical dense INT8 NPU options, deferred CPU weight realization,
128 input/64 output tokens, context 512, three warmups and three measured requests.
The earlier published 3.43/3.15 tok/s candidate used realized weights.
This new matched pair defers weight realization in both arms for the packed-weight
memory experiment; its original-expert control must not be presented as the
earlier baseline. Saved source shows raw Q8 blocks decoded inside the deferred
control expert loops; the candidate prepares packed FP16 weights once. Its gains
therefore include preparation as well as grouped execution. Only the candidate
enables grouped CPU expert projections. It groups selected
rows by expert, reuses packed FP16 weights and computes independent output
channels with the original sequential FP32 feature accumulation. Routing,
activations, shared experts and the final top-k weighted sum stay in the model.

| DeepSeekOCR variant | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| Original CPU-expert control | 81829.83 | 1.56 | 1.47 |
| Grouped CPU-expert candidate | 1345.75 | 95.11 | 23.29 |
| Published RKLLM reference | 701.21 | 182.54 | 31.60 |

The local qualification **passes**: exact bitwise agreement of 32 fixed-teacher full-vocabulary
vectors is **passed**, relative logit RMS is 0.000000 (limit 0.01),
mean probability total variation is 0.000000 (limit 0.02),
and sampled perplexity ratio is 1.000000 (limit 1.02).
Targets repeat the prompt; this is local regression against existing INT8 inference,
not held-out, FP16 or RKLLM quality qualification. The candidate becomes the preferred timing variant.

The checkpoint has one leading dense block and eleven MoE blocks. The candidate
executes all 33 grouped expert kernels in each captured phase; the control uses
the original expert matrices. Dense NPU weights remain 505,446,400 bytes in both
arms. Original expert tensors/layouts are retained, with a separate CPU packed
copy; local RSS includes preparation up to each measured request.
The run used 10 GiB soft/11 GiB hard limits, no swap and a global 2 GiB RAM reserve. Both original serving models were restored with their options and
answered fresh requests. The image encoder and connector are excluded.
[Raw reports, bitwise comparison, source hashes and restoration](docs/benchmark-deepseek-cpu-experts-verification-v1.json).

A subsequent diagnostic of the same configuration attributes 81.17% of recorded
prefill kernel time and 50.42% of decode time to grouped CPU experts. NPU
execution alone accounts for 4.46% and 39.24%; copies are separate. All four
profile-run sequences match the candidate. Instrumented component timings do
not replace the throughput row above. A CPU tile prototype improves the isolated
gate/up and down kernels by 8.9% and 8.5%, with twelve exact-bit routing/length
checks. Its subsequent integration passed exact model-logit checks but lost in
complete-model timing, as recorded below; the runtime option was removed.
[Current profile and restored serving](docs/benchmark-deepseek-cpu-experts-profile-verification-v1.json)
· [Prototype samples and generated sources](docs/benchmark-deepseek-cpu-experts-tile-prototype-v2.json).

### DeepSeekOCR eight-row expert tile v1

Both arms use grouped CPU experts with the same N16 packed FP16 tables,
dense INT8 NPU options, deferred weight realization and 505,446,400 dense NPU
weight bytes. Only `ONPU_EXPERT_TILE8=0/1` changes. The candidate reuses each
weight across up to eight prefill rows, computes eight independent outputs at a
time and separates full row tiles from tails. Each output retains sequential
FP32 feature accumulation. Capacity-one decode retains the original kernel.

| DeepSeekOCR tile variant | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| Four-row control | 1295.03 | 98.84 | 24.71 |
| Eight-row candidate | 1320.75 | 96.91 | 23.83 |
| Published RKLLM reference | 701.21 | 182.54 | 31.60 |

Each arm uses 128 input/64 output tokens, context 512, three complete warmups
and three measurements. All twelve generated sequences match the prior grouped
candidate. Local numerical regression **passes**: bitwise equality of 32
fixed-teacher full-vocabulary vectors is **passed**,
relative logit RMS is 0.000000, mean probability total
variation is 0.000000 and sampled perplexity ratio is
1.000000. The original 0.01/0.02/1.02 numerical
limits and the exact-bit requirement remain unchanged. Targets repeat the
prompt; held-out, FP16 and comparable RKLLM quality remain unqualified.

Preferred-row promotion requires local regression and both measured throughput
medians to improve over this matched control. The prior preferred timing variant is retained. CPU-only qualification
passes 49 tests with one hardware skip, mypy on 274 files and Ruff. A separate
native NPU model test passes changed-prefix and cached-decode equality before
either trained arm runs. The candidate captures 33 eight-row expert programs in
prefill and none in decode; both arms execute 33 expert programs in each phase.
The slower experimental tile option was removed after the comparison; the
runtime and tests were restored byte for byte to their previously qualified
four-row versions. Both original serving models were
restored with their options/settings and answered fresh requests. The image
encoder and connector are excluded. These measurements do not establish a
full VLM or certified RKLLM win.
[Reports, exact logits, source hashes and restoration](docs/benchmark-deepseek-expert-tile-verification-v1.json).

### Selected NPU experts and physical depths

These are operator experiments, not new model rows. The selected-expert INT8
runtime keeps an immutable atlas resident and validates routing IDs before
patching task weight addresses in ordinary and native replay. Raw integer
outputs match independent references, including changed IDs, duplicates and
signed extremes. It remains unselected by the app/model placement configuration.
Separate projections trail the prepared CPU kernels. A partial fused gate/up
trial measures 0.713 ms on NPU versus 0.767 ms on CPU (paired 1.076x), but its
subsequent prefill harness checked native execution too early. The corrected
warmup diagnosis and the completed prefill tests below supersede that harness
failure; no backend admission fix was needed.

`ONPU_INT8_EXPERT_DEPTHS=1` removes zero padding at depths 896 and 1280.
It remains off by default. The hardware tests cover exact raw integer results
with grouped 17/128-row execution and routed single-token execution. Padded
and natural complete decode projections match bit for bit for all six changed
inputs. Timing includes quantization, copies, routing/command cleaning,
submission, output scaling and native replay.

| Selected projection | Padded NPU median ms | Natural NPU median ms | Paired speedup |
|---|---:|---:|---:|
| E8, N1792, K1280, six routes | 0.685 | 0.628 | 1.134x |
| E8, N1280, K896, six routes | 0.435 | 0.403 | 1.081x |

Speedups are medians of paired block ratios, not ratios of separate medians.
The prefill probe uses 128 tokens, six selected experts per token and balanced
12-row groups across 64 experts, with combined gate/up width 1792 and depth
1280. Route-map creation is outside timing. The NPU side includes input gather,
quantization, padded work, copies and dequantization/scatter; the prepared CPU
kernel includes bucketing and uses a favorable combined-width layout.

| Rows allocated per expert | CPU median ms | NPU median ms | Paired NPU speedup |
|---|---:|---:|---:|
| 12 | 51.89 | 10.34 | 5.090x |
| 128 | 51.72 | 41.82 | 1.225x |

The 128-row case includes allocation/computation overhead for worst-case unique
top-k occupancy, but routing in this test is still balanced. All six routing/input
changes pass sampled independent integer/scaling checks and native execution.
Operator differences from original FP16 weights are about 1.1% relative RMS;
that is not a trained-model or RKLLM quality qualification. Efficient dynamic
expert row counts, runtime route-map creation, complete-model quality and
repeated full-model timing remain open. Both serving models were restored and
answered fresh requests. The preferred model rows and GPU baseline stay unchanged.
[Raw samples, raw integer tests, source hashes and restoration](docs/benchmark-expert-depths-prefill-verification-v1.json).

### Dynamic expert row counts

An experimental ABI-4 path accepts per-expert counts, validates all counts before
command mutation, skips empty experts, and builds three-core task chains from
qualified row-count templates. Ordinary and native replay update task counts and
subcore ranges. Exact integer tests cover zero/one/full and changing row counts,
sparse experts, invalid-count rejection and native-to-ordinary recovery. Twelve
changed balanced/skewed/mixed projection cases match fixed-NPU outputs bit for bit.

| Routing | Prepared CPU ms | Fixed NPU ms | Dynamic-count NPU ms | Paired speedup vs fixed NPU |
|---|---:|---:|---:|---:|
| balanced | 51.87 | 40.72 | 44.23 | 0.925x |
| skewed | 51.97 | 42.93 | 35.36 | 1.188x |
| mixed | 55.99 | 39.86 | 42.43 | 0.852x |

These 128-token/top-6/E64 operators still gather, quantize and copy full 128-row
buffers per expert. Dynamic NPU work alone does not consistently improve the
complete operator pipeline. Route-map/count construction is outside timing.
Compact active-route buffers remain necessary before model integration; no
preferred model row changes. All original serving options/settings were restored
and both models answered fresh requests.
[Raw samples, exact checks and restoration](docs/benchmark-bucketed-experts-verification-v1.json).

### Compact expert buffers

The experimental ABI-5 path packs expert input and output rows consecutively,
using prefix sums of validated counts. This 128-token/top-6 workload stores 768
routed rows rather than 8,192 fixed expert slots. Native scale guards and buffer
bounds use the compact row count; weights and task descriptors remain resident.
Twelve changed balanced/skewed/mixed projection cases match padded-NPU outputs
bit for bit. Raw hardware tests cover exact integers/task counts, aggregate
count bounds, recovery, and ordinary/native replay at depths 896 and 1280.
The fixed-slot ABI remains covered by its hardware suite.

| Routing | Prepared CPU ms | Fixed NPU ms | Dynamic slots NPU ms | Compact NPU ms | Paired compact/fixed speedup |
|---|---:|---:|---:|---:|---:|
| balanced | 48.91 | 39.34 | 40.98 | 10.77 | 3.575x |
| skewed | 50.79 | 49.68 | 39.12 | 6.54 | 7.491x |
| mixed | 56.40 | 40.35 | 42.46 | 11.03 | 3.660x |

Speedups are medians of paired block ratios, not ratios of separate medians.
The NPU timings include input gather, format-specific quantization/transfers,
command updates, matrix execution, expert-scale selection and output scatter.
Route-map/count construction is excluded. The prepared CPU combined-width
reference includes bucketing. All cases use E64, width 1792, depth 1280 and
128 tokens/top-6, with balanced, skewed and mixed maps. There are no steady NPU
allocations. Model placement, complete-model quality and repeated trained-model
timing still need qualification; the preferred model rows are unchanged.
Both serving models were restored and answered fresh requests.
[Raw samples, exact checks and restoration](docs/benchmark-compact-experts-verification-v1.json).

### Trained compact NPU experts v2

This paired DeepSeekOCR text-decoder run integrates runtime routing maps,
fused gate/up projections and down projections. Prefill builds stable compact
expert buckets inside inference; decode selects expert weight addresses at
runtime. The original expert tensors/state remain, with no duplicate packed
CPU expert copies on the candidate. Both arms use identical dense INT8 options,
natural depths 896/1280, deferred weight realization, context 512, 128 input/64
output tokens, three full warmups and three measured requests.

| Trained DeepSeekOCR path | TTFT ms | Prefill proxy tok/s | Decode tok/s | Peak RSS MiB |
|---|---:|---:|---:|---:|
| CPU FP16 expert control | 1303.63 | 98.19 | 25.60 | 8751.12 |
| Compact NPU INT8 expert candidate | 516.35 | 247.89 | 37.25 | 8073.47 |
| Published RKLLM reference | 701.21 | 182.54 | 31.60 | 3066.66* |

The local numerical gate **fails**: relative logit RMS is
0.065740 (limit 0.01), mean probability total variation is
0.017152 (limit 0.02), and sampled perplexity ratio is
1.000309 (limit 1.02). All vectors must be finite.
This new expert path changes FP16 expert arithmetic to INT8, so bitwise equality
and equality to old CPU greedy IDs are diagnostics, not admission gates.
Measured candidate greedy sequences must be stable. The fixed 32 teacher targets
repeat the prompt; these are local regression checks, not held-out, FP16-source
or matched RKLLM quality qualification. The prior preferred model timing variant is retained.

Before either trained arm, a synthetic full model matches an independent CPU
INT8 expert recipe across changed prefixes, cache decode and resets. Expert
state keys/IDs are retained. Wide vocabulary tile/tail integer goldens at
N24576/N6400, K1280 pass six changed inputs each through native replay.
Candidate captures contain 22 NPU expert programs per phase and 22 runtime route
maps in prefill, none in decode; CPU expert kernels are replaced. The image
encoder/connector, application placement and broad API qualification are outside
this experiment. The feature remains off by default. Both serving models were
restored and answered fresh requests. Memory metrics differ from the RKLLM
reference methodology; no memory winner is declared.
[Full raw results, quality gates and source/restoration evidence](docs/benchmark-npu-experts-verification-v2.json).

### Precision-protected NPU experts v1

This paired DeepSeekOCR text-decoder run tests trace-guided precision protection.
Transformer blocks 1 and 2 retain CPU FP16 experts; block 3 retains its CPU
FP16 down projection. Other expert projections use compact/routed INT8 NPU
execution. Block 0 is the leading dense block. Prefill builds stable compact
expert buckets inside inference; decode selects expert weight addresses at
runtime. Original expert tensors/state remain. CPU packed weights are prepared only
for the preserved CPU parts; NPU-owned projections avoid duplicate CPU packs. Both arms use identical dense INT8 options,
natural depths 896/1280, deferred weight realization, context 512, 128 input/64
output tokens, three full warmups and three measured requests.

| Trained DeepSeekOCR path | TTFT ms | Prefill proxy tok/s | Decode tok/s | Peak RSS MiB |
|---|---:|---:|---:|---:|
| CPU FP16 expert control | 1274.64 | 100.42 | 25.78 | 8751.28 |
| Hybrid CPU/NPU expert candidate | 651.78 | 196.38 | 34.31 | 8423.65 |
| Published RKLLM reference | 701.21 | 182.54 | 31.60 | 3066.66* |

The local numerical gate **fails**: relative logit RMS is
0.055437 (limit 0.01), mean probability total variation is
0.012442 (limit 0.02), and sampled perplexity ratio is
1.017578 (limit 1.02). All vectors must be finite.
This new expert path changes FP16 expert arithmetic to INT8, so bitwise equality
and equality to old CPU greedy IDs are diagnostics, not admission gates.
Measured candidate greedy sequences must be stable. The fixed 32 teacher targets
repeat the prompt; these are local regression checks, not held-out, FP16-source
or matched RKLLM quality qualification. The prior preferred model timing variant is retained.

Before either trained arm, two synthetic full-model modes match independent CPU
expert recipes (all INT8, and INT8 gate/up plus FP16 CPU down) across changed prefixes, cache decode and resets. Expert
state keys/IDs are retained. Wide vocabulary tile/tail integer goldens at
N24576/N6400, K1280 pass six changed inputs each through native replay.
Candidate captures contain 17 NPU expert programs per phase and 17 runtime route
maps in prefill, none in decode. Seven CPU expert kernels remain per phase.
The hybrid choice was fixed from the earlier layer trace; the finite/RMS/TV/PPL
gates are unchanged. The image
encoder/connector, application placement and broad API qualification are outside
this experiment. The feature remains off by default. Both serving models were
restored and answered fresh requests. Memory metrics differ from the RKLLM
reference methodology; no memory winner is declared.
[Full raw results, quality gates and source/restoration evidence](docs/benchmark-npu-experts-hybrid-verification-v1.json).

### Activation-residual NPU experts v5

This paired DeepSeekOCR text-decoder run adds a second activation product to recover INT8 activation precision. Each routed row shares its packed weight matrix across A0W0 and A1W0. Explicit fused dequantization matches the independent CPU recipe; no test tolerance or quality gate changes. The same trace-guided hybrid mask remains in place.
Transformer blocks 1 and 2 retain CPU FP16 experts; block 3 retains its CPU
FP16 down projection. Other expert projections use compact/routed INT8 NPU
execution. Block 0 is the leading dense block. Prefill builds stable compact
expert buckets inside inference; decode selects expert weight addresses at
runtime. Original expert tensors/state remain. CPU packed weights are prepared only
for the preserved CPU parts; NPU-owned projections avoid duplicate CPU packs. Both arms use identical dense INT8 options,
natural depths 896/1280, deferred weight realization, context 512, 128 input/64
output tokens, three full warmups and three measured requests.

| Trained DeepSeekOCR path | TTFT ms | Prefill proxy tok/s | Decode tok/s | Peak RSS MiB |
|---|---:|---:|---:|---:|
| CPU FP16 expert control | 1337.79 | 95.68 | 25.26 | 8749.05 |
| Activation-residual CPU/NPU expert candidate | 771.40 | 165.93 | 33.28 | 8458.89 |
| Published RKLLM reference | 701.21 | 182.54 | 31.60 | 3066.66* |

The local numerical gate **fails**: relative logit RMS is
0.054358 (limit 0.01), mean probability total variation is
0.014354 (limit 0.02), and sampled perplexity ratio is
1.015918 (limit 1.02). All vectors must be finite.
This new expert path changes FP16 expert arithmetic to INT8, so bitwise equality
and equality to old CPU greedy IDs are diagnostics, not admission gates.
Measured candidate greedy sequences must be stable. The fixed 32 teacher targets
repeat the prompt; these are local regression checks, not held-out, FP16-source
or matched RKLLM quality qualification. The prior preferred model timing variant is retained.

Before either trained arm, four synthetic full-model modes match independent CPU
expert recipes (all INT8 and CPU-down hybrid, each with and without activation residuals) across changed prefixes, cache decode and resets. Two operator tests and nine subtests cover routed row pairs, compact chunking, exact integer products, changed routing/counts and native replay. Expert
state keys/IDs are retained. Wide vocabulary tile/tail integer goldens at
N24576/N6400, K1280 pass six changed inputs each through native replay.
Candidate captures contain 17 NPU expert programs per phase and 17 runtime route
maps in prefill, none in decode. Seven CPU expert kernels remain per phase.
The hybrid choice was fixed from the earlier layer trace; the finite/RMS/TV/PPL
gates are unchanged. The image
encoder/connector, application placement and broad API qualification are outside
this experiment. The feature remains off by default. Both serving models were
restored and answered fresh requests. Memory metrics differ from the RKLLM
reference methodology; no memory winner is declared.
[Full raw results, quality gates and source/restoration evidence](docs/benchmark-npu-experts-activation-verification-v5.json).

### Weight-residual NPU experts v1

This paired DeepSeekOCR text-decoder run computes A0W0+A1W0+A0W1 for
all eleven MoE blocks. The activation pair shares one W0 atlas; a separate W1
atlas stores quantized FP32 weight remainders. This uses two packed INT8 weight
representations, not the same storage cost as ordinary W8A8. Each projection
uses two NPU submissions and one ordered fused CPU dequantization. Original
expert tensors/state remain and CPU packed expert copies are skipped. Both arms
use identical dense INT8 options, natural depths 896/1280, deferred loading,
context 512, 128 input/64 output tokens, three warmups and three measured requests.

| Trained DeepSeekOCR path | TTFT ms | Prefill proxy tok/s | Decode tok/s | Peak RSS MiB |
|---|---:|---:|---:|---:|
| CPU FP16 expert control | 1272.10 | 100.62 | 25.63 | 8749.66 |
| Three-product NPU expert candidate | 791.17 | 161.79 | 27.10 | 11254.34 |
| Published RKLLM reference | 701.21 | 182.54 | 31.60 | 3066.66* |

The local numerical gate **fails**: relative logit RMS is
0.055134 (limit 0.01), mean probability total variation is
0.016913 (limit 0.02), and sampled perplexity ratio is
0.996463 (limit 1.02). All vectors must be finite.
This new expert path changes FP16 expert arithmetic to INT8, so bitwise equality
and equality to old CPU greedy IDs are diagnostics, not admission gates.
Measured candidate greedy sequences must be stable. The fixed 32 teacher targets
repeat the prompt; these are local regression checks, not held-out, FP16-source
or matched RKLLM quality qualification. The prior preferred model timing variant is retained.

Before either trained arm, six synthetic model modes match independent CPU
integer recipes, including activation and weight residuals with/without CPU
down projections. Two operator tests and twelve subtests cover changed IDs/counts,
compact chunking, signed integer outputs and native replay. Wide vocabulary
integer checks cover N24576/N6400 at K1280 with six inputs each. Candidate captures
contain 44 NPU expert programs and 22 fused three-product dequantization kernels
per phase, with 22 runtime route maps in prefill and none in decode. CPU expert
kernels are replaced. Numerical gates and original synthetic tolerances remain
unchanged. The image encoder/connector, application placement and broad API
qualification are outside this experiment. The feature remains off by default.
Both original serving models were restored and answered fresh requests. Memory
metrics differ from the RKLLM reference methodology; no memory winner is declared.
The candidate initially stalled at its 11 GiB hard limit during warmup. The
recorded runtime adjustment raised it to 11.75 GiB before any measured request,
with a 2 GiB global reserve retained. The control retained its initial limit. The original run admission failed only
because its observer omitted indexed-device expert labels. A separate audit
recomputed 44 expert programs per phase from the preserved full labels and
re-ran the original validator with that derived field corrected. Raw reports
and the original failed admission remain unchanged in the evidence.
A separate CPU-only diagnostic evaluates blocks 3 and 4 using captured control
activations. Smoothing calibration uses prefix positions 0..63; evaluation uses
positions 64..127 and captured decode, not held-out text. Activation correction
approaches the W8 weight-error floor (roughly 0.5–0.8% projection RMS). Three
products reduce the tested projection errors to about 0.007–0.025%, but this does
not carry through to the trained logit gate above. The tested smoothing option
also worsens later-position errors and is not integrated. The discrepancy now
requires a trained intermediate trace; operator precision alone does not explain
it. [Diagnostic inputs, formulas, results and serving restoration](docs/benchmark-expert-quant-error-diagnostics-v2.json).

[Full raw results, quality gates and source/restoration evidence](docs/benchmark-npu-experts-weight-verification-v1.json).

### DeepSeekOCR six-row prefill tile v1

Both arms use grouped CPU experts with the same N16 packed FP16 tables,
dense INT8 NPU options, natural depths, deferred loading and 427,540,480 dense
NPU weight bytes. Only `--cpu-expert-prefill-rows 4/6` changes. The candidate
reuses each weight across six prefill rows, keeps sixteen independent output
channels and separates full six-row tiles from tails. Each output retains
sequential FP32 feature accumulation. Capacity-one decode keeps the original
four-row/sixteen-channel kernel; no extra packed weight copy is created.

| DeepSeekOCR tile variant | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| Four-row control | 1202.03 | 106.49 | 25.84 |
| Six-row candidate | 1133.94 | 112.88 | 25.21 |
| Published RKLLM reference | 701.21 | 182.54 | 31.60 |

Each arm uses 128 input/64 output tokens, context 512, three complete warmups
and three measurements. All twelve generated sequences match the prior grouped
candidate. Local numerical regression **passes**: bitwise equality of 32
fixed-teacher full-vocabulary vectors is **passed**,
relative logit RMS is 0.000000, mean probability total
variation is 0.000000 and sampled perplexity ratio is
1.000000. The original 0.01/0.02/1.02 numerical
limits and the exact-bit requirement remain unchanged. Targets repeat the
prompt; held-out, FP16 and comparable RKLLM quality remain unqualified.

Preferred-row promotion requires local regression and both measured throughput
medians to improve over this matched control. The prior preferred timing variant is retained. CPU-only qualification
passes 100 tests and 89 subtests, with twenty hardware skips, mypy on 278 files
and Ruff. Two actual-NPU model tests pass changed-prefix and cached-decode equality before
either trained arm runs. The candidate captures 33 six-row expert programs in
prefill and none in decode; both arms execute 33 expert programs in each phase.
The default remains four rows; six rows are opt-in. Both original serving models were
restored with their options/settings and answered fresh requests. The image
encoder and connector are excluded. These measurements do not establish a
full VLM or certified RKLLM win.
[Reports, exact logits, source hashes and restoration](docs/benchmark-deepseek-cpu-prefill-r6-verification-v1.json).

### DeepSeekOCR natural-text quality sample v1

This matched run uses 128 input/64 output tokens, context 512, three warmups
and three measured requests. Both arms have identical dense INT8 NPU options
and four-row CPU expert settings. The control uses FP16 CPU expert weights;
the candidate uses single-product INT8 NPU experts across all eleven MoE blocks.
These are measured candidate speeds, not certified RKLLM quality wins.

| DeepSeekOCR path | TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---:|---:|---:|
| CPU expert control | 1233.78 | 103.75 | 26.61 |
| Fast NPU expert candidate | 478.80 | **267.33** | **37.38** |
| Published RKLLM reference | 701.21 | 182.54 | 31.60 |

Sixteen separate WikiText-2 test prefixes contribute 512 teacher-forced English
targets. The local point perplexity ratio is 0.996349;
the empirical 95% sequence-cluster bootstrap upper estimate is
1.011648, against the predeclared 1.02 limit.
These local PPL checks **pass**. Natural-vector relative RMS is
0.062065, mean probability TV is 0.046617, and
next-token argmax agreement is 94.73%; the distributions
and predicted token sequences are therefore not identical.
Every saved vector is independently checked finite, hashed and rescored. Repeating
the first sequence after the others reproduces all its logit bits in both arms.
The corpus region was not used for this path's calibration; pretraining overlap
is unknown, and this English-only sample does not qualify vision/OCR tasks.

The original 32-target numerical gate **still fails**:
relative logit RMS is 0.065740 (limit 0.01), mean TV
0.017152 (limit 0.02), and perplexity ratio
1.000309 (limit 1.02). Those gates were not changed.
No automatic promotion occurs; the preferred row and 68 accepted timing variants
remain unchanged. The control is the current mixed-precision decoder, not a full
FP16 model or a matched RKLLM export. The image encoder/connector is excluded.
Both original serving models were restored and answered fresh requests.
[Raw runs, independently rescored logits, uncertainty and restoration](docs/benchmark-deepseek-natural-quality-verification-v1.json).

### DeepSeekOCR decoded Q8_0 GGUF reference v1

This quality-only comparison scores 512 teacher-forced English targets from
16 separate WikiText-2 test prefixes against logits from the existing Q8_0
GGUF decoded to half/native-F32 values with CPU F32 expert projections. It is
not an original HF FP16 checkpoint, an RKLLM export, or a vision/OCR reference.

| Expert path vs decoded GGUF | Point PPL ratio | 95% sequence-bootstrap upper | Local 1.02 PPL gate |
|---|---:|---:|---|
| Mixed CPU FP16 experts control | 1.012232 | 1.023470 | fails |
| Single-product INT8 NPU experts candidate | 1.008536 | 1.018805 | passes |

The candidate passes this narrow PPL comparison; the control's bootstrap upper
estimate exceeds 1.02. Candidate vectors still differ from the decoded-GGUF
reference (relative RMS 0.063864, mean TV
0.046421). The unchanged fixed-32 gate also still fails on
relative RMS 0.065740 (limit 0.01). This English-only
sample has unknown pretraining overlap and does not certify HF FP16, RKLLM,
vision/OCR, or broad output quality. It causes no promotion or timing-row change;
the preferred timing variant remains `deepseek-cpu-experts-v1-candidate` and the canonical
inventory remains at 68 valid timing variants.
[Comparison and provenance](docs/benchmark-deepseek-gguf-reference-verification-v1.json).

### Small-row INT8 buffer-register experiment v2

This isolated test changes both ordered CNA `CBUF_CON0` writes in each task
to the captured SDK value `0xb1`; every other command-body word, input, weight
and integer operation is identical. All 66 checks across 11 three-core shapes
match independent INT32 matrix products exactly, including changed random,
all-127 and alternating -128/127 inputs. No timed call allocates NPU buffers.

| Path | Groups | Rows | Full output N | K | Paired control/candidate time |
|---|---:|---:|---:|---:|---:|
| Grouped | 6 | 1 | 1792 | 1280 | 0.999× |
| Grouped | 6 | 2 | 1792 | 1280 | 1.008× |
| Grouped | 64 | 12 | 1792 | 1280 | 1.001× |
| Grouped | 64 | 24 | 1792 | 1280 | 1.001× |
| Grouped | 6 | 1 | 1280 | 896 | 0.993× |
| Grouped | 6 | 2 | 1280 | 896 | 1.002× |
| Grouped | 64 | 12 | 1280 | 896 | 1.000× |
| Grouped | 64 | 24 | 1280 | 896 | 1.011× |
| Dense | 1 | 1 | 3072 | 3072 | 0.994× |
| Dense | 1 | 1 | 6144 | 3072 | 0.997× |
| Dense | 1 | 1 | 24576 | 3072 | 1.002× |

The paired medians range from 0.993× to 1.011×, with no material speedup established.
Ratios above 1 favor the candidate. Each case has three warmups and twelve
alternating ABBA/BAAB blocks (24 timed calls per arm). Timing includes the
prepared Python runtime call and blocking submission, excluding uploads,
output copies and reference calculation. These are primitive results, not
model timings or RKLLM speed wins; no product guard/default is changed. Both
original serving models were restored and answered fresh requests. The first
attempt stopped before matrix submission because its harness expected one
register write; v2 handles the two ordered writes in the actual recipe.
[Exact outputs, paired samples and restoration evidence](docs/benchmark-smallrow-cbuf-verification-v2.json).

### Qwen3 prefill worker-pool comparison v1

Four separate processes run in control/candidate/candidate/control order, each
with 128 input/64 output tokens, context 512, three full warmups and three
measured requests. The only option change is `--cpu-prefill-pool`.

| Process | TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---:|---:|---:|
| 1-control | 275.90 | 463.93 | 37.43 |
| 2-candidate | 280.11 | 456.96 | 37.78 |
| 3-candidate | 285.08 | 449.00 | 37.90 |
| 4-control | 299.28 | 427.70 | 36.97 |

The candidate actually dispatches through the persistent pool. All 32 saved
full-vocabulary teacher vectors are bitwise equal across all four processes,
and all 24 generated sequences match. This is local numerical regression,
not HF FP16 or matched RKLLM quality qualification. The no-pool attention
kernel already creates temporary threads; this option replaces that dispatch
with persistent workers. The results do not establish a useful prefill gain
relative to the run-to-run variation, and the older preferred prefill result
is faster. The existing preferred row is retained; four valid measurement
variants are added (72 total). Source identities are recorded for each run,
so differences from the older source cohort are not attributed to this flag.
Both original serving models were restored and answered fresh API requests.
[Exact comparisons, samples and restoration](docs/benchmark-qwen3-prefill-pool-verification-v1.json).

### Qwen3 native component profile v1

This diagnostic profiles measured request index 3 after three warmups: one
128-token prefill and 63 decode transitions. Summed native profile rows are
280.696 ms for prefill (CPU 174.629 ms / 62.21%, NPU 80.177 ms / 28.56%, copies
25.889 ms / 9.22%) and 1548.924 ms for decode (CPU 196.768 ms / 12.70%, NPU
1329.906 ms / 85.86%, copies 22.250 ms / 1.44%). Prefill includes 28 CPU
attention calls (70.211 ms) and 28 FFN-pack calls (39.565 ms).

These instrumented component sums exclude Python dispatch and KV reset; they are
not whole-request wall time, throughput, or causal attribution. The profile is
diagnostic only and does not qualify timing or quality. All six generated
sequences match the existing Qwen3 reference. The original source hashes, native
call inventory and generated program sources are retained in the profile report.
Both original serving models were restored and answered fresh requests.
[Profile and restoration evidence](docs/benchmark-qwen3-native-profile-verification-v1.json).

### Qwen3 CPU kernel microbenchmarks v1

Separate CPU-only tests retained the current attention register tile (8 query
rows × 2 channel vectors). Six alternative tiles were slower on the tested
128-row prefill and partial-row cases. All 63 finite-input comparisons were
bitwise equal, and all 21 poisoned-future masking checks passed. Compiling the
identical captured FFN packing source with `-O3` instead of `-O2` passed three
bitwise input-pattern checks but measured 0.995× paired speedup. Neither change
is promoted. These are small CPU kernel experiments, not model-speed or quality
results; the model timing tables and 72 canonical variants remain unchanged.
[Samples and exact-output checks](docs/benchmark-qwen3-cpu-micro-verification-v1.json).

### Cache-from-DMA output collection v1

The six private, aligned output shapes (12 KiB–3 MiB) compare driver
FROM_DEVICE with EL0 CIVAC after a fresh blocking NPU submit. Initial CPU
zeroes are synchronized to the device before its first write. For each of six
changed inputs, the candidate CIVAC result is copied and checked against the
exact INT32 golden before the driver FROM_DEVICE cross-check; all 72 arm/input
checks pass. The CPU reads the previous output before each overwrite.

Median driver/CIVAC ratios by M×N×K are: 1×3072×1024 1.333×, 17×3072×1024 1.106×, 64×3072×1024 1.081×, 128×4096×1024 1.071×, 128×6144×1024 1.078×, 1×24576×1024 1.178×.
These times cover output synchronization plus CPU copying only. They do not
establish arbitrary-alias or dirty-mapping behavior, a general cache policy, or
model-level speed or quality. No canonical timing row or preferred variant is
changed. Both original serving models were restored and answered fresh requests.
[Raw probe and restoration evidence](docs/benchmark-cache-from-dma-verification-v1.json).

### Qwen3 native FROM_DEVICE invalidation ABBA v1

Four control/candidate/candidate/control processes vary only `ONPU_REPLAY_NATIVE_FROM=0/1`. Each uses 128 input/64 output tokens, context 512, three warmups and three measurements; the CPU prefill pool stays off.

| Process | TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---:|---:|---:|
| 1-control | 278.73 | 459.22 | 38.10 |
| 2-candidate | 286.20 | 447.23 | 38.15 |
| 3-candidate | 273.34 | 468.28 | 38.02 |
| 4-control | 289.55 | 442.07 | 38.01 |

Aggregating the six measured requests per role gives:

| Role | TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---:|---:|---:|
| Control | 284.14 | 450.48 | 38.0650 |
| Candidate | 277.10 | 461.93 | 38.0656 |

Prefill proxy here is 128000 divided by the aggregate median TTFT. These
measurements improve prefill versus the matched control, while decode is nearly
unchanged. They do not establish a fixed-clock or comparable-quality RKLLM win.

The candidate invalidates 84 prefill and 112 decode native output sites, leaving 63 and 7 driver FROM_DEVICE sites; control retains 147 and 119 driver sites. All four reports preserve the 32 teacher vectors bitwise and all 24 generated sequences. This is local regression, not HF FP16 or matched RKLLM quality qualification. Native FROM_DEVICE remains opt-in/default-off. The older preferred prefill result remains faster, so the preferred row is retained; four valid timing variants are added (76 total). Native invalidation and source records are descriptive evidence, not a general speed or correctness claim. Both original serving models were restored and answered fresh requests.
[Exact comparisons, per-run sources and restoration](docs/benchmark-qwen3-native-from-verification-v1.json).

### Qwen3 FP32 KV staging microbenchmark v1

A separate CPU-only prototype staged visible FP16 keys/values into FP32 once
per head before the existing query-block loops, retaining the scalar tail and
dot reduction order. Twelve changed-input/future-NaN comparisons were bitwise
equal. Paired control/candidate ratios were 1.003× at 128 rows/end 128,
0.992× at 128 rows/end 256, and 0.816× at 17 rows/end 62. This did not establish
a speed benefit, so no backend attention change is made. These are isolated
CPU kernel measurements, not model throughput or quality certification.
[Raw checks and paired samples](docs/benchmark-qwen3-attention-float-kv-v1.json).

### NPU prefill attention operator revisions v1–v4

These are synthetic complete-attention operator measurements. Each paired
median ratio is computed within its own revision from the raw ABBA blocks;
packing, uploads, grouped QK, causal softmax, grouped PV, output invalidation,
and unpack are included. Revisions used different clock, affinity, IRQ, and
measurement protocols, so ratios are not causal cross-revision comparisons.

| Revision | Layout / mode | Paired median control/candidate ratio |
|---|---|---:|
| v1 | original / single | 0.763× |
| v1 | original / residual | 0.476× |
| v2 | original / single | 0.560× |
| v2 | folded / single | 0.355× |
| v2 | folded / residual | 0.291× |
| v2 | original / residual | 0.301× |
| v3 | original / single | 0.785× |
| v3 | folded / single | 0.938× |
| v3 | folded_parallel / single | 1.102× |
| v3 | folded_parallel / residual | 0.776× |
| v3 | folded / residual | 0.459× |
| v3 | original / residual | 0.465× |
| v4 | blocked / single | 1.040× |
| v4 | sdk / single | 0.676× |
| v4 | sdk / residual | 0.479× |
| v4 | blocked / residual | 0.755× |

Revision 3's fastest ordinary case is folded-parallel single precision at
1.102×; its folded-parallel residual case is 0.776×. Under revision
4's common protocol, blocked/single is 1.040× while
SDK/single is 0.676×; residual blocked/SDK are
0.755×/0.479×. Three
captured SDK row-major FP16→FP32 matrix goldens (source task 28640) are finite;
maximum absolute error is 1.907e-6. This operator result does not add backend
API support for row-128 attention.

Dynamic RHS remains unsupported by current NativeReplay. These synthetic
operator results are not model timing, model quality, or an RKLLM win; they do
not change numerical backend code, defaults, or model timing rows. [Reports, validators,
and restoration evidence](docs/benchmark-npu-prefill-attention-op-series-verification-v1.json).

### Direct NPU/OpenCL FFN chain v1

This synthetic chain uses the Qwen3 projection shapes: NPU INT8 gate/up
(128×6144×1024), activation/quantization, and two NPU down projections
(64×1024×3072). DMA-buffer handles pass the large tensors directly between
NPU and OpenCL; only normal CPU allocations use host import. Blocking NPU
completion, explicit visibility synchronization, GPU completion, input uploads
and output reads are included. Six changed-input cases reproduce every FFN
payload byte and scale bit, and downstream NPU INT32 outputs match independent
CPU integer references.

Twenty-four timed calls per arm in twelve alternating ABBA blocks measure a
paired 1.499× speed ratio: separate median times are 6.916 ms for CPU packing
and 4.702 ms for the DMA-buffer GPU route. These are whole-chain operator
measurements, not trained-model throughput, task quality, or an RKLLM win.
No model timing row or default changes from this probe. Both original serving
models were restored and answered fresh API requests.
[Data visibility, exact checks and complete timing samples](docs/benchmark-npu-opencl-ffn-chain-verification-v1.json).

### DPU layout discovery and pipeline v1/v2

The discovery probe relocates only the source and destination addresses from the
captured 69-word DPU task. Two dtype hypotheses use two patterns each; FP16 reconstructs all
16,384 source elements in the native N16K32 order; FP32 is unsupported. Source
and destination buffers are independently guarded at 8 MiB.

Pipeline v1 preserved all 63,488 finite FP16 encodings but timed out in the consumer
chain before consumer validation or timings. Pipeline v2 uses the corrected PC
successor tail links: the CPU link decoder rejects the old chain and validates
1/2/16/32-task chains. The [Rockchip driver](https://github.com/rockchip-linux/kernel/blob/develop-6.1/drivers/rknpu/rknpu_job.c)
starts the first command, so hardware successor links are required. The completed v2 report passes finite packing checks and
12 consumer checks; its group-1/group-16 paired median CPU-control/pipeline ratios
are 0.899× and 0.948×.

Both ratios are below one: DPU packing loses to CPU packing for the measured
CPU-resident inputs, including finite checks, uploads, matmul, output invalidation
and CPU copying. Group 16 uses four persistent CPU workers for the control;
group 1 uses a single CPU. No softmax or complete attention operation is measured.
A device-resident input could have different costs, but that benefit is untested.
This recipe is not enabled in a model. No model timing rows or preferred variants
change. [Discovery, retained v1 failure, corrected v2 and
restoration proof](docs/benchmark-dpu-layout-series-verification-v1.json).

## Historical FP16 prefill throughput

This section retains the original FP16 baseline. The current INT8 candidate summary appears earlier; these historical values are not its latest timings.

These values are `128000 / TTFT(ms)` for 128 input tokens. They include the first output token's overhead;
they are proxies, not separately timed prefill kernels. The original eight-column table is unchanged.

<!-- onpu-prefill:start -->
| Model | Model Size | Prefill proxy(tok/s), RKLLM / oNPU |
| :--- | :---: | ---: |
| Qwen2 | 0.5B | **877.31** / 99.96 |
| MiniCPM4 | 0.5B | **946.12** / 101.36 |
| Qwen3 | 0.6B | **642.93** / 90.99 |
| TinyLLAMA | 1.1B | **524.74** / 46.78 |
| Qwen2.5 | 1.5B | **338.35** / 31.78 |
| RWKV7 | 1.5B | **201.78** / 0.80 |
| InternLM2 | 1.8B | **336.72** / 30.65 |
| Gemma2 | 2B | **213.90** / 21.94 |
| Gemma3n | 2B | **113.83** / 1.79 |
| TeleChat2 | 3B | **206.96** / 20.61 |
| Phi3 | 3.8B | **125.83** / 0.79 |
| MiniCPM3 | 4B | **90.88** / 0.33 |
| ChatGLM3 | 6B | **94.61** / 0.43 |
| Qwen3-VL | 2B | **333.66** / 32.44 |
| DeepSeekOCR | 3B(A570M) | **182.54** / 4.56 |
| Qwen3.5 | 0.8B | **217.78** / 46.79 |
| Qwen3.5 | 2B | **164.75** / 18.04 |
| Qwen3.5 | 4B | **61.87** / 5.46 |
| Gemma4 | E2B | **213.67** / 2.02 |
| LFM2.5-VL | 450M | **1245.86** / 8.87 |
| Spark-X2.5 | 1.7B | **331.41** / 31.41 |
| Spark-X2.6 | 4B | — / 0.79 |
<!-- onpu-prefill:end -->

## Additional models

[Spark-X2.6-4B](https://github.com/XHToken/Spark-X2.6) is included at the same 128-input / 64-output workload.
It uses the Spark2_5 architecture shared with X2.5. The checkpoint catalog pins the official Q8_0 GGUF revision and SHA256.
There is no published X2.6 row in the referenced RKLLM table; its reference cells remain unavailable.
Decoder checks pass against an independent PyTorch calculation on CPU and Mali OpenCL.
The tokenizer matches the official tokenizer on 92 test cases. The full X2.6 baseline is recorded below; its first four greedy tokens also match an independent streaming PyTorch decoder.
No winner is declared without a reference.

The runner supports `--gpu-no-weight-packing` to avoid retaining a second FP16 copy of the body weights.
This option is needed for the 4B FP16 candidate on a 16 GB board and is recorded in the result.
It preserves the same mathematical operations; the small-decoder checks cover both packing settings.

<!-- onpu-additional-benchmarks:start -->
| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms) | Tokens/s | memory(MB) |
| :---------- | :--------: | :---: | :----: | :--------: | :------: | :------: | :--------: |
| Spark-X2.6 | 4B | — / FP16 | 128 | 64 | — / 161422.06 | — / 2.07 | — / 13190.66* |
| Spark-X2.6 | 1.7B | — / INT8† (experimental) | 128 | 64 | — / 540.37 | — / 14.55 | — / 5805.91* |
<!-- onpu-additional-benchmarks:end -->

### LFM3 candidates (unmeasured)

Liquid AI has released [LFM3](https://huggingface.co/blog/LiquidAI/lfm3).
The following additions are pending loader support and measurement, checked on 2026-10-28.
They are separate from the 21 RKLLM reference models and the measured Spark-X2.6 candidate.

| Model | Intended workload | Configured maximum context (tokens) | oNPU status | Prefill / decode (tok/s) |
| :--- | :--- | ---: | :--- | :---: |
| [LFM3-1.7B](https://huggingface.co/LiquidAI/LFM3-1.7B) | Text generation | 262144 | Planned; loader compatibility unqualified | — / — |
| [LFM3-VL-2B](https://huggingface.co/LiquidAI/LFM3-VL-2B) | Image/video to text | 128000 | Planned; text and vision compatibility unqualified | — / — |

The official [text config](https://huggingface.co/LiquidAI/LFM3-1.7B/blob/40ebe0aa6662c9d40389c2f5d565b6a2c6aebacd/config.json)
has 24 layers: 13 gated short convolutions, five sliding-window attention layers and six global attention layers.
It specifies a seven-element convolution kernel, a 256-token sliding window, sandwich normalization,
and different RoPE settings for sliding and global attention. Existing LFM2 support does not establish LFM3 compatibility.
The [VL config](https://huggingface.co/LiquidAI/LFM3-VL-2B/blob/f83d2b0a2296aaa277f394990a9b8b949ddf9691/config.json)
also introduces a hybrid vision encoder and projector that need their own correctness checks.
The context values above describe the checkpoints; full-context operation on this board is untested.
The initial benchmark target remains 128 input / 64 output tokens on the GPU-first path, with NPU acceleration evaluated separately.
No RKLLM comparison or oNPU speed claim is available for these additions yet.

### Spark-X2.6-1.7B candidate (measured)

The official [Spark-X2.6-1.7B model card](https://huggingface.co/XHToken/Spark-X2.6-1.7B)
identifies this as a separate release following the 4B model. Its complete
[config at f18c032](https://huggingface.co/XHToken/Spark-X2.6-1.7B/blob/f18c032c7675f807c0fdffe281dbe124edba2605/config.json)
matches [Spark-X2.5-1.7B at 14d6e83](https://huggingface.co/XHToken/Spark-X2.5-1.7B/blob/14d6e83c13c7add2b62a7c39b2131f4ed1cddcf8/config.json):
`spark2_5`, 28 layers, hidden size 2048, FFN size 6656, eight attention heads,
two KV heads, head dimension 256, GELU and a 131072-token vocabulary.
The official Q8_0 checkpoint is now downloaded and hash-verified at publisher
GGUF revision `cdc3d8893fba4ce0687f1b49ce1e18b29cae96d0`. Its tensor shapes,
quantization types, token vocabulary, merges and BOS/EOS IDs match the supported
X2.5-1.7B GGUF. Full-model inference and fixed-prefix logits were measured; comparable quality and serving behavior remain unqualified.
[Checkpoint receipt](docs/benchmark-spark-x26-17b-checkpoint-v1.json) ·
[GGUF metadata checks](docs/benchmark-spark-x26-17b-metadata-v1.json).

| Model | Intended workload | Configured maximum context (tokens) | oNPU status | Prefill / decode (tok/s) |
| :--- | :--- | ---: | :--- | :---: |
| [Spark-X2.6-1.7B](https://huggingface.co/XHToken/Spark-X2.6-1.7B) | Text generation | 1048576 | Measured; preferred additional variant | — / 236.87 |

This row does not reuse the measured 4B timings or the X2.5-1.7B results.
The initial target is 128 input / 64 output tokens on the GPU-first path, with
NPU acceleration measured separately. Full configured context on this board
and comparable RKLLM quality are untested; no RKLLM reference timing is available.


Four ABBA processes use the official X2.6-1.7B checkpoint, 128 inputs, 64 outputs and context 512. All 24 outputs match the fresh control reference, and four teacher arrays match bitwise. This checkpoint has no historical preferred timing or RKLLM reference.

| Role | Measured requests | Median TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---:|---:|---:|---:|
| control | 6 | 741.393 | 172.65 | 14.392 |
| candidate | 6 | 539.846 | 237.10 | 14.557 |

The slower-TTFT candidate is raw-erf-gelu-models-v1-spark-x26-17b-2-candidate. Both candidate processes beat both matched controls in TTFT and decode; it is the preferred additional variant.

[Four reports and validation evidence](docs/benchmark-raw-erf-gelu-models-verification-v1.json).

## GPU tuning measurements

These compare **initial / optimized oNPU GPU runs**, with three full warmups and three measured runs each.
All 64 measured greedy IDs match their initial baselines. The main RKLLM table retains the initial baselines
for Gemma4, Gemma3n and ChatGLM3, whose candidates have faster prefill without a demonstrated both-phase improvement.
All three Qwen3.5 sizes improve both phases over their initial runs; their main-table rows use the latest memory-bounded bulk path.

| Model | Prefill proxy(tok/s), initial / optimized | Decode(tok/s), initial / optimized |
| :--- | ---: | ---: |
| Gemma4-E2B | 2.02 / **10.31** | **2.88** / 2.87 |
| Gemma3n-2B | 1.79 / **8.26** | **2.22** / 2.22 |
| ChatGLM3-6B | 0.43 / **3.61** | **1.51** / 1.39 |
| Qwen3.5-0.8B | 3.11 / **46.79** | 3.14 / **4.54** |
| Qwen3.5-2B | 1.26 / **18.04** | 1.27 / **2.40** |
| Qwen3.5-4B | 0.27 / **5.46** | 0.27 / **0.60** |

ChatGLM3 GPU clock snapshots varied between 800 MHz and 1 GHz in the optimized runs. Its decode change
is therefore not isolated from clock variation. [Full measurements and comparisons](docs/benchmark-gpu-tuning.json).

The Qwen3.5 bulk path processes each recurrent scan in one OpenCL kernel and prepares eligible projections.
For every size, the three measured TTFT and decode ranges are separated from the initial baseline at the same CPU affinity.
All six warmup/measured requests per model reproduce the initial 64 generated IDs. These are local GPU improvements;
comparable-quality RKLLM qualification and maximum-context validation remain pending.
The 0.8B worker also passes streaming, context-limit rejection, cancellation and identical greedy recovery checks.

The earlier packed 0.8B experiment reached 56.79 prefill tok/s at 2910.21 MiB steady allocation.
Removing recurrent packed copies gives 46.79 tok/s at 2169.96 MiB, with decode still 4.54 tok/s.
This is a measured memory/speed tradeoff. Seven recurrent/GEMM tests and serving-policy tests pass;
an import/order-sensitive existing attention-suite failure is recorded separately with its controlled runs.
[Current family measurements and checks](docs/benchmark-recurrent-family.json),
[earlier packed 0.8B measurements](docs/benchmark-recurrent-gpu.json).

## oNPU W8A8 CPU+NPU measurements (partial)

This earlier Qwen3 pilot is retained for provenance; see the new sweep section for current CPU+NPU measurements.
SmolVLM is listed separately because its vision path remains FP16. The [W8A8 coverage record](docs/benchmark-w8a8-coverage.json)
keeps the precision, workload, timing and quality evidence explicit. No FP16 GPU result is counted as a local W8A8 measurement.

128 input tokens, 64 generated tokens. Prefill proxy is `128000 / TTFT(ms)`; it includes first-token overhead.
This proxy is not an independently timed pure prefill kernel.

| Engine | TTFT(ms) ↓ | Prefill proxy(tok/s) ↑ | Decode(tok/s) ↑ |
| :--- | ---: | ---: | ---: |
| RKLLM W8A8, published | **199.09** | **642.93** | 32.91 |
| oNPU CPU+NPU W8A8, experimental† | 223.77 | 572.02 | **34.25†** |
| oNPU OpenCL GPU, latest baseline | 1406.79 | 90.99 | 7.96 |

Latest GPU results use three warmups and three measured runs at context 512.
The previous six-run GPU comparison measured a 17.1% decode improvement with bitwise-equal held-out logits;
neither comparison establishes an RKLLM win.

† The CPU+NPU pilot uses dynamic per-token activation/per-channel weight INT8, INT32 accumulation and FP32 host arithmetic.
Three measured runs after three warmups. Its decode median is 4.1% above the published RKLLM number, but TTFT is slower.
This experimental path remains disabled in serving; its matched level-0 SDK speed/output-quality comparison is unfinished.

A separate 256-position quality experiment measured perplexity ratios **1.04464 unscaled** and **1.02194 scaled**
against the GPU FP16 path; both exceed the existing 1.02 limit. This is not an SDK quality comparison,
and its configuration has not been tied to the timing pilot above. [Evidence and scope](docs/benchmark-w8a8-coverage.json).

A native output-copy borrowing experiment passed six replay tests, including bitwise comparisons, input rebinding,
returned tensors, multiple readers, partial writes and scratch release. Its paired full-model runs used five warmups
and three measured runs per setting, with all 64 generated IDs matching. No eligible Qwen3 output-copy sites were
eliminated, so the small timing differences are treated as variation. The experiment defaults to disabled.
[CPU/NPU tuning measurements and limits](docs/benchmark-cpu-tuning.json).

## Multimodal: SmolVLM-256M

| model | Stage | RK3588 RKLLM(w8a8) | oNPU |
| :--- | :---: | :---: | :---: |
| SmolVLM-256M | Img-encoder(512*512) | **842ms** | 1230.36ms† |
| | Prefill(len=128) | **77.3ms (1655.89 tok/s)** | 99.10ms (1291.58 tok/s)† |
| | Decode | 78 tokens/s | **105.74 tokens/s†** |

† Local CPU+NPU baseline: FP16 vision, INT8 text projections, 512-position allocation, three warmups and three measured runs, with 64 generated tokens.
The native C generation loop is enabled. Numerical leaders remain provisional until a matched SDK quality check passes.
[Multimodal measurement details](docs/benchmark-mm-results.json). Earlier long-context results use a different workload/reference recipe.

## Qualification and work order

- [x] Record all 21 published RK3588 rows without substituting measurements from different workloads.
- [x] Check access to the 21 candidate checkpoint configurations and record immutable revisions.
- [x] Benchmark the additional Spark-X2.6-4B checkpoint with the same workload.
- [x] Download the candidate checkpoints, implement the required text-decoder paths, and fill all 21 local baseline rows from complete model runs.
- [ ] Complete reproducible level-0 SDK exports for the available Qwen3 and SmolVLM checkpoints.
- [ ] Compare identical token inputs, context allocation, output count and host clock policies, with repeated warm runs.
- [ ] Check comparable output quality against the actual W8A8 reference before promoting an INT8 path.
- [ ] Measure and publish oNPU CPU+NPU W8A8 results for all 21 models; the FP16 GPU table does not complete this sweep.
- [ ] Optimize and measure both phases, starting with Qwen3-0.6B; qualify each additional model separately.
- [x] Record the [oMLX feature comparison](docs/omlx-feature-comparison.json) from current source and served interfaces.
- [x] Verify the earlier frozen V31/V38 DFlash2 API cohorts at context 8,192 with an actual 8,176-token prompt, sampled cancellation and exact recovery.
- [ ] Requalify the current shared-Q8/no-feature-history layout near 8K with actual proposals, matched ordinary decoding, cancellation/recovery and boundary rejection (V47 produced 16 tokens, then stopped on draft-cache invalidation after adaptive fallback; the optional retention path remains unqualified).
- [ ] Qualify model-maximum context, improve unprofitable speculation, and extend trained checkpoint/EAGLE4 coverage.

A qualified speed win requires at least three warmups and three measured runs per engine, matched provenance,
and the held-out quality gate. The current pair runner additionally requires separated timing ranges in both phases.
Model access or architecture gaps remain explicit rather than being counted as performance wins.

## Evidence

- [Checkpoint catalog and access results](docs/benchmark-catalog.json)
- [Spark-X2.5/X2.6 support and verification](docs/benchmark-spark-support.json)
- [RWKV7 support, tests and remaining limits](docs/benchmark-rwkv-support.json)
- [TeleChat2 source, conversion and tokenizer checks](docs/benchmark-telechat-support.json)
- [MiniCPM3 decoder, scaling and layout checks](docs/benchmark-minicpm3-support.json)
- [ChatGLM3 projections, tokenizer and schema checks](docs/benchmark-chatglm3-support.json)
- [Gemma4-E2B decoder, tokenizer and schema checks](docs/benchmark-gemma4-support.json)
- [Gemma3n-E2B AltUp/LAUREL decoder and schema checks](docs/benchmark-gemma3n-support.json)
- [Streamed GGUF loading checks](docs/benchmark-loading-support.json)
- [DeepSeekOCR text decoder and tokenizer checks](docs/benchmark-deepseek-ocr-support.json)
- [Independent full-model Spark reference checker](../tinygrad/extra/rockchip/check_spark_reference.py)
- [Measured local baselines](docs/benchmark-results.json)
- [Baseline table updater](../tinygrad/extra/rockchip/benchmark_report.py)
- [Coverage and model-specific gaps](../tinygrad/docs/rockchip-rkllm-coverage.json)
- [Recorded results and verification](../tinygrad/docs/rockchip-rkllm-parity-results.json)
- [Matched comparison runner](../tinygrad/extra/rockchip/benchmark_rkllm_pair.py)
- Local raw pilot: `/home/orangepi/vlm-bench/parity/qwen512-cpu-npu-pilot.json`
- [API and long-context verification](VERIFICATION.md)

<!-- onpu-cpu-scan-quality:start -->
## Qwen3.5-0.8B CPU scan: local quality check

On a fixed 256-position WikiText-2 test subset at context 512, conditional perplexity was
10.58231 for local GPU FP16, 10.55392 for serial INT8, and 10.67492 for INT8 with CPU scan.
The ratios versus local FP16 are 0.99732 and 1.00875; both pass the unchanged 1.02 limit.
This reference uses FP16 inference from the same Q8_0 checkpoint. RKLLM quality parity remains unqualified.

The scan still fails the prior INT8 token-identity check, so its timing is reported separately
and does not replace the established main-table row. Timings use three full warmups and three
128-input/64-output measured requests at context 512. All measured samples are retained.

| Model | Model Size | Dtype | Seqlen | New_tokens | TTFT(ms), RKLLM / scan | Tokens/s, RKLLM / scan | memory(MB), RKLLM / scan |
| :--- | :---: | :---: | :---: | :---: | ---: | ---: | ---: |
| Qwen3.5 | 0.8B | w8a8 / INT8 projections | 128 | 64 | **587.74** / 1551.13 | **27.05** / 17.32 | 1039.66 / 2702.41* |

Prefill proxy: **217.78** / 82.52 tok/s. Candidate measured TTFT ranged from 1545.99 to 6424.62 ms.
Local memory is peak process RSS in MiB and differs from the reference memory metric.
The scan remains an opt-in backend experiment; the normal API worker keeps it off.
[Hashes, matched configuration, quality results and failed identity gate](docs/benchmark-qwen35-cpu-scan-quality.json).
<!-- onpu-cpu-scan-quality:end -->

<!-- onpu-gpu-q8-experiment:start -->
## Qwen3.5-0.8B GPU Q8 storage comparison

All three GPU-only variants passed the same prior 64-token GPU output check, with three full warmups and three measured 128-input/64-output requests at context 512.
Q8_0 weights are decoded to FP16 operands; activations remain FP16/FP32. These are not W8A8 activation-quantized measurements.

| GPU variant | TTFT(ms) | Prefill proxy(tok/s) | Decode(tok/s) | Peak RSS(MiB) |
| :--- | ---: | ---: | ---: | ---: |
| fp16-control | 2737.97 | 46.75 | 4.56 | 2440.53 |
| q8-head | 2721.83 | 47.03 | 4.78 | 2711.59 |
| q8-body-head | 2446.49 | 52.32 | 8.49 | 2263.01 |

The Q8 body/head variant improves decode over the FP16 control, but remains below the published RKLLM 27.05 tok/s and the experimental CPU-scan result of 17.32 tok/s.
Defaults are unchanged. [Complete metrics, dispatch counts and hashes](docs/benchmark-qwen35-gpu-q8.json).
<!-- onpu-gpu-q8-experiment:end -->

<!-- onpu-gpu-q8-tile-followup:start -->
## Qwen3.5-0.8B GPU tile follow-up

This is a separate GPU-only follow-up cohort. The previous Q8 body/head row below is retained from the earlier cohort;
the new Q8 body/head run and fresh FP16 control are from this tile cohort. These are separate cohorts, not a paired before/after run.
Q8_0 weights use FP16 runtime operands. This is a storage-format experiment, not W8A8 activation quantization or a W8A8 quality claim.
The tile settings remain opt-in; normal API defaults are unchanged. No API or SDK quality qualification is claimed.

| GPU variant | Cohort | TTFT(ms) | Prefill proxy(tok/s) | Decode(tok/s) | Peak RSS(MiB) |
| :--- | :--- | ---: | ---: | ---: | ---: |
| Q8 body/head (previous) | earlier GPU-Q8 cohort | 2446.49 | 52.32 | 8.4874 | 2263.01 |
| FP16 recurrent control (fresh) | tile follow-up | 2733.67 | 46.82 | 4.5407 | 2446.98 |
| Q8 body/head (tuned) | tile follow-up | **2019.20** | **63.39** | **8.5327** | **2262.86** |

The new rows use three full warmups and three measured 128-input/64-output requests at context 512.
Per-run values, ranges, report hashes, numerical source hashes, and serving receipt are recorded in
[the GPU Q8 experiment record](docs/benchmark-qwen35-gpu-q8.json).
<!-- onpu-gpu-q8-tile-followup:end -->

<!-- onpu-speculative-api-tiled-v38:start -->
## Current tiled DFlash2 API qualification (V38)

The two-row tiled FP32 GEMV source is now qualified within this pinned
Qwen3.5-2B/DFlash2 OpenCL API scope. V38 passed 36 short off/force greedy
requests with three warmups and three measured runs per workload and mode, plus
27 freshly executed probability comparisons with zero measured error and total
variation. The actual 8,176-input plus 16-output boundary passed in off, force
and auto modes. Sampled temperature-0.6 cancellation and exact forced greedy
recovery passed. Both original workers were restored and answered fresh replies.
The normal server was not restarted.

| Workload | Off wall median (s) | Forced speculative wall median (s) |
|---|---:|---:|
| counting | 10.40 | **7.41** |
| short_code | 8.23 | **7.65** |
| explanation | **10.97** | 13.34 |

Forced speculation was slower on explanation. These are scoped same-cohort
request timings, not a general speed claim. The long boundary requests are
single functional trials measured in minutes; forced speculation was slower.

V38 regression accounting is 351 methods plus 156 subtests. The context tested
was 8,192; model maximum 262,144, general speed/quality and RKLLM quality remain
unqualified. See [README](README.md) for the long boundary route outcomes.

[V38 API, tiled-source pins, probability audit and restoration evidence](docs/speculative-api-tiled-v38.json).

A subsequent exact-FP32 prefill operator experiment compared five tile variants
with the existing kernel on real FFN gate/down weights, both packed and row-major,
at 27, 36 and 128 valid rows. Two GPU tests and 150 subtests passed. Most variants
were slower; swapping row/column workgroup axes changed row-major medians by only
about 1–2%. One packed 36-row gate projection fell from 16.97 to 15.63 ms, while
the 128-row cases showed no broad gain. The production kernels remain unchanged.
[Complete operator timings and restoration evidence](docs/speculative-prefill-fp32-tiles-v1.json).

The newer opt-in cross-request prefix cache has no qualified API or general-speed
timing row. Its first cold-replay comparison failed a strict recurrent-state
check; the [failed gate](docs/speculative-prefix-reuse-core-v1.json) is preserved.
A [matched-seed diagnostic](docs/speculative-prefix-reuse-matched-v4.json) then
repeated one short continuation six times: all 42 state buffers and common probe
logits matched ordinary cached continuation bit for bit, and 18 temperature
comparisons had zero probability error and total variation. Cold replay differed
equally from both cached paths. The diagnostic timing summaries are in that
record; ordinary state alignment is excluded from its timer, so the three rows
do not establish a like-for-like speed comparison.

The [V40 API bridge](docs/speculative-prefix-reuse-api-v40.json) verified ten
short requests plus cache-enabled sampled cancellation and greedy recovery.
Forced continuation reused 31 of 55 prompt tokens and matched ordinary cached
output; cached automatic requests stayed ordinary, and cache disabling reported
zero reuse. The experimental loader enables this cache. App checks passed 301
methods and 21 subtests, plus full Ruff. The original controller failed on an
obsolete validator alias; separate corrected validation and an independent
audit verified the unchanged raw evidence. Both original workers answered
fresh requests after restoration. These functional cases add no RKLLM timing
win or new full-context qualification. V38 above records its earlier frozen source.
<!-- onpu-speculative-api-tiled-v38:end -->

<!-- onpu-long-prefix-api-v41:start -->
## Long cached conversation with retained draft features (V41)

Pinned Qwen3.5-2B/DFlash2 OpenCL worker, configured context 8,192. Each completed
request below emitted one token; these are functional cases from one conversation.
The prefill proxy is uncached input tokens divided by time to first output and
includes first-output work. Sustained decode throughput was not measured.

| Request | Prompt tokens | Cached tokens | New input tokens | Prefill proxy (new tok/s) | First output (s) | Request wall (s) |
|---|---:|---:|---:|---:|---:|---:|
| Cold seed | 8,048 | 0 | 8,048 | 19.23 | 418.58 | 422.91 |
| Forced cached follow-up | 8,081 | 8,049 | 32 | 16.13 | 1.98 | 5.27 |
| Cold recovery after cancellation | 8,114 | 0 | 8,114 | 18.03 | 450.07 | 452.03 |
| Automatic cached boundary | 8,191 | 8,115 | 76 | 14.52 | 5.23 | 5.29 |

The forced follow-up returned the expected next number. Sampled cancellation at
temperature 0.6 preserved the request on a wrong-ID stop, stopped on the matching
ID, emitted `[DONE]` and returned the worker to ready. Cold greedy recovery
returned the expected answer. The final automatic request used ordinary cached
decoding and reached the exact 8,191-input plus one-output budget; a subsequent
8,191+2 request was rejected with HTTP 400 before generation, preserving its
completed metrics. Both original workers were restored and answered fresh replies.

This qualifies the tested conversation and cached ordinary boundary. Exact
forced 8,191+1 execution, complete long sampled generation, model maximum
262,144, broad quality and matched RKLLM performance remain unqualified. Cold
first-answer latency remains the main usability problem.
[Complete evidence, per-request metrics and source/restoration provenance](docs/speculative-prefix-reuse-long-api-v41.json).
<!-- onpu-long-prefix-api-v41:end -->

<!-- onpu-draft-feature-history-component-v1:start -->
## Prepared draft feature-history memory option

This component experiment used the actual pinned DFlash2 weights and real shared
target embedding/LM head, with six synthetic target-feature taps. It did not run
the full target model or API. Across 67 appends totaling 8,192 rows, K/V matched
bit for bit. Proposal logits, hidden outputs and candidate IDs matched at five
prefix positions; sampled proposals matched at temperatures 0.6, 1 and 2.

| Component metric | Feature-retaining control | Append-only candidate |
|---|---:|---:|
| Retained full projected history at 8,192 rows | 33,554,432 B | 0 B |
| Native observation-copy bytes across the stream | 2,406,746,112 | 1,284,069,376 |
| Native observation-copy commands | 1,152 | 1,024 |

The byte counts cover retained history and native copies only. Observation
scratch still exists; total RSS, complete-model speed and model-maximum fit
were not qualified. CPU checks covered 24 unique backend methods plus two
subtests, 301 app methods plus 21 subtests, mypy and Ruff. Both original workers
answered fresh replies after the GPU-only lease; the NPU worker stayed loaded.
The later [V42 API check](docs/speculative-draft-feature-history-api-v42.json)
enabled the append-only layout in the pinned experimental loader. Ten short
requests plus sampled cancellation/recovery passed with zero retained-history
bytes reported and correct cached-prefix counts. The V41 long-context timing
table above predates activation; V42 adds no standardized speed result or new
long-context/model-maximum qualification.
[Component records, source pins and restoration evidence](docs/speculative-draft-feature-history-component-v1.json).
<!-- onpu-draft-feature-history-component-v1:end -->

<!-- onpu-speculative-api-routing-v37:start -->
## Prior-source DFlash2 request cost routing (V37)

The pinned Qwen3.5-2B/DFlash2 OpenCL profile passed 36 short `off`/`force` requests,
27 fresh target-probability comparisons with zero measured difference, the actual
8,176-input plus 16-output boundary, sampled scoped cancellation and exact recovery.
Q8_0 checkpoint storage supplies FP16 runtime weights; these are GPU measurements.
Each short workload uses three warmups and three measured trials per mode.
`force` bypasses the upfront router and retains measured per-block fallback.
Bold identifies the better observed median independently for each metric.

| Workload | Engine | n (warmup/measured) | Wall (s) | TTFT (ms) | Prefill (tokens/s, proxy) | Decode (tokens/s) | Total (s) |
|---|---|---|---|---|---|---|---|
| counting | ordinary | 3 / 3 | 10.266 | **1716.888** | **17.473** | 3.397 | 10.253 |
| counting | forced speculative | 3 / 3 | **8.532** | 1776.696 | 16.885 | **4.155** | **8.519** |
| short_code | ordinary | 3 / 3 | **8.126** | **3133.180** | **11.490** | 3.414 | **8.113** |
| short_code | forced speculative | 3 / 3 | 8.417 | 3200.879 | 11.247 | **4.585** | 8.401 |
| explanation | ordinary | 3 / 3 | **10.812** | **1712.109** | **15.770** | **3.412** | **10.799** |
| explanation | forced speculative | 3 / 3 | 13.817 | 1779.055 | 15.177 | 2.582 | 13.803 |

Scoped short trials only. This table makes no RKLLM comparison, general speedup claim,
or causal packed-versus-unpacked full-model claim.

At the actual 8,176-input plus 16-output boundary, single functional request
wall times were 452.06 seconds for `off`, 484.53 for `force`, and 463.65 for
`auto` selecting ordinary. Forced cancellation took 480.52 seconds and exact
forced greedy recovery took 483.23 seconds. These minutes-long trials verify
functionality and routing; they are not repeated speed comparisons.

Separate `auto` checks selected speculation for short counting and ordinary for
the 8,176-token prompt, both with exact reference replies. Estimated long draft
setup was 8.907 seconds versus 4.373 seconds of calibrated ordinary decoding
after the first token. These estimates are heuristics, not runtime bounds.

Long rows below are single functional trials with 8,176 input and 16 output tokens.

| Request | Actual mode | Wall (s) | TTFT (s) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---|---:|---:|---:|---:|
| off | ordinary | 456.46 | 451.54 | 18.11 | 3.08 |
| force | dflash2-experimental | 486.90 | 478.87 | 17.07 | 1.88 |
| auto | ordinary | 465.91 | 461.04 | 17.73 | 3.11 |
| recovery (force) | dflash2-experimental | 484.62 | 478.22 | 17.10 | 2.36 |

The auto request reported `draft_setup_cost` and used ordinary decoding. It did
not beat the explicit ordinary control in this single trial. The sampled force
request ignored the wrong cancellation ID, stopped for the matching ID and
returned to ready state; its subsequent forced greedy recovery matched exactly.
Both original normal models were restored and answered fresh requests. The normal
server was not restarted. General speed, model maximum 262,144 and RKLLM quality
remain unqualified.

[V37 API, routing, probability and restoration evidence](docs/speculative-api-routing-v37.json).
<!-- onpu-speculative-api-routing-v37:end -->

<!-- onpu-speculative-api-half-decode-v36:start -->
## Prior trained DFlash2 API with selective FP16 decode loads (V36)

The frozen V36 Qwen3.5-2B/DFlash2 OpenCL profile passed 36 short greedy
requests: three warmups and three measured trials per engine and prompt, with
alternating measured order. All response views matched the frozen references.
Both engines use the same bounded FP16 prefill and selective FP16 decode loads.
The Q8_0 checkpoint executes with FP16 weights; these are not W8A8 results.

Prefill is input tokens/first-text time. Decode is the server-reported
(completion tokens minus one)/(last-text time minus first-text time), which
can exclude computation after the last visible text. Complete-request wall time
includes that work. Bold marks the better observed median per metric.

| Prompt | Input tokens | API output tokens | Ordinary prefill (tok/s) | DFlash2 prefill (tok/s) | Ordinary decode (tok/s) | DFlash2 decode (tok/s) | Ordinary request (s) | DFlash2 request (s) |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| counting | 30 | 29 | 17.31 | **17.34** | 3.39 | **4.19** | 10.30 | **8.45** |
| short_code | 36 | 17 | **11.45** | 11.45 | 3.39 | **4.65** | **8.17** | 8.29 |
| explanation | 27 | 32 | **15.77** | 15.63 | **3.38** | 2.58 | **10.89** | 13.76 |

Counting favors speculation on complete-request time. Code has a higher reported
decode rate but is slightly slower as a complete request; explanation also loses.
These are same-cohort ordinary/speculative measurements, not a causal speed
comparison with V31 or the V33 target-core experiment.

All 27 probability comparisons were freshly executed on this source/profile
with zero measured probability error and total variation. The exact 8,176-input
+ 16-output API boundary passed for ordinary and speculative execution; both
matched the frozen response.

| Mode | Prefill proxy (tok/s) | Decode (tok/s) | Request (s) |
| :--- | ---: | ---: | ---: |
| ordinary | **20.04** | **3.26** | **412.54** |
| speculative | 19.04 | 1.93 | 437.28 |

The long rows are single uncached functional trials. Speculation was slower;
cold first-answer latency remains minutes and does not meet the speed goal.
Sampled SSE at temperature 0.6 passed wrong-ID preservation, matching-ID stop,
stream completion and exact greedy recovery. Recovery took 496.96 seconds.

V34 regression checks passed 297 methods plus 77 subtests, whole-repository
Ruff and mypy over 262 source files. A short-lived CPU subprocess prepared the
real tokenizer references; the existing memory admission threshold was unchanged.
The runner terminated successfully, restored both original models with exact
options/settings/selection, and verified fresh replies. The normal server was
not restarted. Model maximum 262,144, broader pairs, general speed/quality and
RKLLM parity remain unqualified.

[Frozen V36 API, fresh probability audit and restoration evidence](docs/speculative-api-half-decode-v36.json).
<!-- onpu-speculative-api-half-decode-v36:end -->

<!-- onpu-half-decode-target-v33:start -->
## Trained target core: selective FP16 decode loads (V33)

A paired Qwen3.5-2B experiment at configured context 8,192 compared the existing
FP16 projection path with wider loads that preserve every half product and FP32
sum order. The same resident weights served 36 requests: three warmups and three
alternating measured trials per mode and prompt, with eight generated tokens.
The decode rate below is seven synchronized continuation forwards divided by
their summed duration; between-step fingerprint readbacks are excluded. There
is no draft or HTTP request in this experiment. These are not W8A8 results.

| Prompt | Input tokens | Legacy prefill (tok/s) | Vector-load prefill (tok/s) | Legacy decode (tok/s) | Vector-load decode (tok/s) | Decode ratio |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: |
| counting | 30 | 17.23 | 17.25 | 2.30 | **3.08** | 1.34× |
| short_code | 36 | 11.21 | 11.27 | 2.31 | **3.06** | 1.33× |
| explanation | 27 | 15.30 | 15.07 | 2.32 | **3.11** | 1.34× |

Prefill uses the same path in both modes and is a control; no prefill gain is
claimed. Tokens, full logits, hidden output, six feature taps, and all 42 valid
recurrent/KV state tensors matched exactly. Full and partial verifier cases
passed at captured capacities 3 and 8.

The integrated dispatcher uses only the measured complete projection shapes,
row capacities and Mali-LODX r0p0 / driver 2.1. The eight-row wide projection
keeps its legacy path because wider loads regressed it. Other shapes and
devices retain the existing fallback. The integrated native GPU tests compare
against original scalar projections, including dynamic rows and NaN padding.

[V34 regression checks](docs/speculative-half-decode-preflight-v34.json) passed
297 test methods plus 77 subtests, whole-repository Ruff and mypy over 262 source
files. Both normal models were restored and answered fresh requests.

V38 above qualifies the integrated tiled source within its tested API scope.
V37 below remains a separate historical routing/API cohort for its frozen source;
V31 remains historical for its own frozen source.
Model maximum, general speculative speed and RKLLM speed/quality remain unqualified.

[Paired trained-target measurements and provenance](docs/speculative-half-decode-target-v33.json).
<!-- onpu-half-decode-target-v33:end -->

<!-- onpu-speculative-api-half-prefill-v31:start -->
## Prior-source DFlash2 API with bounded FP16 prefill (V31)

The frozen V31 Qwen3.5-2B/DFlash2 OpenCL profile passed 36 short greedy
requests using three warmups and three alternating measured trials per engine
and prompt. All responses matched frozen references. Both engines use bounded
FP16 prefill. The Q8_0 checkpoint runs with FP16 weights; embeddings enter FP32
and recurrent projections preserve FP16 products with FP32 sums. These are
not W8A8 results. Prefill is input tokens/TTFT, including first-token work;
decode is the server-reported rate. Bold marks the better observed median
independently per metric.

| Prompt | Input tokens | API output tokens | Ordinary prefill (tok/s) | DFlash2 prefill (tok/s) | Ordinary decode (tok/s) | DFlash2 decode (tok/s) | Ordinary request (s) | DFlash2 request (s) |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| counting | 30 | 29 | 17.01 | **17.31** | 2.50 | **3.59** | 13.38 | **9.56** |
| short_code | 36 | 17 | 11.33 | **11.44** | 2.50 | **4.00** | 10.98 | **9.61** |
| explanation | 27 | 32 | **15.76** | 14.92 | **2.50** | 2.01 | **14.15** | 17.23 |

Counting and code favor speculation; explanation remains slower. This is a
same-cohort ordinary/speculative comparison, not a causal timing comparison
with V25 or the separate option-off/on V30 target-core experiment.

All 27 probability comparisons were freshly executed on the frozen V31 source
and worker profile, with zero measured difference. The run also passed the
exact 8,176-input + 16-output API boundary. The new ordinary response matched
the frozen previously qualified response; speculation and post-cancellation
recovery matched it exactly.

| Mode | Prefill proxy (tok/s) | Decode (tok/s) | Request (s) |
| :--- | ---: | ---: | ---: |
| ordinary | **17.79** | **2.32** | **466.02** |
| speculative | 16.99 | 1.66 | 490.27 |

The long rows are single uncached functional trials; speculation was slower.
Sampled SSE at temperature 0.6 passed wrong-ID preservation, matching-ID stop,
stream completion, return to ready and greedy recovery. The recovery request
took 490.29 seconds. No previous probability data or timing was transferred;
the old boundary response was used only as a regression gold.

V29 preflight passed 38 CPU methods plus 24 subtests, four native GPU methods
plus 15 subtests, and 255 app methods plus 17 subtests, whole-repository Ruff,
and mypy over 262 source files. Both original models were restored with exact
options, selection and settings and answered fresh requests. The normal server
was not restarted. Model-maximum context 262,144, general speed/quality and
RKLLM parity remain unqualified.

[V31 frozen-source API evidence, fresh audit and restoration proof](docs/speculative-api-half-prefill-v31.json).
<!-- onpu-speculative-api-half-prefill-v31:end -->

<!-- onpu-bounded-half-prefill-v30:start -->
## Trained target core: bounded FP16 prefill

The pinned Qwen3.5-2B target now has an optional prepared FP16 projection path
that limits work to valid prompt rows. It regenerates the current compiler's
shader during setup, requires qualified source fingerprints and preserves the
shader body and arithmetic. The core default is off; the pinned experimental
DFlash2 app profile enables it. It adds no packed weight copy.

This paired core test used context 8,192, actual prompts of 27–36 tokens and
eight greedy output tokens, with three warmups and three alternating measured
trials per mode and workload. Weights run in FP16 after loading the Q8_0
checkpoint; these are not W8A8 results. Prefill includes the first greedy token.
Continuation is seven one-token calls after that anchor. Bold marks the better
observed median independently per metric.

| Workload | Input tokens | Output tokens | Legacy prefill (s) | Bounded prefill (s) | Legacy prefill tok/s | Bounded prefill tok/s | Legacy continuation tok/s | Bounded continuation tok/s |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| counting | 30 | 8 | 3.595 | **1.792** | 8.345 | **16.739** | **2.331** | 2.308 |
| short_code | 36 | 8 | 4.404 | **3.239** | 8.174 | **11.114** | 2.317 | **2.324** |
| explanation | 27 | 8 | 3.589 | **1.818** | 7.523 | **14.850** | **2.316** | 2.301 |

Prefill medians improved 2.01× for counting, 1.36× for code and 1.97× for
explanation. All frozen eight-token sequences matched. Prefill logits, hidden
states and six target taps were bit-identical, and 42 persistent cache/state
buffers matched after prefill and after seven continuations. Full 128-row,
partial 112-row and position-128 append checks also passed. Every measured
optimized prefill used 54 bounded projections; continuation used none.
The decode kernels are unchanged; their small timing differences do not
establish a decode optimization.

Preflight passed 38 CPU methods and 24 subtests, four native GPU methods and
15 subtests, and 255 app methods and 17 subtests, plus whole-repository Ruff
and mypy over 262 source files. The NPU model stayed resident; observed
available memory stayed above 2.19 GiB. Both original models were restored
with exact options/settings/selection and answered fresh requests.

This target-only cohort has no draft or HTTP layer and remains the separate
causal option-off/on result. V38 above qualifies the integrated tiled API within
its tested scope; V37 and V31 remain historical source cohorts. V30 itself does
not establish model-maximum context or RKLLM speed/quality parity.

[Trained-target measurements, fingerprints and restoration](docs/speculative-half-prefill-target-v30.json),
[integrated regression checks](docs/speculative-half-prefill-preflight-v29.json),
[FP16 operator/source proof](docs/speculative-half-prefill-grid-v1.json).
<!-- onpu-bounded-half-prefill-v30:end -->

<!-- onpu-target-prefill-profile-v28:start -->
## DFlash2 target prefill: bottleneck and kernel experiments

The pinned Qwen3.5-2B target processed the frozen 8,176-token prompt at context
8,192 in 64 prepared chunks. The sum of chunk durations was 416.78 seconds.
This diagnostic excludes draft loading and observation, profiles five chunks,
and does not measure complete API latency or a speed improvement.

| Prompt position | Input rows | Chunk wall (s) | Named linear kernels (GPU s) | Attention (GPU s) | Recurrent scan (GPU s) |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 0 | 128 | 6.01 | 3.18 | 0.019 | 0.063 |
| 3,968 | 128 | 6.41 | 3.19 | 0.409 | 0.065 |
| 7,936 | 128 | 7.26 | 3.27 | 0.865 | 0.067 |

Named linear kernels account for 46–54% of GPU event time in the four full
128-row samples. Generated/other kernels remain separately classified. The
largest named group is the packed FFN projection, with 48 calls per chunk;
the recurrent scan accounts for about 1%. The target starts in FP32, while
recurrent blocks cast their projection inputs to FP16.

Two isolated experiments used the same trained 6,144 × 2,048 FP16 weight and
128-row FP32 activations. These are not W8A8 measurements. Each cohort rotates
timing order, with three measured appearances at every position per mode.
Bold marks the lowest observed median within that cohort.

| Local-memory experiment: 4 warmup + 12 measured trial sets | Median kernel latency (ms) |
| :--- | ---: |
| Current kernel | **32.73** |
| Activation tile 32 | 42.61 |
| Activation tile 64 | 42.22 |
| Activation tile 128 | 43.16 |

All 48 candidate outputs matched baseline FP32 bits. These slower variants
were rejected.

| Register experiment: 5 warmup + 15 measured trial sets | Median kernel latency (ms) |
| :--- | ---: |
| Current kernel | 32.78 |
| 8 rows/thread, 32 columns/group | **29.84** |
| 16 rows/thread, 32 columns/group | 651.35 |
| 4 rows/thread, 64 columns/group | 33.28 |
| 8 rows/thread, 64 columns/group | 29.86 |

All 80 candidate outputs matched baseline FP32 bits. The selected register
variant reduced this isolated kernel's median latency by 8.97%, with no extra
packed weight storage. Follow-up symbolic-row experiments confirmed short and
remainder-row regressions; adaptive branches erased the full-chunk advantage.
The register variant was rejected for default use. The separate bounded FP16
path above preserves the current compiler body and changes only the launch.
Both original models answered fresh requests
after each owned run; the NPU stayed resident during the operator experiments.

[Target diagnostic and provenance](docs/speculative-target-prefill-v28.json),
[rejected local-memory experiment](docs/speculative-packed-prefill-x-tile-v1.json),
[register experiment](docs/speculative-packed-prefill-register-v1.json),
[symbolic/partial-row rejection](docs/speculative-packed-prefill-adaptive-v3.json).
<!-- onpu-target-prefill-profile-v28:end -->

<!-- onpu-speculative-api-deferred-v25:start -->
## Historical DFlash2 API: deferred fallback delivery (V25)

These V25 measurements refer to their frozen source cohort, including its
explicitly reused V24 probability component. V31 above independently qualifies
its frozen source with fresh probability, boundary, cancellation and recovery
checks. The timings below remain historical.

The pinned Qwen3.5-2B/DFlash2 profile passed 36 short greedy requests at configured context 8,192, using three warmups and three alternating measured trials per mode and prompt. Responses matched frozen references. Weights run in FP16 and the target decoder starts with FP32 activations; these are not W8A8 results. Bold marks the better observed median independently per metric. Prefill is input tokens/TTFT, including first-token work; decode is the server-reported rate.

| Prompt | Input tokens | API output tokens | Ordinary prefill (tok/s) | DFlash2 prefill (tok/s) | Ordinary decode (tok/s) | DFlash2 decode (tok/s) | Ordinary request (s) | DFlash2 request (s) |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| counting | 30 | 29 | **8.49** | 8.34 | 2.50 | **3.51** | 15.15 | **11.61** |
| short_code | 36 | 17 | 8.17 | **8.33** | 2.50 | **3.99** | 11.21 | **10.32** |
| explanation | 27 | 32 | 7.52 | **7.64** | **2.50** | 2.01 | **16.02** | 18.97 |

The explanation trials used 28 fallback tokens, 27 fallback target calls and two native state snapshots across two verification blocks. Deferred delivery skips the unused final forward and fallback state copies. Its final token can remain pending, while the cache marker names exactly the processed valid prefix. This option defaults off in the core and is enabled in the pinned experimental app profile. Explanation remains slower than ordinary decoding.

The run also passed the exact 8,176-input + 16-output boundary, sampled SSE cancellation at temperature 0.6 with wrong-ID preservation and matching-ID stop, and exact greedy recovery.

| Mode | Prefill proxy (tok/s) | Decode (tok/s) | Request (s) |
| :--- | ---: | ---: | ---: |
| Ordinary | **19.15** | **2.34** | **433.36** |
| DFlash2 | 17.78 | 1.67 | 468.97 |

These long rows are single uncached functional trials; speculation was slower. No general speed, model-maximum 262,144, RKLLM parity or causal timing improvement over an earlier source cohort is qualified.

The 27 zero-difference probability comparisons are explicitly reused from V24's successful subtest after matching numerical, worker and speculation sources. V24's subsequent API load returned HTTP 400 before worker startup; its API failure remains recorded. V25 independently completed the HTTP cohort. No earlier timing values were transferred. Both original models were restored with exact options, selection and settings and answered fresh requests; the normal server was not restarted.

[Scoped API qualification, explicit evidence composition, source fingerprints, work counters and restoration proof](docs/speculative-api-deferred-v25.json).
<!-- onpu-speculative-api-deferred-v25:end -->

<!-- onpu-speculative-api-fc-v21:start -->
## Historical DFlash2 API with selectively packed draft input projection (V21)

The pinned Qwen3.5-2B/DFlash2 pair passed 36 short greedy requests at configured context 8,192. Each prompt used three warmups and three alternating measured trials per mode; responses matched frozen references. Target weights run in FP16, the target decoder starts with FP32 activations, and the trained draft selectively packs its input projection. These are not W8A8 measurements.

Bold marks the better measured median independently for each metric. Prefill is input tokens/TTFT, including first-token work; decode is the server-reported rate. API output-token accounting can differ from raw generated IDs at EOS.

| Prompt | Input tokens | API output tokens | Ordinary prefill (tok/s) | DFlash2 prefill (tok/s) | Ordinary decode (tok/s) | DFlash2 decode (tok/s) | Ordinary request (s) | DFlash2 request (s) |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| counting | 30 | 29 | **8.45** | 8.44 | 2.51 | **3.55** | 15.13 | **11.45** |
| short_code | 36 | 17 | **8.36** | 8.30 | 2.51 | **4.04** | 11.10 | **10.28** |
| explanation | 27 | 32 | **7.67** | 7.60 | **2.51** | 1.94 | **15.89** | 19.55 |

Counting and short code were faster with speculation; explanation was slower despite switching to ordinary continuation after two unprofitable blocks. The experiment does not isolate a causal packed-versus-unpacked complete-request speedup.

The same run passed the exact 8,176-input + 16-output boundary, sampled SSE at temperature 0.6 with wrong-ID preservation and matching-ID cancellation, and exact greedy recovery. All 27 worker-shaped probability comparisons matched with zero measured difference.

| Mode | Prefill proxy (tok/s) | Decode (tok/s) | Request (s) |
| :--- | ---: | ---: | ---: |
| Ordinary | **18.69** | **2.35** | **443.86** |
| DFlash2 | 17.71 | 1.60 | 471.17 |

These long rows are single uncached functional trials, not repeated performance qualification. Speculation was about 6% slower on this request. Selective draft packing adds 48 MiB to admission. Both original serving models were restored with their exact options, selection and settings and answered fresh requests; the normal server was not restarted. Model-maximum context 262,144, broader checkpoint quality and RKLLM parity remain unqualified.

[Current scoped API qualification, source fingerprints, regression checks and restoration proof](docs/speculative-api-fc-v21.json).
<!-- onpu-speculative-api-fc-v21:end -->

<!-- onpu-fp32-workgroup-operator-v1:start -->
## FP32 projection workgroup experiment

A trained 6,144 × 2,048 FP16-weight projection was tested with FP32 inputs and outputs, matching the verifier's activation path. Each row count used four warmup trial sets and twelve measured sets. Four modes rotated equally through every execution position; timings include the operator call and OpenCL synchronization.

| Input rows | Current 256 threads (ms) | 64 threads (ms) | 128 threads (ms) | 256-thread control (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1.928 | 1.926 | **1.901** | 1.922 |
| 3 | **1.947** | 2.014 | 1.986 | 1.983 |
| 8 | 5.578 | **5.532** | 5.576 | 5.581 |

Differences were small and mixed, so the application retains its existing kernel. All 48 trial sets matched the original output bits across the candidate modes; first and last sets also matched independent scalar GEMV calls. Three GPU test methods and 72 subtests passed, together with Ruff and mypy. No extra weight storage was used.

This is an isolated projection result; the full-vocabulary head and complete requests were not benchmarked here. Both original models were restored with fresh replies, and the NPU stayed loaded throughout. [Measurements and source fingerprints](docs/speculative-fp32-workgroup-operator-v1.json).
<!-- onpu-fp32-workgroup-operator-v1:end -->

<!-- onpu-speculative-api-context-v19:start -->
## Historical DFlash2 API boundary (V19)

The pinned Qwen3.5-2B FP16-runtime target and trained DFlash2 pair passed the isolated API at configured context 8,192 with 8,176 prompt tokens and 16 new tokens. Ordinary/speculative greedy responses matched; sampled SSE at temperature 0.6 passed wrong-ID preservation, matching-ID cancellation and exact greedy recovery. Both original serving models were restored and answered fresh requests. All 27 worker-shaped probability comparisons matched with zero measured difference.

These are single uncached functional trials, not a repeated performance qualification or an RKLLM comparison. Bold marks the better observed number. Prefill is input tokens/TTFT; decode is the server-reported rate.

| Mode | Prefill proxy (tok/s) | Decode (tok/s) | Request (s) |
| :--- | ---: | ---: | ---: |
| Ordinary | **19.52** | **2.32** | **425.37** |
| DFlash2 | 17.92 | 1.34 | 467.45 |

Speculation was slower on this long request. Growing feature/full-attention KV buffers bypass the allocator size cache; fixed sliding buffers retain reuse. This is not model-maximum-context, general quality or speed qualification.

[Exact-boundary qualification, source fingerprints, CPU checks and restoration proof](docs/speculative-api-context-v19.json).
<!-- onpu-speculative-api-context-v19:end -->

<!-- onpu-draft-fc-operator-v1:start -->
## DFlash2 input projection: isolated packed-weight experiment

The trained draft's 2,048 × 12,288 input projection was tested with the existing Mali packed and unpacked GEMM kernels. Each size used three warmup pairs and ten measured pairs, alternating execution order. All 65 pairs produced identical FP32 output bits; independent NumPy checks also passed the existing GEMM tolerances.

| Input rows | Unpacked median (ms) | Packed median (ms) | Operator speedup |
| ---: | ---: | ---: | ---: |
| 8 | 25.67 | **16.20** | 1.58× |
| 13 | 27.71 | **16.45** | 1.68× |
| 30 | 33.08 | **16.47** | 2.01× |
| 112 | 125.02 | **63.96** | 1.95× |
| 128 | 134.28 | **64.73** | 2.07× |

Packing added 48 MiB and took 143.51 ms once. Timings cover the operator call and OpenCL synchronization; readback and reference checks are outside the timed region. Selective packing is now wired into the local experimental candidate, with 48 MiB added to admission. The V21 cohort passed scoped complete-request API checks for this source, including the 8,192-token boundary and sampled cancellation/recovery. These operator results do not establish a complete-request or RKLLM win. Both original models answered fresh requests after GPU restoration; the NPU remained loaded throughout. [Evidence](docs/speculative-draft-fc-operator-v1.json).

<!-- onpu-draft-fc-operator-v1:end -->

<!-- onpu-speculative-api-state-v15:start -->
## Historical short-prompt DFlash2 API: greedy and sampled

The pinned Qwen3.5-2B Q8_0 checkpoint runs with FP16 runtime weights and the trained DFlash2 draft on OpenCL GPU. Configured context is 512; prompts contain 27–36 tokens and request at most 32 new tokens. Model-maximum context and RKLLM output-quality parity remain unqualified.

One full run passed 36 greedy and 38 sampled nonstream requests, greedy/sampled SSE, wrong-ID preservation, matching-ID cancellation, and exact recovery. All 27 worker-startup-shaped probability comparisons passed with zero measured difference. Both original GPU/NPU models were restored and answered fresh requests.

Three warmups and three alternating measured trials per engine were run for each greedy prompt, with uncached input and identical outputs. Bold marks the better median: higher throughput or lower wall time. Prefill is the API prompt-token/TTFT metric; decode is the server-reported rate, whose EOS accounting can differ from visible tokens.

| Prompt | Input tokens | Visible tokens | Ordinary prefill (tok/s) | DFlash2 prefill (tok/s) | Ordinary decode (tok/s) | DFlash2 decode (tok/s) | Ordinary wall (s) | DFlash2 wall (s) |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| counting | 30 | 29 | **8.55** | 8.48 | 2.50 | **3.66** | 15.13 | **11.21** |
| short_code | 36 | 17 | **8.38** | 8.33 | 2.50 | **4.08** | 11.12 | **10.19** |
| explanation | 27 | 32 | **7.70** | 7.64 | **2.50** | 1.95 | **15.94** | 19.48 |

Counting was 1.35× faster and code 1.09× faster end to end. Explanation was 22% slower despite switching to ordinary continuation after two unprofitable blocks. Packed state snapshots were used by every recorded speculative snapshot call. This profile avoids the unused 970 MiB packed output head; the observed peak RSS of all owned test processes was 9288.30 MiB, not GPU-only memory.

Sampled tests cover temperatures 0.6, 1, and 2. Their output lengths and descriptive timings are recorded without paired sampled speedup claims.

[Full-run qualification, source fingerprints, restoration proof and measured summaries](docs/speculative-api-state-v15.json). The [V13/V14 composite](docs/speculative-api-sampled-v14.json) remains historical evidence; its original failed full-run record is retained.
<!-- onpu-speculative-api-state-v15:end -->

<!-- onpu-trained-long-context-v16:start -->
### Long-prefix backend check

Configured context was 8,192 with an actual 2,061-token prompt. The trained pair matched all 16 ordinary-reference IDs, exercised the 2,048-row sliding caches, and passed sampled cancellation plus exact greedy recovery. All 27 probability comparisons passed with zero measured difference.

These are single functional trials, not a repeated performance qualification or an RKLLM comparison. Prefill is input tokens divided by first-token delay.

| Mode | Prefill proxy (tok/s) | Request (s) |
| :--- | ---: | ---: |
| Ordinary | **20.48** | **106.71** |
| DFlash2 | 19.62 | 115.39 |

This trial was slower with speculation. At the time of this core check the API limit was 512; the later V19 API run tested the 8,192 boundary. The model maximum of 262,144 remains unqualified.

[Core-run evidence and restoration proof](docs/speculative-long-context-core-v16.json).
<!-- onpu-trained-long-context-v16:end -->

<!-- onpu-speculative-http-v3:start -->
## Historical trained DFlash2 through HTTP (V3)

The pinned Qwen3.5-2B pair passed 36 uncached ordinary/speculative requests at context 512, with three warmups and three measurements per engine for each prompt.
Visible text, usage and finish reasons matched frozen references. Streaming, sampled ordinary fallback, scoped cancellation and post-cancel recovery passed.
The following medians include the complete HTTP request. Output counts exclude EOS, whose computation and cleanup remain in the timing.

| Prompt | Visible output tokens | Ordinary request(s) | Speculative request(s) | Ordinary/speculative |
| :--- | ---: | ---: | ---: | ---: |
| counting | 29 | 17.88 | **13.17** | 1.36x |
| short_code | 17 | 12.91 | **11.34** | 1.14x |
| explanation | 32 | **18.72** | 35.74 | 0.52x |

First-text latency remains higher with this speculative configuration. Gains depend on the prompt; the explanation workload is slower.
These observations do not establish an RKLLM win or model-maximum context qualification. The normal GPU/NPU sessions were restored and answered fresh requests.
[Per-run values, TTFT, full-cost decode definitions, source hashes and restoration proof](docs/speculative-api-prepared-v3.json).
<!-- onpu-speculative-http-v3:end -->

<!-- onpu-speculative-http-adaptive-v4:start -->
## Historical adaptive speculative HTTP V4

V4 passed the same three frozen greedy prompts as fixed V3 at context 512: 36 requests total, with three warmups and three measurements per engine/workload. V3 is retained as a separate fixed-pipeline cohort.
The table reports complete HTTP request medians after loading and warming. Setup times for both cohorts are recorded separately below.

| Prompt | Visible | V3 ordinary (s) | V3 fixed (s) | V4 ordinary (s) | V4 adaptive (s) | V4 fallback tokens/request |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: |
| counting | 29 | 17.88 | 13.17 | 17.90 | **12.91** | 0/0/0 |
| short_code | 17 | 12.91 | 11.34 | 12.92 | **11.34** | 0/0/0 |
| explanation | 32 | 18.72 | 35.74 | **18.71** | 22.95 | 28/28/28 |

| Prompt | V3 ordinary TTFT (ms) | V3 fixed TTFT (ms) | V4 ordinary TTFT (ms) | V4 adaptive TTFT (ms) |
| :--- | ---: | ---: | ---: | ---: |
| counting | 5837.89 | 7696.76 | **5835.95** | 5849.37 |
| short_code | 5845.63 | 7785.74 | **5845.63** | 5857.92 |
| explanation | 5832.54 | 7759.26 | **5830.50** | 5845.12 |

V3 load-request-to-first-Ready: 139.50s; V4: 226.63s. These are separate cohorts.
V4 setup used three ordinary decode calibration samples (128 prompt tokens) and 3 prepared-graph warmups × 24 output tokens before Ready.
V4 improves the counting and short-code request medians; explanation remains slower than ordinary. Per-round fallback is measured, while full-request routing/probe overhead remains open.
This is an isolated greedy HTTP result, not an RKLLM comparison, sampled speculation, model-maximum context, or general speed qualification.
[Per-run medians, TTFT, fallback counts, setup timing and source/job/receipt hashes](docs/speculative-api-adaptive-v4.json).
<!-- onpu-speculative-http-adaptive-v4:end -->

<!-- onpu-speculative-http-validrows-v5:start -->
## Historical valid-row GEMM speculative HTTP V5

V5 passed the same three frozen greedy prompts as V4 at context 512. V4 and V5 are distinct source cohorts; the comparison does not transfer V4 evidence to V5.
The table uses full HTTP request medians. Per-request fallback counts retain all three measured values for each workload.

| Prompt | Visible | V4 ordinary (s) | V4 adaptive (s) | V5 ordinary (s) | V5 valid-row (s) | V5 fallback tokens/request |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: |
| counting | 29 | 17.90 | 12.91 | 15.57 | **10.65** | 0/0/0 |
| short_code | 17 | 12.92 | 11.34 | 11.38 | **9.69** | 0/0/0 |
| explanation | 32 | 18.71 | 22.95 | **16.41** | 20.66 | 28/28/28 |

| Prompt | V4 ordinary/adaptive TTFT (ms) | V5 ordinary/valid-row TTFT (ms) |
| :--- | ---: | ---: |
| counting | 5835.95 / 5849.37 | 3509.81 / 3516.98 |
| short_code | 5845.63 / 5857.92 | 4314.12 / 4299.63 |
| explanation | 5830.50 / 5845.12 | 3505.85 / 3512.27 |

| Setup cohort | Load request to first Ready (s) | Worker load (s) | Ordinary calibration | Prepared graph warmup |
| :--- | ---: | ---: | :--- | :--- |
| V4 adaptive | 226.63 | 179.01 | 3 single-token samples after 128 -token prefills | 3 × 24 tokens |
| V5 valid-row | 223.05 | 174.61 | 3 single-token samples after 128 -token prefills | 3 × 24 tokens |

These are separate source/setup cohorts; the V5 readiness interval includes its configured setup cost.
V5 passed the isolated HTTP gate for this workload. It does not establish RKLLM parity, sampled speculation, model-maximum context, or general serving performance.
[Per-run metrics, fallback vectors, setup timing and V4/V5 source/job/receipt hashes](docs/speculative-api-validrows-v5.json).
<!-- onpu-speculative-http-validrows-v5:end -->



<!-- onpu-cpu-gdn-head-parallel-operator-v1:start -->
## CPU GDN head-parallel correctness prototype

A staged C scan partitions independent batch/head slices across the existing CPU
worker pool. Twelve shapes matched the serial C baseline exactly for output,
state and history; null-dispatch fallback and partial/completed dispatch errors
were checked. Four real-pool cases covered both `parallel` and `parallel_parked`,
including parked workers and restored caller affinity. Both original models
were restored and answered fresh requests. The initial operator proof preceded the opt-in backend binding and model
measurements below. Its own scope does not establish model speed or quality.

[CPU operator correctness and restoration evidence](docs/benchmark-cpu-gdn-head-parallel-operator-v1.json).
<!-- onpu-cpu-gdn-head-parallel-operator-v1:end -->

<!-- onpu-cpu-gdn-head-parallel-model-v1:start -->
## Qwen3.5-2B CPU scan with parked head workers

The optional CPU scan/pool binding is integrated in tinygrad. Both new CPU+NPU
INT8 variants use 128 input tokens, 64 output tokens and context 512, with three
full warmups and three measured requests. All twelve sequences match each other
and the six earlier preferred INT8 sequences. Pool counters record 18 prefill
and 1,134 decode dispatches per pooled request; both phases submit NPU work.
Only pooling differs between the two new variants.

| Variant | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| CPU scan, serial | 2002.41 | 63.92 | 10.00 |
| CPU scan, parked pool | **1798.98** | **71.15** | **10.80** |

This historical pooled candidate first replaced the original Qwen3.5-2B row. Its
71.15/10.80 tok/s remain below the recorded RKLLM 164.75/13.59 tok/s reference.
Output quality versus GPU FP16/RKLLM and full learned-matrix coverage remain
unqualified. The app worker does not automatically enable this model profile.
Both original models were restored and answered fresh requests.

[Matched model candidates and provenance](docs/benchmark-cpu-gdn-head-parallel-model-v1.json),
[CPU tensor/JIT/configuration and App checks](docs/benchmark-cpu-gdn-head-parallel-preflight-v1.json).

The separate C microbenchmark used four warmups and twelve measured trials per
mode/profile, caller CPU4, workers CPU5-7, no state-history output and normalized
query/key inputs. Reset, allocation and hashing were outside timers; timings
include repeated C calls through ctypes. All 512 warmup/measured trials had
identical output/state bits. These are scan timings, not full-model speedups.

| Valid rows | Original serial (ms) | Candidate serial (ms) | Parallel (ms) | Parked parallel (ms) |
|---:|---:|---:|---:|---:|
| 1 | 0.940 | 0.894 | **0.224** | 0.250 |
| 3 | 1.807 | 1.657 | **0.419** | 0.474 |
| 8 | 3.967 | 3.565 | **0.903** | 0.960 |
| 128 | 56.409 | 50.749 | **12.723** | 12.740 |

The 16-head/key128/value128 shape matches the recorded 2B recurrent geometry;
the artifact also contains synthetic 32-head coverage. Parking workers avoids
leaving them spinning between NPU calls.

[C scan timing and restoration evidence](docs/benchmark-cpu-gdn-head-parallel-perf-v1.json).
<!-- onpu-cpu-gdn-head-parallel-model-v1:end -->

<!-- onpu-native-replay-warmup-profile-v1:start -->
## Native replay profile and warmup preparation

The pooled Qwen3.5-2B diagnostic attributes about 88% of captured native prefill
wall time to CPU kernels, and about 78% of native decode wall time to Rockchip
calls. Rockchip labels include validation/submission/driver time as well as NPU
execution; these are label wall times, not pure hardware utilization. Measured
deltas subtract the counters after warmup trial2 from those after measured trial5.

The first diagnostic exposed native prefill compilation inside measured trial3:
its TTFTs were 11,647.53 / 1,799.08 / 1,799.94 ms. Replay preparation now happens
after the existing ordinary warmup update, without executing the graph twice.
The verification run constructed decode replay in warmup0 and prefill replay in
warmup2; all three measured TTFTs were 1,799.97 / 1,801.71 / 1,801.79 ms, with
matching INT8 output IDs. Captured native work accounted for 99.2% of the measured
prefill interval after preparation moved into warmup.

Both original models were restored and answered fresh requests. This diagnostic
did not replace the unprofiled timing entry; the subsequent pooled-sigmoid
comparison below supplies the current entry. Profiling and source capture do
not establish a new SDK win, output quality or API scope.

[Initial diagnostic](docs/benchmark-cpu-npu-native-profile-v1.json),
[Warmup fix and generated CPU source](docs/benchmark-native-replay-warmup-model-v1.json),
[CPU/App regressions](docs/benchmark-native-replay-warmup-preflight-v1.json).
<!-- onpu-native-replay-warmup-profile-v1:end -->

<!-- onpu-cpu-sigmoid-backend-model-v1:start -->
## Qwen3.5-2B pooled prefill sigmoid

The opt-in CPU+NPU profile dispatches the gate-half sigmoid over parked CPU
workers during prefill. It retains the captured scalar arithmetic and the
existing split-down projection path. Decode keeps its existing path.

Both variants use pooled recurrent CPU scan, 128 input tokens, 64 output tokens,
context 512, three full warmups and three measured requests. Only the candidate
enables the FFN flag that selects the pooled float sigmoid for this model.

| Variant | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| Pooled scan, generic sigmoid | 1796.29 | 71.26 | 10.69 |
| Pooled scan and sigmoid | **1602.53** | **79.87** | 10.73 |

Prefill improved by 12.1%. Decode ranges overlap (10.683–10.756 versus
10.676–10.758 tok/s), so no decode improvement is established. The main table
uses the complete latest candidate, including its 6326.94 MiB lifetime process
peak RSS. It does not combine the new prefill timing with an older decode run.
All twelve generated sequences equal the prior INT8 control. Actual pool
dispatches increase from 18 to 42 per prefill request; decode remains 1,134.

The recorded RKLLM reference remains faster at 164.75/13.59 tok/s. FP16/RKLLM
output quality, full learned-matrix W8A8 coverage, API use and model-maximum
context remain unqualified. The app worker does not automatically enable this
profile. Both original serving models were restored and answered fresh requests.

[Whole-model measurements and provenance](docs/benchmark-cpu-sigmoid-backend-model-v1.json),
[CPU/App checks](docs/benchmark-cpu-sigmoid-backend-preflight-v4.json),
[Isolated sigmoid correctness and timings](docs/benchmark-cpu-prefill-sigmoid-pool-v1.json).
<!-- onpu-cpu-sigmoid-backend-model-v1:end -->

<!-- onpu-speculative-extra-budget-model-v2:start -->
## Optional early fallback after an expensive speculative block

The backend accepts `max_speculative_extra_seconds` alongside an ordinary
decode reference. After each completed block, it compares accumulated measured
compute time with the ordinary cost of the same committed token count. An
explicit threshold can trigger fallback before the existing two-block rate
check. Consumer pauses are excluded. This is a decision threshold, with possible
overshoot by a complete block; it does not interrupt GPU kernels. The default
remains `None`, and the app does not enable this option.

The trained Qwen3.5-2B/DFlash2 core comparison used the same resident pair in
three modes: ordinary, existing policy, and a threshold equal to one calibrated
ordinary token time. Each workload/mode had three full warmups and three measured
requests, with balanced execution positions. All 54 output sequences matched the
frozen references, including natural EOS. Timers include iterator cleanup and
final GPU synchronization; cache reset and loading are outside the timers.

| Workload | Ordinary (s) | Existing policy (s) | Extra-cost threshold (s) |
|---|---:|---:|---:|
| Counting | 10.28 | **8.86** | 8.89 |
| Short code | **8.19** | 8.52 | 8.70 |
| Explanation | **10.91** | 14.24 | 13.02 |

The threshold reduced the observed explanation median by 8.6%, switching after
one speculative block instead of two. Counting ranges overlap. Code measured
2.03% slower, although both policies used three blocks, accepted 15 proposals
and generated zero fallback tokens. Frequency endpoints changed during trials;
these timings do not isolate a causal policy or kernel effect. Every sample is
retained, and the app/default policy stays unchanged.

These are short greedy core requests with context 8192 configured, not a new
HTTP, long-context, model-maximum, sampled GPU, or RKLLM qualification. The
ordinary mode shared draft residency, so its memory is not an ordinary-only
serving footprint. Both original serving models were restored with their exact
settings and answered fresh requests. The first harness attempt failed before
any trial because it omitted the worker's fixed-prefill generator wrapper;
that attempt and its restoration receipt are preserved separately.

[Measurements, ranges, policy counters and provenance](docs/speculative-extra-budget-model-v2.json),
[CPU/App regression checks](docs/speculative-extra-budget-preflight-v1.json).
<!-- onpu-speculative-extra-budget-model-v2:end -->

<!-- onpu-trained-gpu-kernel-profile-v2:start -->
## Current trained GPU kernel costs

The current Qwen3.5-2B/DFlash2 profile collected OpenCL event timestamps after
three unprofiled warmups per workload. Each diagnostic replays the last warmup's
fallback decisions so the added waits do not change the execution path. All
twelve requests retained the frozen IDs, and block/acceptance/fallback counts
matched the successful unprofiled control.

| Workload | Prefill GPU kernels (s) | Draft GPU kernels (s) | Verify GPU kernels (s) | Fallback GPU kernels (s) | All GPU kernels (s) | Vocabulary-head share |
|---|---:|---:|---:|---:|---:|---:|
| Counting | 1.659 | 1.760 | 3.577 | 0 | 7.173 | 23.25% |
| Short code | 3.053 | 1.400 | 2.737 | 0 | 7.352 | 17.20% |
| Explanation | 1.629 | 0.882 | 1.789 | 6.399 | 10.815 | 20.72% |

Totals also include observation, snapshot and restore kernels.

The vocabulary head uses FP32 activations and FP16 stored weights. Its full
248,320×2,048 shape accounts for 1.668 / 1.265 / 2.241 seconds of recorded GPU
kernel work across the three workloads. Counting also spent 0.965 seconds in
8-row 6,144×2,048 projections and 0.500 seconds in 8-row 2,048×6,144 projections
during verification. Matrix dimensions come from recorded buffer extents and
the kernel interfaces; no per-layer weight identity is inferred.

These serialized kernel times exclude copies, CPU work and gaps. They are not
complete-request latency measurements, and adding host wait time to GPU event
time would double-count work. Frequency readings varied. The table supplies
optimization priorities without changing the inference timing tables above.
The earlier workgroup sweep covered only the 6,144×2,048 shape and showed mixed
small differences; it did not qualify the full vocabulary head.

The collector passed a real GPU event/output check before model loading. Its
first attempt failed before inference because the collector omitted the name
field from the runtime's four-field argument signature. Both attempts retain
their own evidence; the successful run restored both original workers and
verified fresh replies.

[Kernel sources, dimensions, phase totals and provenance](docs/speculative-trained-gpu-profile-v2.json),
[Earlier limited workgroup sweep](docs/speculative-fp32-workgroup-operator-v1.json).
<!-- onpu-trained-gpu-kernel-profile-v2:end -->

<!-- onpu-vocabulary-row-tiling-model-v1:start -->
## Qualified two-row GPU GEMV and trained-model timings

The new kernel keeps two output rows live per work item and interleaves row
tiles within each column group. Each output retains its original 16 K lanes,
FP32 FMA sequence, component additions and ordered lane reduction. Dispatch is
limited to FP16 stored weights on the qualified Mali device/driver: the 8-row
248,320×2,048 head and 3/8-row 2,048×6,144 down-projection shapes. Other cases
retain their existing path. No extra packed weight copy is introduced.

The actual-checkpoint operator grid measured the selected 8-row head at
203.58 → 109.14 ms and down projection at 5.65 → 3.10 ms, with exact output and
weight bits. Six warmup sets and twelve measured sets used balanced forward
and reverse mode orders. Earlier workgroup/unrolling variants gave no material
gain for the currently used 1/8-row head cases; aggressive 8-row unrolling
regressed and was not integrated.

The whole-model comparison runs legacy and integrated kernels in separate
processes, forcing the legacy factory before capture in the control. Both use
the same trained Qwen3.5-2B/DFlash2 pair, configured context 8192, the three frozen
short prompts, and three full warmups plus three measured requests per mode.
The candidate process also measures ordinary decoding on the same resident pair.

| Workload | Ordinary (s) | Legacy speculation (s) | Two-row speculation (s) |
|---|---:|---:|---:|
| Counting | 10.39 | 8.86 | **7.95** |
| Short code | 8.21 | 8.58 | **7.80** |
| Explanation | **10.92** | 14.18 | 13.70 |

The observed speculative latency reductions versus the legacy kernels were
10.3%, 9.1% and 3.4%. The new counting and code medians were 23.5% and 5.1%
shorter than ordinary decoding. Explanation remains slower than ordinary.
Every one of the 54 warmup/measured sequences matched its frozen reference.
Runtime counters recorded 104 / 78 / 52 tiled-kernel calls per candidate
speculative request and zero in legacy/ordinary requests.

Timers include iterator cleanup and final GPU synchronization. State reset,
loading and graph warmup are excluded. The ordinary mode shares draft residency;
its memory is not an ordinary-only serving footprint. The control process ran
before the candidate process. Clock endpoints varied, and every measured sample
is retained. These are scoped core-model results, with natural EOS or a 32-token
budget; they do not change the canonical 128-input/64-output W8A8 table.

The integrated shader source matches the qualified prototype except for its
entry-point name. CPU/GPU/App checks passed 315 methods plus 125 subtests, Ruff
and mypy. Both original serving workers were restored with their exact options,
selection and settings and answered fresh requests. New-source HTTP, sampled
GPU, long-context/model-maximum and RKLLM quality/speed qualification remain open.

[Whole-model records, ranges and provenance](docs/speculative-vocabulary-row-tiling-model-v1.json),
[Operator grid](docs/speculative-vocabulary-row-tiles-v2.json),
[Integration checks](docs/speculative-vocabulary-row-tiling-preflight-v2.json),
[Rejected workgroup/unrolling variants](docs/speculative-vocabulary-fp32-operator-v1.json).
<!-- onpu-vocabulary-row-tiling-model-v1:end -->

<!-- onpu-draft-reusable-inputs-component-v2:start -->
## Reusable draft K/V input staging (component only)

The opt-in backend layout retains owned fixed-capacity proposal inputs. It
updates changed full-attention rows and refreshes sliding windows; reset,
rollback and failed writes invalidate reuse and clear stale padding. Native
rectangular copies use the existing in-order OpenCL queue. Unsupported storage,
profiling and capture use the Tensor fallback.

The trained Qwen3.5-2B DFlash2/shared-head component comparison streamed 67
synthetic six-tap feature appends through 8,192 rows. All K/V bits matched;
five proposal positions matched logits, hidden states and candidate IDs.
Thirteen proposal-input comparisons matched all padded bits and zero tails;
three sampled temperatures matched tokens and conditional probabilities.
The target body and HTTP API were not executed in this comparison.

Each row below uses three warmup pairs and six measured pairs, alternating
control/candidate order. Timers cover repeated unchanged-prefix `_inputs`
staging plus GPU synchronization. They exclude observation and complete
proposal/generation work.

| Committed prefix tokens | Pad/clone control (ms) | Native reusable inputs (ms) |
|---:|---:|---:|
| 128 | 16.55 | **1.45** |
| 2,048 | 16.10 | **2.87** |
| 4,096 | 14.62 | **2.84** |
| 8,086 | 16.07 | **2.84** |

The first Tensor-assignment variant passed parity but was 11.6–14.6% slower in
these staging-only measurements; it was not enabled. The native follow-up
recorded 304 copy commands and 503,361,536 logical input-copy bytes. Fixed
proposal-input capacity is still 29,360,128 bytes alongside committed K/V.
These counters exclude observation copies, attention scratch, model traffic
and total RSS; they do not establish a memory-fit or generation-speed claim.

CPU checks passed 61 methods plus 56 subtests; eight existing explicit-hardware
cases were skipped in the CPU run. Three Mali fixtures passed, including partial
Tensor-write recovery and native enqueue-failure/retry. Full Ruff and mypy over
263 backend sources passed. Both original serving workers were restored with
fresh replies, while the NPU worker remained loaded throughout each GPU lease.

The option defaults off and the app does not enable it. Whole-model and current
HTTP qualification, model-maximum context and RKLLM quality/performance remain
open. The canonical W8A8 table is unchanged.

[Native-copy results and provenance](docs/speculative-draft-reusable-inputs-component-v2.json),
[Slower Tensor-assignment result](docs/speculative-draft-reusable-inputs-component-v1.json).
<!-- onpu-draft-reusable-inputs-component-v2:end -->

<!-- onpu-draft-reusable-inputs-model-v1:start -->
## Native draft-input copies: full-target comparison

A single resident Qwen3.5-2B/DFlash2 pair compared ordinary decoding, the
current pad/clone proposal inputs and native reusable inputs. Both proposal
graphs were kept resident. Each workload/mode used three warmups and three
measurements with balanced execution orders, configured context 8192 and a
32-token reply budget. Actual prompts contain 30/36/27 tokens; natural EOS
ends counting/code at 30/18 outputs and explanation reaches 32. These are
FP16-runtime core measurements, separate from the W8A8 table.

All 54 warmup/measured sequences matched their frozen IDs. Both speculative
modes used the same adaptive-fallback reference as the serving worker. Timers
include iterator exhaustion/cleanup and final synchronization; loading and
state reset are excluded.

| Workload | Ordinary wall (s) | Current speculation (s) | Native-input speculation (s) |
|---|---:|---:|---:|
| counting | 10.27 | **7.37** | 7.45 |
| short_code | 8.13 | **7.46** | 7.50 |
| explanation | **10.80** | 13.16 | 13.20 |

Prefill proxies include first-token work. Decode rates include cleanup after
the first output; values below are current speculation / native-input candidate.

| Workload | Prefill proxy (tok/s) | Decode full cost (tok/s) |
|---|---:|---:|
| counting | 17.34 / 17.01 | 5.14 / 5.12 |
| short_code | 11.36 / 11.45 | 3.96 / 3.92 |
| explanation | 15.65 / 15.66 | 2.71 / 2.70 |

The native candidate's complete-request medians were 1.12%, 0.54% and 0.34%
higher than control. Code/explanation sample ranges overlap; counting ranges
are separate in these three measurements. GPU clock observations span 300 MHz
to 1 GHz, so the small differences do not establish their cause. Faster isolated
input staging did not yield a demonstrated generation gain. The app continues
to leave `reuse_prefix_inputs` off. Model-maximum context, current-source HTTP
qualification and RKLLM quality/performance remain open.

The child exited successfully and every strict data-validator gate passed.
The original controller exited 2 because its 269-entry package scan was compared
with the report's 270-entry map, which additionally pins the timing/reset helper.
The original job/failure remains unchanged. Independent data audit and separate
full-map revalidation verify the complete map, helper hash and all 314 frozen
pins. Both original workers were restored and answered fresh requests; the
normal server was not restarted. Two earlier harness attempts are preserved:
one prefill-bound mismatch and one canceled before measurement to restore the
worker's adaptive policy. Neither supplies published timing results.

[Full-target records, ranges and corrected source validation](docs/speculative-draft-reusable-inputs-model-v1.json),
[Separate faster staging component](docs/speculative-draft-reusable-inputs-component-v2.json).
<!-- onpu-draft-reusable-inputs-model-v1:end -->

<!-- onpu-q8-short-head-operator-v4:start -->
## Short Q8 vocabulary projections (operator qualification)

The new opt-in `gemv_q8_rows` reconstructs FP16-rounded Q8_0 weights and
retains the dense FP32 GEMV's 16 K lanes, component additions and ordered lane
reduction for capacities 1–8. It rejects FP16 activations, whose existing
consistent-decode path rounds each product differently. Existing model and app
projection dispatch is unchanged.

The public operator selects the measured g2/t8 geometry only for eight rows,
the 248,320×2,048 vocabulary matrix and the qualified Mali device/driver. Other
shapes retain its original geometry. The direct paired test below uses the
actual tied Qwen3.5-2B embedding/output weight, six warmup pairs and twelve
measured pairs per capacity, with alternating order. Timers cover the complete
operator call plus GPU synchronization.

| Row capacity | Dense FP16 storage (ms) | Q8 storage, FP16-rounded values (ms) |
|---:|---:|---:|
| 1 | 53.70 | **34.77** |
| 3 | **55.39** | 57.03 |
| 8 | **113.43** | 119.06 |

All 54 pairs had identical FP32 output bits and argmaxes, with finite outputs.
Runtime kernel-name counters confirm the public path used the expected t1,
t3 and tuned t8/g2 kernels. Three Mali fixtures also passed, including symbolic
row rebinding, NaN padding, partial columns and all experimental geometries.
CPU checks passed seven methods plus 24 subtests; Ruff and mypy over 263
backend sources passed.

The one-row case reduced latency by 35.2%. Three- and eight-row paired medians
were 3.0% and 5.0% higher than dense, so no general projection or inference win
is declared. Earlier balanced six-variant grids found an eight-row Q8 median
below their dense control; that apparent win did not reproduce in this direct
paired public-operator cohort. Each cohort remains separately recorded; clock
variation and workload mixing prevent a cross-cohort before/after claim.

Raw matrix storage is 540,344,320 bytes versus 1,017,118,720 bytes for dense
FP16, but both matrices are resident in this comparison. Current head attachment
also retains the dense embedding/output wrappers. Releasing that dense storage
requires separate shared raw-embedding/head integration; these byte counts do
not establish a whole-model RAM saving or model-maximum fit.

This is Q8 storage with FP16-rounded weights and FP32 arithmetic, not W8A8.
No target body, draft, API, long-context request, SDK quality comparison or
whole-model speedup was qualified here. The normal NPU worker stayed loaded;
the original GPU worker was restored with its exact options, and both workers
answered fresh requests. The normal server was not restarted.

[Direct public-operator results and activation proof](docs/benchmark-mali-q8-short-head-operator-v4.json),
[First untuned operator cohort](docs/benchmark-mali-q8-short-head-operator-v1.json),
[First geometry grid](docs/benchmark-mali-q8-short-head-operator-v2.json),
[Final bounded geometry grid](docs/benchmark-mali-q8-short-head-operator-v3.json).
<!-- onpu-q8-short-head-operator-v4:end -->

<!-- onpu-shared-q8-table-model-api44:start -->
## Shared Q8 embedding/head: trained model and API

The opt-in replacement shares one owned Q8_0 allocation between native token
lookup and the bounded FP32 vocabulary head. Its `weight` is a real lazy FP16
dequantization view. Native requests leave that view unrealized; reading and
explicitly realizing it still produces the correct dense values. Replacement
runs after Mali configuration and before warmup/capture, with tied/unpacked
FP16, residency, state and graph guards. Default ordinary profiles are unchanged.

The real target comparison ran dense control then shared-table candidate in
separate processes. Both kept the same dense body kernels and trained draft,
configured context 8192, actual prompts 30/36/27 and natural EOS or a 32-token
budget. Each workload/mode/variant used three warmups and three measurements.
All 72 output sequences matched frozen references. Speculation retained the
worker's 128-token prefill and adaptive fallback calibration.

| Workload | Dense ordinary (s) | Shared ordinary (s) | Dense speculative (s) | Shared speculative (s) |
|---|---:|---:|---:|---:|
| counting | 10.36 | 9.71 | 7.91 | **7.88** |
| short_code | 8.21 | 7.85 | 7.83 | **7.74** |
| explanation | 10.96 | **10.28** | 13.71 | 13.02 |

The observed ordinary-request medians were 4.4–6.2% shorter and speculative
medians 0.5–5.0% shorter. The counting/code speculative sample ranges overlap.
Clock variability and control-before-candidate ordering limit causal/general
speed claims. Explanation remains faster with ordinary decoding.

Prefill proxies include first-token work; decode includes cleanup after the
first output. The shared-table candidate measured:

| Workload | Ordinary prefill proxy (tok/s) | Ordinary decode (tok/s) | Speculative prefill proxy (tok/s) | Speculative decode (tok/s) |
|---|---:|---:|---:|---:|
| counting | 17.62 | 3.62 | 16.97 | 4.77 |
| short_code | 11.43 | 3.62 | 11.43 | 3.69 |
| explanation | 15.43 | 3.63 | 15.72 | 2.74 |

In the actual model the old tied allocation's weakrefs died before inference,
and lookup/head retained 540,344,320 raw bytes instead of the 1,017,118,720-byte
dense matrix. The lazy dense view stayed unrealized through calibration and all
requests. Lifetime peak RSS is recorded per process; loading, mappings and draft
residency are included. These observations do not establish whole-service RAM
savings or model-maximum fit. Admission reserve and the 8192 context cap remain
unchanged. Arithmetic/precision is not W8A8; the canonical SDK table is unchanged.

The V44 private HTTP run then qualified the current worker hook on the pinned
experimental target/SHA and Mali-LODX r0p0 driver 2.1. Other profiles/devices keep
their existing path. All ten short controls passed: forced cache reuse 31/55,
matched off/auto cached responses, cache disabling, repeated cold reference,
sampled temperature-0.6 scoped stop, wrong-ID preservation, DONE/ready and exact
greedy recovery. Every forced request reported one shared raw table, resident
raw storage, an unrealized logical dense view and zero projected-feature history.
App checks passed 307 methods plus 23 subtests (330 JUnit cases), with no errors,
failures or skips, and full Ruff. Both original workers were restored with their
exact options/selection/settings and answered fresh requests; normal server not
restarted.

This qualifies short functional HTTP serving. New-layout full-8192 API boundary,
model maximum 262144, broad sampled-distribution/output-quality coverage and
RKLLM parity remain open. Prior V41 long timings belong to a different frozen
layout. Core times above are not transferred into API or SDK speed claims.

[Trained dense/shared target comparison](docs/benchmark-mali-q8-shared-table-model-v1.json),
[Ownership and numeric component proof](docs/benchmark-mali-q8-shared-table-component-v1.json),
[Current-source V44 API proof](docs/speculative-shared-q8-table-api-v44.json).
<!-- onpu-shared-q8-table-model-api44:end -->

<!-- onpu-shared-q8-long-api46-attempt:start -->
## Current shared-Q8 long API attempt

The [V46 attempt](docs/speculative-shared-q8-long-api-v46-attempt.json) reached an
8,081-token forced request, reused 8,049 tokens and executed one seven-token
proposal block. It accepted zero draft tokens and stopped after visible `2` plus
EOS, despite a requested upper budget of 16. The harness required exactly 16
visible tokens and stopped before matched ordinary decoding, cancellation,
recovery or boundary controls. This is **not a long API qualification**.

The cold 8,048-token seed took 424.36 seconds to first output: **18.96 prefill
proxy tok/s**. The cached request processed 32 new prompt tokens at a **16.31
tok/s prefill proxy** and took 7.21 seconds overall. Each returned one visible
token, so neither establishes sustained decode throughput or a speed win.
The shared raw table remained resident, its logical dense view unrealized, and
projected feature history zero. The 8,192 cap and admission reserve were unchanged.

The next comparison must honor EOS as well as the output cap, compare exact
ordinary output from the same seed, and account for EOS in the processed cache.
It must also avoid interleaving ordinary work before testing the speculative
cache, since that deliberately invalidates the draft's cache identity.
Both original workers were [restored and freshly verified](docs/speculative-shared-q8-long-api-v46-closure.json); the normal server was not restarted.
<!-- onpu-shared-q8-long-api46-attempt:end -->

<!-- onpu-fallback-prefix-retention-v1:start -->
## Long-context fallback prefix retention candidate

The [V47 run](docs/speculative-shared-q8-long-api-v47-attempt.json) changed the
8,048-token seed to explicitly request one digit. Its cached 8,081-token follow-up
then produced all 16 visible tokens, proposed 14 draft tokens and accepted 8.
After two rounds the measured-cost policy switched to ordinary decoding for
6 tokens. The draft did not observe those fallback inputs, so finalization
cleared its reusable prefix. The probe stopped on its incorrect assumption
that every completed forced request retains a full draft prefix. Matched ordinary,
cancellation, recovery and boundary controls did not run; full qualification is false.

| Observed request | New prompt tokens | Prefill proxy (tok/s) | Decode (tok/s) | Visible output tokens |
|---|---:|---:|---:|---:|
| Cold seed | 8,048 | 18.77 | — | 1 |
| Cached forced follow-up | 32 | 15.91 | 2.24 | 16 |

These are single-request FP16-arithmetic observations with Q8 weight storage,
not W8A8 results, a repeated timing protocol or an RKLLM win. Both original
workers were restored and answered fresh requests; the normal server was not restarted.

The new backend-only `retain_fallback_prefix=False` option can observe existing
fallback features and retain the processed target/draft prefix. It requires
`reuse_prefix=True`, preserves the unprocessed final token in deferred mode,
and defaults off. The app does not enable it. CPU checks cover both fallback
modes, strict continuation, EOS, cancellation, close, observation errors,
unchanged target-forward counts and early anchors. The trained-model study below measures overhead and combined cost for these
short prompts. API and long-context qualification remain pending.
<!-- onpu-fallback-prefix-retention-v1:end -->

[Fallback-prefix candidate CPU evidence](docs/speculative-fallback-prefix-retention-cpu-v1.json):
28 targeted methods plus 31 subtests passed (two GPU-only skips), all 330 app
JUnit cases passed, mypy checked 264 sources and full Ruff passed. The option
remains disabled in the app; the trained-model study below measured mixed costs.

<!-- onpu-fallback-prefix-retention-trained-v1:start -->
## Trained fallback-retention comparison

The [trained-pair experiment](docs/speculative-fallback-prefix-retention-model-v1.json)
completed 72 requests on the shared-Q8 Qwen3.5-2B/DFlash2 pair. Each of two
workloads ran three warmup and three measured rounds across three rotating arms.
Every seed matched its frozen IDs, and every retained forced follow-up matched
ordinary decoding from the same cached target prefix. Retention preserved 59
processed tokens for counting and 58 for explanation, including the deferred
pending-token contract, without adding seed target-forward calls.

Median combined seed + follow-up latency, seconds (lower is better):

| Workload | Discard draft, forced follow-up | Retain draft, forced follow-up | Discard draft, cached ordinary follow-up |
|---|---:|---:|---:|
| counting | 15.079 | 13.828 | **12.391** |
| explanation | 22.431 | 23.563 | **16.761** |

Retention reduced combined counting time by 8.30% versus the old forced path,
but increased explanation time by 5.05%. Cached ordinary follow-ups had the
lowest combined cost in both workloads. The option stays **off in the app**.
The added seed observation cost is included; a faster follow-up alone is not
counted as an end-to-end win.

The seed fallback reference was deliberately 1e-12 seconds/token to force the
path under test; this is not the calibrated API policy or an RKLLM benchmark.
Raw generated ID counts include EOS. Actual seeds were 30/27 prompt tokens and
follow-ups 90/82; allocated context was 8192. This does not qualify actual 8K or
model-maximum execution, API serving, broader quality or general speed.

The child exited 0 and passed strict validation. The historical owner exited 2:
its copied completion gate still expected two processes although this protocol
uses one process with three internal arms. That failure is preserved. A separate
single-process revalidation (path and hash in the proof)
verified all required data; the proof links exact paths and hashes. Both original
workers were restored and answered fresh requests; the normal server was not restarted.
Follow-up prefill proxies in tok/s (new prompt tokens / raw first-token latency):

| Workload | Discarded forced | Retained forced | Cached ordinary |
|---|---:|---:|---:|
| counting | 19.64 | 17.89 | 18.16 |
| explanation | 17.93 | 13.94 | 14.14 |

Cold forced follow-ups process all 90/82 prompt tokens; cached follow-ups process
31/24 new prompt tokens. These rates cover different amounts of prefill work and
are not a general throughput ranking.
<!-- onpu-fallback-prefix-retention-trained-v1:end -->

<!-- onpu-fallback-feature-batching-v2:start -->
## Batched fallback feature observations

The backend can now batch up to eight completed fallback feature rows with
`retain_fallback_prefix=True, fallback_observation_batch_size=8`. Default size
remains one and the app does not enable retention. Only captured feature rows
are cloned immediately from expiring target graph buffers; logits/hidden outputs
are not copied or fabricated. Feature-only DFlash observation uses contiguous
rows, flushes the final tail before reuse, and leaves the final deferred input
unprocessed. Cancellation, close and errors discard the queue and invalidate
reuse. Legacy reset-failure behavior is preserved.

CPU checks passed 305 methods plus 293 subtests, with 35 skips; all 330 app JUnit
cases passed. Mypy checked 264 sources and full Ruff passed. App checks used a
GPU-only temporary lease after the broad CPU suite briefly left little free RAM;
the NPU stayed loaded, and original serving was restored and freshly checked.
[CPU/source and lifecycle proof](docs/speculative-fallback-prefix-batching-cpu-v1.json).

The [trained v2 comparison](docs/speculative-fallback-prefix-retention-model-v2.json)
completed 72 requests: two workloads, three rotating arms, three warmups and
three measured rounds. Seeds retained frozen EOS-aware IDs, all retained
follow-ups matched the cached ordinary oracle, and target/fallback call counts
were unchanged. Batching retained the same processed prefix with at most eight
owned rows. The queue peaked at eight rows; total copied bytes per seed were
638,976 for counting and 1,327,104 for explanation (total traffic, not peak RAM).

Median combined seed + follow-up seconds, lower is better:

| Workload | Scalar retention | Batch of eight | Cached ordinary follow-up |
|---|---:|---:|---:|
| counting | 13.670 | 12.577 | **12.406** |
| explanation | 23.646 | 20.809 | **16.819** |

| Workload | Observation calls scalar / batch | Seed observation seconds scalar / batch | Combined reduction vs scalar |
|---|---:|---:|---:|
| counting | 13 / 2 | 2.019 / 0.913 | 8.00% |
| explanation | 27 / 4 | 3.809 / 1.432 | 12.00% |

All follow-ups reused the same 59/58-token target prefixes and processed 31/24
new prompt tokens. Follow-up prefill proxies, tok/s (new tokens / raw first-token
latency):

| Workload | Scalar retention | Batch of eight | Cached ordinary |
|---|---:|---:|---:|
| counting | 17.89 | 17.89 | 18.14 |
| explanation | 13.93 | 13.92 | 14.14 |

Batching improved both scalar-retention workloads, but cached ordinary decoding
still had the lowest combined cost. The app keeps retention off. This experiment
forces seed fallback with a 1e-12 seconds/token reference; it is not calibrated
API routing, an RKLLM/W8A8 benchmark, full-8K/model-maximum execution or broad
quality qualification. Seeds were 30/27 prompt tokens; context allocation was 8192.

The original frozen v2 validator incorrectly required the *post-follow-up* draft
prefix to equal the seed prefix. Actual valid lengths grew from 59/58 to 98/89.
The child exited 0; strict parent validation failed and owner exited 1. Those
failures and files remain preserved. A corrected standalone validator checks
`follow_input + generated_outputs - pending_last_token`, rejects stale/missing/
incorrect counters and altered oracle IDs, and passes every scoped gate. An
independent audit verifies all 327 pins and the corrected contract. Exact paths
and hashes are in the proof; no raw result was rewritten. Both original workers
were restored and answered fresh requests; the normal server was not restarted.
<!-- onpu-fallback-feature-batching-v2:end -->

<!-- onpu-forced-batched-retention-api48:start -->
## Current forced-retention API: short and near-8K qualification

This V48 status supersedes earlier app-off/pending notes only for explicitly
forced requests on the measured profile. Earlier cohorts remain historical;
automatic/off behavior and the default loaded-model setting are unchanged.

The [V48 source-bound API proof](docs/speculative-forced-batched-retention-api-v48.json)
passed the original validator without correction: 19 gates, 327 pins, 13 short
non-stream controls, six long non-stream requests, two scoped sampled cancellations
and one budget rejection. All 341 App JUnit cases passed. Explicit `force` on the
measured shared-table profile enables fallback-prefix retention with batch size 8;
backends without the required capabilities retain their previous configuration.
Automatic speculative cold requests reset to non-retaining scalar observations;
cached automatic requests remain ordinary, as in the measured cost policy.

Single-request long API observations (prefill proxy = new prompt tokens / TTFT):

| Case | Prompt tokens | Cached tokens | Visible outputs | Prefill proxy (tok/s) | Decode (tok/s) | API wall (s) |
|---|---:|---:|---:|---:|---:|---:|
| Cold forced seed | 8,048 | 0 | 1 | 18.43 | — | 438.850 |
| Cached forced decode | 8,081 | 8,049 | 16 | 16.12 | 2.31 | 9.252 |
| Cold recovery after cancellation | 8,129 | 0 | 16 | 17.06 | 2.39 | 482.826 |
| Cached automatic boundary | 8,191 | 8,144 | 1 | 12.46 | — | 3.825 |
| Cold forced seed for ordinary control | 8,048 | 0 | 1 | 16.91 | — | 476.794 |
| Cached ordinary control | 8,081 | 8,049 | 16 | 14.82 | 3.22 | 6.871 |

The forced cached request proposed 14 and accepted 8 tokens. Five fallback inputs
were observed in one batch, retaining 8096 processed rows while leaving the final
generated token pending. After sampled cancellation the recovery correctly began
with zero cached tokens and produced 16 outputs, retaining 8144 processed rows.
The exact 8191+1 automatic boundary reused those 8144 rows; requesting two outputs
instead returned 400 without replacing completed metrics. Recreated seed history
then gave exactly the same 16-token response under ordinary decoding.

These are functional single-request observations, not repeated speed measurements
or an RKLLM comparison. Context allocation was 8192; model maximum 262144 remains
unqualified. Broad sampled output/probability quality and forced exact/full-all-mode
8192 boundary execution are separate pending scopes. The interrupted stream's exact
cached-token count is not exposed, although strict extension and scoped stop were
checked. Both original workers were restored with exact options/selection/settings
and answered fresh requests; the normal server was not restarted.
<!-- onpu-forced-batched-retention-api48:end -->

<!-- onpu-context-capacity-small-request-v1:start -->
## Context capacity allocations: small-request characterization

The [source-bound capacity experiment](docs/speculative-context-capacity-allocation-v1.json)
completed four frozen small requests per configured capacity: counting at 30 input
tokens and explanation at 27, each ordinary and speculative. All 16 output sequences
matched their frozen EOS-aware references. Target KV, prepared attention workspace
and draft proposal capacities were checked against source formulas. These are
allocation and early-prefix execution checks, **not full 16K/32K/64K prompt tests**.

| Configured capacity | Target KV capacity (MiB) | Draft proposal input capacity (MiB) | Lifetime process peak RSS (GiB) | Minimum available RAM (GiB) |
|---|---:|---:|---:|---:|
| 8,192 | 96 | 28 | 7.788 | 4.803 |
| 16,384 | 192 | 44 | 7.908 | 4.506 |
| 32,768 | 384 | 76 | 8.236 | 4.156 |
| 65,536 | 768 | 140 | 9.156 | 3.237 |

The 2 GiB reserve was preserved. Best-effort buffer inventories, process RSS,
GlobalCounters and system available RAM are distinct metrics; the listed tensor
capacities do not sum to total peak RAM. At 16K and above, `mali.configure` also
prepares a 64-query workspace. This probe explicitly wrapped ordinary generation
to 128 to match speculative prefill; the 64 slot is reported unrealized. Its logical
capacity must not be presented as measured resident memory.

The initial 16K child exited 0 and all four requests matched, but its frozen checker
incorrectly expected only 1/8/128 workspaces. That failed validation and parent
exit 1 are preserved. The source-derived corrected checker requires 1/8/64/128,
rejects a missing 64 slot, and passes 8K/16K data. A second lease tested only the
remaining 32K/64K cases with that contract and exited 0. Both leases restored the
original workers, options, selection and settings, with fresh serving replies.

The served API remains capped at 8192 for this experimental pair. The declared
model maximum 262144 still needs total-peak accounting, scaled admission and actual
long-prefix quality/latency checks. The enumerated logical capacities alone grow
to 4.883 GiB at model maximum (4.716 GiB above 8K), but exclude weights, graph arenas,
allocator/driver memory and other scratch. They cannot prove fit. Before any API
extension, ordinary/speculative prefill grouping must be aligned and the 64-row
observation path qualified if using the larger-context default.
<!-- onpu-context-capacity-small-request-v1:end -->

## Actual 16K-prefix core diagnostic

The selected 64-token path completed a 16,256-token prompt at actual context
16,384. Cold ordinary/speculative and cached ordinary/speculative cases each
emitted 16 identical output IDs within their pair. The cached control restored
the same 16,271-token target prefix and recurrent state. Core cancellation after
3 outputs released the lock; both short recovery paths matched frozen IDs. All
seven cases passed the original validator and an independent source/artifact
audit.

| Case | Prompt tokens | Cached tokens | TTFT(s) | Uncached prefill proxy(tok/s) | Decode(tok/s) | Request(s) |
|---|---:|---:|---:|---:|---:|---:|
| Cold ordinary | 16,256 | 0 | **968.662** | **16.78** | **2.87** | **973.890** |
| Cold speculative | 16,256 | 0 | 1102.276 | 14.75 | 1.72 | 1111.006 |
| Cached ordinary | 16,274 | 16,271 | **2.360** | **1.27** | **3.10** | **7.202** |
| Cached speculative | 16,274 | 16,271 | 2.392 | 1.25 | 2.03 | 9.787 |

Lower TTFT and request time are better; higher throughput is better. The ordinary
case was faster in both single-request comparisons, so speculation is not a
speed win here and should not be promoted as an automatic speed basis. The
cached rows have only 3 uncached suffix tokens; their prefill proxy includes
first-token work and is not comparable to a full-prompt prefill rate. Decode
includes iterator cleanup and synchronization. These are single diagnostic
requests with short startup warmup, not repeated benchmark results.

The 64-row observation graph ran 257 times including startup; retained projected
feature history stayed at zero. Child lifetime peak RSS was 7.578 GiB; the parent
monitor's minimum available RAM was 5.055 GiB, with the 2 GiB reserve preserved.
These values do not prove model-maximum fit. Both original workers were restored
and answered fresh requests.

The experimental DFlash2 API cap remains 8K. HTTP/API16K, sampled16K, a fresh
probability audit, broad quality, model maximum 262,144, benchmark qualification
and RKLLM speed/quality remain unqualified. See the [raw-backed diagnostic and
lifecycle evidence](docs/speculative-actual16k-core-v1.json).

## GPU/NPU shared-buffer projection operators

An experimental projection path packs GPU activations directly into imported
Rockchip buffers, runs the existing blocking NPU matrix runtime, and unpacks the
result into GPU memory. Each shape used three distinct inputs, three warmups and
nine rotated measured calls per implementation. All 144 numerical comparisons,
20 rejection checks and post-guard recoveries passed. Shared-path output bits
matched the existing NPU copy path, with zero measured NPU allocations.

| Shape (M × K × N) | GPU, FP32 activations(ms) | NPU copy, FP16 activations(ms) | NPU shared, FP16 activations(ms) | Shared speedup over NPU copy |
|---|---:|---:|---:|---:|
| 64 × 2048 × 2048 | 16.854 | 6.958 | **2.354** | 2.96× |
| 64 × 2048 × 6144 | 23.430 | 8.978 | **3.455** | 2.60× |
| 64 × 2048 × 12288 | 33.177 | 11.296 | **5.391** | 2.10× |
| 64 × 4096 × 2048 | 11.771 | 13.114 | **4.273** | 3.07× |

All paths use FP16 weights and FP32 outputs. The two NPU paths use the same
FP16-rounded activations; the GPU comparison uses FP32 activations. The latter
is a different arithmetic contract, so its ratio is not a precision-matched
model speedup. The bit-identical NPU comparison shows a 2.1–3.1× reduction in
steady-state call latency.

Times include per-call packing, cache/queue synchronization, finite-value
validation, NPU execution and GPU unpacking/completion. One-time weight
preparation, imports, allocation, compilation and validation readback are
excluded. These random operator inputs do not establish model output quality.

The helper is experimental and imperative; it is not installed in serving or
recorded by TinyJit. A JIT-visible bridge plus full-model quality/performance
checks is required before model integration. Both original workers were restored
and answered fresh requests. [Raw records, source pins and audit](docs/benchmark-gpu-npu-shared-prefill-operator-v1.json).

Portable source, validators and the four historical records are now included in
the backend at `extra/rockchip/shared_prefill/`. The helper matches the measured
source byte for byte. Packaging and CLI checks used no devices; the portable
wrapper has not been rerun on hardware.

<!-- onpu-expert-activation-residual-status-v1:start -->
### NPU expert activation-residual qualification status

The initial failed qualification is superseded by the completed v5 run above.
The compact fixture now prepares its sliced atlas on CPU before upload. A
bitwise-verified intermediate trace identified separate-product versus fused
rounding in residual dequantization; an explicit FMA now matches the independent
CPU recipe. No tolerances or admission gates changed. Qualification passes
95 CPU tests and 86 subtests, mypy, Ruff, two hardware operator tests with nine
subtests, all four synthetic model modes, and the wide vocabulary integer checks.

The trained residual candidate measures 165.93 prefill proxy tok/s and 33.28
decode tok/s, but fails the local relative-logit RMS gate (0.054358 versus 0.01).
It remains off by default and the prior preferred model row is retained. Both
original serving models were restored and answered fresh requests.
[Current trained result and restoration](docs/benchmark-npu-experts-activation-verification-v5.json).
[Historical failed checks](docs/benchmark-npu-expert-activation-residual-status-v1.json).
<!-- onpu-expert-activation-residual-status-v1:end -->

<!-- onpu-expert-firstdiff-v2:start -->
### Expert-to-attention numerical boundary

Two diagnostic traces preserve all 32 teacher logit vectors bit for bit against
their respective untraced runs. First-MoE outputs differ by about 0.01–0.02%,
while the next MoE input differs by about 0.69%. The boundary trace locates
amplification at the intervening dynamic INT8 quantizers and attention path.
A 0.0105% attention-input difference flips 131 of 163,840 prefill codes by one;
the QKV output difference becomes 0.0807%, attention output 0.2751%, attention
output projection 1.0279%, and the following normalized input 0.6866%.

Independent CPU reconstruction of the layer-2 QKV weights predicts every changed
integer sum exactly: 491,520 prefill sums and 3,840 decode sums. Decode changes
only one of 1,280 input codes at that first quantizer. Static weight scales and
FP32 dequantization also match exactly. This rules out incorrect NPU integer
products at this boundary; small expert arithmetic differences are amplified
through later quantization. The original logit gate remains failed.

These captures use shortened diagnostic generation and provide no new throughput
or comparable-quality claim. Preferred timing rows remain unchanged. Both original
serving models were restored and answered fresh requests.
[Early expert boundaries](docs/benchmark-npu-expert-firstdiff-v1-verification.json).
[Quantizer/attention boundary and independent integer verification](docs/benchmark-npu-boundary-firstdiff-v2-verification.json).
<!-- onpu-expert-firstdiff-v2:end -->

<!-- onpu-gpu-ffn-integration-status-v1:start -->
### NPU/OpenCL FFN integration: historical qualification failures

The optional `ONPU_FFN_GPU=1` integration remains disabled by default. The earlier
standalone **1.50× FFN-chain speedup** is an operator result, not a whole-model win.
These early attempts did not pass hardware numerical qualification, so no new
Qwen3 control/candidate timing was accepted at that point. The later v5 comparison
below resolves the numerical and dispatch failures; preferred rows remain unchanged
because the integrated candidate is slower in prefill.

| Integration attempt | Observed result |
|---|---|
| CPU scale arguments | Stopped at unsupported CPU-to-Rockchip buffer mapping. |
| All-device arguments | Stopped when an NPU output slice required an unavailable generic renderer. |
| Direct tile outputs | Reached GPU execution, then failed exact CPU packed-payload comparison; the first reported mismatch is one byte in a scale header (index 56: 35 versus 36). |

The six-buffer implementation uses DMA-buffer imports and writes each NPU input
tile directly. CPU checks pass: 41 tests, 9 hardware skips, 66 subtests; type checking
passes for 280 source files and Ruff passes. Native replay, trained-model equality,
and model speed were unqualified in these early attempts. The later v5 result
resolves numerical equality and replay for its checked workload; no exact-output
check was relaxed. Both original serving
models were restored and answered fresh requests after each attempt.
[Qualification failures, source hashes and restoration evidence](docs/benchmark-gpu-ffn-integration-status-v1.json).
<!-- onpu-gpu-ffn-integration-status-v1:end -->

### GPU FFN rounding arithmetic trace v5

The failing synthetic CPU/OpenCL trace exposed quotient/activation rounding
differences; the corrected v5 division trace has zero bit mismatches across
gate, up, exp argument, exp2, denominator, quotient and activation for eight
128×3072 cases. Its activation-derived scale bits also match the compiled CPU
FFN scale path in all eight cases. CPU checks pass 41 tests, 9 skips and 66
subtests; mypy passes 280 files and Ruff passes.

This is operator arithmetic evidence only: no NPU is used and no timing is
qualified. The historical GPU integration-v1 failure remains retained; this
trace does not supersede it. The v4 hardware qualification did not pass: its
changed payload/scale/down integer and native replay checks passed on eight
inputs, but its final captured GPU-call count was 3 instead of the required 1;
no model timing arms ran.
The separate CPU probe shows three separately realized outputs capture three
calls, while grouped realization captures one with identical outputs. The separately validated v5 model comparison below supersedes these integration failures: it passes the hardware and local exact-output gates, but is slower in prefill.
The feature remains off by default. No model timing, quality or RKLLM win is
claimed.
[Traces, leases, CPU checks, historical failure and v4 status](docs/benchmark-gpu-ffn-rounding-status-v2.json).


### Qwen3 direct NPU/OpenCL FFN ABBA v5

Residual-corrected GPU division and grouped output realization now pass the
full eight-input NPU/OpenCL/NPU test: both packed tiles, scale bits, downstream
integer references, input rebinding, native replay and exactly one GPU dispatch.
The four-process control/candidate/candidate/control model comparison also
completes all three warmups and three measured 128-input/64-output requests
per process at context 512.

| Aggregate role (six measured requests) | TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---:|---:|---:|
| Control | 284.24 | 450.32 | 37.5766 |
| Candidate | 309.32 | 413.81 | 37.8200 |

All four processes preserve 32 full-vocabulary teacher vectors bit for bit and
all 24 generated sequences. Candidate prefill is slower than its matched control;
decode uses the unchanged CPU/NPU path and is nearly unchanged. The candidate
records 28 GPU FFN calls in prefill and zero in decode. Native FROM_DEVICE
invalidation stays disabled in both roles. The earlier standalone 1.50× chain
result does not predict this integrated full-model result.

`ONPU_FFN_GPU` remains off by default and the older preferred Qwen3 row is retained.
The arithmetic and dispatch failures above are historical; they are resolved
for this qualified workload, while performance remains unsuccessful. Four valid
timing variants are added (80 total). Local numerical equality does not establish
held-out, HF FP16, or comparable RKLLM quality. Both original serving sessions
were restored and answered fresh requests.
[Raw reports, comparisons, source hashes and restoration](docs/benchmark-qwen3-gpu-ffn-verification-v5.json).

A read-only follow-up on the existing GDB capture verifies a DPU conversion
source at BO offset 0x420000 and destination at 0x840000. That destination
matches the next FP16 task's CNA register used as RHS by the local renderer.
This establishes address linkage only: buffer bytes, tensor semantics and
packing equivalence require a fresh bounded payload capture before any port
or speed claim.
[Captured addresses and source hash](docs/benchmark-dpu-conversion-address-inventory-v1.json).


### CPU/OpenCL host-attention diagnostics v1–v6

Six FP32 OpenCL prototypes directly import owned, page-aligned CPU Tensor mmaps.
All 288 numerical cases pass the same relative-RMS limit of 1e-5, including partial
prompts, longer prefixes and masked future NaNs. The largest observed error is
below 6e-7. These tests do not establish bitwise equality or comparable model quality.

Query/GQA reuse improves some larger-prefix operator cases: the four-query version
records paired CPU/GPU ratios of about 1.25 at end 256 and 1.67 at end 512. The
initial 128-token case does not show a robust benefit, and 17-row partial prompts
lose. Early GPU samples often differ substantially from later samples; CPU/GPU
frequencies vary and memory stays at 528 MHz in these isolated tests, whereas
mixed NPU model runs record 2.112 GHz. These measurements are not substitutes for
full-model request timing. These CPU-backed adaptations are not enabled in serving.

Independent checks found:

- The old and current CPU attention generators compile to byte-identical ELF for
  the checked one-row and 128-row Qwen3 shapes on the current toolchain.
- Native quantizer input writes into owned NPU memory are 7–12% faster than normal
  CPU packing plus copying across six tested shape/sync combinations, with identical
  payload and scale bits. This rules out that mechanism as a demonstrated regression
  in those isolated cases; it is not a model speed claim.
- Idle-priority CPU wake workers, with or without explicit attention-worker placement,
  did not establish a useful speed benefit in the simulated prefill sequence and remain unselected.

A controlled maximum-clock comparison needs an administrator-held frequency lease.
The reviewable helper changes only supported minimum-frequency requests and restores
them afterward; the agent has not applied it. Model rows and all 80 valid model
variants remain unchanged. Both original serving sessions were restored and answered
fresh requests after each completed GPU lease.
[Raw prototypes, diagnostics, clock conditions and restoration evidence](docs/benchmark-gpu-host-attention-series-verification-v1.json).

### Qwen3 static SwiGLU fragment loads v1

The CPU SwiGLU packer can resolve three-core gate/up fragment addresses before
entering the channel loops. The complete operator is 1.056x faster at Qwen3's
128x3072 geometry by the median paired ratio; all 54 cases preserve payload
and scale bits. The full-model comparison below uses four ABBA processes,
three warmups and three measured 128-input/64-output requests per process,
context 512, identical packed weights and native replay, with only
`ONPU_SWIGLU_PACK_STATIC_LAYOUT` changed.

| Aggregate role (six measured requests) | TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---:|---:|---:|
| Control | 300.61 | 425.81 | 37.7555 |
| Candidate | 285.04 | 449.06 | 37.7783 |

All four processes preserve 32 full-vocabulary teacher vectors bit for bit
and all 24 generated sequences. Captured source inspection confirms 28 pack
calls in each phase and the intended fragment-load implementation in each
role. These are adaptive-clock measurements; the operator ratio must not be
applied to whole-model throughput. The option remains off by default and
the older preferred Qwen3 row is retained. Comparable RKLLM quality and an
RKLLM prefill win remain unqualified. CPU verification passed 80 tests and
74 subtests (nine explicit hardware skips), mypy on 280 files, and Ruff.
The initial 700 MiB CPU test attempt exhausted its cap during worker startup;
the successful retry used 2 GiB. Both original serving models were restored
and answered fresh requests after CPU checks and after the model comparison.
The original model owner encountered a stdout BrokenPipeError while recording
restoration; its failed job is preserved and its final exit code is unknown.
A separate successful recovery check verified both original options, selection,
settings, no remaining benchmark processes and fresh API replies. Completed
model measurements were revalidated without rerunning them.
[Raw measurements, exact local checks and restoration](docs/benchmark-qwen3-swiglu-static-verification-v1.json).

### QKV preparation without head normalization: three-model ABBA v1

The new explicit `--fused-qkv-without-norm` option skips Q/K normalization
when the checkpoint has none. Qwen2 keeps dense bias addition before fused
RoPE/cache preparation; MiniCPM4 and TinyLlama consume raw INT8 projection
tiles directly. Existing geometry, full-head RoPE, context and attention-feature
guards remain. Four ABBA processes per model use the same checkpoint/input,
128 inputs, 64 outputs, context 512, three warmups and three measured requests.
Only this QKV option changes between each matched control/candidate pair.

| Model | Prefill proxy tok/s, control / candidate | Decode tok/s, control / candidate |
|---|---:|---:|
| Qwen2/0.5B | 252.30 / 255.74 | 37.244 / 37.618 |
| MiniCPM4/0.5B | 539.71 / 607.20 | 44.807 / 45.982 |
| TinyLLAMA/1.1B | 183.06 / 189.40 | 24.216 / 24.338 |

All 24 generated sequences per model match each other and the previous
preferred sequence. All four sets of 32 full-vocabulary teacher vectors per
model match bit for bit. Captured native source confirms prepared QKV in
every candidate attention block during prefill and zero such calls in decode;
the candidate source has no normalization reduction. The independent audit
and final comparison recheck report/NPZ hashes and full-vector equality.
These are adaptive-clock measurements. They do not exceed the older preferred
prefill rates, so preferred main-table rows stay unchanged and the option
remains opt-in. Comparable HF/RKLLM quality remains unqualified.

CPU checks passed 77 tests plus 35 subtests, with seven explicit hardware skips;
mypy checked 280 files and Ruff passed. Two failed test-fixture attempts are
preserved; the final fixture uses the existing QKV test's precompiled function
boundary and fixed-capacity NumPy readback. No numerical assertion was relaxed.
All twelve model processes exited successfully and cleaned up. Both original
serving sessions were restored with their original settings/selection and
answered fresh requests. Twelve actual timing variants bring the inventory to 96.
[Full runs, source hashes, numerical checks and restoration](docs/benchmark-qkv-without-norm-models-verification-v1.json).

### Explicit CPU prefill pooling: wide-FFN ABBA v1

Explicit `--cpu-prefill-pool` now creates the requested parked-worker pool even
when two KV heads and context 512 do not qualify for decode attention pooling.
The existing wide-FFN sigmoid path becomes available during prefill. Both arms
request `--cpu-pool`; only the prefill-pool switch changes. New QKV preparation,
static SwiGLU packing, GPU FFN and native FROM invalidation remain disabled.
Four ABBA processes per model use 128 inputs, 64 outputs, context 512,
three full warmups and three measured requests per process.

| Model | Prefill proxy tok/s, control / candidate | Decode tok/s, control / candidate |
|---|---:|---:|
| Qwen2/0.5B | 262.83 / 373.38 | 37.429 / 37.934 |
| TinyLLAMA/1.1B | 183.97 / 267.10 | 24.353 / 24.418 |
| Qwen2.5/1.5B | 109.27 / 158.52 | 15.493 / 15.866 |

All 24 generated sequences per model match each other and the previous
preferred sequence; all four sets of 32 full-vocabulary teacher vectors per
model match bit for bit. Captured source verifies nonzero parked-worker
callbacks in 24, 22 and 28 sigmoid kernels respectively, only during prefill.
Each teacher check records positive pool dispatches. Creating a pool also
enables its existing decode affinity policy; decode is measured rather than
attributed solely to the prefill sigmoid change.

The main CPU+NPU rows select the slower-TTFT candidate process per model.
Both candidates individually improve prefill and decode over the previous
preferred row. Each selected row is an actual three-warmup/three-measurement
run; the table above aggregates six measured requests per role. Existing
adaptive clocks remain unchanged. Comparable HF/RKLLM quality and RKLLM
prefill wins remain unqualified; the option is still explicit.

CPU verification passed 82 tests and 35 subtests, with seven explicit hardware
skips; mypy checked 280 files and Ruff passed. A fixture-only formatting edit
was verified to have identical ASTs under the benchmark interpreter. All
twelve model processes exited successfully and cleaned up. Both original
serving models were restored with original options/settings/selection and
answered fresh requests. The timing inventory now contains 108 valid variants.
[Full reports, selection policy and restoration](docs/benchmark-explicit-prefill-pool-models-verification-v1.json).


A separate CPU-only prototype folds raw INT32 dequantization, SwiGLU and
independent split-K quantization into one pack function. Eight cases preserve
payload and scale bits across widths 4,864, 5,632 and 8,960, partial rows and
fragmented raw projections. This prototype is not integrated or timed.
[Numerical prototype](docs/benchmark-grouped-swiglu-pack-operator-v1.json).

### Grouped SwiGLU v1: arithmetic mismatch detected

The optional raw SwiGLU packer passed its CPU and full-FFN hardware test,
but the full-model gate stopped at TinyLlama because generated IDs differed.
Six model processes completed; remaining cases were not run. These attempts
do not replace any canonical timing or preferred row; the inventory stays at 108.
A CPU trace against the serving sigmoid helper identifies a rounding difference:
`gate / denominator` does not preserve materialized sigmoid followed by
gate/up multiplication. Direct division changes payload and scale bits in
all four traced geometries; explicit multiplication matches exactly. The
original tensor-only test reference allowed sigmoid algebraic fusion and
did not cover this serving boundary. The option remains off by default.
Both original serving models were restored and answered fresh requests.
[Failed runs, arithmetic diagnosis and restoration](docs/benchmark-grouped-swiglu-integration-status-v1.json).

### Grouped SwiGLU v2: materialized-sigmoid arithmetic

The corrected optional `--fused-swiglu-ffn` combines raw INT32 dequantization,
SwiGLU and independently scaled split-K packing. It preserves the serving
order: sigmoid reciprocal is rounded before gate and up multiplication.
The failed division-form v1 and the stricter serving-reference diagnosis
remain recorded above. Both roles request CPU prefill pooling; only the new
raw-FFN switch changes. Four ABBA processes per model use 128 inputs, 64
outputs, context 512, three warmups and three measured requests per process.

| Model | Prefill proxy tok/s, control / candidate | Decode tok/s, control / candidate |
|---|---:|---:|
| Qwen2/0.5B | 392.70 / 507.22 | 37.995 / 37.978 |
| TinyLLAMA/1.1B | 280.40 / 337.78 | 24.054 / 24.112 |
| Qwen2.5/1.5B | 158.72 / 230.75 | 15.905 / 15.857 |

All 24 generated sequences per model match the previous preferred sequence,
and all four sets of 32 teacher vectors per model match bit for bit. The
exclusive full-FFN NPU/native-replay test also passed with the serving sigmoid
helper as reference. Captured source confirms the new packer in every
candidate FFN prefill block and no such calls in decode. Controls retain the
separate pooled sigmoid. Clocks remain adaptive; comparable HF/RKLLM quality
and all-model RKLLM wins remain unqualified.

Preferred rows change only where both candidate processes individually improve
both phases over the previous preferred timing; selection uses the slower
candidate TTFT. Other preferred rows remain unchanged. Each selected row is
one actual three-warmup/three-measurement process, while the table above
aggregates six measured requests per role.

CPU verification passed 91 tests and 35 subtests, with 9 explicit hardware skips;
mypy checked 280 files and Ruff passed. The initial typecheck failure was a
reused optional local binding; it was renamed before the successful checks.
The qualification and twelve model processes exited successfully and cleaned
up. Both original serving models were restored and answered fresh requests.
The timing inventory now contains 120 valid variants.
[Full runs, arithmetic checks, selection and restoration](docs/benchmark-grouped-swiglu-models-verification-v2.json).

### Narrow INT8 decode CBUF: numerical qualification v2

A bounded single-core probe verifies M=1,K=4096 at per-core output widths
320,352,640,704,832 and864. Changing both writes of CNA_CBUF_CON0 from
0x48 to0xb1 preserves all60 independent INT32 checks across zeros, extrema,
alternating signs and random inputs. Output buffers are poisoned before every
arm to reject stale results. These are correctness checks, not timing or
model wins; production settings remain unchanged. The GPU model stayed
resident, and both original models answered fresh requests after NPU restoration.
[Commands, golden outputs, source hashes and restoration](docs/benchmark-narrow-decode-cbuf-verification-v2.json).

### Narrow INT8 decode CBUF: paired primitive measurements v3

A new single-core M=1,K=4096 sweep changes only the two CBUF register
writes. It passes 180 independent integer checks and rechecks every retained
timed output (2,880 checks). Three warmups precede 40 alternating ABBA/BAAB
blocks per shape, 80 calls per arm. Timing covers blocking submission;
command preparation, uploads and output checks are outside the interval.
Existing adaptive clocks remain unchanged. N=512 and N=1024 are unchanged
controls, already using one input/eleven weight banks.

| Per-core N | Baseline ms | One-input-bank ms | Median paired speedup | Faster blocks |
|---:|---:|---:|---:|---:|
| 128 | 0.144373 | 0.135624 | 1.064x | 38/40 |
| 192 | 0.138248 | 0.123373 | 1.120x | 40/40 |
| 256 | 0.180685 | 0.160123 | 1.120x | 37/40 |
| 320 | 0.210873 | 0.184914 | 1.140x | 40/40 |
| 352 | 0.176748 | 0.150790 | 1.173x | 40/40 |
| 416 | 0.270664 | 0.238434 | 1.126x | 39/40 |
| 448 | 0.296913 | 0.259726 | 1.145x | 40/40 |
| 512 | 0.337600 | 0.337308 | 1.001x | 21/40 |
| 576 | 0.308871 | 0.270663 | 1.141x | 39/40 |
| 608 | 0.438077 | 0.385870 | 1.136x | 40/40 |
| 640 | 0.336579 | 0.294434 | 1.143x | 40/40 |
| 704 | 0.497723 | 0.437640 | 1.140x | 40/40 |
| 768 | 0.533452 | 0.472494 | 1.130x | 39/40 |
| 832 | 0.383099 | 0.327684 | 1.168x | 39/40 |
| 864 | 0.433411 | 0.375370 | 1.168x | 40/40 |
| 896 | 0.410515 | 0.350141 | 1.171x | 40/40 |
| 960 | 0.437932 | 0.372745 | 1.175x | 40/40 |
| 1024 | 0.396078 | 0.396078 | 1.000x | 21/40 |

These are primitive measurements; no full-model timing is replaced and no
production default changes. The GPU model stayed resident. Both original
sessions were restored and answered fresh requests.
[Full samples, register hashes, exact outputs and restoration](docs/benchmark-narrow-decode-cbuf-verification-v3.json).

### Narrow CBUF combined v2: INT8 decode input and weight banks

The decode-only narrow-CBUF option changes captured INT8 decode commands from
CBUF 0x48 to 0xb1. Both roles use CPU pooling, CPU prefill pooling, and fused
SwiGLU; only `ONPU_INT8_DECODE_NARROW_CBUF` changes (0 control, 1 candidate).
QKV-without-norm, static SwiGLU, GPU FFN, and native FROM remain off. Four ABBA
processes per model use 128 inputs, 64 outputs, context 512, three warmups and
three measured requests per process.

| Model | Prefill proxy tok/s, control / candidate | Decode tok/s, control / candidate |
|---|---:|---:|
| Qwen2/0.5B | 493.03 / 498.15 | 37.771 / 38.687 |
| TinyLLAMA/1.1B | 342.42 / 339.64 | 24.044 / 25.004 |
| InternLM2/1.8B | 259.66 / 248.03 | 14.849 / 15.367 |

For each model all 24 generated sequences match. Each of four processes emitted
32 full-vocabulary FP32 teacher vectors, and the four arrays match bitwise.
These matched-output checks establish local consistency; HF/RKLLM quality and
the all-model speed goal remain unqualified. Clocks were adaptive.

The earlier narrow-CBUF primitive tests showed a 6–17% decode improvement;
that is a primitive-level result, not a full-model claim. Preferred rows change
only when both candidate processes individually improve TTFT and decode over
the previous preferred row; selection uses the slower-TTFT candidate. The
qualified timing inventory contains 132 variants. The v1 TinyLLAMA control
setup interruption was a monitor status-read timeout with zero measured trials,
not a numerical failure; its artifact is retained with this report.
[Combined runs, evidence, interruption, and selection](docs/benchmark-narrow-cbuf-models-combined-verification-v2.json).

### FFN prefill pool v2: pooled raw SwiGLU and GELU packing

All four models use the raw FFN packer in both roles and CPU attention pooling.
The control passes no raw-FFN pool callback; the candidate enables pooled
workers for raw FFN packing. Both roles use narrow-CBUF decode and keep GPU FFN
and native FROM off. Gemma2 retains file-backed CPU weights, deferred weight
realization, CPU GELU, CPU softcap, and three NPU domains in both roles. Four
ABBA processes per model use 128 input IDs, 64 outputs, context 512, three
warmups, and three measured requests per process.

| Model | Prefill proxy tok/s, control / candidate | Decode tok/s, control / candidate | Measured requests, control / candidate |
|---|---:|---:|---:|
| Qwen2/0.5B | 481.74 / 503.99 | 38.676 / 38.617 | 6 / 6 |
| TinyLLAMA/1.1B | 335.23 / 347.20 | 24.954 / 25.038 | 6 / 6 |
| InternLM2/1.8B | 252.74 / 252.51 | 15.149 / 14.746 | 6 / 6 |
| Gemma2/2B | 174.11 / 174.21 | 9.654 / 9.678 | 6 / 6 |

Each model has 32 full-vocabulary FP32 teacher vectors in each process; all four
arrays match bitwise, and all 24 generated sequences match. NPU/native-replay
qualification passed for SiLU and GELU at 17/128 rows with seven changed inputs.
The earlier CPU prototype passed eight tests, 800 exact timed output checks,
and 46 CPU tests with two hardware skips; mypy checked 280 files and Ruff
passed. Comparable HF/RKLLM quality and all-model speed qualification remain
open. Clocks were adaptive.

Preferred rows change only when both candidate processes individually improve
TTFT and decode over the previous preferred row; choose the slower-TTFT
candidate. The FFN study contributes 16 valid timing reports and brings the
valid timing inventory to 148. The earlier v1 qualification failure was a
lazy native-plan test-order issue; it ran no model timings and its job, report,
log, failed test source, and correction diagnosis are retained in the evidence.
[Full runs, qualification, source evidence, prior failure and restoration](docs/benchmark-ffn-prefill-pool-models-verification-v2.json).

### CPU MLA latent projections: MiniCPM3 full-model v1

The candidate adds only `--cpu-mla-projections` to the established CPU MLA
weights/attention baseline. Both arms use 124 prepared CPU weights, 62 CPU MLA
attention blocks, three NPU domains, deferred realization, no file-backed
weights, and zero GPU native calls. The candidate prepares 62 CPU MLA
projection blocks (162,529,280 packed bytes); the control prepares none.
Both prefill and decode call the serial native projection helper 124 times in
the candidate; neither arm profiles native calls or invokes native GPU work.
Four ABBA processes use 128 input IDs, 64 output tokens, context 512, three
warmups and three measured requests per process.

| Role | Aggregate median TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---:|---:|---:|
| control | 10944.79 | 11.70 | 3.942 |
| candidate | 8092.56 | 15.82 | 4.578 |

All 24 warmup/measured 64-token sequences match the previous preferred sequence. Four
32-row full-vocabulary FP32 teacher arrays match bitwise across all four processes,
and their float64 NLL values were independently recomputed. This validates the
fixed-prefix local numerical gate, not comparable model quality or a speed
goal. Adaptive clocks were observed; process RSS is not exclusive physical
memory. The unrelated MLA projection primitive's speedup is not a full-model
claim.
[Full reports, numerical evidence, CPU checks and restoration](docs/benchmark-cpu-mla-projections-models-verification-v1.json).

### LFM2.5-VL/450M: CPU SwiGLU prefill worker options v1


The candidate enables only the existing CPU SwiGLU prefill worker options:
`--cpu-prefill-pool`, `--share-projection-weights`, and
`--fused-swiglu-ffn`. Control keeps those three options off. Both roles retain
CPU INT8 math, one NPU domain, 16 fused FFN blocks, six attention blocks, and
zero native GPU calls. LFM2.5-VL configuration is hidden size 1024 and FFN
intermediate size 4608 (not 6656), with ten short-convolution and six
attention layers. Four ABBA processes use 128 input IDs, 64 generated tokens,
context 512, three warmups and three measured requests each.

| Candidate process | Median TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---:|---:|---:|
| lfm450-options-models-v1-lfm25-vl-450m-2-candidate selected | 161.745 | 791.37 | 60.368 |
| lfm450-options-models-v1-lfm25-vl-450m-3-candidate | 139.638 | 916.66 | 60.844 |

| Role aggregate | Measured requests | Median TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---:|---:|---:|---:|
| control | 6 | 333.442 | 383.88 | 59.218 |
| candidate | 6 | 156.697 | 816.86 | 60.529 |

The table above reports both actual candidate processes. Preferred selection is
conservative: both candidates must individually beat the previous preferred
report in TTFT and decode, then the slower-TTFT candidate is selected. The
role-level summary uses all six measured requests per role. All 24 warmup and
measured 64-token sequences match; all four 32-row full-vocabulary FP32 teacher
arrays match bitwise, with float64 NLL recomputed independently. The new timing
remains below the RKLLM reference in both prefill and decode. Comparable output
quality and the all-model speed goal remain unqualified. Clocks were adaptive;
RSS is lifetime process peak, not exclusive physical memory.
[Full reports, numerical audit, source pins and restoration](docs/benchmark-lfm450-options-models-v1-verification.json).

### LFM2.5-VL/450M: narrow decode CBUF v1


Both roles retain `--cpu-prefill-pool`, `--share-projection-weights`, and
`--fused-swiglu-ffn`; only narrow decode CBUF changes (control 0, candidate
1). Both roles use CPU INT8, one NPU domain, 16 fused FFN blocks, six attention
blocks, and no native GPU calls. The 128-input/64-output, context-512 ABBA
run uses three warmups and three measured requests per process.

| Candidate process | Median TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---:|---:|---:|
| lfm450-narrow-cbuf-models-v1-lfm25-vl-450m-2-candidate | 189.150 | 676.71 | 61.546 |
| lfm450-narrow-cbuf-models-v1-lfm25-vl-450m-3-candidate | 183.639 | 697.02 | 61.170 |

| Role aggregate | Measured requests | Median TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---:|---:|---:|---:|
| control | 6 | 159.998 | 800.01 | 59.382 |
| candidate | 6 | 187.335 | 683.27 | 61.290 |

Prepared decode commands have M=1, K=4096 and per-core N=320 or 352. The two
CBUF values are 0x48/0x48 for control and 0xb1/0xb1 for candidate; no prefill
commands use the narrow buffer. All 24 warmup and measured 64-token sequences
match the prior preferred output. Four full-vocabulary FP32 teacher arrays are
bitwise identical and their float64 NLL was independently recomputed.

The candidates do not both improve TTFT and decode over the current preferred options process. Keep the existing preferred row and report both measured candidates without promotion. The candidate-role aggregate is slower than RKLLM in both phases. Quality and the all-model speed goal
remain unqualified. Clocks were adaptive; process RSS is not exclusive physical
memory.
[Reports, comparison, numerical audit and restoration](docs/benchmark-lfm450-narrow-cbuf-models-v1-verification.json).

### Qwen2/0.5B: natural K896 full-model v1

Both roles keep CPU prefill pooling and raw SwiGLU FFN pooling enabled, with
24 fused FFN blocks, 24 attention blocks, 49 CPU norms, no prepared QKV, and
shared projection packing disabled. The only role change is
`ONPU_INT8_EXPERT_DEPTHS=0/1`. Control uses physical input K=1024; candidate
uses natural K=896. Both remain CPU INT8 with NPU work enabled, one domain,
and native GPU calls disabled. Four ABBA runs use 128 inputs, 64 outputs,
context 512, three warmups and three measured requests per process.

| Candidate process | TTFT ms | Prefill proxy tok/s | Decode tok/s | Role |
|---|---:|---:|---:|---|
| qwen2-natural896-models-v1-qwen2-05b-2-candidate | 268.055 | 477.51 | 40.668 | candidate |
| qwen2-natural896-models-v1-qwen2-05b-3-candidate | 248.047 | 516.03 | 40.510 | candidate |

| Role aggregate | Measured requests | Median TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---:|---:|---:|---:|
| control | 6 | 248.801 | 514.47 | 37.895 |
| candidate | 6 | 258.051 | 496.03 | 40.625 |

Each phase records 237 prepared input-width commands. Natural candidates use
K=896 and controls K=1024, with the actual width fields, register values,
three-core splits, and invalidation evidence retained. The separate golden
probe checks 48 shape/arm/input combinations against int32 references with
zero max error and no poison remaining. All 24 full-model generated sequences
match the prior preferred output; four full-vocabulary FP32 teacher arrays are
bitwise equal and float64 NLL was recomputed.

The candidate pair does not satisfy the two-process promotion gate; keep the existing preferred variant and publish these measurements without promotion. Candidate aggregate is slower than RKLLM in both timing phases. Model quality and the all-model speed goal remain unqualified. Clocks were adaptive; process RSS is not exclusive physical memory.
[Model reports, comparison, golden probe, numerical audit and restoration](docs/benchmark-qwen2-natural896-models-verification-v1.json).

### Qwen2/0.5B: current native phase profile v3

This diagnostic profiles one warmed request after four warmups, with 128 input
tokens, 64 outputs and context 512. Native counts confirm one prefill and 63
decode transitions; no warmup counts are included. Both processes reproduce
all five prior 64-token sequences. Control uses padded K1024, candidate K896.

| Recipe | Phase | CPU call ms | NPU call ms | Copy call ms |
|---|---|---:|---:|---:|
| control | prefill | 144.104 | 66.869 | 23.960 |
| control | decode | 3.947 | 20.181 | 0.342 |
| candidate | prefill | 144.429 | 64.929 | 24.528 |
| candidate | decode | 3.954 | 18.461 | 0.355 |

Decode values are per transition. These are instrumented call wall times,
including driver and cache work, rather than pure hardware busy time. The
largest prefill labels are CPU raw SwiGLU packing (55.54/59.64 ms), CPU
attention (38.94/35.68 ms), and the combined gate/up NPU projection
(30.23/29.04 ms), shown control/candidate. CPU work totals about 144 ms in
both prefill profiles. A separate materialized sigmoid costs about 1.4 ms
per decode transition; the current raw FFN path excludes one-token decode.

The initial diagnostic stopped at its native-run assertion after three
warmups. Its restoration and fresh-request receipts are preserved. The
corrected protocol retains that assertion and uses four warmups. Both
original serving sessions were restored and answered fresh requests.
These profiles do not change the 164 valid timing variants or preferred
model rankings. Comparable RKLLM quality and the all-model speed goal remain
unqualified.
[Profiles, source inventory, independent audit and restoration](docs/benchmark-qwen2-phase-profile-verification-v3.json).

### Experimental raw SwiGLU decode integration v1

An opt-in `--fused-swiglu-decode` path now reuses the raw FFN packing helper
for one-row CPU FP32 decode, retaining per-K-group quantization and materialized
sigmoid rounding. The CPU gate passed 41 tests (two hardware skips), mypy on
281 files and repository Ruff. NPU/native replay and full-model speed checks
are pending. The option defaults off and does not promote a benchmark row.
[CPU evidence and source changes](docs/benchmark-raw-swiglu-decode-cpu-verification-v1.json).

### Raw SwiGLU decode placement qualification v2

The decode option and reported block count now require all gate/up and down
projections to select NPU decode. Mixed placement retains the ordinary path
and reports zero eligible decode blocks. Updated CPU checks passed 44 tests
with three hardware skips, mypy on 281 files and repository Ruff. Both serving
sessions answered fresh requests after restoration. NPU/native replay and
full-model performance remain pending; no preferred timing row changes.
[Current CPU qualification](docs/benchmark-raw-swiglu-decode-cpu-verification-v2.json).

### Qwen2/0.5B: raw SwiGLU decode v1

Both roles retain raw FFN prefill pooling, CPU prefill pooling, 24 fused SwiGLU
blocks, and 24 attention blocks. The candidate enables the serial raw SwiGLU
decode path for 24 blocks; the control keeps that decode path disabled. The
only varied model flag is `--fused-swiglu-decode`; expert depths stay enabled
and narrow CBUF stays off in both roles. Four ABBA runs use 128 input IDs, 64
outputs, context 512, three warmups and three measured requests per process.

| Candidate process | TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---:|---:|---:|
| qwen2-raw-decode-models-v1-qwen2-05b-2-candidate | 278.487 | 459.63 | 41.796 |
| qwen2-raw-decode-models-v1-qwen2-05b-3-candidate | 262.430 | 487.75 | 41.700 |

| Role aggregate | Measured requests | Median TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---:|---:|---:|---:|
| control | 6 | 253.359 | 505.21 | 40.563 |
| candidate | 6 | 270.458 | 473.27 | 41.748 |

Both roles use 237 prepared input-width commands per phase with physical K=896.
Raw FFN helper calls remain at 24 in prefill for both arms; decode helper calls
are 0 in control and 24 in candidate. All 24 warmup and measured 64-token
sequences match; four full-vocabulary FP32 teacher arrays are bitwise equal
and their float64 NLL was independently recomputed. The one-row materialized
INT8/native-replay hardware qualification passed separately.

The candidate pair does not meet the two-process promotion gate; the previous preferred variant is retained. The candidate aggregate measures 473.27 prefill proxy tok/s and 41.748 decode tok/s, versus RKLLM's published 877.31 and 41.58. This does not establish comparable-quality performance. Full-model quality and the all-model speed goal remain unqualified. Clocks were adaptive; process RSS is not exclusive physical memory.
[Timing, qualification, numerical audit and restoration](docs/benchmark-qwen2-raw-decode-models-verification-v1.json).

### CPU raw FFN row-batching prototype v1

This CPU-only prototype interleaves two or four rows in the existing raw
SwiGLU packer. All 174 payload/scale comparisons and 640 timed output checks
were exact; two dense Tensor references also matched in the probe. Both
serving models stayed resident and answered fresh requests. No accelerator
was opened, and no model timing row changes.

| Hidden width | Row batch | Baseline median ms | Candidate median ms | Paired speedup | Faster blocks |
|---:|---:|---:|---:|---:|---:|
| 4864 | 2 | 3.103 | 2.954 | 1.114x | 29/40 |
| 4864 | 4 | 3.077 | 2.530 | 1.219x | 33/40 |
| 4608 | 2 | 2.955 | 2.602 | 1.143x | 38/40 |
| 4608 | 4 | 2.972 | 2.496 | 1.198x | 34/40 |

Each arm has 80 timed calls in 40 alternating ABBA/BAAB blocks. Speedups
are medians of paired block ratios. Clocks were adaptive; output checks and
poisoning were outside timing. Production integration and full-model gains
remain unqualified.
[Operator samples, generated C, source pins and independent audit](docs/benchmark-ffn-row-batch-cpu-verification-v1.json).

### Direct raw FFN row-batching generator v2

The proposed production generator emits row batches directly rather than
rewriting C text. It passed the same 174 exact payload/scale comparisons,
two dense-reference assertions and 640 checked timing calls. Single-row code
remains the original program. Both serving models remained loaded and
answered fresh requests; no accelerator opened.

| Hidden width | Row batch | Baseline median ms | Candidate median ms | Paired speedup | Faster blocks |
|---:|---:|---:|---:|---:|---:|
| 4864 | 2 | 3.484 | 3.196 | 1.095x | 23/40 |
| 4864 | 4 | 3.085 | 2.521 | 1.229x | 36/40 |
| 4608 | 2 | 3.332 | 3.060 | 1.034x | 20/40 |
| 4608 | 4 | 3.337 | 3.150 | 1.118x | 21/40 |

The four-row Qwen-width result is more consistent than the liquid-model
width result. These are operator measurements under adaptive clocks, with
checks outside timing. Full-model benefits remain unqualified and the
168 valid LLM timing variants are unchanged.
[Direct generator, samples and independent audit](docs/benchmark-ffn-row-batch-cpu-verification-v2.json).

### Experimental raw FFN row-batching integration v1

The direct row-batching generator is now available behind
`ONPU_SWIGLU_PREFILL_ROWS=2/4`; its default remains 1. CPU integration checks
passed 51 tests with three hardware skips, mypy on 281 files and repository
Ruff. Dynamic partial rows, exact payload/scales, inactive data and unchanged
one-row/GELU selection are covered. NPU and model measurements remain
pending; the 168 valid timing variants are unchanged.
[Integrated CPU qualification](docs/benchmark-ffn-row-batch-integration-cpu-verification-v1.json).

### Qwen2/0.5B: four-row SwiGLU prefill v1

Both roles retain raw FFN prefill pooling, CPU prefill pooling, 24 fused SwiGLU
blocks, and 24 attention blocks. Both roles keep serial raw SwiGLU decode enabled for 24 blocks. The only
varied setting is `ONPU_SWIGLU_PREFILL_ROWS=1/4`; expert depths stay enabled
and narrow CBUF stays off in both roles. Four ABBA runs use 128 input IDs, 64
outputs, context 512, three warmups and three measured requests per process.

| Candidate process | TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---:|---:|---:|
| qwen2-row-batch-models-v1-qwen2-05b-2-candidate selected | 242.799 | 527.19 | 41.919 |
| qwen2-row-batch-models-v1-qwen2-05b-3-candidate | 238.218 | 537.32 | 42.097 |

| Role aggregate | Measured requests | Median TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---:|---:|---:|---:|
| control | 6 | 248.232 | 515.65 | 41.992 |
| candidate | 6 | 240.508 | 532.21 | 42.002 |

Both roles use 237 prepared input-width commands per phase with physical K=896.
Raw FFN helper calls remain at 24 in prefill for both arms; decode helper calls
are 24 in both roles. Candidate prefill source contains four-row batching;
control prefill and both serial decode sources do not. All 24 warmup and measured 64-token
sequences match; four full-vocabulary FP32 teacher arrays are bitwise equal
and their float64 NLL was independently recomputed. The SiLU/GELU full-FFN
INT8/native-replay qualification passed at 17 and 128 rows with seven changed
inputs each.

Both candidates individually beat the prior preferred report in TTFT and decode; the slower-TTFT candidate is selected. The candidate aggregate measures 532.21 prefill proxy tok/s and 42.002 decode tok/s, versus RKLLM's published 877.31 and 41.58. This does not establish comparable-quality performance. Full-model quality and the all-model speed goal remain unqualified. Clocks were adaptive; process RSS is not exclusive physical memory.
[Timing, qualification, numerical audit and restoration](docs/benchmark-qwen2-row-batch-models-verification-v1.json).

### Qwen2/0.5B: combined current-recipe QKV v1

Both roles retain four-row raw SwiGLU prefill, fused decode and natural K896.
Only the candidate adds `--fused-qkv-without-norm`; actual prefill QKV helper
calls are 24 versus zero in control, with zero in decode for both. All 24
generated sequences and four full-vocabulary FP32 teacher arrays match the
current preferred output bitwise.

| Role | Measured requests | Median TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---:|---:|---:|---:|
| control | 6 | 240.482 | 532.26 | 42.014 |
| candidate | 6 | 243.072 | 526.59 | 41.999 |

The candidate pair did not both improve prior preferred TTFT and decode.
The preferred row remains the four-row SwiGLU recipe. Local clocks were
adaptive; comparable RKLLM quality and the all-model goal remain unqualified.
[Raw reports, independent audit and restoration](docs/benchmark-qwen2-combined-qkv-models-verification-v1.json).

### CPU core affinity and attention query tiles v1

Device-tree and runtime checks identify cores 0–3 as Cortex-A55 efficiency
cores and 4–7 as Cortex-A76 performance cores. Benchmark processes use
`taskset -c 4-7`; monitors use 0–3. Persistent worker masks are 5, 6 and 7,
with pooled caller work on 4. Frequencies remain dynamic; affinity does not
lock either A76 pair to its maximum frequency.

The CPU attention probe tests existing query/PV tile options for Qwen2
geometry (14 query heads, 2 KV heads, head dimension 64, context 512).
All 96 output comparisons against the 4x2 baseline and 1600 timed checks
were bitwise exact. Both serving sessions remained resident and answered
fresh requests; only CPU/NPY devices opened.

| Total KV tokens | Query x channel tile | Baseline median ms | Candidate median ms | Paired speedup | Faster blocks |
|---:|---:|---:|---:|---:|---:|
| 128 | 8x1 | 2.140 | 2.053 | 1.039x | 33/40 |
| 128 | 8x2 | 2.150 | 1.972 | 1.090x | 37/40 |
| 128 | 8x4 | 2.130 | 2.464 | 0.861x | 0/40 |
| 128 | 16x1 | 2.132 | 2.151 | 0.992x | 18/40 |
| 128 | 16x2 | 2.152 | 2.138 | 1.007x | 23/40 |
| 512 | 8x1 | 7.718 | 7.278 | 1.069x | 36/40 |
| 512 | 8x2 | 7.990 | 6.712 | 1.187x | 39/40 |
| 512 | 8x4 | 7.792 | 8.799 | 0.886x | 2/40 |
| 512 | 16x1 | 7.728 | 7.463 | 1.030x | 30/40 |
| 512 | 16x2 | 7.770 | 6.750 | 1.162x | 39/40 |

Each arm has 80 timed calls in 40 alternating ABBA/BAAB blocks. Readback,
checks and output poisoning are outside timing. The 8x2 candidate is selected
for full-model qualification; no model timing row changes. There is no
independent Tensor oracle in this probe, and comparable RKLLM quality is
unqualified.
[Core masks, samples, generated C and independent audit](docs/benchmark-attention-query-tiles-cpu-verification-v1.json).

### MiniCPM4/0.5B: CPU pooling and QKV preparation v1

Four ABBA processes used 128 input tokens, 64 output tokens and context 512.
All 24 generated sequences and four full-vocabulary FP32 teacher arrays
match the pinned prior output bitwise.

| Role | Measured requests | Median TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---:|---:|---:|---:|
| control | 6 | 226.033 | 566.29 | 42.207 |
| candidate | 6 | 220.115 | 581.51 | 48.896 |

Both candidate processes did not improve the prior preferred result in both
phases. The preferred row stays unchanged. Clocks were adaptive; comparable
RKLLM quality and all-model performance remain unqualified.
[Reports, exact-output comparison and restoration](docs/benchmark-minicpm4-pooled-qkv-models-verification-v1.json).

### TinyLLAMA/1.1B: four-row prefill and fused SwiGLU decode v2

Four ABBA processes used 128 input tokens, 64 output tokens and context 512.
All 24 generated sequences and four full-vocabulary FP32 teacher arrays
match the pinned prior output bitwise.

| Role | Measured requests | Median TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---:|---:|---:|---:|
| control | 6 | 368.661 | 347.20 | 24.997 |
| candidate | 6 | 357.479 | 358.06 | 25.295 |

Both candidate processes improved the prior preferred TTFT and decode.
The primary row selects the candidate with the slower process median TTFT.
Clocks were adaptive; comparable RKLLM quality and all-model performance
remain unqualified.
[Reports, exact-output comparison and restoration](docs/benchmark-tinyllama-row-batch-models-verification-v2.json).

## Spark phase profiles v1 (diagnostic only)

These are diagnostic per-call native profiles captured at request index 4. CPU, ROCKCHIP, and COPY times are sums of labeled calls; decode values divide the 63 measured transitions. Instrumentation includes driver/cache and supporting work, so these figures are not throughput or end-to-end qualification. The erf/GELU subset includes only CPU labels whose every matched native source contains both approximation constants; mixed source labels are marked ambiguous.

| Model | Prefill CPU ms | erf subset ms (prefill CPU) | NPU calls ms (prefill) | Decode CPU ms/transition | NPU ms/transition |
|---|---:|---:|---:|---:|---:|
| Spark-X2.5/1.7B | 658.906 | 313.067 | 290.289 | 8.427 | 58.495 |
| Spark-X2.6/4B | 1392.051 | 667.206 | 481.026 | 13.424 | 144.730 |

Timing, quality, and goal qualification remain false. Full raw per-phase labels and provenance are in [the verification artifact](docs/benchmark-spark-phase-profiles-verification-v1.json).

### CPU erf-GELU prefill vector qualification

The opt-in `--cpu-erf-gelu` kernel preserves the tensor erf formula and is
limited to CPU prefill; one-row decode stays generic. In 40 paired blocks
per geometry, finite output bits match in every timed call.

| Width, 128 rows | Tensor baseline ms | Serial vector ms | Paired speedup | Faster blocks |
|---|---:|---:|---:|---:|
| 6,656 | 11.48 | 5.93 | 1.934× | 40/40 |
| 10,240 | 17.41 | 8.78 | 1.982× | 40/40 |

The operator study checked 960 timed outputs, 22 finite datasets, two
nonfinite-classification datasets and four dynamic-row datasets. The port
passed 80 repository tests with three hardware skips, mypy on 282 files and
Ruff. Full-model speed and comparable RKLLM quality remain pending.
[Operator evidence](docs/benchmark-cpu-erf-gelu-operator-verification-v1.json) ·
[Integration checks](docs/benchmark-cpu-erf-gelu-integration-cpu-verification-v1.json).

### Spark: vector erf-GELU model comparison v2

Candidate adds only `--cpu-erf-gelu` to the current pooled recipe. Four ABBA
processes per model use 128 inputs, 64 outputs and context 512. All 24
generated sequences and four full-vocabulary FP32 teacher arrays per model
match exactly. The helper executes only in prefill; decode stays generic.

| Model | Role | Measured requests | TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---|---:|---:|---:|---:|
| Spark-X2.5/1.7B | control | 6 | 958.569 | 133.53 | 14.358 |
| Spark-X2.5/1.7B | candidate | 6 | 735.179 | 174.11 | 14.250 |
| Spark-X2.6/4B | control | 6 | 2010.554 | 63.66 | 6.118 |
| Spark-X2.6/4B | candidate | 6 | 1699.716 | 75.31 | 6.056 |

Preferred rows select the slower-TTFT candidate only when both candidate
processes improve the previous preferred TTFT and decode. Improvements over
the older preferred recipe do not isolate the GELU option: current controls
also use the current pool placement. Clocks remain adaptive, and comparable
RKLLM quality and the all-model goal remain unqualified.
[Reports, comparison and serving restoration](docs/benchmark-spark-erf-gelu-models-verification-v2.json).

### Raw erf-GELU fusion operator qualification v3

This private CPU prototype fuses raw INT32 scaling, erf GELU and independent
per-K-group quantization. The baseline is the existing multi-stage path with
the vector erf helper. Both use the corrected storage-view memory planner.
All 40 payload cases, two dynamic-row cases and 960 timed checks match the
independent oracle exactly. Timings below are operator timings, not LLM rates.

| Rows | Hidden width | Fused mode | Baseline ms | Fused ms | Median paired speedup | Faster blocks |
|---:|---:|---|---:|---:|---:|---:|
| 128 | 6,656 | serial | 16.518 | 9.453 | 1.745× | 40/40 |
| 128 | 6,656 | pooled | 16.514 | 8.966 | 2.073× | 40/40 |
| 1 | 6,656 | serial | 0.903 | 0.347 | 2.584× | 40/40 |
| 128 | 10,240 | serial | 26.004 | 14.212 | 1.840× | 40/40 |
| 128 | 10,240 | pooled | 26.039 | 13.488 | 1.971× | 40/40 |
| 1 | 10,240 | serial | 1.138 | 0.393 | 2.892× | 40/40 |

The prototype is not installed in inference. NPU/full-model qualification and
comparable RKLLM quality remain pending. Both serving models stayed resident
and answered fresh requests.
[Payloads, timings, sources and restoration](docs/benchmark-raw-erf-gelu-operator-verification-v3.json).

### Raw erf-GELU full-model comparison v1

The first case passed its opt-in hardware qualification. Twelve model reports then measured three Spark checkpoints in per-model ABBA order. Both arms use the same pooled CPU recipe and standalone CPU erf helper; candidates add fused raw erf-GELU prefill and decode. The official X2.6-1.7B checkpoint has no historical timing prior or RKLLM row.

| Model | Role | Measured requests | Median TTFT ms | Prefill proxy tok/s | Decode tok/s |
|---|---|---:|---:|---:|---:|
| Spark-X2.5/1.7B | control | 6 | 730.576 | 175.20 | 14.415 |
| Spark-X2.5/1.7B | candidate | 6 | 554.414 | 230.87 | 14.659 |
| Spark-X2.6/4B | control | 6 | 1723.674 | 74.26 | 6.054 |
| Spark-X2.6/4B | candidate | 6 | 1427.393 | 89.67 | 6.164 |
| Spark-X2.6/1.7B | control | 6 | 741.393 | 172.65 | 14.392 |
| Spark-X2.6/1.7B | candidate | 6 | 539.846 | 237.10 | 14.557 |

For the two previously timed checkpoints, promotion requires both candidate processes to improve that checkpoint’s indexed preferred TTFT and decode. The new X2.6-1.7B candidate is considered only if both candidate processes improve both matched controls in both phases. Where a gate passes, the selected candidate is the one with the slower TTFT. A missing promotion does not invalidate the timing comparison. These are local INT8 timings and fixed-prefix regressions; no HF quality or RKLLM speed claim is made.

[Twelve model reports, comparison, qualification, current-source proof and serving restoration](docs/benchmark-raw-erf-gelu-models-verification-v1.json).


### Current-source Qwen3 baseline, October 28

Qwen3-0.6B was remeasured after the storage-view lifetime fix using the same
matched checkpoint, 128 input tokens, 64 outputs, context 512, three warmups
and three measured requests. The main W8A8 row now uses this current baseline:
**292.91 ms TTFT**, **436.99 prefill-proxy tok/s**, and
**37.80 decode tok/s**. The historical 227.34 ms / 34.24 tok/s source
cohort remains in the run index; this replacement is a requalification, not an
optimization win. Comparable HF/RKLLM output quality remains unqualified.

The separately instrumented request accounts for CPU attention at 61.12 ms
and raw FFN packing at 40.74 ms across 28 layers. NPU projections dominate
decode. Its call timers are disjoint; residual request time is reported rather
than assigned to an unmeasured cause. This profile is excluded from throughput
selection. Both processes produced six identical local sequences, identical to
each other and the recorded historical IDs. Affinity was CPUs 4–7; clocks were
adaptive and are retained in each trial.

A synthetic dynamic FP16 QK/PV prototype passed twelve changed-input oracle
checks, including poisoned future cache. Its first NumPy pipeline was slower
than CPU attention and was not integrated. Operator experiments do not count as
full-model results. Both original serving models were restored and answered
fresh requests with the original options and selection.
[Raw timing, separate profile, probe and restoration evidence](docs/benchmark-qwen3-current-baseline-v1-verification.json).

## October 29: bounded Qwen3 prefill screens

The post-reboot CPU+NPU screen uses the same source cohort, checkpoint, input
IDs, context 512, three full warmups and three measured 128-input/64-output
requests per process. CPU affinity is 4–7 and clocks are adaptive. The API and
its model sessions were absent in both arms. These are two screening processes,
not a final alternating-process speed qualification.

| Configuration | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| Control: existing FFN threads | **285.66** | **448.09** | 36.57 |
| Candidate: reuse parked workers only for FFN packing | 291.77 | 438.70 | **37.76** |

All twelve generated sequences match the prior IDs. Both runs use native replay
in both phases, and all 32 full-vocabulary teacher vectors match bit for bit.
The pooled worker path executes in prefill only; decode keeps its existing
serial FFN kernel. The candidate does not improve measured prefill, so it is
rejected as a standalone optimization and has not changed production defaults.
Bold marks better reported samples, not RKLLM-qualified wins.

A separate NPU prototype streams two 64-row INT8 tiles per core under one
submission. All 36 independent integer-output checks pass, including partial
rows and one-core execution. Its paired matmul timings are slower for all six
tested geometries, including the three main Qwen3 projections; the full-model
test is therefore skipped. Copying the reference's row count alone is not a
speed improvement for this command/layout configuration.

The experimental mixed INT8/FP16 attention path also remains off: after reboot,
standalone FP16 attention passes, while one INT8 vocabulary projection followed
by FP16 attention still fails score validation. None of these results qualifies
an all-model or comparable-quality RKLLM win. The preferred comparison rows
remain unchanged.
[Raw screen statistics, integer oracles and source-linked evidence](docs/benchmark-qwen3-bounded-prefill-screen-v1.json).

## October 29: attention pipeline qualification

The complete captured DPU producer/FP16 matrix pair passes its initial constant
oracle, then fails after a valid INT8 projection. The producer still writes
the exact FP16 weights, while 160 matrix output values are nonfinite. Adding
the producer alone does not resolve the mixed-operation failure.

An experimental entirely INT8 attention runtime passes 21 changed-input cases
after INT8 work, independent integer QK/PV oracles, native replay, causal future
invariance, cached-tail equality and invalid-input rejection. Frozen balancing
and per-token scales avoid future-dependent quantization. It remains off:
operator correctness does not establish model quality or request speed.

| Separate paired operator screen | CPU control (ms) | Candidate with frontend/transfers (ms) |
|---|---:|---:|
| INT8 NPU attention | **5.48** | 10.56 |
| Online OpenCL attention, subgroups off | **5.13** | 8.60 |
| Online OpenCL attention, subgroups on | **6.76** | 9.93 |
| Dense Tensor OpenCL attention | **5.95** | 7.69 |

Each row is its own comparison; adaptive clocks prevent treating controls from
different runs as interchangeable. GPU checks include numerical, causal and
cached-tail comparisons and preserve both API sessions. No row is a full-model
result or an RKLLM win. Separate direct-call phase profiles attribute roughly
2 ms to host packing/softmax/unpack and 1.1 ms to NPU execution; the IRQ helper
has little effect there. Those instrumented direct-call timings use a different
protocol and are not substituted for the paired operator timings above.
No production setting or preferred full-model number is promoted.
[Qualification, profiles and original artifact hashes](docs/benchmark-qwen3-attention-paths-v1.json).


### October 29: mixed-precision tile-width boundary

The existing INT8 decode recipe now passes 25 changed-input mixed head/QKV/
FP16-attention cycles at **24,384 total columns (8,128 per core)**, followed by
the native cached-attention and invalid-input test. The 8,192-column per-core
case fails even with one core, despite correct INT32 projection outputs.
`configure` now rejects that larger tile when INT8 projections and experimental
NPU prefill attention are selected together. Normal serving defaults stay unchanged.

A narrow GDB capture preserved the four missing command-tail words for the
first 12 prefill and 6 decode submissions; the normal SDK run finished.
A separate ten-shape, 30-oracle INT8 qualification passed. The five-setting
SDK-style decode recipe alone measured 292.70 ms TTFT / 37.65 decode tok/s
versus 284.49 ms / 37.96 for its old-recipe control, with bitwise-equal teacher
vectors. It was rejected as a standalone speed improvement and was not used
in the width-only model comparison below.

| Configuration | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) | Qualification |
|---|---:|---:|---:|---|
| Published RKLLM W8A8 | **199.09** | **642.93** | 32.91 | Published reference |
| oNPU CPU attention, 24,384-column tiles | 305.69 | 418.72 | 37.51 | Local screening control |
| oNPU FP16 NPU attention, same tiles/INT8 recipe | 283.74 | 451.11 | **37.87** | Rejected by local numerical gate |

Both arms complete three full warmups and three measured 128-input/64-output
requests at context 512, with native replay and adaptive clocks on CPUs 4–7.
The candidate executes 28 prepared NPU attention calls per prefill. Decode
keeps the existing CPU-attention/INT8-projection path; rates vary with adaptive
clocks. Each arm's six generated sequences are stable, but they first differ at output index 2
and differ at 19 of 64 positions. Independent recomputation of 32 fixed-prefix
full-vocabulary teacher vectors gives maximum logit error **2.91887**, relative
L2 error **12.303%**, and top-1 agreement **93.75%**, failing the predeclared
0.05 / 0.2% / 96.875% limits. The repeated-prefix NLL decreases by 0.01645;
that does not establish held-out quality.

The configuration remains experimental and the preferred W8A8 rows are
unchanged. The next gate is numerical diagnosis and comparison with the original
FP16 checkpoint on frozen held-out text. Both original serving sessions were
restored and answered fresh requests. CPU regressions pass (57 passed, one
hardware skip); the final guard-scope check passes 11 tests with one hardware
skip, plus mypy and Ruff. Bold marks reported numerical samples only.
[Raw reports, independent audits, failed gate and serving receipts](docs/benchmark-qwen3-mixed-width-v1.json).


### October 29: original-checkpoint quality and output borrowing

A four-prefix live diagnostic now checks all 28 NPU attention layers against
independent CPU emulation of the declared FP16 query/probability casts. Worst
relative output error is 0.00338%; exported output and raw PV output agree
exactly after head reordering. Ordinary and native-replay logits match bit for
bit and reproduce the prior candidate's first teacher vector. A further 120
mixed cycles verify exact full INT32 matrices after FP16 attention across all
six required projection shapes, including changed signed inputs.

The gate uncovered a static-call scheduling bug before NPU submission:
constant length/count tensors reached a pointer-input kernel as `CONST`.
The helper now creates CPU integer buffers for constants while retaining its
existing symbolic path. CPU checks pass: 12 tests and 3 subtests, one hardware
skip; replay checks pass 19 tests and 27 subtests, two hardware skips; mypy and
Ruff pass. The original failed attempt and all source records are retained.

The separate original-checkpoint quality protocol was frozen before evaluation:
16 disjoint WikiText-2 prefixes, 64 following targets each, 1,024 targets total,
context 512, identical token IDs and the existing matched FP16 checkpoint.
Every full-vocabulary logit vector is retained and the NLL was independently
recomputed. Repeating the first sequence reproduces all 64 vectors bitwise.

| Arithmetic/configuration | Sampled perplexity | Change from original FP16 | Predeclared 2% mean-ratio screen |
|---|---:|---:|---|
| Original FP16 checkpoint, OpenCL | **30.61051** | Reference | Reference |
| INT8 projections, FP32 CPU attention | 31.45853 | +2.770% | Fail |
| INT8 projections, FP16 NPU prefill attention | 30.94500 | +1.093% | Pass on this sample |

The NPU-attention candidate also passes the predeclared comparison with the
CPU-INT8 control (perplexity ratio 0.98368). Its sequence-bootstrap 95% interval
against original FP16 is 0.98705–1.03584; uncertainty remains beyond the mean
screen. The earlier fixed-prompt FP32 logit gate remains failed and unchanged.
These are separate arithmetic modes, and the new original-checkpoint protocol
was not chosen after observing its quality results. This is sampled text
quality evidence, not broad VLM or model-maximum-context qualification.

An independent matched timing pair exercises existing mapped-output borrowing
with **CPU attention in both arms**, the original INT8 recipe and 24,384-column
tiles. Both use three full warmups and three measured 128-input/64-output
requests at context 512, native replay on CPUs 4–7 and adaptive clocks.

| CPU-attention configuration | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| Output borrowing off | 328.78 | 389.32 | 37.03 |
| Output borrowing on | **263.79** | **485.23** | **37.78** |

Borrowing removes 84 prefill copies and 28 decode copies at qualified sites.
All twelve generated sequences and all 32 full-vocabulary teacher vectors
match bit for bit. This is one process pair with clock drift, not a final ABBA
or RKLLM speed qualification. Borrowing remains opt-in; its 1,024-target quality
run was not repeated. The quality-passing NPU-attention run and this timing
screen use different attention paths. Their combination is the next measured
candidate. Preferred comparison rows remain unchanged, and the all-model goal
is still incomplete. Both original serving models were restored and answered
fresh requests.
[Full arithmetic, quality, borrowing, source and serving evidence](docs/benchmark-qwen3-original-quality-and-borrow-v1.json).

### October 29: RKLLM CPU ISA capture

The existing Qwen3-0.6B W8A8 SDK model was sampled on performance cores 4–7,
with separate prefill/decode windows and bounded GDB entry observations.
The capture completed with 8,650 user-CPU samples, zero reported lost samples,
16 hot-range disassemblies and 24 entry records. Debugger/profiler timings are
excluded from speed tables; preferred comparison rows remain unchanged.

Observed SDK CPU paths include eight-lane FP16 reductions, a five-output FP32
reduction reusing its input, min/max-based asymmetric scale calculation, and
INT32-to-float output conversion. These give specific comparison targets for
our generated CPU code. FP16 accumulation and quantization policy changes
require quality checks. The SDK's hottest OpenMP locations are polling loops;
its 58.94% decode libgomp CPU-sample share is not a request-latency saving.

Inspection also corrects the prior claim that packed INT8 FFN preparation is
serial: the 128×3072 kernel creates three pthreads and joins them on each call.
A CPU-only check confirms these threads inherit the caller's affinity. The
unexecuted combined-host stage's single-core prefill restriction was corrected
to CPUs 4–7; no speed result is claimed for that correction. Both original
serving models were restored and answered fresh requests.
[Findings and next actions](docs/rkllm-cpu-isa.md) ·
[Machine-readable capture and verification evidence](docs/benchmark-rkllm-cpu-isa-v1.json).

### October 29: combined host optimizations and preserved sampled quality

Four unprofiled Qwen3-0.6B processes compare NPU FP16 prefill attention with
existing mapped output borrowing, native cache invalidation and static FFN
layout off/on/on/off. Each uses three complete warmups and three measured
128-input/64-output requests, context 512, CPUs 4–7, adaptive clocks and the
original INT8 recipe. All 24 generated sequences match; all subsequent arms'
32 full-vocabulary teacher rows match the first control bitwise.

| Process / reference | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| Published RKLLM W8A8 | **199.09** | **642.93** | 32.91 |
| Control 1 | 261.39 | 489.69 | 37.96 |
| Candidate 1 | 253.19 | 505.54 | **38.04** |
| Candidate 2 | 247.64 | 516.88 | 37.68 |
| Control 2 | 271.64 | 471.22 | 37.92 |

Bold marks the best reported number in this table, not a qualified matched
RKLLM win. The candidate remains roughly 50 ms short on TTFT. Its lower TTFT
repeats across both processes, while decode shows little consistent change.
It borrows 84 prefill and 28 decode outputs; the earlier CPU-attention borrowing
pair's larger gain does not transfer unchanged to this attention configuration.

The first held-out quality worker stopped before model loading because of an
unescaped quote in its harness. That failure is retained. A corrected retry
preserves **all 1,024 full-vocabulary vectors bitwise** against the prior
NPU-attention candidate, including the repeated first sequence. Sampled
perplexity remains 30.94500, versus 30.61051 original FP16 (+1.093%). The prior
bootstrap uncertainty remains unchanged; this does not qualify all models,
VLM images, the API or maximum context. Production defaults remain unchanged.

Diagnostic clocks inside the quality retry split the prepared attention call
across all 28 layers. Median CPU packing/softmax/unpacking is 30.90 ms; NPU
QK/PV submit and wait is 15.85 ms; synchronization is 3.65 ms. Total median is
50.27 ms across 16 prefixes. These clocks are excluded from the unprofiled
speed measurements above, and category medians need not sum exactly. CPU
softmax alone has a median of 18.56 ms, identifying a concrete host-side cost.
Both benchmark owners have exited; original options, settings and selection
were restored, and both original serving models answered fresh requests.
[Raw timing arms, quality preservation, phase clocks and failed attempt](docs/benchmark-qwen3-combined-host-v1.json).

### October 29: shared CPU workers during prefill

A staged prototype replaces per-call thread creation across large RMSnorm,
quantization, dequantization, QKV preparation and FFN packing. It pins the main
thread once during prefill, uses the existing workers on CPUs 5–7, and parks
them/restores affinity afterward. Arithmetic, four work partitions, NPU recipe,
FP16 attention and the three previously measured host flags remain unchanged.
This is experimental code; production defaults and the historical preferred
cohort are unchanged.

Each process uses three full warmups and three measured 128-input/64-output
requests at context 512 with adaptive clocks. All 24 generated sequences
match, and the later processes' 32 teacher vectors match the first control
bitwise. Both candidate medians improve on both control medians.

| Process / reference | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| Published RKLLM W8A8 | **199.09** | **642.93** | 32.91 |
| Control 1 | 253.47 | 504.98 | 37.93 |
| Shared workers 1 | 230.00 | 556.52 | **38.06** |
| Shared workers 2 | 221.84 | 576.99 | 37.98 |
| Control 2 | 267.57 | 478.38 | 38.05 |

Bold denotes the best reported number, not a qualified matched RKLLM win.
Prefill still needs another 22.75–30.91 ms reduction to meet the published
target. The quality process preserved all **1,024 full-vocabulary vectors
bitwise**, including the repeated first sequence: sampled perplexity remains
30.94500 (+1.093% versus original FP16). The same sampling/uncertainty and
API/VLM/model-maximum-context limits still apply.

All five workers exited successfully. The final quality report validator
raised a missing-helper error after inference; a corrected copy revalidated
all saved arrays and 28 checks without rerunning the model or altering any
numerical gate. The original failed validator/job remain recorded. Serving
options, settings and selection were restored, and both original models
answered fresh requests.

Six standalone CPU operators also have native tinygrad VIZ CLI JSON traces.
The reader runs with tracing disabled, and raw profile/rewrite hashes are
verified unchanged. Those graph traces are separate from model timing because
whole-model PROFILE currently bypasses optimized Rockchip native replay.
[Model timings and quality](docs/benchmark-qwen3-shared-host-pool-v1.json) ·
[Operator comparisons and agent-readable VIZ traces](docs/benchmark-shared-host-pool-operators-v1.json).

### October 29: worker reuse integrated into tinygrad

The repository now contains the opt-in shared dispatcher and guarded prefill
scope. The default remains off. Current-source inference was measured with
all five worker processes succeeding, without prototype monkeypatches. Each
process uses three warmups and three measured 128-input/64-output requests at
context 512, CPUs 4–7 and adaptive clocks, with the existing host flags enabled
in both arms.

| Process / reference | TTFT (ms) | Prefill proxy (tok/s) | Decode (tok/s) |
|---|---:|---:|---:|
| Published RKLLM W8A8 | **199.09** | **642.93** | 32.91 |
| Integrated control 1 | 252.09 | 507.76 | 37.94 |
| Integrated shared workers 1 | 211.12 | 606.29 | 38.08 |
| Integrated shared workers 2 | 207.47 | 616.96 | 38.03 |
| Integrated control 2 | 265.69 | 481.77 | **38.11** |

Bold marks the best reported number, not a matched RKLLM qualification.
Prefill remains 8.38–12.03 ms short of the published target. All 24 generated
sequences, all 32 teacher rows and all 1,024 held-out full-vocabulary vectors
match bitwise. Sampled perplexity remains 30.94500; prior quality uncertainty,
other-model and API/VLM/maximum-context limits remain explicit.

The subsequent serving reload exposed parameter discovery recursively entering
new JIT/runtime metadata. Both metadata attributes now hold weak references;
the model-state getter dereferences explicitly. Two new regressions cover a
warmed JIT and cyclic runtime state. The final CPU checks include 108 tests
and 8 subtests, 6 explicit hardware skips, mypy on 285 files and repository
Ruff. Generated C for all six operator fixtures and the native dispatcher
expression remain identical after this metadata-only fix. Exact timing-source
files are preserved with hashes matching the frozen measurement manifest;
post-fix throughput has not been rerun.

The original GPU worker stayed loaded. Only the failed NPU session was reloaded
after the fix, and both original models are ready with their original options,
settings and selection. Both answered fresh requests. The all-model speed goal
remains incomplete.
[Integrated timings, quality, source provenance and serving recovery](docs/benchmark-qwen3-shared-host-pool-integrated-v1.json) ·
[Shared-worker implementation](/home/orangepi/tinygrad/tinygrad/llm/kernels/rockchip_shared_pool.py).

### Qwen2.5 1.5B adaptive software screen — October 29

| Model / candidate | Prefill proxy, RKLLM / oNPU (tok/s) | Decode, RKLLM / oNPU (tok/s) | Decision |
|---|---:|---:|---|
| Qwen2.5 1.5B, prepared QKV + shared CPU + fused SwiGLU | **338.35** / 284.96 | **16.69** / 12.24 | Rejected; decode regressed. |

Three measured 128-input/64-output requests at context 512, adaptive governors and no sudo. The worker failed during report finalization after writing timing and 32-target teacher arrays. Independent comparison of those saved arrays confirms bitwise equality to the prior preferred recipe; the failed worker status is preserved. This does not qualify independent RKLLM quality equivalence. A separate opt-in decode pool for two KV heads is being tested next. [Measured trials and independent numerical verification](docs/benchmark-qwen25-adaptive-screen-v1.json).

### Qwen2.5 1.5B: opt-in two-KV-head decode pool — October 29

| Model / candidate | Prefill proxy, RKLLM / oNPU (tok/s) | Decode, RKLLM / oNPU (tok/s) |
|---|---:|---:|
| Qwen2.5 1.5B, CPU decode pool | **338.35** / 303.94 | 16.69 / **16.73** |

Three unprofiled measured requests after three warmups, 128 input/64 actual output, context 512. All 32 checked full-vocabulary teacher vectors remain bitwise equal to the prior local recipe. No sudo or governor/IRQ changes. Prefill is still below the reference; decode's small lead needs process-level repetition. The worker completed successfully, but the original validator incorrectly required 28 distinct source hashes for 28 same-shaped CPU kernel calls; independent revalidation preserved that ancillary failure and verified primary timing/numerical gates and actual shared source hashes. [Trials, scope and verification](docs/benchmark-qwen25-decode-pool-v1.json).

## Qwen3.5 scalar-loop backend qualification — October31

The actual backend C-loop port reports 0.8B at 324.04 / 27.48 and 2B at 238.66 / 13.63 prefill/decode tok/s. Each uses 128 input / 64 output tokens at context 512, three full warmups and three measured requests. All 32 full-vocabulary vectors were read from the actual scalar replay's live argmax input and match the same-day control bits. The 2B decode median margin over 13.59 is only 0.3%; this is not a broad statistical or independent quality certification. The 0.8B HTTP result above is separate. [All scalar trials and restoration](docs/benchmark-qwen35-scalar-production-v1.json).
