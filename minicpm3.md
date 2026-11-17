# MiniCPM3-4B: observations, hypotheses, and test ledger

## CURRENT VERDICT 2026-11-14 — **decode wins; prefill verdict depends on build**

**Shipped exact-FP32 build:** MiniCPM3 prefill still loses in five strict-clock cohorts, with
oNPU/RKLLM ratios **0.8884–0.9559** and paired gaps **+64.7…+183.7 ms**. The 9-pair soak-v4
measurement below is historical evidence for its own cohort, not the current headline.

**Experimental FP16-attention build:** `cohort-224828` measured prefill **1304.3 vs 1395.7 ms
(1.0701×)** and decode **6.160 vs 5.923 tok/s (1.0400×)** in one window. This path is
default-OFF, emits **4 distinct IDs/64** with a period-2 cycle, and its output defect remains
**unidentified**. The timing win is not approved as a quality-qualified or shipped-build result.

**Decode on the shipped build is qualified:** `soak-minicpm3-hb-v1` measured oNPU **6.0195 tok/s /
166.1 ms** vs local RKLLM **5.8260 tok/s / 171.6 ms**, paired median ratio **1.0389**, with all
output IDs matching our own recorded reference.

Never combine these build-specific results into one MiniCPM3 prefill verdict.

---

## 1. Workload contract

MiniCPM3 timing comparisons use the declared cross-scheme basis: oNPU Q8_0 GGUF versus RKLLM w8a8.
The workload is 128 input tokens, 64 requested output tokens, context 512,
`--chunk-size 128 --tile-columns 24384`, NPU domains 3 × 3 GiB, clocks pinned CPU4/6 = 2256000,
NPU min = 1e9, DDR = 2112000. "Bit-exact" means identical `generated_ids` (64/64 against
`analysis/minicpm3/recorded_reference.json`, sha `69d2b997…`), not equality to RKLLM output.

Never quote cross-window medians on this box: RKLLM's own median moved 1447.3 → 1580.0 ms
between windows, and in soak v2 its per-pair spread was **49 %** (1417–2109 ms). Only paired,
same-window numbers count.

---

## 2. CPU labels and vendor inter-submit gaps

oNPU values come from the `F32W2-ON1` profile; RKLLM values come from three ioctl traces. For each
trial, `gap_i = t0(i+1) − t1(i)` is summed separately within each `core_mask` stream; the reported
trial value is the **mean of the three per-core gap sums**. These measured intervals are not a
complete host-phase total and do not directly identify individual CPU operations. Full ledger and derivation:
`analysis/minicpm3/prefill/PREFILL_TABLE_CPU_NPU.md`.

| measured quantity | oNPU | RKLLM | basis |
|---|---:|---:|---|
| CPU profile-label sum / mean per-core gap sum | **969.252 ms** | **646.111 ms** | different measurement boundaries; not a direct CPU comparison |
| MLA fused-attention CPU label | **467.581 ms** | not separated | RKLLM trace places QK/PV on NPU; softmax share unresolved here |
| MLA-projection CPU label | **197.492 ms** | not separated | no verified role-level mapping in these gap buckets |
| copies | **42.119 ms** | not separately measured | keep outside the CPU label total |

## 3. NPU phase — emitted oNPU labels and vendor busy estimate

The canonical profile sums to **466.317 ms** of oNPU NPU labels: **385.825 ms** on dom0 and
**80.491 ms** on dom1. The vendor's three traces give a mean per-core `hw_ns` busy estimate of
**777.483 ms**. These are different estimators, so the approximately **311.2 ms** difference is indicative and does
not support the former role-by-role speed claims. The measured labels and raw derivation are in
`analysis/minicpm3/prefill/PREFILL_TABLE_CPU_NPU.md`.

## 4. Resource summaries and limits

| measured quantity | oNPU | RKLLM | interpretation |
|---|---:|---:|---|
| CPU profile-label sum / mean per-core gap sum | **969.3 ms** | **646.1 ms** | different boundaries; not directly comparable |
| NPU-label sum / per-core driver-busy mean | **466.3 ms** | **777.5 ms** | different estimators; indicative only |
| copies | **42.1 ms** | not separately measured | keep separate |
| wall observations | **1488.0 ms** | runner walls **1468.0 / 1446.1 / 1495.5 ms** | separate runs, not a paired verdict |

The oNPU labels reconcile to 1477.7 ms versus its 1488.0 ms wall (10.3 ms residual). The mean
per-core gap sums plus mean per-core busy estimates leave 19.5–35.8 ms against the three JSONL spans;
this per-core residual is not assigned to a named cause. The raw measurements and method are in
`analysis/minicpm3/prefill/PREFILL_TABLE_CPU_NPU.md`.

## 5. Current work and remaining gates

- The shipped exact-FP32 prefill remains behind in five strict-clock cohorts
  (**+64.7…+183.7 ms**); see `analysis/minicpm3/prefill/FINAL_SPEED_VERDICT.md`.
- The faster FP16-attention configuration remains default-OFF and unapproved because its output
  defect is unexplained. A default-off decision trace is prepared in
  `~/tg-minicpm3-fp16-trace` (branch `codex/minicpm3-fp16-trace-20261114`); no hardware trace has
  been captured.
- Historical roofline and path-to-win documents remain model-based forecasts, not current savings
  budgets or a measured path to parity.
- Any new hardware measurement awaits the required manual clock preflight and an exclusive hardware
  window.

## 6. Historical exact-FP32 lever evidence (not additive)

| # | lever | env | measured |
|---|---|---|---|
| 1 | row-fold + value-row-major + row-paired attention | `ONPU_INT8_ROW_FOLD` `ONPU_MLA_VALUE_ROWMAJOR` `ONPU_MLA_ATTN_ROWS=2` (`+ONPU_MLA_HEAD_BLOCK=4`) | 1773.2 → 1576.8 ms (−196) |
| 2 | quantize share | `ONPU_PREFILL_QUANT_SHARE` | −14 ms (quantize 562 → 438 calls) |
| 3 | FFN residual fold (SwiGLU-pack route) | `ONPU_PREFILL_RESIDUAL_FUSE` | −43.7 ms in one window, **−6 ms at paired median** ⇒ single-window A/Bs overstate |
| 4 | residual fold joins the parked pool | `@shared_program` on `_dequant_residual` | offline −113.8 ms/62 blocks, BITDIFF 0 |
| 5 | MLA projection k-pair kernel | `ONPU_MLA_PROJ_KPAIR` | **−25.0 ms ABBA** (label −21.7) |
| 6 | **FP32-prepacked projection weights** | `ONPU_MLA_PROJ_F32W` | corrected F32W2 ABBA: TTFT **−36.82 ms**; projection label **237.6 → 198.8 ms (−38.8)**; uint32-identical (0 of 1,810,432). **Costs +310 MiB RSS** |
| 7 | (bundle) b1+b2+b4 combined arm | — | 1562.6 ms TTFT, ids 64/64 |

Bundles: `analysis/minicpm3/prefill/bit-exact-b1`, `-b2`, `-b3`, `-b4`, `l1-proj-kpair`,
`proj-f32w` (+ `f32w-hw` hardware A/B). Trees: `/home/orangepi/tg-exp-h1` (5 levers),
`tg-exp-h4` (soak-v4 config), `tg-exp-h5` (+ f32w).

**Caveats on levers 3 and 6:** the FFN fold's −43.7 ms came from a single-window A/B, while the
paired medians moved only −6 ms; use the paired result. The initial F32W run was half-patched and is
superseded by the corrected `f32w2-hw` ABBA. Its **−36.82 ms** is a local increment, not a
soak-validated end-to-end saving. The **+310 MiB RSS cost** must be considered before integrating
candidate levers.

## 7. Closed levers — measured negatives, do not retry

| attempt | what it tried | result |
|---|---|---|
| 8-unit qk blocking (8 shapes) | more accumulators ⇒ fewer loads per FMA | +1.4 … +66 % slower, all bit-exact (armv8: 32 v-regs; `attn6/`) |
| pointer-increment addressing | hoist packed addressing | −1 %, inside noise; LLVM already strength-reduces (`attn7/`) |
| 8-column PV / vector-max softmax | wider PV, vector max pass | ≤1 %, bit-exact (`attn-round4/`) |
| causal softmax tail skip | stop max/sum at the causal end | bit-exact (fnv identical), **~0.4 ms/call ≈ −2 %**, inside the harness noise band (`attn-causal-smskip/`) |
| PV tail skip | shorten PV loops | **already exists** in `mla_pv_row2x2`; the zero-tail scan costs 0.0003 ms/call ⇒ 0.02 ms/prefill, no hidden win (`pv-rowskip/`) |
| idle A55 cluster as 4 extra workers | hybrid 8-worker pool | **1.7–2.3× slower** (A55 5.3–6× slower/core; DDR saturates at 2–4 threads: memcpy 23.9/13.2/7.6/3.5 GB/s for 1/2/4/8 threads; `cluster9/`) |
| NPU MLA-projection prefill | move projections to grouped FP16 NPU matmuls | **net-neutral** (+3.4 ms; grouped matmul task-bound at 111.6 ms/124 calls, pack 95 ms) **and changes ids** (`npu-proj-hw/`) |
| shared host pool for prefill | `ONPU_SHARED_HOST_POOL=1` | slower than per-call dispatch at this granularity (`RFPOOL-C`) |
| vendor A16/C4 M64 recipe | port the captured register recipe | analysed, not armed (`SDK_EXTENSION_REJECTED.md`, `K128_REJECTED.md`) |

## 8. What has been tried and closed (attention optimization remains unproven)

The measured local increments do not establish an integrated exact-FP32 win. Do not use
roofline-efficiency percentages or sum isolated lever results as a current path-to-win:
the combined H5 candidate still needs a matched hardware cohort. Every listed attempt to move the
fused attention kernel has been measured, and none succeeded:
8-unit qk blocking (8 shapes, +1.4…+66 % slower, armv8 32-v-register ceiling); pointer-increment
addressing (−1 %, inside noise); 8-column PV and vector-max softmax (≤1 %); causal softmax tail skip
(bit-exact but ~0.4 ms/call ≈ −2 %); PV tail skip (already implemented; the zero-tail scan is
0.0003 ms/call); the idle A55 cluster as 4 extra workers (1.7–2.3× **slower** — A55 is 5.3–6× slower
per core and DDR saturates at 2–4 threads). The projection kernel has local measured increments:
kpair (−25 ms) and corrected F32W2 ABBA (−36.82 ms). Their combined effect in the current
candidate has not been measured.

## 9. Evidence index

- Decomposition tables: `analysis/minicpm3/prefill/PREFILL_DECOMPOSITION_20261111.md`
- Roofline accounting + the case study where a projection was off by 166 ms:
  `analysis/minicpm3/prefill/ROOFLINE_ACCOUNTING.md`, `PREFILL_FORECAST.md`
- Soaks: `soak-prefill-paired-20261110-222655` (v1, inconclusive), `soak3-prefill-paired-20261111-045856`
  (v2-equivalent, inconclusive + one protocol violation documented),
  `soak4-prefill-paired-20261111-065048` (**decisive LOSE for the exact-FP32 build in that cohort**)
- Pre-registrations: `PREFILL_SOAK3_PREREGISTRATION.md`, `PREFILL_SOAK4_PREREGISTRATION.md`,
  `PREFILL_PAIRED_SOAK_PROTOCOL.md`
- Register/dispatch capture: `analysis/minicpm3/rkllm-regs/{DISPATCH.md,VERIFY.md,submits/,bo/}`
- Remaining-budget sheet and closed-lever list: `analysis/minicpm3/prefill/budget-20261111/`
- Strategy: `analysis/minicpm3/prefill/STRATEGIC_ACCOUNTING_20261111.md`
