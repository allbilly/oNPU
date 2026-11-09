# ChatGLM3-6B INT8 decode: progress against RKLLM

**Objective: make oNPU faster than RKLLM on ChatGLM3-6B INT8 decode.**
**Status: NOT MET.** Best measured arm is **4.9611 tok/s vs RKLLM 5.0500**, ratio
**0.9824 = −1.76%**, wall gap **3.55 ms** (soak-v13, 2026-11-09).

No measurement in any session shows oNPU ahead. This file is the honest scoreboard;
the detailed reasoning and every closed route live in
`CHATGLM_DECODE_ANALYSIS.md`.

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

## 9. Honest position

The objective is not met and has not been met at any point. Nine bit-exact wins cut
the soaked gap from 11.74 ms to 3.55 ms, and the last one (+1.02%) was the largest since
group=16. But oNPU remains 1.76% behind after ~40 measured experiments. The
remaining gap is now explained rather than mysterious: a 34.8 µs fixed cost per
submission (5.95 ms/token across 171 submits) on top of a 31.95 GB/s asymptotic
stream — 94.6% of the 33.79 GB/s DRAM ceiling — plus ~7.55 ms of non-NPU time.
Closing it needs fewer-or-overlapped submits, not faster kernels.

Two errors in this session's reporting were caught and corrected (§6). Where a
number above is a projection it is labelled as such; everything in the tables is
measured from a saved artifact.
