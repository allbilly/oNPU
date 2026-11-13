# ChatGLM3-6B INT8 decode: progress against RKLLM

**Objective: make oNPU faster than RKLLM on ChatGLM3-6B INT8 decode.**
**STATUS: MET on 2026-11-10.** Two independent soaks of the final stack, all
`generated_ids` bit-exact on every trial:
- **soak-v18 — the authoritative clean run: PASS on every hard gate, all 3 pairs
  accepted (0 °C start gaps). oNPU 5.1180–5.1214 tok/s (195.3–195.4 ms/token) vs
  RKLLM 5.0560–5.0630 (197.5–197.8), paired median ratio 1.0115 = oNPU +1.15%,
  every pair ahead (1.0109–1.0129), sd 0.0010.**
- soak-v17: +1.72% on its accepted pairs (1.0184/1.0161; third pair rejected on a
  5 °C start gap but +1.43% anyway), sd 0.0016.

**MiniCPM3-4B decode WINS, verified twice (2026-11-10).**
- soak-minicpm3-hb-v1: oNPU 6.0195 vs RKLLM 5.8260 tok/s, paired median
  **+3.89%**, ids bit-exact, gates PASS.
- s11 re-verify of the full stack: oNPU **6.1244/6.1298** vs RKLLM
  5.8915/5.8545, paired median **1.0433 (+4.33%)**, sd 0.0053, 312
  submits/token, all trials 1 GHz, gates PASS.
Decisive levers: head-blocked MLA decode kernels (`ONPU_MLA_HEAD_BLOCK=4`, qk
8.09->7.46, pv 8.07->4.11 ms/token) plus the session-2/3 host stack.

**MiniCPM3-4B prefill — current answer is build-dependent. The shipped EXACT-FP32
build trails; the default-OFF fp16 build WINS 1.0701× (`cohort-224828`, every gate
passed).** This block records the **exact-FP32** measurement only — it is not a
rebuttal of the win and it must never be quoted as "MiniCPM3 prefill lost".
soak-v5 (2026-11-11, pre-registration committed `788719f` BEFORE any arm, n=7 ABBA
pairs, 55 °C start gate, per-arm single-owner gate `owner=0 load=0.35–1.96`, ids 64/64
every oNPU arm, **exact-FP32 build**): oNPU **1477.5 ms** median vs local RKLLM
**1427.3 ms** in the same window ⇒ delta **+50.2 ms**, median pair delta **+54.7**,
ratio **0.9661** (median ratio 1.0390), sign **0/7** (exact binomial p=0.0156),
paired-bootstrap 95 % CI **[+36.1,+61.0] ⇒ decisive LOSE**. Together with soak-v4 (0/9)
that is **16 of 16 pairs favouring RKLLM on that build**: a real ~3.5 % gap, not drift.
soak6 adds oNPU 1466.1 vs 1403.0 (**+63.2 ms**) and a **+64.7…+183.7 ms** spread over
five strict-bucket cohorts (`analysis/minicpm3/prefill/FINAL_SPEED_VERDICT.md`).
TTFT trajectory (bit-exact, warm-cache probe):
**2407 (recorded cohort) -> 2300 -> 1911 -> 1850 -> 1799 -> 1706 -> 1684 -> 1477.5 ms**
= **−206 ms of genuine progress**, but the old "-13 %" compares oNPU 1684 against a
recorded RKLLM 1461.6 from a *different cohort* — this board's rival median moved
**+16.5 ms** between cohorts, so that comparison is invalid. Do not re-derive a
favourable ratio by mixing cohorts.
New bit-exact lever found and measured this round: `ONPU_SWIGLU_CHANNEL_SCRATCH=1`
+ `ONPU_SWIGLU_BATCHED_PACK=1` (+ `ONPU_EXP2_FAST_PATH`/`ONPU_EXP2_SCALE_BITS`)
activates a fully implemented but **never-executed** batched-exp2 pack path (the
`sdk_batch4` conjunction needs all four flags; the shipped env set only two).
ABBA **−5.91 ms** (sign 2/2), pack label 76.30/76.65 → 71.55/72.27 ms, and
byte-equality proven (623,616-byte payload identical, scales identical). Evidence:
`analysis/minicpm3/prefill/batched-pack-ab/`. Three bit-exact fusion levers got
most of it: `ONPU_MLA_QK_SOFTMAX=1` (-59 ms), `ONPU_MLA_FUSED_ATTN=1`
(638.8 -> 553.0 ms attention, -86 ms), `ONPU_MLA_FUSED_QUERY=1` (-21 ms).
The earlier "structurally blocked / NPU floor 1486 ms" claim was **wrong** — it
came from a non-native 32-second profile; the native prefill NPU phase is
~462 ms and the phase is host-bound.
The last attempt (the one that would have won prefill): reimplement the vendor's
FP16 CNA attention QK+PV on the NPU (`ONPU_ATTN_FP16_NPU=1`, 12-file patch set,
default OFF). It measured TTFT 1289.2/1305.4/1319.7 ms (median 1305.4) vs
in-session RKLLM 1440.1/1462.5/1579.1 (median 1462.5) and left decode unchanged
at 6.02 tok/s — a real prefill speed win. The decisive same-window cohort is
`cohort-224828` (2026-11-12 22:48, every gate passed): prefill **1304.3 ms** (sd
1.5; trials 1307.6/1304.1/1304.2/1306.1/1304.3) vs RKLLM **1395.7 ms** pooled
(`rk_before` 1397.748 + `rk_before2` 1392.293, merging to 5.4 ms) ⇒ **1.0701×
faster**; decode in the same cohort **6.160 vs 5.923 tok/s ⇒ 1.0400×**. Both
arms were NPU-pinned at 1 GHz before *and* after every trial, DDR 2112 MHz.

The build is default-OFF and its output diverges: **4 distinct ids/64, a period-2
limit cycle** (`1544, 59324, 73440, 73440, 1217, …`, **longest run 2**). The
older "max run 123 / period-1 attractor" figure came from a **different prompt**
(`FP16_LEVER_REPRODUCED.md`) and must not be quoted as current.

The 2026-11-10 "inherent systematic FP16-rounding accumulation" certification is
**SUPERSEDED**. The 2026-11-12 measurements put fp16-vs-exact **prefill** logits
at **max │Δ│ 0.0064, mean 0.0005, top-1 128/128**, with the attention pool
(`POOL_REFUTED_DIVERGENCE_IS_POST_PREFILL.md`) and **62/62 `cache_k`** tensors
(`CACHE_IDENTICAL_CONTRADICTION.md`) **bit-identical**, and JIT=0 ids == JIT=1
ids. So the divergence is **post-prefill and its cause is UNIDENTIFIED**
(`ROUND21_PROBE_FAILURES_AND_LESSON.md`) — the win is **measured and gated,
withheld for an unexplained defect**, not a proven precision limit. Decision:
exact-FP32 attention stays the shipped default; the speed win is withheld until
the defect is explained. Next prefill work is (a) explaining that post-prefill
divergence and (b) the bit-exact margin (quantize-reuse -11 ms, row-fold/value-
row-major ~-35 ms, row-paired attention -95 ms, `E_*` layout reshapes ~-55 ms,
f16→f32 cast fold ~-39 ms — **do not sum these; overlap has never been measured**).
See `benchmark.md` (its `## READ THIS FIRST` section) and
`analysis/minicpm3/prefill/{THREE_WAY_LOGITS.md,POOL_REFUTED_DIVERGENCE_IS_POST_PREFILL.md,
CACHE_IDENTICAL_CONTRADICTION.md,ROUND21_PROBE_FAILURES_AND_LESSON.md}`.

**MiniCPM3-4B status (current): prefill is WON on the fp16 build (1.0701×)
subject to that build gate; decode wins outright (1.0400× same cohort, 1.0389×
soak-minicpm3-hb-v1).** The shipped **exact-FP32** build is a *separate* measurement
and still trails prefill: soak-v5 oNPU 1477.5 vs 1427.3 (**+50.2 ms**), soak6
oNPU 1466.1 vs 1403.0 (**+63.2 ms**), spread **+64.7…+183.7 ms** across five
strict-bucket cohorts (`analysis/minicpm3/prefill/FINAL_SPEED_VERDICT.md`); soak-v4
0/9 plus soak-v5 0/7 = **16 of 16 pairs favour RKLLM on that build**. The old
"≈-13 % / 1683.9/1685.1 ms" framing is dead — it compared across cohorts. Remaining
work is the divergence explanation plus the bit-exact margin, not the SDK tiling
port (that premise was refuted, see §0.5 of this file).

**Fairness, operating protocol and the retraction list now live in §11–§16 below** — they
were previously only in the two session-transfer files (`handoff.md`, `HANDOFF.md`), which
are archived at `analysis/archive/2026-11-13/` as
`handoff-session4-minicpm3-prefill.md` and `HANDOFF-session2-chatglm-decode.md`. Read §11
before quoting any cross-scheme number.

**Session-5 update (2026-11-10 evening): the prefill gap is fully measured and the
premise is corrected; the user authorised the vendor-style FP16 NPU attention.**
A direct measurement of the stock RKLLM runner (LD_PRELOAD `ioctl` shim reading the
driver's `hw_elapse_time`; reference-only, oNPU never calls librknnrt) gives vendor
prefill = **1468 ms wall = ~780 ms NPU busy/core (690 matmul + 90 attention) + ~690 ms
host**, vs oNPU = **462 ms NPU + ~1222 ms host** (TTFT 1683.9). The vendor's NPU is
*slower* than ours, so the gap is host-side. Two premises are refuted at the register
level: the vendor has **no m=128 deep-K tile** (executed prefill is 2x64-row A16/C4
M-chains 14+50; weights stream twice, exactly like oNPU) and the *SDK M128/A16-C4
tiling port* is at best an ioctl-count lever (~-11 ms, measured: `ONPU_SDK_DEEPK`
gave 1826/1699 ms vs baseline 1749/1695, a wash/regression). The real vendor advantage
is that it runs MLA attention **QK+PV as FP16 CNA matmuls on the NPU** (dom1 helper
stream: 160 chains/layer = 40 heads x (QK+PV) x 2 chunks, 250 ms device; softmax stays
on the CPU), while oNPU runs exact FP32 attention on the CPU (553 ms). Evidence:
`analysis/minicpm3/rkllm-regs/{vendor-timing/VERIFY.md,DOM1_HELPERS.md}`,
`analysis/minicpm3/prefill/HOST_GAP_STRATEGY.md`.
Bit-exact margins measured/landed: `ONPU_PREFILL_QUANT_REUSE=1` (-11 ms, 64/64 ids
identical), `ONPU_MLA_VALUE_ROWMAJOR + ONPU_INT8_ROW_FOLD` (~-35 ms, byte-identical),
residual fold parked on a symbolic-shape guard crash. The user then authorised the
vendor-style FP16 NPU attention for prefill (generated_ids will change; quality parity
vs the FP32 reference + a new recorded reference become the gate). GO cost model:
-491 ms central / -330 pessimistic; design and wiring plan in
`analysis/minicpm3/prefill/attn-npu/REPORT.md`, implementation in progress.
Negative results banked this session: m=128/128-row K-split and the SDK deep-K chain
(wash/regression), FP16 NPU absorbed projections (ids diverge at token 3 -> rejected
under the exact gate, reintroduced only as part of the authorised attention path).

**FP16 NPU attention landing (2026-11-10 evening, authorised basis).** The vendor-style
prefill attention is implemented and measured on hardware (12-file patch set, flag
`ONPU_ATTN_FP16_NPU=1`, default OFF; see
`analysis/minicpm3/prefill/attn-npu/{REPORT.md,wiring/merged/MANIFEST.md}`):
unabsorbed MLA form with two grouped FP16 expansion matmuls (k_nope/v from the latent
cache), QK (40 groups, m=128, n=128, k=96) and PV (k=128, n=64) as version-9/10
row-major FP16 grouped plans on the NPU, and the exact-order CPU softmax (pool-
parallel, byte-identical to the serial path) in between; decode untouched.
**SPEED measured, and that win now stands: cohort-224828 reads prefill 1.0701×
(1304.3 vs 1395.7 ms) and decode 1.0400×. The 2026-11-10 quality read (`QUALITY_STATUS_20261110.md`)
called the 64-token greedy sequence degenerate (repetition of 73440/1217 after token 2
vs the FP32 reference's normal sequence) and attributed it to an implementation bug;
that attribution is **SUPERSEDED** — the divergence is post-prefill with cause
UNIDENTIFIED (top of this file). The build stays default-OFF: the number is measured
and gated, not shipped.**
Measured (clean paired sequence, 2-token prefill probe, same session, clocks pinned):
oNPU baseline **1697.3 ms** TTFT, vendor RKLLM **1462.5/1440.1/1579.1 ms** (median
1462.5), FP16-attention build **1319.7 ms** (earlier clean run 1289.2) -> **-377.6 ms
vs our own baseline (-22.2%) and -142.8 ms vs in-session RKLLM (prefill 9.7% faster;
+11.8% vs the recorded 1461.6 ms reference)**. Prefill submits 932 -> 1180 (=932+248
attention) with native prefill replay; label sum 1738.1 -> 1282.8 ms; the pooled
softmax pack 338.3 -> 87.3 ms; decode unchanged 6.02 tok/s (still the verified +3.9%).
This is the prefill speed win on the AUTHORISED basis:
FP16 QK/PV/expansion operands change generated_ids (first token [1544,59324] vs
[59320,0]), so the exact-id gate is replaced by the pre-registered quality criterion
v2 (`attn-npu/verify/QUALIFICATION.md` §3: BUG/NOISE-CONSISTENT/GREY bands on per-step
logit deltas vs top-1/top-2 margins, two-capture determinism, held-out 128-token
prompts). That v2 gate was then read as a failure and is now **SUPERSEDED**: see the
top of this file (divergence is post-prefill, cause UNIDENTIFIED).
The old bit-exact prefill levers remain available as margin: `ONPU_PREFILL_QUANT_REUSE`
(-11 ms measured), `ONPU_MLA_VALUE_ROWMAJOR`+`ONPU_INT8_ROW_FOLD` (~-35 ms), and the
bit-exact row-paired attention kernel in `analysis/minicpm3/prefill/attn3/` (-95 ms).
Bug fixes required in the set: `mla_exp2v` needed the shipped `rockchip_exp2_vector`
|x|>=125 guard (the unguarded fast path produced 84,684/655,360 NaN probabilities on
real scores), and the replay needed the row-major weight-gate exemption for per-forward
pack operands (ABI 9/10) or native prefill capture refuses to engage (2q evidence:
2548 ms = eager fallback).

The gap is now **−2.2 ms/token in oNPU's favour** (195.3 vs 197.5 ms), from +11.74 ms
against it at session start.

Path: session start 4.7711 tok/s (soak-v3, gap 11.74 ms) → soak-v13 4.9611
(−1.76%) → session-2 parity 4.96→5.05 (§0.3–0.4e) → **session-3 win 5.124
(+1.72%)**. The winning lever is the **block-major weight placement**
(`ONPU_BLOCK_DOMAIN_ORDER`, §0.4f): it removed ~107 of the 111 IOMMU-domain
switches the blocking submit path was paying per token.

Every step is bit-exact: `generated_ids` identical to the reference, 64 tokens,
on every trial and every soak. This file is the honest scoreboard; the detailed
reasoning and every closed route live in `CHATGLM_DECODE_ANALYSIS.md`.

---

## 0. Session 2 (2026-11-10) — corrected model and a proven 2 ms lever

Three facts changed the plan. Read this before §1; the numbers in §4 and §8 are
superseded where they conflict.

### 0.1 The host labels were inflated 1.3387× (measurement bug, corrected)

`run_decode_arms.py:184` divided the cumulative replay profile by 186 tokens, but the
profile file accumulates over 249 decode replays. Every per-label ms/token in the
2026-11-09 arms artifacts is therefore inflated by 1.3387×. Corrected shipped-config
per-token costs (per-call µs in brackets):

| label | ms/tok | calls |
|---|---:|---:|
| `rockchip_cpu_attention` | 1.305 | 28 (46.6 µs) |
| `rockchip_quantize` | 1.219 | 171 (7.1) |
| `rockchip_gated_activation_vector` | 1.106 | 28 (39.5) |
| all COPY | 0.838 | 342 (2.5) |
| `rockchip_dequantize` | 0.544 | 143 (3.8) |
| `E_32_32_2_2` (q-rotary+cat, identified by host-attn) | 0.500 | 28 (17.9) |
| `rockchip_cpu_rmsnorm` | 0.386 | 57 (6.8) |
| `E_1024_4` | 0.371 | 143 (2.6) |
| `E_3424_4` | 0.211 | 56 (3.8) |
| `E_4096_3` | 0.176 | 84 (2.1) |
| `rockchip_grouped_dequantize` | 0.139 | 28 |
| **host + copy total** | **6.91** | 1351 host ops |

NPU labels sum to 193.28 ms; profiled total 200.19 ms vs soak-v13 wall 201.57 ms.
The launch census is the point: **1351 host ops/token at ~5.1 µs each**. Host time is
launch overhead, so fusion/reduction of launches is the lever, not arithmetic.

### 0.2 The n-split merge lever is REFUTED (0.00 ms)

A 3-core decode matmul is *already* one ioctl containing 3 tasks
(`ops_rockchip._matmul_parts` -> `RockchipMatmul.prepare`: `self.tasks=3`,
`core_mask=0b111`, one `DRM_IOCTL_RKNPU_SUBMIT`). A 3-group grouped call is also one
ioctl with 3 tasks (`RockchipGroupedMatmul`, `active=3`), so merging n-parts changes
neither submits nor tasks; it only adds activation payload replication. Counters
confirm: profile lines carry `submits=171, tasks=513` per decoded token, exactly 3.000
tasks/submit, and unprofiled soak-v13 `decode_submits=10773` over 63 decode steps =
171.0/token. Do not build the n-split merge.

### 0.3 The real per-call fixed cost is per SUBMIT, and merging submits works

Refit from the same artifacts (988 token deltas, 14 label rows):
`ms_per_call = 0.034573 + MB_per_call / 32.03 GB/s` (R² = 0.99985). On decode data
this is degenerate with a per-task model (every call has 3 tasks), so it was settled
with a primitive probe, `scripts/probe_merged_submit.py`: two independent real INT8
matmuls submitted as 2 ioctls vs 1 ioctl (6 tasks either way), interleaved paired
rounds, outputs compared byte-for-byte:

| pair (MB) | 2 submits | 1 submit | saving | outputs |
|---|---:|---:|---:|---|
| 22.5 | 0.8798 ms | 0.8579 ms | **−22.9 µs** | identical |
| 67.1 | 2.1476 | 2.1214 | **−25.2 µs** | identical |
| 201.3 | 6.3297 | 6.2936 | **−36.2 µs** | identical |

**The ~34.6 µs is paid per ioctl, not per task.** Mechanism that works: patch the
earlier plan's per-core terminating tail into a PC jump to the later plan's body, then
submit one ioctl with the descriptors ordered core-major `[A0,B0,A1,B1,A2,B2]` and
`subcore_task = ((0,0),(0,0),(0,2),(2,2),(4,2))`.

The decode graph has exactly **113 adjacent NPU submit groups vs 171 submits**: 28×
`[24576_4096, 2816_4096]`, 28× `[grouped 4096_4096, 1536]`, 1×
`[15872_4096, 24576_4096, 24576_4096]` (lm_head shards). Merging them is expected to
save **≈1.9-2.0 ms/token** at bit-identical output. Implementation is in progress
(`rockchip_replay.py`, flag `ONPU_MERGE_SUBMITS`, default off).

### 0.4 Stack measured on hardware: soak-v14, gap −1.76% → −0.94%

`soak-v14-20261110` (55 °C cold start, n=3 pairs, 5 trials, 64 tokens, bit-exact ids)
ran the integrated stack with two levers active — the submit merge
(`ONPU_MERGE_SUBMITS=2`) and the fused FFN/decode pack
(`ONPU_WIDE_RAW_SWIGLU_DECODE=1`). The QKV/RoPE lever was gated at the time (a
boolean-precedence bug in its install predicate; fixed afterwards, see §0.5).

| pair | oNPU tok/s | RKLLM tok/s | ratio | gap % |
|---|---:|---:|---:|---:|
| 1 | 5.0194 | 5.0670 | 0.9906 | −0.94 |
| 2 | 5.0223 | 5.0460 | 0.9953 | −0.47 |
| 3 | 4.9400 | 5.0580 | 0.9767 | −2.33 |
| **median** | | | **0.9906** | **−0.94** |

oNPU ms/token 199.23 / 199.11 / 202.43 against RKLLM 197.36 / 198.18 / 197.71.
`decode_submits` = 7119/63 = **113.0 submits/token** (merge confirmed), tasks
unchanged at 513, all 64-token ids bit-exact, `fused_swiglu_ffn_blocks=28`,
`fused_swiglu_decode_blocks=28`, native replay engaged. Pair 3's oNPU arm degraded
monotonically (5.004 → 4.863, last two trials ending at 800 MHz NPU) while its
RKLLM arm stayed flat — thermal, not lever-related; it is included, not excluded.
Cumulative: **11.74 ms → 1.9 ms gap**, from 4.9611 to 5.02 tok/s.

### 0.4b soak-v15: PARITY — paired median ratio 1.0003 (+0.03%)

`soak-v15-20261110` is the same protocol as v13/v14 (55 °C cold start, n=3 pairs,
5 trials, 64 tokens) and adds the prepared-QKV/RoPE fusion
(`ONPU_DECODE_FUSED_QKV_ROPE=1`) with the per-token QKV-bias materialisation fixed
(§0.4c). All pairs accepted (0 °C temp gap), all ids bit-exact.

| pair | oNPU tok/s | RKLLM tok/s | ratio | gap % | oNPU ms | RKLLM ms |
|---|---:|---:|---:|---:|---:|---:|
| 1 | 4.9996 | 5.0500 | 0.9900 | −1.00 | 200.02 | 198.02 |
| 2 | 5.0380 | 5.0300 | 1.0016 | +0.16 | 198.49 | 198.81 |
| 3 | 5.0374 | 5.0360 | 1.0003 | +0.03 | 198.52 | 198.57 |
| **median** | | | **1.0003** | **+0.03** | | |

**oNPU is at parity with RKLLM.** Two of three pairs are ahead; pair 1 is a −1.0%
thermal/baseline outlier of the same kind seen in every soak. Spread 0.9900–1.0016,
sd 0.0063. Scoreboard: 4.7711 (v3) → 5.0378 (v15 median) = **+5.6% over the session,
gap 11.74 ms → ~0.0 ms**.

### 0.4c The per-token QKV-bias densification ("E_36_2_32_2"), found and fixed

The prepared-QKV lever initially *cost* 1.042 ms/token via a new profile label
`CPU:E_36_2_32_2` (28 calls, 37 µs, shape 36×2×32×2 = 4608). Root cause: ChatGLM3-6B
has a per-layer `attn_qkv.bias` (F32, 4608); under `--defer-weight-realization` it is
a lazy gather, and the prepared kernel's `bias.contiguous()` re-materialised it —
head permutation + F32→F16 cast, one kernel per layer — inside *every* replayed token,
hoisted to the head of the graph because it is weight-only. Fix (host-attn,
`stream-bias-realize.patch`): realise `joint.bias` once in
`RockchipPreparedQKV.__init__`; `bias.contiguous()` then compiles to nothing. 258 KB
resident, bit-identical values; E_36 vanishes from the profile
(host+copy 5.916 → 5.047 ms/token) and the QKV/RoPE lever becomes net **+0.51 ms**
instead of −0.53. Verified on hardware: placement `prepared_qkv_blocks=28`,
`E_36_2_32_2` absent, ids exact.

### 0.4d Fast replay-valid guard: 0.425 → 0.018 ms (banked)

An instrumented unprofiled run (`probe_where_time_goes_stack.py`) splits the
out-of-replay 1.35 ms into `valid` 0.425 (the `_valid_deduplicated` walk over 171 plans
+ guards, every token), `external_model_generate` 0.680, `input_copies` 0.115,
`jit_pre`+`native_pre` 0.121, `sym_infer` 0.002. `ONPU_REPLAY_FAST_VALID=1`
(stream-diag/verifier, default off) caches the last successful verdict behind an epoch
that is bumped only by genuinely-invalidating mutations; measured on hardware:
`valid` 0.425 → **0.0183 ms**, ids exact, decode 5.0304 → 5.0523 tok/s in the same
probe. This is carried into soak-v16.

### 0.4e soak-v16: repeat confirms parity (−0.19%, sd 0.0022)

`soak-v16-20261110` repeats the protocol with the 4-flag stack that additionally
enables `ONPU_REPLAY_FAST_VALID` (and with the unproven phase-wrapper reverted).
All pairs accepted, ids bit-exact.

| pair | oNPU tok/s | RKLLM tok/s | ratio | oNPU ms | RKLLM ms |
|---|---:|---:|---:|---:|---:|
| 1 | 5.0500 | 5.0590 | 0.9982 | 198.02 | 197.67 |
| 2 | 5.0453 | 5.0740 | 0.9943 | 198.20 | 197.08 |
| 3 | 5.0553 | 5.0650 | 0.9981 | 197.81 | 197.43 |
| **median** | **5.0500** | **5.0650** | **0.9981** | **198.02** | **197.43** |

soak-v15 (3-flag) and soak-v16 (4-flag) bracket parity: **+0.03%** and **−0.19%**
— statistically indistinguishable, both vastly better than soak-v14 (**−0.94%**)
and soak-v13 (**−1.76%**). The RKLLM reference itself drifts ±0.4% between soaks
(5.030–5.074), which is now larger than the residual oNPU deficit.

**Shipped configuration (session 2), all bit-exact, all default-off flags enabled
by the runner scripts:** the previous 11 flags plus
`ONPU_MERGE_SUBMITS=2 ONPU_WIDE_RAW_SWIGLU_DECODE=1
ONPU_DECODE_FUSED_QKV_ROPE=1 ONPU_REPLAY_FAST_VALID=1`. The benchmark tree
`/home/orangepi/tg-decode-all` now carries this stack (PROVENANCE refreshed
2026-11-10); the pre-session-2 tree is backed up in
`patches/tg-decode-all-20261110-session2/`.

**What is left to turn parity into a win (next round, in priority order):**
1. attention QK two-position pairing — bit-exact, measured ceiling 0.13–0.27 ms
   (`host-attn-task1/stream-attn-qk-pair.patch`, default off, spill risk).
2. external/model.generate Python 0.68 ms — the residual is
   `_TinyJit._prepare_jit_inputs` (per-call substitution/unbind) + `out.item()` +
   loop bookkeeping; a template cache is the only route and touches tinygrad's hot
   path (unproven).
3. norm+quantize fusion and the E_1024_4 residual-add/cast ops (~0.2–0.4 ms),
   each needing exactness work.
4. The ~0.9 ms of NPU→CPU/CPU→NPU copies (≈292 ops) — only a graph-level
   buffer-layout change can reduce them.
Estimated stacked gain of 1–3: ~0.4–0.8 ms, i.e. enough for a **+0.2–0.4%**
headline, which the soak can resolve now that its sd is 0.0022.

### 0.4f SESSION-3 WIN: block-major weight placement — 111 → 4 IOMMU domain switches/token

Root cause found by the submit-cost workstream: **every blocking NPU submit whose
`iommu_domain_id` differs from the previous submit** calls
`rknpu_iommu_domain_get_and_switch` → `iommu_detach_device` + `iommu_attach_device`
(an arm-smmu domain switch + TLB work, plus a `pr_info` printk), because in blocking
mode the previous job's domain refcount is already 0 when the next ioctl arrives.
The shipped placement prepared all fused joint projections (qkv, gate+up) in one pass
and the standalone projections (attn_out, ffn_down) in a second pass, so the
sequential `int8_weight_device` cursor put a layer's four submits in alternating
domains. The **recorded execution order** of the stack profile is
`[0,1,0,0,1,1]` per layer = **111 domain switches/token** (3.96/layer); dmesg's ring
buffer (~34 s of history) is entirely full of `switch iommu domain` messages.

Fix (`ONPU_BLOCK_DOMAIN_ORDER=1`, 15 lines in `configure()`, default OFF): prepare
each block's standalone linears immediately after its joint groups, so the domain
cursor walks **block-major**. Packed weight bytes are identical — only which domain
a tensor lives in changes (bit-exact by construction).

| | shipped (session-2 stack) | block-order | Δ |
|---|---:|---:|---:|
| domain switches/token | 111 | **4** | −107 |
| NPU phase (profiled) | 192.37 ms | **189.94 ms** | **−2.43 ms** |
| decode submits/token | 113 | 114¹ | +1 |
| **soak-v17 wall** | 198.02 ms (soak-v16) | **195.0–195.2 ms** | **−2.9 ms** |

¹ two layers straddle a 3 GB domain boundary; their down-pair merge falls back to two
submits, as predicted. The measured per-switch cost (~22.7 µs) matches the
independent estimate (22–34 µs) from the profile residuals and the domain probe.

soak-v17: oNPU 5.1240 / 5.1275 / 5.1240 tok/s vs RKLLM 5.0520 / 5.0350 / 5.0430 →
ratios 1.0143 / 1.0184 / 1.0161; paired median **1.0172 (+1.72%)**, sd 0.0016. Pair 1
rejected only because its arms started 5 °C apart (it read +1.43% anyway).
**soak-v18 is the clean confirmation** (box pre-warmed so every pair started at
55 °C): ratios 1.0129 / 1.0115 / 1.0109, paired median **1.0115 (+1.15%)**, sd
0.0010, 3/3 pairs accepted, verifier gate checker VERDICT: PASS.

**Follow-up levers already built and validated but not yet in the shipped soak**
(they would add a further ~0.6–0.9 ms/token of margin; all default-OFF, CPU-tested):
`ONPU_NORM_QUANT_DECODE=1`, `ONPU_HOST_REALIZE_NORM_WEIGHTS=1`,
`ONPU_FFN_DOWN_MERGE=1` (host-fuse, ~0.45–0.55 ms host), `ONPU_CPU_ATTN_FUSE_Q8=1`
(+`ONPU_CPU_ATTN_QK_PAIR=1`) (host-attn, ~0.2 ms), `ONPU_REPLAY_TOUCH_OUTPUTS=1`
(copy-trim, ~0.18–0.22 ms), and the jit-trim external-overhead patch. Integration is
the next round's work; none is needed for the win.

### 0.5 Where the remaining time is (profiled 3-lever stack, 248 token deltas)

After also fixing the prepared-QKV install gate (`prepared_qkv_blocks=28`), the
corrected per-label costs of the 3-lever stack are:

| label | ms/tok | note |
|---|---:|---|
| `rockchip_cpu_attention` | 1.361 | 28 calls, 48.6 µs; largest remaining |
| **`E_36_2_32_2`** | **1.042** | **28 calls, 37 µs, 4608 el — NOT present in the pristine profile; a per-layer buffer init/materialisation introduced by the prepared-QKV path; under investigation** |
| `rockchip_int8_swiglu_pack` | 0.726 | the fused FFN pack (26 µs/call, pool-parallel) |
| `rockchip_quantize` | 0.501 | 85 calls (was 1.219) |
| `E_1024_4` | 0.407 | |
| `rockchip_cpu_rmsnorm` | 0.389 | |
| copies (all) | 0.881 | ~292 calls |
| `rockchip_dequantize` | 0.155 | was 0.544 |
| `rockchip_prepare_qkv` | 0.137 | 4.9 µs/call, matches projection |
| `rockchip_grouped_dequantize` | 0.137 | |
| `E_4096_3` + new `E_3088_4`/`E_400_4`/`E_3` | 0.109 | |
| **CPU+COPY total** | **5.916** | |

Next levers in priority order: (1) eliminate `E_36_2_32_2` (~1.0 ms, the biggest
single item); (2) attention ILP — per-worker head slice 8 instead of 4 without
changing any dot-product order (bit-exact, up to ~0.4 ms); (3) the ~1.3 ms that
lives outside the replay (instrumented probe ready); (4) fewer copies.
NB: the QKV/RoPE fusion is currently **net negative** until `E_36_2_32_2` is
removed: it adds 1.18 ms (E_36 1.042 + prepare_qkv 0.137) where the three kernels
it replaced cost ~0.59 ms.

**Remaining arithmetic after that win:** wall ≈ 199.5 ms (5.01 tok/s) against RKLLM
5.05, so ~1.2-1.5 ms more must come from the 6.91 ms host budget. Priorities there:
(a) fuse the 11-launch FFN segment (dequant×2, E_3424_4×2, gated activation,
E_4096_3×2, E_352_4×2, quantize×2) into 1-2 pool-parallel kernels; (b) fuse the
8-launch down segment; (c) fold RoPE into attention and absorb E_32_32_2_2 (0.5 ms).
The gated activation (1.106 ms, single-threaded ~26 cycles/float4) is compute-bound and
should go onto the parked decode pool, as attention already did.

---

## 1. Where it stands

### All soaks, same protocol (55 °C cold start, n=3 pairs, 5 trials, 64 tokens)

| soak | oNPU tok/s | RKLLM tok/s | ratio | gap % | ms/token |
|---|---:|---:|---:|---:|---:|
| v3 | 4.7711 | 5.0540 | 0.9455 | −5.45 | 209.60 |
| v4 | 4.8313 | 5.0390 | 0.9588 | −4.12 | 206.98 |
| v5 | 4.8513 | 5.0430 | 0.9626 | −3.74 | 206.13 |
| v6 | 4.8832 | 5.0410 | 0.9701 | −2.99 | 204.78 |
| v8 | 4.8911 | 5.0440 | 0.9697 | −3.03 | 204.45 |
| v9 | 4.9111 | 5.0350 | 0.9754 | −2.46 | 203.62 |
| v10 | 4.9049 | 5.0370 | 0.9738 | −2.62 | 203.88 |
| v11 | 4.9004 | 5.0410 | 0.9721 | −2.79 | 204.07 |
| v12 | 4.9043 | 5.0360 | 0.9730 | −2.70 | 203.90 |
| **v13** | **4.9611** | **5.0500** | **0.9832** | **−1.68** | **201.57** |

Every row: `generated_ids` identical across pairs, `fused_swiglu_ffn_blocks = 28`.

`soak-v7-256tok` is excluded from this table: it used **256 tokens**, a different
protocol, and must not be compared with the 64-token rows (it reads −1.42% but at
4.5499 tok/s for both arms, i.e. a longer, hotter run).

### Trend

The earliest *soaked* reference (v3) reads 209.60 ms/token against RKLLM's
197.86 ms — an **11.74 ms** gap. (The frequently-quoted 23.12 ms is the original
pre-soak baseline, a different protocol; do not compare it to the soak rows.)
That gap is now **3.55 ms**. Nine measured, bit-exact wins.

---

## 2. The nine wins

Cumulative: soaked gap 11.74 ms → 3.55 ms.

| # | change | effect | kind |
|---|---|---|---|
| 1 | group=16 fused GQA | +2.43% | read emitted C; 16× KV re-read removed |
| 2 | vectorised Q8 embedding | +1.82% | read emitted C; byte-at-a-time dequant |
| 3 | vectorised gated activation | +1.20% | read emitted C; scalar-per-lane sigmoid |
| 4 | attention on worker pool + WFE | −2.9 ms/tok | decompose a "noise" result |
| 5 | fast exp2 | +0.47% | flag, after proving bit-exactness |
| 6 | attention head slice | +0.66% | −49% on the label |
| 7 | `grouped_down` | +0.41% | GEMM merge; originally mis-discarded as noise |
| 8 | exact decode RMSNorm kernel | correctness | gate fix + FMA/division arithmetic |
| 9 | **narrow-CBUF for the 2816 tail** | **+1.02%** | `n>=1024` silently excluded the shape |

### Win 9 detail (most recent, largest since group=16)

`rockchip_int8.py:145` gave the wide CBUF (`banks=0xb1`) only when `n>=1024`. The
gate+up tail splits into **960/960/896**, so every one of its parts fell through to
the generic narrow recipe. `896` and `960` are both in `NARROW_DECODE_WIDTHS`; the
opt-in was simply never enabled.

| | before | after |
|---|---:|---:|
| `2816_4096` (24 calls) | 25.71 GB/s | **29.65** (87.8% of ceiling) |
| tail total | 12.55 ms | **10.86 ms** (−1.69) |
| whole NPU phase | 195.24 ms / 90.8% | **194.02 ms / 91.4%** (−1.22) |

The tail fell 1.69 ms while the phase fell 1.22 ms; the 0.47 ms difference is
run-to-run noise in the *other* kernels (each ±0.2–0.4 ms), not a cost. Quote the
phase, not the tail, when reasoning about wall time.

Enabled by `ONPU_INT8_DECODE_NARROW_CBUF=1`. A/B: median +0.67%, 3/4 rounds
positive, 8/8 arms bit-exact.

---

## 3. The current best config

Set by `scripts/run_soak_coldstart.py` (= soak-v13):

```
ONPU_WIDE_RAW_SWIGLU=1
ONPU_CPU_GROUP_MAX=16
ONPU_VECTOR_SIGMOID=1
ONPU_EXP2_FAST_PATH=1
ONPU_CPU_DECODE_POOL=1
ONPU_HOST_POOL_WFE=1          # mandatory with the pool
ONPU_GROUPED_DECODE_DOWN=1
ONPU_CPU_RMS_ALL_ROWS=1
ONPU_INT8_REUSE_ACTIVATION=1
ONPU_INT8_DECODE_NARROW_CBUF=1
ONPU_NPU_DOMAINS=3
ONPU_NPU_DOMAIN_BYTES=3221225472
DEV=CPU HALF=1 JIT=1
```

`ONPU_CPU_RMS_ALL_ROWS` and `ONPU_INT8_REUSE_ACTIVATION` remove real host work
(0.75 and 0.18 ms) but are **below the n=3 soak floor (~1.1 ms)** and therefore
unproven at the wall — they are kept because they are bit-exact and cut thermal
load, not because they were shown to help. Only `grouped_down` and
`narrow_cbuf` are soak-confirmed.

All are bit-exact: `generated_ids` =
`[6181, 290, 267, 1603, 5611, 2116, 1580, 906, 3013, 30994, ...]`,
`fused_swiglu_ffn_blocks = 28`.

---

## 4. The decomposition (soak-v13, measured)

| component | ms/token | basis |
|---|---:|---|
| NPU weight streaming | 194.02 | **measured** (profiled, `narrow_cbuf` config) |
| host CPU + copies | ~6.8 | estimated from the profiled run |
| dispatch / unaccounted | ~0.7 | **derived**: 201.57 − 194.02 − 6.8 |
| **wall** | **201.57** | **measured** (soak-v13, unprofiled) |

The non-NPU remainder is 7.55 ms, and it is split into host/dispatch by a figure
from a *different, profiled* run — so treat the 6.8 / 0.7 split as approximate.
Only the 194.02 NPU phase and the 201.57 wall are direct measurements.

**The NPU phase streams 5.9916 GB at 30.88 GB/s = 91.4% of the 33.79 GB/s DRAM
ceiling** (64-bit LPDDR @2112 MHz, DDR). RKLLM's whole token is ~30.2 GB/s, so
oNPU already streams *faster* end to end. The deficit is not streaming rate.

### Per-kernel bandwidth, after win 9

| kernel | calls | MB/tok | ms/tok | GB/s | % ceiling |
|---|---:|---:|---:|---:|---:|
| `15872_4096` | 1 | 65.0 | 2.04 | 31.94 | 94.5% |
| `24576_4096` | 2 | 201.3 | 6.34 | 31.77 | 94.0% |
| `24576_4096` | 24 | 2415.9 | 76.28 | 31.67 | 93.7% |
| `24576_4096` | 4 | 402.7 | 12.84 | 31.36 | 92.8% |
| grouped down | 6 | 302.0 | 9.74 | 31.02 | 91.8% |
| grouped down | 22 | 1107.3 | 35.95 | 30.80 | 91.1% |
| `2816_4096` | 4 | 46.1 | 1.52 | 30.26 | 89.6% |
| `2816_4096` | 24 | 276.8 | 9.34 | 29.65 | 87.8% |
| **`4608_4096`** | 25 | 471.9 | 15.92 | **29.64** | **87.7%** |
| `4096_4096` | 7 | 117.4 | 3.98 | 29.52 | 87.4% |
| `4608_4096` | 3 | 56.6 | 1.92 | 29.48 | 87.3% |
| **`4096_4096`** | 21 | 352.3 | 12.06 | **29.22** | **86.5%** |
| `4096_1536` | 6 | 37.7 | 1.30 | 29.13 | 86.2% |
| `4096_1536` | 22 | 138.4 | 4.81 | 28.76 | 85.1% |
| **TOTAL** | | **5991.6** | **194.02** | **30.88** | **91.4%** |

---

## 5. What has been ruled out (do not retry)

Each of these was measured, not assumed.

| route | verdict |
|---|---|
| `cores=1` | **−44.8%** (2.68 vs 4.85 tok/s). RKLLM's 3 single-core jobs are concurrent. |
| quantize batching | bit-exact but **−0.38%**; 55.9 ms of new elementwise kernels vs ~35 ms saved |
| 2-part wide-K `ffn_down` | runs and is faster but **corrupts at token 0** — k-split changes *activation* scales |
| `reuse_activation` | real −0.178 ms host, **no wall effect** |
| `norm_quant` fusion | **not bit-exact** (diverges at token 39, 24/64 ids) |
| attention micro-opts | label **1.300 ms vs a 1.627 ms 4-core FLOP model** — i.e. 1.25× *faster* than the model, so the modelled headroom was never there |
| all 5 gate+up `tile_columns` | 24576 is the measured optimum; **16384 and 13696 have no tail and are still slower** |
| heterogeneous-group kernel | targeted the 28 `2816` tail submits. Earlier estimate **0.36 ms** assumed 12.8 µs/submit; the fitted cost is **34.8 µs**, so the true payoff is **~0.97 ms** — the only >1 ms lever left, but a substantial build (§8). |
| single-task wide-K `down` | impossible: needs k=13824 > the **11264** CBUF wall |
| decode QKV/RoPE prepared path | bit-exact but **+0.289 ms host**; `model.py:324` hardcodes `prefill_attention`, so the prefill-only gate is deliberate |
| `2816` core rebalance | **impossible**: `n%32==0`, 2816/32=88 units ⇒ best max part is 960 regardless |

---

## 6. Two things this project got wrong, and the corrections

Recorded because they change how much to trust the numbers above.

**The `+0.52%` "eighth win" was an artefact.** The A/B control omitted
`ONPU_GROUPED_DECODE_DOWN`, so `base` was ~0.4% slower than the shipped config and
the arm inherited that gap. Corrected anchor: `rms_all` = **−0.05%**. `base` itself
moved +0.40%, which is `grouped_down`'s own value recovered. The runner is fixed so
`base` now matches the shipped config.

**soak-v11 was reported as "the arm improved" when it went down.** 4.9111 → 4.9004
is a decrease; I read the sign off the ratio direction rather than the arm.

Consequence: the confirmed win count is lower than I claimed mid-session. The nine
in §2 are the ones that survived re-measurement.

---

## 7. Resolved contradiction: host is SERIAL

Two claims were incompatible: *"host is fully serial"* vs *"removing host work
bought nothing because it overlaps NPU submits."* Settled with a calibrated probe
(`ONPU_PROBE_SPIN=N` → dependent FMA chain inside `gated_activation_vector`):

| arm | added CPU | wall delta | pass-through |
|---|---:|---:|---:|
| spin4 | +0.88 ms | +0.67 ms | **76%** |
| spin12 | +2.65 ms | +2.26 ms | **85%** |

**Host work IS on the critical path.** The "overlapped" explanation is refuted.

Why the nulls then:
1. **Reverse direction pays less.** Same-session, `rms_all` off→on: host −0.504,
   NPU −0.356, sum **−0.861 ms**. (A cross-session reading showed the NPU *rising*
   0.763 ms; that was clock drift, not contention.)
2. **The soak cannot see 0.5–0.75 ms.** Paired-ratio sd 0.0027–0.0056 =
   **0.6–1.1 ms of wall.** `rms_all` removes 0.5–0.75 ms — at or below the floor.
   soak-v11/v12 are **unresolved**, not nulls.

**So: host trimming is not the lever.** Total host is ~6.8 ms, which would cover
the 3.55 ms gap *if it could all be removed* — but the available reductions are
0.18–0.75 ms each, every one at or below the n=3 floor, so none can be
*demonstrated* to help. The measurement floor, not the physics, is what blocks
this route. The NPU phase is where 1% = 1.94 ms and a win is directly
verifiable.

---

## 8. Next step

**The per-kernel rate is fully explained by a fixed cost per submit.** Fitting all
14 measured rows from the soak-v13 profile:

```
ms_per_submit = 0.034793 + 0.0312995 * MB_per_submit
```

**34.8 µs fixed cost per submission** plus **31.95 GB/s asymptotic streaming**
(R² = **0.9998**, worst residual 7.3%, over 6.29–100.7 MB/submit). Summing it:
171 submits × 34.8 µs = **5.95 ms fixed** + 5991.6 MB / 31.95 GB/s = **187.53 ms
streamed** = 193.48 ms, against a measured NPU phase of **194.02 ms**.

The unit matters and was previously confused: a profile **submit** is one label
occurrence and carries **3 tasks** (513 tasks / 171 submits = 3.0, matching the
interrupt counter's 3.2). The three n-parts of a projection are already tasks
*inside one submit* — there is nothing to merge there. The runner's own submit
counter reports **165.7**; the profile counts **171** matmul submits. The two
counters have always differed by ~5–7; use one consistently, and use 171 for this
fit.

### What this rules out

* **Retiling `4608`/`4096` is impossible.** `_matmul_parts` caps
  `n <= 8192*cores`, so a 4608-wide output over 3 cores is forced to 1536-wide
  parts, and `cores=1` measured −44.8%.
* **The "potential 1.15 / 1.21 ms" projection was wrong.** It assumed the
  narrow-part kernels could reach the 8192-part rate (31.67 GB/s), but that rate
  is itself just the asymptote minus a smaller fixed-cost share. A 6.29 MB submit
  cannot get there.
* **Merging n-parts is not available**: they are already tasks in one submit.

### The remaining lever

The submit count itself. With `grouped_down` the runner reports **165.7
submits/token**; RKLLM's 405.31 tasks is **~126.7 submits** at the same 3.2
tasks/submit. Surplus **~39 submits**, of which **28 are the `2816` gate+up tail**.

At the fitted **34.8 µs** per submit that surplus is **~1.36 ms — 38% of the 3.55 ms
gap**, and it is the largest single identified lever. Note this supersedes the
earlier 0.36 ms estimate, which implicitly used 12.8 µs per submit; re-derive with
the fitted value before committing to a build.

Every *cheap* merge of that tail is closed (measured or bounded):
grouping `2816` with `24576` needs padding 2816→24576 (**+80.5 ms** dead
traffic); `tile_columns=27392` is slower; `13696` exceeds the grouped kernel's
`n≤4096` cap; `tile_columns=4096` is slower. Removing the 28 tail submits needs a
grouping kernel that accepts **heterogeneous group shapes**, which does not exist
in the tree and is a substantial change — not a flag.

Second lever: raise the **31.95 GB/s asymptote** toward the 33.79 GB/s bus. That
is 10.2 ms of theoretical headroom, but the SDK A16/C4 recipe is register-
identical to RKLLM's capture and measured null, and CBUF is already `0xb1` for
every width ≥1024. No mechanism is currently known.

Third: host is ~7.55 ms and serial, but every available reduction is below the
soak floor; do not lead with it.

### Required verification for any claim

1. `generated_ids` = `[6181, 290, 267, 1603, 5611, 2116, 1580, 906, ...]`, 64 tokens
2. `fused_swiglu_ffn_blocks == 28`
3. submits/tasks via `scripts/count_npu_submits.py` (expect ~541 tasks/token to fall)
4. `run_soak_coldstart.py --tokens 64 --target-c 55 --pairs 3` — nothing else running

---

## 9. Honest position (HISTORICAL — this records the pre-session-2/3 state, soak-v13 era;
the ChatGLM decode objective was met later on 2026-11-10 at soak-v17/v18, see the top of
this file)

At that point the objective was not met: nine bit-exact wins cut
the soaked gap from 11.74 ms to 3.55 ms, and the last one (+1.02%) was the largest since
group=16. But oNPU remains 1.76% behind after ~40 measured experiments. The
remaining gap is now explained rather than mysterious: a 34.8 µs fixed cost per
submission (5.95 ms/token across 171 submits) on top of a 31.95 GB/s asymptotic
stream — 94.6% of the 33.79 GB/s DRAM ceiling — plus ~7.55 ms of non-NPU time.
Closing it needs fewer-or-overlapped submits, not faster kernels.

Two errors in this session's reporting were caught and corrected (§6). Where a
number above is a projection it is labelled as such; everything in the tables is
measured from a saved artifact.


### Round 5 (2026-11-11): FFN residual fold (bit-exact) and the NPU-projection lever (closed)

- **FFN residual fold: WIN, bit-exact.** Diagnosed that the FFN block-output residual never folded
  because the prefill down route is the fused SwiGLU pack (not the grouped split-linear branch —
  that branch is dead code for MiniCPM3: `ffn_down` has 2 parts, the grouped path needs ≥4). Registered
  the pack route's per-K-group dequantizers (plus a row-major layout descriptor for the grouped
  route used by other models) and folded `E_28toks2A256029` + one `rockchip_dequantize` per block into
  one fused kernel. Same-tree A/B, ids 64/64 both arms: **1597.1 vs 1640.8 ms = −43.7 ms**; label sum
  1587 vs 1629. Bundle `analysis/minicpm3/prefill/ffn-fold/`, tree `/home/orangepi/tg-exp-h1`.
- **NPU MLA-projection prefill: closed as net-neutral + numerics-changing.** Merged the old patch
  onto the five-lever tree (CPU tests/offline probes green), but hardware says 1568.5 vs 1565.1 ms
  (+3.4) and the ids differ: the grouped FP16 matmul costs 111.6 ms / 124 calls (40 tasks/call,
  task-bound) and the pack cost 95 ms, not the projected 53/26/60. Recorded in
  `analysis/minicpm3/prefill/npu-proj-hw/`; the prefill forecast table was corrected with a
  case-study note (the −163.5 ms projection was off by 166 ms).
- Best measured config now ≈ **1509 ms** window-adjusted vs RKLLM 1417–1529: a win only against
  RKLLM's slower sub-cohorts, still +~90 ms against its best. Remaining host levers: SwiGLU pack
  76 ms, projection 258 ms, attention 465 ms (issue-bound, most structural ideas measured negative),
  quantize 46 ms.

### Round 6 (2026-11-11 05:00–06:30): pre-registered soak v3 — no win; the real gap is ~108 ms

- Pre-registered a 7-pair ABBA cohort (n+2 pairs over v2) *before* collecting data, with a
  three-part WIN rule (median Δ < −20 ms AND sign ≥ 6/7 AND CI upper bound < 0).
- Result: 6 accepted pairs, **median Δ +111.0 ms**, ratio 1.0782, sign 1/6, CI [−22.9, +229.9]
  ⇒ PARITY/INCONCLUSIVE. One pair rejected by the 54–56 °C start gate; two pairs (2–3)
  contaminated by CPU-side teammate compiles/pytest during the arms (self-inflicted protocol
  violation, documented in the soak README; the post-hoc exclusion sensitivity still says
  INCONCLUSIVE).
- **FFN residual fold did not reproduce end-to-end** (−43.7 ms in-window A/B, but paired medians
  moved only 1552.6 → 1546.8 = −6 ms). Conclusion: single-window A/Bs of ~40 ms are unreliable;
  only paired soaks count.
- **RKLLM's fast sub-cohort is 1414–1428 ms**, so the true remaining gap is **≈+108…+120 ms**, not
  the ~+30 ms the noisy v2 median implied.
- New bit-exact host lever ready (CPU-verified, projected −25 ms): `ONPU_MLA_PROJ_KPAIR=1` — MLA
  projection kernel paired-k (16 loads/32 FMLA vs 24/32), 37 % → 62–64 % of the 2.00-FMLA roofline
  (blocked 57 %), flag-off compiles to a byte-identical object, cross-tree uint32 equality proven.
  Bundle `analysis/minicpm3/prefill/l1-proj-kpair/`.

### Round 7 (2026-11-11 06:50–08:30): pre-registered soak v4 — DECISIVE LOSE (+91 ms, 6.5 %)

- Pre-registered n=9 ABBA cohort with a per-arm single-owner gate *before* collecting data
  (`PREFILL_SOAK4_PREREGISTRATION.md`, commit `18f793e` at 06:50:11; first arm 06:50:48).
- Candidate: `tg-exp-h4` = five bit-exact levers + FFN residual fold + **`ONPU_MLA_PROJ_KPAIR=1`**
  (MLC projection paired-k kernel: 1903 µs/call vs 2069 off, ABBA −25.0 ms; bit-exact, flag-off
  object byte-identical).
- Result: 9/9 pairs accepted, ids 64/64, `owner=0` on every arm. Median Δ **+91.1 ms**, ratio
  **1.0650**, sign **0/9** (p=0.0039), CI **[+66.6,+92.8]** ⇒ **LOSE** — the first decisive prefill
  cohort. oNPU now very stable (1499–1505 ms) vs RKLLM 1406–1449.
- Reproducible lever accounting: kpair **−45 ms** (median 1546.8 → 1500.7); FFN fold only ~−6 ms
  end-to-end though −43.7 in a single-window A/B ⇒ single-window A/Bs of that size are unreliable.
- Overall campaign for MiniCPM3 prefill: 1773.2 → **1500.7 ms (−272 ms, −15.3 %)** with 7 bit-exact
  levers, yet still **+91 ms slower** than RKLLM. Largest remaining measured headroom is the
  projection kernel (~92 ms to the 2.00-FMLA roofline); attention options are measured negatives.

## 10. Session 6 (2026-11-10): FP16 attention lever measured faster — then-superseded NO-GO (current status: WIN 1.0701×, build-gated; see the top of this file)

**Objective.** Close the last open benchmark phase (MiniCPM3-4B prefill ≈ −13 % vs
RKLLM) by implementing the mechanism the RKLLM register capture proved: the vendor
runs MLA attention QK+PV as FP16 CNA matmuls on the NPU (softmax on CPU), while
oNPU paid 553 ms of exact-FP32 CPU attention. The user explicitly authorized the
numerics-basis change (generated_ids may change) with a quality-parity gate.

**Result: speed MET (1305.4 vs 1462.5 ms in-session). The then-recorded quality
failure was re-diagnosed on 2026-11-12 as a post-prefill divergence with
UNIDENTIFIED cause, not inherent fp16 rounding; the lever is default-OFF, not
shipped, and the current same-window cohort (cohort-224828) reads 1.0701× on
prefill and 1.0400× on decode.**
- Speed (`ONPU_ATTN_FP16_NPU=1`, 12-file default-OFF patch set): prefill TTFT
  **1289.2 / 1305.4 / 1319.7 ms** (median 1305.4) vs in-session RKLLM
  **1440.1 / 1462.5 / 1579.1 ms** (median 1462.5), oNPU baseline 1697.3 ms;
  decode unchanged **6.02 tok/s**; prefill submits 932→1180, softmax pack
  338.3→87.3 ms. This is a real ~12 % prefill win over RKLLM.
- Quality (as recorded 2026-11-10, competitor parity, `r1_wikitext` 128-token
  continuation): the FP16 build gave **4 distinct tokens / 128, max run 123,
  period-1 attractor** (text: `" . . .`) while local RKLLM W8A8 gave **36 distinct,
  max run 2** and coherent English prose from the same tokens; `r2_wikitext`
  reproduces it. On the **64-token benchmark prompt** the same build gives 4
  distinct ids / 64, period-2, longest run 2 (`FP16_LEVER_REPRODUCED.md`). ⇒
  speed-positive, output-not-usable — **not** a proven precision limit (see the
  SUPERSEDED note below).

**Why (root cause as recorded 2026-11-10 — SUPERSEDED 2026-11-12).** Not a
wiring/layout/plan bug: three independent reproductions verified the device math
(QK `scores == qa@deblock(ka)^T` 1e-7..6e-7; softmax pack bit-identical to shipped
order, 2.44e-4 vs f32 exact; PV `ctx == prob@deblock(va)^T` 1e-7..2e-7; pack
layouts bit-exact; expansions 1.2e-7 vs checkpoint-dequantized weights), the
operands are fp16-class vs the checkpoint (LongRoPE-corrected), and explicit
rounding-point emulation predicts only 2.7e-4 relative per-block error. The
2026-11-10 reading called this "systematic FP16-rounding accumulation"; the
2026-11-12 measurements **refute that**: fp16-vs-exact **prefill** logits differ by
max │Δ│ 0.0064 / mean 0.0005 with top-1 128/128, and the attention pool plus all
62 `cache_k` tensors are bit-identical, so the divergence is **post-prefill with
cause UNIDENTIFIED**. Double-fp16 expansion operands (hi/lo) would remove the
largest single rounding source at ~+54 ms NPU prefill but P/v FP16 stays
irreducible in the CNA path — low ceiling, not pursued.

**Outcome.** exact-FP32 attention is still the shipped default; the fp16 lever is
default-OFF. The measured speed win is **withheld for an unexplained defect**, not
a proven precision limit. Remaining bit-exact prefill margin: quantize-reuse −11 ms,
row-fold/value-row-major ~−35 ms, row-paired attention kernel −95 ms, plus
host-side targets (f16→f32 residual-cast fold ~39 ms, E_* layout reshapes ~55 ms,
SwiGLU pack/quantize fusion) — overlap between these is **never measured**, so do
not sum them.
Artifacts: `analysis/minicpm3/prefill/attn-npu/wiring/gate/debug/
FINAL_VERDICT_task26.md` (`9975c958…`), `.../debug/OFFLINE_BLOCK0_ANALYSIS.md` §5,
`.../debug-dump/artifacts/FINAL_STAGE_ANSWER.md` (`3402e770…`),
`.../verify/QUALIFICATION.md` §10–§12 + `FIX_GATE_v2_1_AMENDMENT.md` §12, parity
inputs/outputs in `/tmp/minicpm/parity/`.

### Bit-exact prefill follow-up (round 18): −115 ms, ids still bit-exact

After the fp16 lever was set aside, the bit-exact route produced its first qualified win. Three default-OFF levers
were merged from the staged session-4/5 artifacts, unit-tested (13 CPU tests) and hardware-qualified
together on a clean tree: `ONPU_INT8_ROW_FOLD` (row-window quantize on the shared dense buffer,
removes the `E_64_40_16_4` slice copies), `ONPU_MLA_VALUE_ROWMAJOR` (value projection writes the
token-major layout directly; measured −49 ms) and `ONPU_MLA_ATTN_ROWS=2` (row-paired fused MLA
qk+softmax+pv kernel, `fused_attn` 557.9→466.3 ms). Measured prefill TTFT: **1691.7 ms (flags off)
→ 1625.8 (row-fold+attn-rows) → 1576.8 (clean tree, all three; merged tree 1579.7)**, decode
unchanged 5.9–6.0 tok/s, **64/64 generated_ids bit-identical to the recorded reference in every
trial**. Recorded RKLLM is 1461.6 ms — still ~115 ms ahead; remaining host budget: fused attn 466,
MLA projection 259, swiglu pack 77, quantize 58, dequantize 40, residual adds 36+22, copies/rmsnorm
~80. Two folds are staged but NOT bit-exact yet (block-output residual fuse; structural q_a/kv_a
quantize share) and stay default-OFF. Bundle: `analysis/minicpm3/prefill/bit-exact-b1/`
(README + diffs + files + SHA256SUMS + `BE-OFF/BE-CLEAN2/BE-FINAL/BE-ALL2` arm reports).

Round 2 (same session): the real q_a/kv_a quantize share was implemented structurally (share the
quantized payload between the two projections that consume the same normalized tile; the earlier
memo could not hit because each consumer materialises its own padded copy). It is provably
bit-exact (CPU byte/uint32 tests + 15-test suite) and removes 124 quantize launches + 124 CPU→NPU
payload uploads per prefill, but its measured hardware effect is within this box's ±10 % window
noise (b1+qshare medians 1579.4 ms vs b1 1581.8 ms). Clean-tree flags-off baseline arms measured
1773.2/1736.8 ms in the same late window, so the b1 delta is ~−135 ms on the nearest-window pair
(median of medians −173 ms; cross-window pairs flagged), with
`generated_ids` 64/64 identical in every trial of every arm. A paired 55 °C soak is required before
any "faster than RKLLM" claim: RKLLM's own prefill moved 1447→1580 ms median between two same-session
cohorts. Bundle: `analysis/minicpm3/prefill/bit-exact-b2/`; remaining identified host levers:
fused attention components qk 239 / pv 147 / softmax 126 ms, projection 259 ms, swiglu pack 77 ms,
and the staged-but-not-qualified residual fold.

**Round 3 (same session): paired 55 °C soak completed — INCONCLUSIVE/no win (independently verified).** Pre-registered protocol
(`PREFILL_PAIRED_SOAK_PROTOCOL.md`), 5 ABBA pairs, all accepted on temp/ids gates: oNPU b1 TTFT
1570.4/1573.9/1575.3/1573.4/1570.0 ms vs local RKLLM 1704.6/1425.1/1470.6/1417.3/1415.5 ms; median
per-pair Δ **+148.8 ms** (ratio 1.104), sign test 1/5. One RKLLM outlier pair (1704.6 ms vs
1415-1471 for the rest) keeps the bootstrap CI straddling 0, but the direction is consistent:
the bit-exact oNPU prefill is ~10 % behind RKLLM in this window. Remaining lever list (bit-exact,
~100-150 ms): 8-unit qk blocking (~25-30), softmax max-pass (~15-20), residual-fold fix (~25-30),
projection weight repack (~17), swiglu pack fusion, plus 8-column pv re-measure (~30 if it holds).
Evidence: `analysis/minicpm3/prefill/soak-prefill-paired-20261110-222655/`.

**Round 4 (2026-11-11 early): soak v2 with five levers — gap 148.8 → 32.5 ms, still NO WIN.**
Fresh pre-registered 5-pair ABBA cohort (`soak2-prefill-paired-20261111-014615`), all pairs
accepted, ids 64/64 on every oNPU arm. oNPU **1543.2/1552.0/1552.6/1554.2/1565.7 ms** (median 1552.6,
stable) vs RKLLM **1417.0/1479.6/1529.2/1533.3/2109.1 ms** (median 1529.2, 49 % spread). Medians:
Δ **+32.5 ms**, ratio 1.0212, sign 1/5, CI [−556.5,+126.3] ⇒ INCONCLUSIVE. Excluding the RKLLM
outlier pair: median Δ +53.5 ms. oNPU ran at 1 GHz in pairs 1–3 and 800 MHz NPU in pairs 4–5.
The new levers contributed: residual-fuse joined the parked pool (+@shared_program, commit
`d8fa001`, label-level −19.2 ms with `rockchip_dequantize` 376→314 calls) and quant-share
(−11 ms); combined oNPU 1573.4 → 1552.6 ms. Remaining host budget: fused attention 467 ms
(issue-bound, 38 % of the measured 2.00 FMLA/cycle A76 roofline; 8-unit blocking proven
impossible), projection 258, swiglu pack 77, quantize 46, dequantize 34, copies 52.

---

## 11. Fairness — what is actually being compared (read before quoting any win)

- **The official table.** `~/rkllm/benchmark.md`, RK3588 section: all **21** LLM rows are
  `w8a8`, `optimization_level=0`, max CPU/NPU clocks. The only FP16 mention in the whole
  file is the multimodal **img/audio encoders on RKNN** (`:158`) — no LLM row is FP16.
- **Our side.** A **Q8_0 GGUF from a third-party republisher for every model**. Of the
  three that have a rival artifact: only **LFM** is auditable (self-converted by us from
  the official `LiquidAI` GGUF, toolkit 1.3.1, `w8a8`/`normal`/`opt0`/ctx512, receipt on
  disk). **ChatGLM3** is a download with no `.provenance.json`; **MiniCPM3** is a
  download from `HanzoHuang`, toolkit 1.3.0, `optimization_level` unstated. **3 of 21**
  models have both artifacts; 18 have no rival artifact at all; Qwen3-0.6B has a rival
  but no oNPU checkpoint; TeleChat2's checkpoint is F16, not Q8_0.
- **Runtime weight density is equal, not 6 % apart.** Q8_0's *8.5 bits/w* figure is
  **on-disk only**. oNPU re-packs to int8 plus **one fp32 scale per output row** =
  `8 + 32/k` ≈ **8.008 bits/w at k=4096** — measured `packed_weight_bytes` 5,991,563,264
  on ChatGLM3-6B and 3,992,289,280 on MiniCPM3-4B, versus w8a8's 8.0. So the old
  "~6 % more bytes ⇒ ≈10 % higher effective streaming rate" argument is **void**: the
  traffic is equal and a tok/s delta is engine, not artifact.
- **The rival emits no token ids.** `rkllm/rkllm.json` has no `generated_ids` anywhere
  (timing only), so "identical `generated_ids` vs RKLLM" was never checkable.
  **"Bit-exact" means identical to our own `analysis/minicpm3/recorded_reference.json`**
  (sha `69d2b997…`) — reproducibility, not competitor parity. Compare *timing* against
  RKLLM and *quality* by coherence / logit distance.
- **Its sampler is not argmax-as-reported.** Rival sampling is `top_k=1, top_p=1.0,
  temperature=0.0, ignore_eos=true`, but `repeat_penalty=1.1` still applies: the raw
  argmax `59320` (logit 11.337) is reported as `1544` because `11.337/1.1^15 = 2.714`
  drops below the next candidate's 11.263. Any id-level comparison must account for that.
- **Physical ceiling.** RK3588 has a 64-bit LPDDR bus; at 2112 MHz the ceiling is
  `2112e6 × 8 bytes × 2 (DDR)` = **33.79 GB/s**. Every "we stream at X % of the bus"
  claim is against this number, and a report's `ddr_hz` sampled before/after a run is
  usually the **idle** value.

**Consequence:** every row in this project is **cross-scheme** (our Q8_0 GGUF vs the
rival's w8a8). That is the mission's declared basis and it is allowed. Do not re-open
quantisation fairness, `.rkllm` ingest or conversion, and never present the 20 non-LFM
rows as w8a8-vs-w8a8 parity.

## 12. Operating protocol — pinning, two trees, tmpfs, locks

### 12.1 Pin the clocks before any hardware benchmark (root, manual step)

```
sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh        # --check / --status to inspect only
```

`sudo -n` asks for a password on this host, so **ask the user to run it**; the script
exits non-zero if any domain failed to pin, so a partial pin cannot pass silently.
Without it the CPU clusters sit on `ondemand` and **CPU6 swings 408 kHz–2.256 GHz** — a
5.5× change uncorrelated with the code under test. Observed inside one arm's ten trials:
`1200000, 600000, 2256000, 408000, 408000, 600000, 600000, 408000, 600000, 600000`.

Verify (this is the validity test, and it is **`min_freq`**, not `max_freq`):

```
cat /sys/class/devfreq/fdab0000.npu/min_freq                    # 1000000000
cat /sys/devices/system/cpu/cpufreq/policy6/scaling_cur_freq    # 2256000
```

**Trap 1 — the NPU clock cannot be fully pinned.** Even with `min_freq == max_freq ==
1000000000` and governor `userspace`, the rknpu driver lowers `cur_freq` to **800 MHz**
under sustained thermal load, bypassing devfreq; there is no `npu` devfreq cooling device
(only `cpufreq-cpu0/4/6`, `devfreq-dmc`, `devfreq-fb000000.gpu`). Measured cost is
**−0.54 %** (4.5474 tok/s at 1 GHz vs 4.5229 at 800 MHz) — under 1 %, consistent with a
DRAM-bound phase. **So do not reject a run for it; bucket trials by the clock they
finished at and compare arms within the same bucket.** Checking `max_freq` alone is not a
validity test either.

**Trap 2 — a report's `ddr_hz` is often the idle value.** RKLLM's own report records
`ddr_hz: 528000000` sampled before/after the run. If that were the operating frequency,
peak would be 8.45 GB/s and RKLLM's own measured 31.32 GB/s would be 371 % of the bus —
impossible. Cross-check against physics (§11) rather than trusting the field.

**Trap 3 — "cool to 55 °C" is not sufficient.** A cohort can start cool and still be
contaminated by residual state from the previous arm (page cache, MEM/SLAB, IRQ affinity).
The correct comparator control is a **longer quiet gap before the rival arm** (~5+ min of
no benchmark) *and* two comparator passes to prove reproducibility; this is what
`scripts/bench/sandwich_cohort.sh` does, with **both rival passes before the oNPU arm**
(see §12.5).

**Trap 4 — pre-warm before a cold-start soak.** If the first arm starts below the target
temperature while its paired arm starts at it, the `>2 °C` start-gap gate rejects the pair
(soak-v17 pair 1 was lost this way). Run one short warm-up benchmark first.

### 12.2 Benchmark tree and frozen source snapshots

| tree | role | source directory has `.git`? | frozen snapshot in `~/tinygrad` |
|---|---|---|---|
| `/home/orangepi/tinygrad` | Git repo and current active branch `oNPU` | **yes** | active worktree left untouched |
| `/home/orangepi/tg-decode-all` | **every measurement runs from here** | **no** | `codex/freeze-tg-decode-all-20261113` (`518ea2db`) |
| `/home/orangepi/tg-exp-attnnpu` | opt-in FP16 NPU-attention experiment | **no** | `codex/freeze-tg-exp-attnnpu-20261113` (`47783ca7`) |
| `/home/orangepi/tg-exp-h5` | prefill-margin experiment set | **no** | `codex/freeze-tg-exp-h5-20261113` (`bad06095`) |

`TREE` in `run_soak_coldstart.py`, `run_decode_arms.py` and `count_npu_submits.py` all
point at the benchmark tree, and the benchmark is launched with `PYTHONPATH=<that tree>`.
The source directories remain plain, no-`.git` snapshots and should still not be edited
destructively. Their current source states are now preserved by the three local branches above;
the active benchmark tree and source directories were not modified by the freeze. The FP16
candidate's 12-file manifest verified 12/12. The freeze branches are **local only** and must be
pushed for off-card protection. Two large `codex-session-*.md` conversation dumps were excluded
from the code snapshots and remain untouched in their original directories. The benchmark tree
and `/tmp` **are not** the same lifetime: the tree is durable, `/tmp` is not.

### 12.3 `/tmp` is tmpfs — do not keep work there

`/tmp` on this host is **tmpfs** (RAM, `findmnt -no FSTYPE,SIZE /tmp` → `tmpfs 7.8G`).
Everything in it vanishes on reboot/crash/power loss, and this box reboots hard and
unpredictably under load. Durable artifacts (scripts, arms, soak results, JSON reports,
notes) go in `~/oNPU/analysis/` or the runs directory; `/tmp/opencode` is for throwaway
probe files only. Never edit a script that is currently running (bash re-reads it and
byte offsets shift).

### 12.4 Stale locks

Old soak runs left `.lock` files in their `--out` directories (the script now removes its
lock on exit; historical ones remain). If a run aborts with "soak run already active" and
no benchmark is running, delete that run's `.lock`. Never delete a lock while a benchmark
is live.

### 12.5 The 15 GB RAM constraint shapes every cohort

`cohort-224828` and its predecessors cannot run an `rk_after` pass: the oNPU arm's
**~9.4–9.56 GB peak RSS** evicts the **4.51 GB** `.rkllm`, so a rival pass after it always
starts cold (the 95 s warm-up that contaminated sandwich2). The fix is structural, not a
protocol nicety: measure **both comparator passes before the oNPU arm**, while the cache
is warm, and record in the log that no `rk_after` was taken by design. Gate exits:
`8` prewarm failed, `9` cooling failed, `4` rival arm throttled. One arm heats the box
~24 °C and cooling 79→45 °C takes ~8–9 min, so a 4-arm cohort is ~45–50 min.

## 13. Validity gates and measurement traps

Run these before believing any number:

1. **Clocks pinned** (§12.1) — `min_freq`, not `max_freq`.
2. **Bit-exactness vs the recorded reference** — `generated_ids` identical to
   `[6181, 290, 267, 1603, 5611, 2116, 1580, 906, 3013, …]` on the ChatGLM path /
   `69d2b997…` on the MiniCPM3 path, plus `fused_swiglu_ffn_blocks == 28` where that
   applies.
3. **Submission count** via `scripts/count_npu_submits.py` (~541 tasks/token on the
   ChatGLM stack; RKLLM 405.3 — the rival issues *fewer* tasks, not more).
4. A fresh `--out` on every soak; the script refuses to overwrite `soak.json` without
   `--force`, and marks pairs whose arms started `> --max-temp-gap` (default 2 °C) apart
   as `rejected: temp_gap`.

**Traps (each cost real time):**

| trap | what to do |
|---|---|
| NPU drops to 800 MHz under sustained load even when pinned | ~0.3–0.5 % cost. Bucket by finishing clock; never discard a run for it. |
| the ioctl tracer's NPU *durations* are wrong | its decode windows sum to 15.3 % of a wall that streams 5.98 GB in ~198 ms — physically impossible; `hw_elapse_time_ns` cannot time a GEMM (median 0.593 ms vs a 1.071 ms floor). Trust its **submit counts**, not its durations. |
| A/B anchor drift | `base` must equal the shipped config; this exact mistake manufactured a retracted "+0.52 % rms_all win". |
| reading the sign off the ratio | read the arm's tok/s. |
| unpaired / uncooled numbers | sequential trials overstate throughput ~7.7 %. |
| quoting the tail instead of the phase | win 9: the 2816 tail fell 1.69 ms but the whole NPU phase fell 1.22; quote the phase. |
| the `23.12 ms` baseline gap | that is a *pre-soak* number; the earliest soaked reference (v3) is **11.74 ms**. |
| `ONPU_REPLAY_PROFILE` timings are per-process | it accumulates across trials; divide by the trial count before quoting ms/token. The arms runner once divided by the wrong replay count (1.3387× inflation). |
| mixed protocols | `soak-v7-256tok` used 256 tokens; it is not comparable to the 64-token rows. |
| resolution floor | paired-ratio sd 0.0027–0.0056 = **0.6–1.1 ms** of wall. Below that is **UNRESOLVED, not null** — stack small wins before soaking. |
| profiling cost | per-label profiling adds ~1.5–2 ms to the wall; use unprofiled runs for timing, profiled runs for attribution. |

## 14. Phase decomposition — the rival trace correction (a real retraction, not a footnote)

Three phases must be tabulated per engine: **(1) CPU compute, (2) submission plumbing, (3)
device.** Never two mixed columns.

**The rival trace.** From the **full 12,890-submit** recording
(`analysis/minicpm3/rkllm-regs/submits/run1.jsonl`, not a first burst): rival **host
655.4 ms** and **device 777.5 ms** (Σhw/3, three concurrent `core_mask` streams), which
matches the independently reported vendor 777.5. The earlier figures — rival host
**301.7** / device **379.0** — came from a **half-burst error** (6,439 of 12,890 submits)
and are **wrong**. Consequently:

| claim | was | corrected |
|---|---|---|
| rival host | 301.7 | **655.4** |
| rival device | 379.0 | **777.5** |
| "oNPU host is 3.29× the rival" | 3.29× | **1.46×** |
| "oNPU device is 1.23× the rival" | 1.23× slower | oNPU is **1.68× FASTER** (462.58 vs 777.5) |

The rival's two host columns are **different categories of work**: its ~50.8 µs/submit is
*submission plumbing* (the 34.6 µs per-ioctl cost plus IOMMU switches), while our ~1029.9
µs/submit on 932 submits is *actual CPU compute* (attention 461 + projection 196). Row-matching
them as "the same work in a different place" is a category error.

**The placement trade, stated arithmetically** (the honest form of "we lost"):

```
host  : rival 655.4  vs oNPU  959.89  →  oNPU  +304.5 more host
device: rival 777.5  vs oNPU  462.58  →  rival +314.9 more device
                                       ──────────────────────
                          net ≈ −10.4 ms  →  the measured +68.1 deficit (exact build)
```

We do **few large submits** and lots of CPU compute; the vendor does **many small device
submits** and little CPU compute. That trade — who computes MLA attention — *is* the
deficit, and it is why moving attention onto the NPU is the only route that clears it.

**The rival's "two modes" were a hot-box artefact.** RKLLM appeared in two regimes
(~1401 vs ~1688–1699) with no clock or temperature discriminator, and the slow cohorts
actually ran **cooler** (73.9–81.3 °C) than the fast one (81.3–84.1 °C) at identical
clocks. The discriminator is **what ran immediately before** (residual state after an
~9.4 GB oNPU arm). From a hard-cooled 45 °C quiet start, RKLLM reproduces **1395.3 /
1396.2 ms with sd 1.5** — the fast regime is the valid comparator. **The two "oNPU wins
~220 ms" cohorts (`base55b-054215` 1698.7, `base55c-050734` 1688.4) are RETRACTED as
contaminated**, not a second engine mode; do not cite them.

**Cores.** "Three of four big cores are idle during prefill" is **RETRACTED**: the 45 s
`/proc/stat` sample covered the **49 s single-threaded `prepare`**, not prefill. Phase-gated
utilisation by the workload's own markers is **cpu4 27.8 %, cpu5 88.7 %, cpu6 70.7 %,
cpu7 80.5 %, cluster ≈67 %**, so "use the idle cores" is **CLOSED**.

## 15. Retraction list — do not re-quote

| claim | status |
|---|---|
| rival host **301.7 ms**, device **379.0 ms** | **WRONG** — half-burst error; correct **655.4 / 777.5**. |
| "oNPU host is **3.29×** the rival" | **WRONG** → **1.46×**. |
| "oNPU device is 1.23× the rival" | **WRONG** → oNPU is **1.68× faster** (462.58 vs 777.5). |
| `base55c` "transient" / "two RKLLM modes" / "thermal ladder" | **WRONG** — contaminated cohorts from residual prior-arm state; a hard 45 °C quiet control reproduces 1395–1396 ms. |
| "three of four cores idle during prefill" | **RETRACTED** — the sample measured `prepare`, not prefill. |
| softmax `/sum` scalar fdiv, 22–45 ms | **REFUTED** — clang already emits `fdiv v1/v2`; measured 1.3 ms/prefill (17× over-costed). |
| `E_*`/`r_toks`, pack, quantize, projection, PV loop-order, roofline rows | **CLOSED / WITHDRAWN**, 0 ms each. |
| "oNPU wins MiniCPM3 prefill by ~220 ms" | **RETRACTED** (hot-box rival, §14). |
| "the FP16 lever is inherently degenerate fp16 rounding" | **SUPERSEDED** (top of this file): divergence is post-prefill, cause UNIDENTIFIED. |
| exact-build prefill "≈ −13 %" and 1683.9/1685.1 ms | **SUPERSEDED** by the paired cohorts; never compare across cohorts (the rival median moves ±16.5 ms between them). |
| "+0.52 % rms_all win" | **RETRACTED** — bad A/B anchor (`base` omitted `grouped_down`). |
| soak-v11 "arm improved" | **RETRACTED** — sign error; 4.9111 → 4.9004 is a decrease. |

## 16. Next actions, ranked with honest tags

| # | action | value | tag |
|---|---|---|---|
| 1 | Explain the **post-prefill divergence** of `ONPU_ATTN_FP16_NPU=1` (logits differ max │Δ│ 0.0064 with pool + 62/62 `cache_k` bit-identical ⇒ the difference is introduced after prefill) | converts a gated win into a shippable one | OPEN |
| 2 | Candidate repair already designed: **QK-only fp16 on the NPU in the unabsorbed form** (`QK_ONLY_IS_EXACT.md`, `QK_ONLY_DESIGN_CONSTRAINT.md`) — qk-only error is 9.8×10⁻⁸…1.03×10⁻⁷ with realistic fp32 inputs, but **only unabsorbed**; the absorbed form costs 2.9–3.5×10⁻⁴ | could pass the 64/64 gate | HYPOTHESIS (measured offline, not on hardware) |
| 3 | Bit-exact prefill margin on the shipped build: row-paired attention −95, `E_*` layouts ~−55, f16→f32 cast fold ~−39, value-rowmajor+row-fold ~−35, quant reuse −11 | closes part of +64.7…+183.7 | MEASURED individually, **overlap never measured — do not sum** |
| 4 | Zeroing deletion `ONPU_MLA_ATTN_ZERO_CAP` (tail-only zeroing of the 5.24 MB output) | −8.9…−9.5 ms, bit-exact | MEASURED + IMPLEMENTED |
| 5 | packed transpose into the parallel phase | −2.3 ms (bounded 1.0–3.1) | HYPOTHESIS |
