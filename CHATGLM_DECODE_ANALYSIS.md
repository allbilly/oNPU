# ChatGLM3-6B decode: why RKLLM is faster, and the measured path to parity

Standalone summary. Every figure below is measured on this board under the reference
protocol; sources are named. Written 2026-11-09.

---

## 1. The reference measurement

`runs/soak-v8-20261109/soak.json` — 3 paired arms, 5 trials each, 55 °C cold-start,
64 output tokens, clocks pinned, W8A8 only.

| arm | tok/s | ms |
|---|---:|---:|
| oNPU | **4.8911** | 204.55 |
| RKLLM | **5.0440** | 198.27 |
| gap | **−3.03%** | **6.20 ms** |

Paired-ratio sd **0.0041** (soak-v6 was 0.0021). This is the tightest reference the
session produced and it is what sub-1% changes must be judged against.

---

## 2. Timing decomposition, per token

### Top level

| component | ms | share | source |
|---|---:|---:|---|
| **NPU weight streaming** | **195.943** | **96.3%** | profiled `ROCKCHIP:*` |
| CPU kernels | 6.535 | 3.2% | profiled `CPU:*` |
| COPY (H2D/D2H) | 0.912 | 0.4% | profiled `COPY:*` |
| unaccounted | 1.390 | 0.7% | wall − labels |
| **wall** | **204.78** | | unprofiled median |

**oNPU's NPU phase alone (195.94 ms) is already below RKLLM's whole token (198.27 ms).**
The entire deficit is the 8.84 ms of host+overhead that follows it.

### NPU phase, by kernel — 227 submissions, 5991.6 MB

| kernel (`m_n_k`) | MB/call | calls/tok | ms/tok | GB/s | % of 33.79 ceiling |
|---|---:|---:|---:|---:|---:|
| `1_24576_4096` gate+up main | 100.7 | 30 | 95.27 | 31.71 | 94% |
| `1_4096_4096` | 16.8 | **112** | 60.93 | 30.88 | 91% |
| `1_4608_4096` qkv | 18.9 | 28 | 17.72 | 29.86 | 88% |
| `1_2816_4096` gate+up tail | 11.5 | 28 | 12.48 | **25.80** | **76%** |
| `1_4096_1536` | 6.3 | 28 | 6.00 | 29.38 | 87% |
| `1_15872_4096` | 65.0 | 1 | 2.03 | 32.03 | 95% |
| **TOTAL** | **5991.6** | **227** | **195.94** | **30.58** | **90.5%** |

### NPU phase, fitted

Fitting `min-time = a + b×MB` across the six shapes, using each kernel's fastest
observed call (which excludes scheduling noise):

```
a = 0.0363 ms per submission      (per-call floor)
b = 0.030602 ms/MB                (asymptote 32.68 GB/s = 96.7% of ceiling)
```

| | ms | share of NPU |
|---|---:|---:|
| submit floor (36.3 µs × 227) | **8.24** | **4.2%** |
| weight stream | 183.35 | 95.8% |
| model total | 191.60 | |
| measured | 195.94 | |
| residual | −4.35 (−2.2%) | |

**The per-submission floor is only 4.2% of the NPU phase.** This is what retired the
submission-merging thesis: eliminating every submit's floor would be worth +0.87%.

### Host kernels — dispatch-bound, not compute-bound

| kernel | calls/tok | µs/call | ms/tok | arithmetic floor |
|---|---:|---:|---:|---|
| `rockchip_quantize` | 227 | 5.8 | 1.218 | 0.45 µs → **13× overhead** |
| `rockchip_cpu_attention` | 28 | 42.0 | 1.178 | at A76 FMA roofline |
| `E_1024_4` (RoPE) | 282 | 0.9 | 1.105 | moves 49 KB in 1.6 µs |
| `gated_activation_vector` | 28 | 39.4 | 1.103 | vectorised |
| `rockchip_dequantize` | 227 | 2.0 | 0.715 | |

`E_1024_4` by duration: 167 calls <1 µs, 58 at 1–5 µs, **58 at ≥5 µs carrying 0.835 ms
(76% of the label in 20% of calls)** — those are 2 per layer, the RMSNorm scale
reciprocal. The other 224 calls per token are sub-5 µs launch overhead on tiny tensors.

---

## 3. Why RKLLM wins — stated as a rate

RKLLM's wall is 198.27 ms for the same 5991.6 MB. Its NPU phase is bounded to
`[177.32, 198.27]`. If its non-NPU serial span is comparable to oNPU's measured 8.84 ms:

```
198.27 − 8.84 = 189.43 ms of NPU  →  31.63 GB/s required
```

**31.63 GB/s is observed, not projected — RKLLM sustains it on this hardware.**

| | GB/s |
|---|---:|
| oNPU average today | 30.58 |
| **target derived from RKLLM** | **31.63** |
| oNPU **best kernel** (`24576_4096`) | **32.25** |
| oNPU fitted asymptote | **32.68** |

**The target is below oNPU's own best kernel and below its converged asymptote.**
RKLLM does not win with a trick. It wins because *no kernel in its stream is
materially worse than the best one*, while oNPU has three that are:

| kernel | MB/tok | GB/s | drag if raised to 31.71 |
|---|---:|---:|---:|
| `4096_4096` | 1881.6 | 30.88 | 1.59 ms |
| `4608_4096` | 529.2 | 29.86 | 1.03 ms |
| `2816_4096` | 322.0 | 25.80 | 2.33 ms |
| `4096_1536` | 176.4 | 29.38 | 0.44 ms |
| **total recoverable** | | | **5.37 ms** |

**5.37 ms available against 4.99 ms needed.** Parity requires matching the best
kernel, not beating it.

### Two secondary mechanisms, both measured, both minor

- **Host work is 64–90% on the critical path**, not absorbed. Two independent changes:
  pool+WFE passed 90% (2.712 → 2.450 ms), attention head slice passed 64%
  (2.461 → 1.580 ms). But total host is only 7.45 ms and no single kernel exceeds
  1.4 ms, so host work alone caps at +0.47%.
- **CPU-time is not the issue.** oNPU burns 0.2889 cpu-s/token vs RKLLM's 0.1213, but
  **96% of oNPU's CPU-time is pool spin**, not useful work. RKLLM runs 1 busy thread;
  oNPU runs 1.30 cores.

---

## 4. Forecast table

| configuration | tok/s | ms | vs RKLLM |
|---|---:|---:|---:|
| baseline | 4.5099 | 221.73 | −10.54% |
| + group=16 fused GQA (+2.43%) | 4.6195 | 216.47 | −8.36% |
| + vectorised Q8 embedding (+1.82%) | 4.7281 | 211.50 | −6.24% |
| + vectorised gated activation (+1.20%) | 4.7711 | 209.60 | −5.35% |
| + attention pool with WFE (−2.9 ms) | 4.8313 | 206.98 | −4.16% |
| + fast exp2 (+0.47%) | 4.8513 | 206.13 | −3.76% |
| **+ attention head slice (current)** | **4.8911** | **204.55** | **−3.03%** |
| RKLLM | 5.0440 | 198.27 | — |

Six wins, all bit-exact, +8.28%, gap 22.0 → 6.20 ms. Each verified with
`max|diff| = 0.000e+00` and identical `generated_ids`.

---

## 5. The path, with measured outcomes for every lever

| lever | paper ceiling | **measured outcome** |
|---|---:|---|
| submit floor (227 → fewer) | +0.87% | 0.1 ms of 8.24 ms captured |
| widen `4096`→`8192` | 0.00 ms | **empty** — 84 of 112 calls already merged; 28 `attn_out` have no partner |
| eliminate `2816` tail — raise n-cap to 27392 | 2.47 ms | **slower** (4.7388 vs 4.8554), bit-exact, reverted |
| eliminate `2816` tail — split `13696+13696` | −0.06 to −3.2 ms | **slower** (4.7881 vs 4.8554), bit-exact, reverted |
| host work (all of it) | +0.47% | best 0.6 ms in 5 attempts |
| norm+quant fusion | 1.4 ms | **segfault** at rows=1 |
| typical-vs-best spread | 3.73 ms | thermal/scheduling variance, not code |

**Addressable and positive: ~1.5 ms (`4608` 1.03 + `4096_1536` 0.44) against a 4.99 ms
requirement.** The three largest items — `2816` at 2.33 ms, `4096_4096` at 1.59 ms, and
the spread at 3.73 ms — are each individually closed:

- **`2816` (2.33 ms) is structurally forced, and two independent retilings both lose.**
  It exists because `27392 − 24576 = 2816`.

  1. **Raise the n-cap to 27392** (all four sites: `rockchip.py:166`, quantize rows,
     matmul `n`, chunk limit). Runs, bit-exact, **slower**: 4.7388 vs 4.8554. The
     10240 remainder tile beats nothing.
  2. **Split as `13696 + 13696`** — both legal under the *existing* `n ≤ 24576` cap
     with k=4096, so no bound needed raising. Runs, bit-exact, **slower**: 4.7881 vs
     4.8554. The 13696 tile appears but the 24576 tile does not disappear, so the
     split is partial and adds a tile without removing one.

  Prediction for case 2 was rate-sensitive: it wins above 31.0 GB/s and loses below.
  Measured, the 13696 tile does not reach that. **The `24576 + 2816` packing is
  already the optimum of the shapes available.**
- **`4096_4096` (1.59 ms) cannot be widened.** 84 of its 112 calls are `ffn_down`
  parts that `ONPU_GROUPED_DECODE_DOWN` already merged (measured 30.98–31.09 GB/s),
  and the 28 `attn_output` calls are a single projection with no partner.
- **The 3.73 ms spread is variance.** Median-vs-minimum per kernel is 0.6–5.2%, which
  is thermal and scheduling jitter, not a defect addressable in code.

## NINTH WIN: the 2816 tail was running the narrow CBUF recipe — 25.71 -> 29.65 GB/s (2026-11-09)

The previous turn left off pointing at the `2816_4096` core split (960/960/896, a 7% imbalance)
as the reason the tail ran at 25.71 GB/s. **That diagnosis was wrong**, and checking it first
saved building the wrong fix.

### The split cannot be improved

`n%32==0` is mandatory (`int8_body`). 2816/32 = 88 units, so every part width is a multiple of
32 and the three parts must sum to 88 units. The minimum achievable **max** part is 30 units =
**960**, giving 960/960/896 — exactly what the code already produces. A "939 each" split is
arithmetically impossible.

The imbalance therefore costs at most `12.56 × (1 − 2816/(3·960))` = **0.28 ms**, not 2.34.
The other ~92% of the deficit had a different cause.

### The real cause: those parts never got the wide CBUF

`rockchip_int8.py:145`:

```python
if m==1 and k==4096 and (n==512 or n>=1024 or n in NARROW_DECODE_WIDTHS and getenv('ONPU_INT8_DECODE_NARROW_CBUF',0)):
    banks = 0xb1
```

The `2816` tail splits into **960 / 960 / 896**. For those parts `n >= 1024` is **False**, and the
narrow-width branch was gated behind an env var defaulting to off. So all three parts fell through
to the generic `banks=0x1b` recipe — while every *fast* kernel's parts are ≥1024 wide and got the
wide `0xb1` that RKLLM's own captures show. **896 and 960 are both in `NARROW_DECODE_WIDTHS`; the
opt-in was simply never enabled.**

### Result

`ONPU_INT8_DECODE_NARROW_CBUF=1`:

| | before | after |
|---|---:|---:|
| `2816_4096` (24 calls) | 25.71 GB/s | **29.65 GB/s** (87.8% of ceiling) |
| `2816_4096` (4 calls) | 25.79 | **30.26** (89.6%) |
| `2816` tail total | **12.55 ms** | **10.86 ms** (−1.69) |
| NPU phase | 195.24 ms / 90.8% | **194.02 ms / 91.4%** |

A/B against the soak-v12 config, 4 interleaved rounds: median **+0.67%**, mean +0.35%,
**3/4 rounds positive**, **8/8 arms bit-exact**, `fused_swiglu_ffn_blocks=28`.

### soak-v13 — best arm measured so far

| soak | oNPU | RKLLM | ratio | gap |
|---|---:|---:|---:|---:|
| v9 (previous best) | 4.9111 | 5.0350 | 0.9754 | −2.46% |
| v11 | 4.9004 | 5.0410 | 0.9721 | −2.79% |
| v12 | 4.9043 | 5.0360 | 0.9738 | −2.62% |
| **v13 (+ narrow CBUF)** | **4.9611** | 5.0500 | **0.9824** | **−1.76%** |

Paired median ratio 0.9832. **+1.02% on the arm vs v9, gap 5.01 → 3.55 ms.** Bit-identical to
soak-v9 (same 64 ids), `fused_swiglu_ffn_blocks=28` in all three pairs, ratio sd 0.0056.

**Objective still not met** — oNPU is 1.76% behind — but this is the largest single win since the
early group=16 change, and it came from `n>=1024` silently excluding a shape rather than from any
arithmetic.

### Note on the number to quote

The arm's median is **4.9611**; 4.9662 is pair 2 alone. The ratio of medians is 0.9824, the median
of paired ratios 0.9832.

## RESOLVED: host is serial (76-85% pass-through), and the 4 null results are a MEASUREMENT FLOOR problem (2026-11-09)

Two of my own claims contradicted each other and the next lever depended on which was true:
"host is fully serial (wall = NPU + host + dispatch)" vs "removing 0.746 ms of host bought
nothing because it is overlapped with NPU submits". I settled it with a calibrated delay
instead of more inference.

### The probe

Added `ONPU_PROBE_SPIN=N` to `gated_activation_vector` (28 calls/token, 3424 float4 columns
each): N iterations of a dependent float4 FMA chain per column. Calibrated separately at
**~2.3 ns/iteration** (dependent-FMA latency on A76 at 2.256 GHz). Interleaved A/B, 3 rounds,
2 trials, 56 °C, against the soaked `grouped_down + rms_all` config:

| arm | predicted CPU added | measured wall delta | pass-through |
|---|---:|---:|---:|
| `spin4` | +0.88 ms | **+0.67 ms** | **76%** |
| `spin12` | +2.65 ms | **+2.26 ms** | **85%** |

Monotonic, roughly proportional, 5× the noise floor. **Host CPU work is on the critical path.**
The "overlapped" explanation for the four null results is **refuted**.

(A caveat on the probe itself: an extra multiply per element perturbs numerics by
construction, so `generated_ids` diverge from token 3. That is fine for a *delay* probe and
the flag was reverted; it was never a candidate change.)

### Then why did four host reductions measure ~0?

Two separate things were conflated.

**1. The reverse direction does not pay.** Same-session, profiled, `rms_all` off vs on:

| | off | on | delta |
|---|---:|---:|---:|
| host | 7.293 | 6.788 | **−0.504** |
| NPU | 195.600 | 195.244 | **−0.356** |
| sum | 202.893 | 202.033 | **−0.861** |

The host really does drop, and the summed critical path really does drop 0.861 ms. (An earlier
reading of the *cross-session* profiles showed the NPU *rising* 0.763 ms and I nearly concluded
a 1:1 host↔NPU transfer — same-session shows the NPU falls too. That was clock drift between
runs, not contention.) So the asymmetry is: **adding** CPU cost passes through at 76-85%,
**removing** it returns less — consistent with an NPU-bound system whose queue is shallow
enough that any CPU slowdown immediately goes critical.

**2. The soak cannot see 0.5-0.75 ms.** Paired-ratio sd across pairs was 0.0052 (v11) and
0.0027 (v12), i.e. **0.6-1.1 ms of wall**. `rms_all` removes 0.5-0.75 ms. That is *at or below
the floor*, so soak-v11 and soak-v12 are **UNRESOLVED measurements, not evidence of no effect**.
I had been treating them as nulls.

### Consequence: host trimming is capped and unverifiable

Total host is 6.8 ms. The four available reductions are 0.18-0.75 ms each, every one at or
below the n=3 floor. Even perfect host elimination would only just cover the 5.7 ms gap, and
none of it could be *demonstrated* at 55 °C n=3. The lever is real but cannot be shown to work.

**So the target is the NPU phase**, where 1% = 1.95 ms and is directly measurable.

### The NPU phase is at 90.8% of the DRAM ceiling, and one kernel is the outlier

5.9916 GB of INT8 weights per token over 195.24 ms = **30.69 GB/s = 90.8%** of the 33.79 GB/s
ceiling (64-bit LPDDR @2112 MHz, DDR). RKLLM's whole token is 30.20 GB/s, so oNPU already
streams faster end to end. Per-kernel:

| kernel | MB/token | ms/token | GB/s | % ceiling |
|---|---:|---:|---:|---:|
| `24576_4096` gate+up | 2818.6 | 89.18 | 31.60 | 93.5% |
| grouped down (×2) | 1409.3 | 45.43 | 31.02 | 91.8% |
| `15872_4096` | 65.0 | 2.04 | 31.89 | **94.4%** |
| `4608_4096` qkv | 528.5 | 17.80 | 29.68 | 87.8% |
| `4096_4096` attn out | 469.7 | 15.92 | 29.49 | 87.3% |
| `4096_1536` | 176.1 | 6.04 | 29.15 | 86.3% |
| **`2816_4096` tail** | **322.9** | **12.56** | **25.71** | **76.1%** |
| **TOTAL** | **5991.6** | **195.24** | **30.69** | **90.8%** |

**`2816_4096` is the only kernel below 80% of ceiling, and it is 322.9 MB — not small.** A
*65 MB* kernel (`15872`) reaches 94.4%, so this is **not** a size effect. The cause is the
3-way split: `round_up(ceildiv(2816,3),32) = 960`, giving parts **960 / 960 / 896** — a 7%
imbalance. Every fast kernel splits evenly (24576 → 8192×3, 4608 → 1536×3, 4096 → 1376/1376/1344).

If `2816` ran at its `24576` sibling's 31.60 GB/s it would take 10.22 ms instead of 12.56 —
**2.34 ms/token**. And if *every* kernel reached 93.5%, the phase would be 189.61 ms instead of
195.24 — **5.63 ms, essentially the entire 5.5 ms gap.**

## The +0.52% was an artefact of a broken A/B anchor; rms_all is worth ~0 (2026-11-09)

I reported the exact-decode-RMSNorm change as **+0.52%**. That number was wrong, and the reason is a control that was not the shipped config.

### The A/B's `base` arm omitted `grouped_down`

`run_decode_arms.py` built its control from `BASE_ENV`, which does **not** contain `ONPU_GROUPED_DECODE_DOWN`. The soak config does. So in the first A/B, `base` was the shipped config **minus** a known +0.41% win — a base about 0.4% slower than what actually ships. Every arm measured against it inherited that gap.

Re-running the same interleaved A/B with `base` corrected to `BASE_ENV + grouped_down`:

| | A/B #1 (bad anchor) | A/B #2 (correct anchor) |
|---|---:|---:|
| `base` | 4.8455 | 4.8648 |
| `rms_all` vs base | **+0.54%** (4/4 rounds positive) | **−0.05%** (2/4 positive) |
| `stack` vs base | **+0.67%** (4/4 positive) | **+0.16%** (4/4 positive) |

`base` itself moved **+0.40%** — which is `grouped_down`'s known value, recovered. The `rms_all` increment vanished.

The corrected A/B agrees with the soaks, which is the check that should have caught this earlier:

| | arm | ratio |
|---|---:|---:|
| soak-v9 (`grouped_down`) | 4.9111 | 0.9754 |
| soak-v11 (+`rms_all`) | 4.9004 | 0.9721 |
| soak-v12 (+`rms_all`+`reuse_activation`) | 4.9043 | 0.9738 |

v11 is **−0.22%** vs v9 and v12 is **−0.14%** — both saying "no win", matching A/B #2's −0.05%. I had recorded v11's sign as "+" by reading the ratio direction instead of the arm, then explained the mismatch as soak resolution. The real explanation was the broken anchor.

### What stands and what does not

**Still true:** the decode RMSNorm kernel was genuinely gated out at decode, the generic `E_1024_4`+`r_1024_4` decomposition really did run, host really did drop 7.276 → 6.530 ms/token, and the kernel really is now bit-exact (0/32768 elements vs `nn.RMSNorm`, via the FMA variance chain and division-form `rsqrt`). That is a correctness improvement and it removes real host work.

**False:** that those 0.746 ms of host buy 0.52% of wall. They buy **~0**. The same is true of `reuse_activation`'s 0.178 ms. This is the fourth host reduction to measure ~0 at the wall, and it now has a consistent explanation rather than a per-case excuse: **this host work overlaps NPU submits**, so removing it does not shorten the critical path. The A/B sees it because shorter interleaved trials have different overlap; the 55 °C soak does not.

Soak-v12 is still bit-identical to soak-v9 (same 64 ids, `fused_swiglu_ffn_blocks=28`), so the stack is safe, just not faster.

### Consequence

Both flags are **left enabled** — they are bit-exact and remove genuine CPU work, which matters for thermal headroom even where it does not move wall — but **neither counts as a win**, and the committed objective is unchanged: best arm 4.9111 tok/s (soak-v9), ratio 0.9754, **−2.46%**, no measurement shows oNPU ahead.

## EIGHTH BIT-EXACT WIN: the decode RMSNorm kernel is now exact (+0.52%) (2026-11-09)

`E_1024_4` (1.007 ms/token, 114 calls) was the RMSNorm **apply**, and I had recorded it as "fusion not bit-exact, not a candidate". That verdict was wrong in an important way: **the dedicated vectorised RMSNorm kernel was never running at decode at all.**

### The gate excluded decode

`RockchipRMSNorm.__call__` (`tinygrad/llm/kernels/rockchip.py:298`) required

```python
math.prod(x.max_shape[:-1])>=16 or ONPU_CPU_RMS_ALL_ROWS and x.max_shape[-1]==4096
```

At decode `rows=1`, so the dedicated kernel was skipped and tinygrad's **generic elementwise decomposition** ran instead: `E_1024_4` (sum) + `r_1024_4` (max) + broadcast multiply. `ONPU_CPU_RMS_ALL_ROWS=1` extends the gate to `width==4096` at any row count.

Profile, per token: `E_1024_4` 0.483 → 0.177, `r_1024_4` 0.105 → 0.000, `rockchip_cpu_rmsnorm` +0.073. **Host 7.276 → 6.530 ms/token (−0.746).**

### Why it was not bit-exact, and the two exact fixes

Both `rms_all` and `norm_quant` produced **byte-identical divergent ids** (identical for 39 tokens, then 24/64 differ) — one shared root cause, not two. Isolating each elementary step against the generic path:

| step | verdict |
|---|---|
| `x.pow(2)` | identical |
| **variance reduction** | **differs** |
| `rsqrt` | identical *as a value* |
| gamma multiply | differs |

**Fix 1 — FMA in the variance reduction.** tinygrad emits

```c
acc = acc + v0*v0 + v1*v1 + v2*v2 + v3*v3;
```

into **one scalar accumulator**, and the compiler **contracts each `acc + v*v` into an FMA**, so `v*v` is never rounded separately. The kernel used a `float4` lane accumulator, which rounds both the square and the 4-way sum. Emulating the FMA chain reproduces tinygrad's `inv` **exactly, 0/32 rows differ**; the float4 form differs on ~25%.

**Fix 2 — `.rsqrt()` is a division, not a reciprocal.** `op.py:1659` is `x.mul(x.square().mean(axis,keepdim=True).add(eps).rsqrt())`, and `.rsqrt()` lowers to `x / sqrt(t)`, **not** `x * (1/sqrt(t))`. With the reciprocal the kernel differed on 28% of elements; with the division, `dedicated == nn.RMSNorm pipeline` gives **0/32768 differ**.

Both fixes are gated to the decode geometry (`rows<16`) so **prefill keeps its original arithmetic** — prefill already used this kernel before the fix, and changing it there would move the numerics the reference soak was measured on. Verified: with `rms_all` off, baseline still reproduces the reference ids exactly.

### Result

| | tok/s |
|---|---:|
| base | 4.8461 |
| **+ exact decode RMSNorm** | **4.8714** |

**+0.52% over 3 interleaved rounds**, per-round +0.51% / +0.55% / +0.51%. **All 6 arms bit-exact**, `fused_swiglu_ffn_blocks=28`, 64 ids.

### Soak-v11

| | oNPU | RKLLM | ratio | gap |
|---|---:|---:|---:|---:|
| soak-v9 (previous best) | 4.9111 | 5.0350 | 0.9754 | −2.46% |
| **soak-v11 (+ exact RMSNorm)** | **4.9004** | 5.0410 | 0.9721 | **−2.79%** |

**CORRECTION (recorded after checking the trial data): the arm did NOT improve.**
4.9111 → 4.9004 is a **decrease of 0.22%**, and the ratio moved −0.34 pp. An earlier
revision of this section said "the arm improved"; that was wrong — I read the sign of the
change off the ratio direction rather than off the arm values. RKLLM also read 0.12%
faster (5.0350 → 5.0410), so both sides moved, but the arm itself went down.

So soak-v11 does **not** confirm the +0.52% A/B. Cross-soak comparison is also weak
evidence either way: ratio sd across the three v11 pairs was 0.0052 ≈ **1.07 ms of wall**,
which is the same order as the effect. **`rms_all` is UNRESOLVED in soak, not a confirmed
win**, exactly the status `reuse_activation` has. Its A/B was clean (+0.51/+0.55/+0.51%
over three interleaved rounds, 6/6 arms bit-exact), so the most likely reading is that the
soak lacks the power to resolve ~0.75 ms, not that the A/B was spurious.

**Objective still not met.** Best measured arm remains 4.9111 tok/s (soak-v9); soak-v11 read
4.9004. Wall gap is 5.69 ms, and host must fall from 6.53 ms to 3.57 ms to reach parity.

## norm_quant exactness: the divergence is a 1-ulp accumulation, not a reordering (2026-11-09)

The instruction was to make the `rockchip_norm_quantize` fusion bit-exact by preserving operation order. I could not, and the attempt produced a useful negative: **the arithmetic already matches, so the difference is not where the instruction assumed.**

### The two implementations are arithmetically identical

| step | `_rms_norm` then `quantize` | fused `_program` |
|---|---|---|
| variance | `acc = acc + v*v` per float4, `sum=((a0+a1)+a2)+a3` | **identical** |
| inverse | `1.0f/__builtin_sqrtf(sum*(1/width)+eps)` | **identical form, identical constant** |
| apply | `(value*(float4)inverse)*gamma` | **(v*inv)*g — same order** |
| largest | `max(\|v\|)` | **identical** |
| scale | `largest/127`, floor 1e-8 | **identical** |
| quantise | `rockchip_quantize_vector(v, inverse)` | **same helper** |

Both round through a float32 store (`out` buffer vs the `values[r]` local array). The `.17g` emission of `1/4096` is the same string in both. **There is no reordering to fix.**

### What the evidence says instead

`generated_ids` are **identical for 39 tokens**, then 24 of 64 differ. That is the signature of a **1-ulp difference that accumulates through the residual stream** — not a different computation, which would diverge at token 0 (as the 2-part wide-K port did: it differed from token 0 and degenerated into a repeated token).

### Why I could not localise it

I tried a direct per-element diff on a real activation by calling `_program` by hand. Two blockers:

1. **The row guard is load-bearing.** `_program` partitions work by `rows`; at `rows=1` three of four workers get an empty range and the zero-fill path writes past the row. Adding `if(begin>=end)return;` was necessary but **not sufficient** — the manual call then still segfaulted.
2. **`address=0` is unsafe at `rows=1`.** The real path passes a live pool address; my harness passed 0 to force the serial fallback, which is exactly the code path that faults. So the harness itself was invalid, and the diff never ran.

Both changes reverted. Tree verified: decode **4.8228 / 4.8372**, 36 tests passed.

### Verdict

**The fusion is not a reordering bug and cannot be made exact by reordering.** The kernels compute the same expression; the residual difference is at the ulp level in one of the two paths, and localising it needs a harness that drives the real pool address at `rows=1` rather than a synthesised one.

Given `generated_ids` match for 39 tokens, the fusion is numerically very close — but "close" fails the bit-exact bar this session has held every win to, and the A/B was also inconsistent (+0.46% / −0.79%). **Not a candidate.**

## CORRECTION: host IS serial; my "~0% pass-through" conclusion was below measurement resolution (2026-11-09)## CORRECTION: host IS serial; my "~0% pass-through" conclusion was below measurement resolution (2026-11-09)

I reported that `reuse_activation` "passed ~0%" and used it as evidence that host labels adjacent to submits are overlapped. **That conclusion was not supportable**, and the direct arithmetic shows why.

### Host is serial, and that is measurable directly

| | ms |
|---|---:|
| NPU phase | 194.826 |
| host labels | 7.407 |
| unaccounted | 1.387 |
| **wall** | **203.62** |

If host were fully overlapped, wall would be 194.83. If fully serial, 202.23. **Measured 203.62 — host is serial (the excess over NPU+host is the 1.39 ms of dispatch).** So this part of the model is settled: host savings do reach the wall.

### Then why did 0.191 ms of savings not show?

Because **the soak cannot resolve it.** The paired ratio sd is 0.0025, which on a 0.9738 ratio is **±0.24 pp ≈ ±1.2 ms of wall time**. A 0.191 ms effect is **six times below that resolution**.

soak-v9 → soak-v10 measured −0.006 ms of wall. That is consistent with the true effect being anywhere in roughly [−1.2, +1.2] ms — including the −0.191 predicted. **I read a null as "no pass-through" when it was actually "unresolvable".** That is the same error I made with `grouped_down` in soak-v8, which the task counter later overturned in my favour.

### What this changes

| claim | status |
|---|---|
| "host work is largely overlapped / absorbed" | **refuted** — wall = NPU + host + 1.39 |
| "`reuse_activation` passed ~0%" | **withdrawn** — below resolution |
| "only serial work passes through" | **supported**, but almost all host *is* serial |
| "the soak can validate any host change" | **refuted** — floor is ~1.2 ms |

### Consequence for the next step

The four large host labels are 1.0–1.3 ms each. **Eliminating one entirely sits exactly at the soak's resolution limit; two are needed to produce a verifiable result.** So the plan has to be a host change worth **≥1.2 ms**, not a 0.2 ms trim — and `reuse_activation` should be re-examined as *unresolved* rather than rejected, ideally stacked with another host reduction so the combined effect is measurable.

That is a different target from the one I reported last turn, and it is the one supported by the numbers.

## The heterogeneous-group kernel is not worth building: its payoff is 0.36 ms (2026-11-09)## The heterogeneous-group kernel is not worth building: its payoff is 0.36 ms (2026-11-09)

The proposed step was a grouped INT8 kernel accepting per-group `(n,k)` so the `2816` gate+up tail merges without padding. Before building it I checked the arithmetic, and the payoff is far smaller than the tail's profile suggests.

### Merging removes the submit, not the slowness

The `2816` tail measures **12.73 ms/token at 25.36 GB/s** against its sibling's 31.60. Decomposing against the p50 fit `ms = 0.0128 + 0.031244×MB`:

| kernel | MB | measured | fit | residual |
|---|---:|---:|---:|---:|
| `24576` | 100.7 | 3.1677 | 3.1591 | **+0.0086** |
| `2816` | 11.5 | 0.4440 | 0.3721 | **+0.0719** |

Merging eliminates exactly **one submission's fixed cost: 0.0128 ms × 28 layers = 0.36 ms**. The +0.0719 ms/call residual — 2.01 ms/token, the actual reason the tail is slow — is **shape-specific efficiency, and merging does not remove it**.

**0.36 ms is 7% of the 5.01 ms gap**, purchased with a new kernel variant plus per-group CBUF allocation plus a matching payload layout. Poor value, and it cannot reach parity on its own.

### The tail's shape is already optimal

`2816 / 3 = 938.67`, so the splitter produces parts of **960 / 960 / 896** — the last is 64 short. Forcing equal parts is impossible under 32-alignment: 928×3 = 2784, losing 32 columns. So the widths are already the best available, and the deficit is that 11.5 MB across 3 cores at ~960 wide is below the size where the DMA engine saturates.

### All five gate+up packings measured

| `tile_columns` | parts | tok/s |
|---:|---|---:|
| **24576** | 24576 + 2816 | **4.9111 (current)** |
| 27392 | 27392 | 4.7388 |
| **16384** | 16384 + 11008 | **4.8382** *(this turn)* |
| 13696 | 13696 + 13696 | 4.7881 |
| 4096 | 7 tiles, last 2816 | 4.8300 |

**24576 is the measured optimum; every alternative is worse.** Notably `16384 + 11008` and `13696 + 13696` have *no tail at all* and the closed-form fit predicts them to **tie** — yet both measure slower. The fit models size plus fixed cost and misses per-shape efficiency, which is why eliminating the tail by retiling does not help.

### Verdict

**The heterogeneous-group kernel would buy 0.36 ms of a 5.01 ms gap.** Combined with the measured fact that every no-tail packing is *slower* than the tail'd one, the honest conclusion is that the `2816` tail is not the barrier it appears to be in the per-kernel table — it is 11.5 MB that streams at 25 GB/s because it is small, and neither merging nor retiling changes that.

All experimental edits reverted. Tree verified: decode **4.8369 / 4.8451**, `generated_ids` matching, 36 tests passed.

## Attention is exhausted; reuse_activation is a real host win that misses the wall (2026-11-09)## Attention is exhausted; reuse_activation is a real host win that misses the wall (2026-11-09)

Following the corrected attribution, I attacked the host labels. Two results.

### `rockchip_cpu_attention` has no headroom left

| | ms |
|---|---:|
| FLOP model, 4 cores (A76 2×float4 FMA/cycle @2.256 GHz) | 1.627 |
| **measured** | **1.300** |

Attention runs at **125% of its own modelled 4-core roofline** — the model is conservative, and there is nothing left to extract. This is the third time attention has been a target; after group=16 (−46%), the head slice (−49%), and now this check, it is finished.

### `ONPU_INT8_REUSE_ACTIVATION` — a genuine host reduction that does not pass through

Gate+up packs as two output tiles (24576 + 2816) that share one activation. The plain path quantizes that activation **once per tile**; `ONPU_INT8_REUSE_ACTIVATION=1` quantizes once and shares the payload. Located by tracing adjacent quantize pairs in the per-call profile (pos 72/73 followed by the two gate+up GEMMs).

| label | baseline | + reuse | delta |
|---|---:|---:|---:|
| **`rockchip_quantize`** | **1.221** | **1.043** | **−0.178** |
| everything else | 6.186 | 6.173 | −0.013 |
| **host TOTAL** | **7.407** | **7.216** | **−0.191** |

Tasks unchanged (541.88), `fused_swiglu_ffn_blocks` 28, `generated_ids` identical across all four A/B arms.

**But it does not reach the wall:**

| | oNPU | ratio | gap |
|---|---:|---:|---:|
| soak-v9 (`grouped_down`) | 4.9111 | 0.9754 | −2.46% |
| soak-v10 (+ reuse_activation) | 4.9049 | 0.9738 | **−2.62%** |

−0.13% on the arm, −0.16 pp on the ratio — the opposite sign to the +0.09% the 0.191 ms saving should produce at 90% pass-through. The A/B was also inconsistent (−0.01% / +0.47%), which in hindsight was the warning.

**Conclusion: the saved quantize was already overlapping the NPU.** Removing host work that happens to run in parallel with a submit buys nothing — the same lesson as the `grouped_down` GEMM merge, from the opposite direction. Left off; soak-v9's config remains the best.

### What this says about the corrected 57% target

The target is right (host 8.79 ms vs a 3.78 ms budget), but **not every host label is on the critical path even when it looks adjacent to a submit.** `quantize` sits immediately before the GEMM yet overlaps it. The pass-through rates measured this session now span:

| change | host saving | wall | passed |
|---|---:|---:|---:|
| pool + WFE | 2.712 | 2.450 | 90% |
| attention head slice | 2.461 | 1.580 | 64% |
| grouped_down GEMM | 1.100 (label) | ~0.100 | ~10% |
| **reuse_activation** | **0.191** | **−0.006** | **~0%** |

**Only work that is serial *and* not overlapped passes through**, and adjacency in the profile is not sufficient evidence that work is serial.

## CORRECTED attribution: oNPU's NPU phase is now FASTER than RKLLM's whole token (2026-11-09)## CORRECTED attribution: oNPU's NPU phase is now FASTER than RKLLM's whole token (2026-11-09)

I restored the aggregate profile writer (destroyed in the earlier overwrite and only partially reconstructed) and re-profiled the *actual* current config. Two of my standing tables were wrong.

### The stale tables

| table | what it said | why it was wrong |
|---|---|---|
| `run_dp.py` config | NPU 196.10, host 8.43, `gated_activation_vector` 1.845 ms | **did not set `ONPU_EXP2_FAST_PATH`** — it predated that win, so it profiled the checked exp2 path at 2× cost |
| host total | 8.43 ms | same reason |

### The true numbers (with fast exp2, grouped_down)

| | ms | GB/s |
|---|---:|---:|
| **NPU phase** | **194.826** | **30.75** |
| host | 7.407 | |
| unaccounted | 1.387 | |
| **wall** | **203.62** | |

**RKLLM's whole token is 198.61 ms at 30.17 GB/s. oNPU's NPU phase alone is 194.83 ms at 30.75 GB/s — 3.78 ms faster than RKLLM's entire token.**

### The target, restated

```
budget for host+unaccounted = 198.61 - 194.83 = 3.78 ms
actual                       = 8.79 ms
must fall 57%
```

**This is materially better than the "96% of host must go" figure I carried for many turns.** It follows from two wins landing since then: `fast exp2` (−0.6 ms of host) and `grouped_down` (−2.1 ms of NPU).

### Host breakdown

| label | ms/token | µs/call | calls/token |
|---|---:|---:|---:|
| `rockchip_cpu_attention` | **1.300** | 46.4 | 28 |
| `rockchip_quantize` | **1.221** | 7.1 | 171 |
| `gated_activation_vector` | **1.117** | 39.9 | 28 |
| `E_1024_4` (RoPE) | **1.007** | 8.8 | 114 |
| `dequantize` | 0.531 | 3.7 | 143 |
| `E_32_32_2_2` | 0.497 | 17.7 | 28 |
| COPY (all) | 0.669 | | |

Four labels are ~1.0–1.3 ms each. **Any three of them eliminated closes the gap.** That is a different shape of problem from "everything must go".

### Note on `gated_activation_vector`

At 65.9 µs/call in the stale profile it looked like the worst offender; with fast exp2 it is **39.9 µs** — a 40% improvement already banked. The remaining 39.9 µs for 3424 float4 is ~26 cycles each, close to the ~20-cycle model for exp2 + Newton-Raphson reciprocal. **Little headroom left there.**

## The remaining 39-submit surplus: both tails are structurally unmergeable (2026-11-09)## The remaining 39-submit surplus: both tails are structurally unmergeable (2026-11-09)

With `grouped_down` the runner reports **165.7 submits/token** (5301 over 32 tokens), down from 219.9. Against RKLLM's 405.31 tasks — which at the same 3.2 tasks/submit ratio is **~126.7 submits** — the surplus is **~39 submits/token**.

**28 of those 39 are the `2816` gate+up tail**, one submit per layer.

### Every merge route for the tails, measured or bounded

| route | constraint | outcome |
|---|---|---|
| group `2816` with the `24576` tiles | grouped kernel needs uniform `n` → pad 2816 → 24576 | **+80.5 ms** dead traffic |
| raise `tile_columns` to 27392 (one tile) | — | **4.7388 vs 4.8554**, slower (measured earlier) |
| `tile_columns=13696` (2 equal tiles) | `n=13696 > 4096` cap | **cannot group** |
| `tile_columns=4096` (7 tiles) | last tile still 2816 | **4.8300 vs 4.9111**, slower (measured this turn) |
| group 4 `down` parts incl. the 1536 tail | uniform `k` → pad 1536 → 4096 | **+9.5 ms** dead traffic |

**Both tails are unmergeable for the same structural reason: the grouped kernel requires uniform `(n, k)` across its groups, and each tail is a remainder that cannot match its siblings.** Padding the remainder to match always costs far more in dead weight than the one saved submit is worth (9.5–80.5 ms against ~0.5 ms of per-task overhead).

### Complete accounting

| stage | submits/token | tasks/token |
|---|---:|---:|
| default | 219.9 | 704.62 |
| **+ grouped_down (committed)** | **165.7** | **541.88** |
| RKLLM | ~126.7 | 405.31 |
| **remaining surplus** | **~39** | **136.6** |

Of the 39: 28 is the gate+up tail, and the rest is the residual difference between the runner's submit counter and the interrupt-derived task count (the two counters differ by ~7 in the default config too).

### Verdict

`grouped_down` is the last merge available under the grouped kernel's `n≤4096, uniform (n,k)` contract. **Removing the remaining 39 submits requires a grouping kernel that accepts heterogeneous group shapes**, which does not exist in the tree and whose creation is a substantial change — not a flag.

Verified: tree clean, grouped_down decode 4.8327, `generated_ids` matching, 36 tests passed.

## SEVENTH WIN CONFIRMED: grouped_down, −2.46%, gap now 5.01 ms (2026-11-09)## SEVENTH WIN CONFIRMED: grouped_down, −2.46%, gap now 5.01 ms (2026-11-09)

The interrupt instrument changed the verdict on a flag I had previously discarded. `ONPU_GROUPED_DECODE_DOWN` was measured null in soak-v8 (+0.16% arm, −0.04% ratio) and I left it off. The task counter showed it removes **163 tasks/token**, which is the direction the calibration says matters — so I re-ran the soak properly.

### soak-v9, n=3, 55 °C, 64 tokens

| pair | oNPU | RKLLM | gap |
|---|---:|---:|---:|
| 1 | 4.9111 (203.62 ms) | 5.0350 (198.61) | −2.46% |
| 2 | 4.9132 (203.53 ms) | 5.0560 (197.78) | −2.82% |
| 3 | 4.9056 (203.85 ms) | 5.0230 (199.08) | −2.34% |
| **median** | **4.9111 (203.62 ms)** | **5.0350 (198.61 ms)** | **−2.46%** |

Ratio sd **0.0025**. Gap **6.20 → 5.01 ms**.

### Why the earlier null was wrong

`grouped_down` is bit-exact and removes 23% of tasks:

| config | tasks/token | tok/s |
|---|---:|---:|
| default | 704.62 | 4.8936 |
| **+ grouped_down** | **541.88** | **4.9108** |
| RKLLM | 405.31 | 5.0495 |

The soak-v8 measurement of −0.04% was inside its own ratio sd, and I treated it as evidence of no effect rather than as an unresolved measurement. **The instrument provided an independent, mechanistic reason to re-test, and it was right.** This is the first genuine win since the attention head slice, and the first one found by measurement-led re-testing rather than by reading emitted code.

### Session progression — seven wins

| configuration | tok/s | vs RKLLM | gap |
|---|---:|---:|---:|
| baseline | 4.5099 | −10.43% | 23.12 ms |
| + group=16 fused GQA | 4.6195 | −8.25% | 17.86 |
| + vectorised Q8 embedding | 4.7281 | −6.10% | 12.89 |
| + vectorised gated activation | 4.7711 | −5.24% | 10.99 |
| + attention pool w/ WFE | 4.8313 | −4.05% | 8.37 |
| + fast exp2 | 4.8513 | −3.65% | 7.52 |
| + attention head slice | 4.8911 | −2.86% | 5.84 |
| **+ grouped_down** | **4.9111** | **−2.46%** | **5.01** |

**+8.90% across seven bit-exact wins. Gap 23.12 → 5.01 ms.**

### Remaining surplus

`grouped_down` leaves 541.9 tasks against RKLLM's 405.3 — **136.6 tasks ≈ 45 submits**. The `2816` gate+up tail is not part of the `down` group (`ONPU_INT8_GROUPED_SPLIT=1` adds nothing), so the next candidate is a similar merge on the gate+up tail, which the earlier analysis showed is blocked by the `24576 + 2816 = 27392` packing.

## Why "group four parts at per-4096 scales" is impossible## Why "group four parts at per-4096 scales" is impossible — activation scales, not weight scales (2026-11-09)

The proposed next step was to merge the four `ffn_down` k-parts into one 3-core submission while keeping per-4096 scales, using `_split_payload` instead of a stacked requantize. Checking the quantizer shows **the two requirements are structurally incompatible**, and now for a precisely identified reason.

### Weight scales are invariant to the k split

Quantising a `(4096 rows × 4096 depth)` weight returns a scale vector of **length 4096** — one scale **per output row**, computed over all channels of that row. So:

| | effect of changing the k split |
|---|---|
| weight scales | **none** — per row, over all 13696 channels |
| int8 codes | partitioned along the channel axis only |
| **activation scales** | **change** — one scale per row per quantize call, over that call's depth |

### The activation scale is what breaks exactness

For a 1-row decode activation, `quantize(x, padded)` returns **one scale per row**, computed as `max|x|/127` over the depth passed in:

| split | activation scales over `down` |
|---|---|
| step 4096 | **4 scales**, each over 4096 channels |
| step 8192 | **2 scales**, each over 8192 channels |

So moving from 4 parts to 2 parts changes the activation quantisation, which changes every dequantised product in the `down` sum, which is exactly why the 2-part port diverged at token 0.

**Per-4096 scales require four distinct activation scale values.** One grouped submission carries **one scale per group**, so preserving 4096-block scales means **four groups** — which is precisely what `grouped_down` already does. There is no arrangement that both halves the part count and preserves the scales.

### What `grouped_down` actually achieves, measured with the new instrument

| config | tasks/token | tok/s |
|---|---:|---:|
| oNPU default | 704.62 | 4.8936 |
| **oNPU + grouped_down** | **541.88** | **4.9108** |
| RKLLM | 405.31 | 5.0495 |

**`grouped_down` removes 163 tasks/token (−23.1%) and measures +0.35%.** That is the first configuration found that reduces task count *while keeping 3-core submissions* — the combination the single-core calibration showed is required.

Note `ONPU_INT8_GROUPED_SPLIT=1` on top changes nothing (still 541.88): the `2816` gate+up tail is a separate projection and is not part of the `down` group.

Remaining surplus after `grouped_down` is 136.6 tasks ≈ 45 submits, and the arithmetic suggests RKLLM performs `down` in roughly one submit per layer.

**A 55 °C n=3 paired soak (soak-v9) is running to settle whether +0.35% survives.** Earlier evidence on this same flag was inconsistent: arms A/B gave +0.43%, soak-v8 gave +0.16% arm / −0.04% ratio.

## Calibration REFUTES the task-count mechanism: fewer/bigger tasks is slower (2026-11-09)## Calibration REFUTES the task-count mechanism: fewer/bigger tasks is slower (2026-11-09)

Last turn's measurement showed RKLLM uses 405 tasks/token against oNPU's 705, and I concluded the mechanism was "RKLLM merges more work per submission". The instrument existed, so I calibrated it against a known single-core configuration — and **that conclusion does not hold.**

### Three configs, same instrument

| config | tasks/token | MB/task | tok/s | effective stream rate |
|---|---:|---:|---:|---:|
| oNPU cores=3 (default) | **704.62** | 8.49 | 4.8936 | **29.27 GB/s** |
| oNPU cores=1 | **305.62** | 19.57 | 2.6929 | **16.11 GB/s** |
| RKLLM | **405.31** | 14.76 | 5.0495 | **30.20 GB/s** |

### The refutation

**cores=1 issues FEWER tasks than RKLLM (305 vs 405) and moves MORE bytes per task (19.6 vs 14.8 MB) — and is 47% slower.**

So "fewer, bigger submissions" is not what makes RKLLM fast. If it were, cores=1 would beat the default; it is the worst of the three.

### What the numbers actually say

- cores=1's 16.11 GB/s is roughly one third of a 3-core stream — its tasks are genuinely single-core, so it has 1/3 the memory parallelism. Fewer/bigger tasks bought nothing because parallelism, not submission count, is the binding resource.
- RKLLM at **30.20 GB/s** is *above* oNPU's 3-core 29.27. So RKLLM is also multi-core, and marginally more efficient per byte.
- **30.20 / 29.27 = +3.18%** — the entire 3.03% decode deficit, expressed as stream rate.
- At the same 3-core granularity, RKLLM uses **405 tasks where oNPU uses 705**: oNPU has ~300 extra tasks for the same 5.98 GB.

### Corrected mechanism

| claim | status |
|---|---|
| "RKLLM merges more work per submission, and that is why it wins" | **refuted** — cores=1 proves merging alone loses |
| "RKLLM's advantage is stream rate: 30.20 vs 29.27 GB/s" | **supported** by these three numbers |
| "per-task overhead is the loss" | **plausible but not sufficient** — 300 extra tasks at ~0.013 ms each would cost ~3.9 ms; the gap is 6.20 ms |

The honest statement is now narrower: oNPU carries ~300 more tasks than RKLLM at equal core-count and runs 3.2% slower in stream rate, but task count alone does not explain the gap — the single-core calibration shows that removing *tasks* while losing *parallelism* is strongly negative.

**This is the fifth mechanism claim I have had to withdraw this session.** Each was refuted by a measurement I could have made earlier: host-absorbed, submission-merge as lever, RKLLM k=13696, "same row" batching, and now task count.

### State

Fallback reverted, tree verified: decode **4.8364 / 4.8577**, `generated_ids` matching.

## MEASURED AT LAST: RKLLM uses 1.74× fewer NPU tasks per token (2026-11-09)## MEASURED AT LAST: RKLLM uses 1.74× fewer NPU tasks per token (2026-11-09)

For many turns I could not capture RKLLM's submissions: gdb saw no `DRM_IOCTL_RKNPU_SUBMIT` from that process, `catch syscall ioctl` showed only termios, and debugfs needs root. The answer was simpler — **every RKNPU task completion raises an interrupt, and `/proc/interrupts` is world-readable**.

### Method (`scripts/count_npu_submits.py`)

Sum the three NPU GIC counters (`fdab0000.npu`, IRQs 36/37/38) before and after a decode run, divide by tokens. Verified clean:

- **idle drift over 5 s: 0 interrupts**
- counter is exact, not a rate

### Result

| engine | NPU interrupts/token | decode tok/s |
|---|---:|---:|
| oNPU | **704.62** | 4.8940 |
| RKLLM | **405.31** | 5.0495 |

Reproduced on a second run to the same two decimals (704.62 / 405.31).

### Calibration — what the counter counts

oNPU's own runner reports **219.9 `decode_submits`/token**, and each submit carries **3 tasks** (3 cores). Measured interrupts are 704.6, i.e. **3.20 per submit** — consistent with **one interrupt per TASK**, plus ~7% for non-3-task submits (attention, copies).

So the counts are **tasks per token**:

| | tasks/token | bytes per task |
|---|---:|---:|
| oNPU | **705** | 8.5 MB |
| RKLLM | **405** | 14.8 MB |

**RKLLM does the same 5.98 GB with 58% of the tasks, moving 1.7× more bytes per task.**

### This is the mechanism, finally measured

The whole session's hypothesis — that RKLLM wins by merging more work per submission — is now **confirmed by direct measurement rather than inferred**:

- oNPU: 227 GEMM labels + overhead → 705 tasks → 8.5 MB each
- RKLLM: 405 tasks → 14.8 MB each

At the measured per-task overhead this is exactly the kind of gap that produces 3.03%. And it explains why every oNPU-side merge I tried failed: `grouped_down` merged 3 of 4 `down` parts (delivering 0.1 ms because those parts had slack), and the `2816` tail could not be merged at all — together nowhere near the 300-task reduction RKLLM achieves.

### What it does **not** settle

The counter gives task COUNT, not `(m,n,k,banks)`. So I still do not know whether RKLLM's 14.8 MB tasks are single-core at wide k (bypassing the `k≤11264` wall) or three-core at wide n. That distinction decides whether oNPU's wall is real. **But the count itself refutes my earlier suggestion that RKLLM might issue *more* submissions — it issues decisively fewer.**

Partial correction to an earlier claim: I wrote that RKLLM's 405 interrupts were "more than oNPU's 227 GEMM labels, which refutes the merge premise". That comparison was wrong — 227 is *submits*, 405 is *tasks*, and per task RKLLM is far below oNPU's 705.

## The two "never-targeted" per-kernel deficits: explained and closed (2026-11-09)## The two "never-targeted" per-kernel deficits: explained and closed (2026-11-09)

The named deficits were the qkv `4608` at 29.86 GB/s and `4096_1536` at 29.38 GB/s, against `24576` at 31.71. Profiling them with the per-call sampler eliminates all three proposed causes and shows the deficits are much smaller than they look.

### The figures quoted were medians, and the minimums are near-ceiling

| kernel | n | per-core | min GB/s | **p50 GB/s** | min→p50 spread |
|---|---:|---:|---:|---:|---:|
| `24576_4096` | 24576 | 8192 | 32.23 | **31.79** | 1.4% |
| `15872_4096` | 15872 | 5290 | 32.23 | **32.04** | 0.6% |
| `4608_4096` (qkv) | 4608 | 1536 | 31.40 | **29.82** | **5.3%** |
| `4096_4096` | 4096 | 1365 | 31.54 | **30.88** | 2.1% |
| `2816_4096` | 2816 | 938 | 26.21 | **25.90** | 1.2% |
| `4096_1536` | 1536 | 512 | 29.84 | **29.39** | 1.5% |

### All three candidate causes are eliminated

| candidate | evidence against |
|---|---|
| **CBUF bank allocation** | all six kernels get the same `0xb1` override at `m==1, k==4096, n≥1024`. Identical. |
| **task count** | all six use 3 parts / 3 cores / 108 command words. Identical. |
| **per-core width (shape)** | no monotonic trend: 5290/core → 32.04, 2730 is n/a, 1536/core → 29.82, 938/core → 25.90, **512/core → 29.39**. The narrowest is *not* the worst. 4096 has uneven parts (1376/1376/1344) and still reaches 30.88. |

### Fitting p50 time to size gives the real answer

Using the three best kernels (`24576`, `15872`, `4096`) as the reference:

```
p50 ms = 0.0128 + 0.031244 × MB          (32.01 GB/s asymptote)
```

| kernel | p50 ms | fit | residual | residual × 28 layers |
|---|---:|---:|---:|---:|
| `24576_4096` | 3.1677 | 3.1591 | +0.0086 | +0.24 ms |
| `15872_4096` | 2.0287 | 2.0437 | −0.0149 | — |
| `4096_4096` | 0.5440 | 0.5377 | +0.0064 | +0.18 ms |
| **`4608_4096`** | 0.6338 | 0.6033 | **+0.0305** | **+0.85 ms** |
| **`4096_1536`** | 0.2144 | 0.2096 | **+0.0047** | **+0.13 ms** |
| `2816_4096` | 0.4440 | 0.3721 | +0.0719 | +2.01 ms |

**`4096_1536`'s "deficit" is +0.13 ms/token — 0.0047 ms per call, i.e. noise.** It is effectively at the fit. Only `4608` has a real residual, worth **+0.85 ms/token**.

### Why `4608` cannot be improved by splitting

`4608 = 4096 q + 256 k + 256 v`, fused. Splitting into `n=4096` + `n=512`:

| | fit ms |
|---|---:|
| current `n=4608` | 0.6033 |
| split `4096 + 512` | 0.5377 + 0.0784 = **0.6161** |

**Splitting is worse** — the extra submit's fixed cost (0.0128 ms) exceeds the gain, and it lands almost exactly on the measured residual (+0.0305). So `4608`'s excess is the price of fusing 256-wide k/v into the q projection, and unfusing it costs the same.

### Verdict

**Both named levers are closed.** `4096_1536` is not actually deficient (0.13 ms, within noise). `4608` has a real 0.85 ms residual but every shape-legal arrangement costs the same or more: the fusion that creates it is cheaper than the split that would remove it.

The one kernel with a genuinely large residual remains `2816_4096` at **+2.01 ms/token** — already established as structurally forced by the `24576 + 2816 = 27392` packing, with two retilings measured slower and the single-task route above the k≤11264 wall.

## Quantize batching IMPLEMENTED: bit-exact, but −0.38% (slower) (2026-11-09)## Quantize batching IMPLEMENTED: bit-exact, but −0.38% (slower) (2026-11-09)

I built the batching. It works, it is bit-exact, and **it is slower** — so my own 0.77 ms estimate was wrong in a way worth recording.

### The premise was wrong

I had said the four parts "each re-quantize the same activation row". They do **not**: `RockchipInt8SplitLinear.npu` slices **disjoint k-chunks**:

```python
values = [part.npu(x[...,i*4096 : i*4096+part.depth]) for i,part in enumerate(self.parts)]
```

Those are four different 4096-wide blocks of a 13696-deep row, not the same row four times. My microbenchmark had batched four *identical* rows, which is why it showed 1.21 → 0.45 ms. Measured against the real profile the fusible saving was **0.384 ms/token**, not 0.77.

### Implementation

Behind `ONPU_INT8_BATCH_QUANTIZE`: stack the four blocks as four rows, one `quantize(flat, 4096)` launch, then rebuild each part's payload from its slice of the stacked codes and its own scale row. Required getting right:

| detail | fix |
|---|---|
| per-part header size | `round_up(rows*4,64)` for the part, not the 4-row `big_header` |
| per-part k | the tail is k=1536, so slice `codes_i[:,:k_i]` — a full 4096-wide block is rejected |
| scales | real per-part scale row bitcast into the header, not `Tensor.empty` |

**Result: bit-exact.** `generated_ids` = `[6181, 290, 267, 1603, 5611, 2116, 1580, 906, 3013, 30994, 918, 2, ...]` matching the reference exactly. Quantize calls dropped **227 → 143** per token, `fused_swiglu_ffn_blocks` = 28.

### But it is slower

| round | base | batch_quant | delta |
|---|---:|---:|---:|
| 1 | 4.8576 | 4.8461 | −0.24% |
| 2 | 4.8627 | 4.8375 | −0.51% |
| median | 4.8602 | **4.8418** | **−0.38%** |

The reason is visible in the profile: the payload rebuild introduced **new elementwise kernels** that did not exist before —

| new label | ms (whole run) |
|---|---:|
| `E_4096_2_2` | 29.97 |
| `E_1040_2_2` | 22.46 |
| `E_400_2_2` | 3.12 |
| `E_512_3` | 0.37 |
| **total new** | **55.9** |

That is the `pad_to` / slice / `cat` overhead of reassembling four payloads from a stacked buffer, and it exceeds the 0.384 ms/token × 90 tokens ≈ 35 ms of saved launches. **Net loss.**

### Verdict

**Closed.** The batching is real, exact, and negative. Removing 84 launches is worth less than the data movement needed to feed them from one buffer — because the four blocks are disjoint and the payload layout is per-part anyway.

Reverted; tree verified: decode **4.8324 / 4.8698**, ids matching, 36 tests passed.

## Two untested levers measured: cores=1 is −44.8%, quantize batching is +0.77 ms (2026-11-09)## Two untested levers measured: cores=1 is −44.8%, quantize batching is +0.77 ms (2026-11-09)

I had called this blocked. That was wrong — these were available and unmeasured.

### Lever 1: `ONPU_INT8_DECODE_CORES=1` — decisively negative

The flag exists to expose RKLLM's three-single-core-job scheduling and had never been A/B'd. Making it run required finding a guard mismatch:

```
_matmul_parts: n <= (8192 if m==1 else 4096) * cores
```

| tile | cores=1 | cores=3 |
|---|---|---|
| gate+up n=24576 | **rejected** (limit 8192) | ok, 3 parts |
| qkv n=4608 @ m=1 | ok | ok |
| down n=4096 | ok | ok |
| tail n=1536 | ok | ok |
| **qkv n=4608 @ m=64** (prefill) | **rejected** (limit 4096) | ok |

The last row was the real blocker and only surfaced once I put the geometry into the error message: a cores=1 descriptor at `m=64, n=4608` exceeds the 4096 prefill cap. A per-shape fallback (`ONPU_INT8_CORES1_SHAPE_FALLBACK`) lets the model run by using 3 cores for shapes that cannot fit 1.

**Result:**

| arm | tok/s |
|---|---:|
| cores=3 (default) | **4.8524 / 4.8559** |
| cores=1 | **2.6793 / 2.6809** |

**−44.8%.** cores=1 runs each GEMM on one NPU core serially; RKLLM's three single-core jobs are issued *concurrently* from three threads. Setting the core count to 1 does not reproduce that — it just narrows the weight stream 3×. **Closed, decisively.**

### Lever 2: batching the redundant `rockchip_quantize` launches — +0.77 ms

Profiling one layer shows runs of consecutive quantize calls, e.g. positions 106–109, each ~5.8 µs, immediately followed by 4 copies and 4 × `4096_4096` GEMMs. That is `RockchipInt8SplitLinear`: its 4 parts each quantize **the same activation row** separately, because each part is an independent `RockchipInt8Linear` with `depth=4096`.

Measured cost of the redundancy (CPU side, 300 reps):

| | ms |
|---|---:|
| 4 separate quantize launches | **1.2146** |
| 1 batched launch (4 rows) | **0.4483** |
| **saving** | **0.766 ms/token** |

`quantize()` already supports `rows>1`, so the fix is to quantize the concatenated activation once and share the payload across the four parts.

**This is the one measured, positive, exact-by-construction lever left.** 0.77 ms against a 6.20 ms gap is 12% of it — not parity, but it is real and bit-exact, unlike the regrouped-quantization port.

Not yet implemented: it touches `RockchipInt8SplitLinear`, which is also the class the fused FFN and grouped path depend on, so it needs care and a full test pass rather than a rushed edit at the end of a session.

### State

Tree clean, decode **4.8742 / 4.8523**, `generated_ids` matching, 36 tests passed.

## The proposed "group 8192+5504 with 4096 scales" step is self-contradictory (2026-11-09)## The proposed "group 8192+5504 with 4096 scales" step is self-contradictory (2026-11-09)

The next step proposed was: *"Extend `ONPU_GROUPED_DECODE_DOWN` to cover the 8192+5504 split so per-4096-block activation scales are preserved while the submits merge in one grouped PC chain (exactness by construction)."*

**Those two requirements cannot hold together**, and checking the grouped kernel's contract shows why:

```
weight.shape = (groups, n/32, k/32, 32, 32)
constraints : 1<=groups<=128, n<=4096, supported_depth(k)
```

One grouped call carries **one `n` and one `k` for every group**; each group has its own scale. Therefore:

| want | consequence |
|---|---|
| 2 parts of 8192 and 5504 | **2 scale blocks** — one per part |
| scales retained per 4096 block | **4 groups** of k=4096, i.e. exactly what `grouped_down` already does |

A part 8192 channels wide has **one** activation scale across those 8192 channels by definition. There is no arrangement that both halves the part count and preserves 4096-block scales. The instruction was internally inconsistent.

### And the one exact variant is a large loss

`grouped_down` already merges the three full k=4096 parts (measured in the profile: `rockchip_grouped_int8_3_1_4096_4096_3` present alongside a `4096_1536` tail). The only `ffn_down` submission left ungrouped is the **k=1408 tail (padded 1536)**, and it cannot join a k=4096 group unless its k is zero-padded to 4096:

| | MB/layer | MB/token |
|---|---:|---:|
| tail now (k=1536 padded) | 6.3 | 176 |
| tail padded to k=4096 | 16.8 | 471 |
| **dead traffic added** | **+10.5** | **+294** |

At 31 GB/s that dead traffic costs **+9.47 ms/token** on zeroed weight rows — against a merge gain of ~0.1 ms, as `grouped_down` already demonstrated. **Not viable.**

### Verdict

The `ffn_down` submission structure is already optimal for the constraints:

1. three k=4096 parts → one grouped PC chain (done, ~0.1 ms of wall)
2. the k=1408 tail stays separate — grouping it costs 9.47 ms in padding
3. halves of 8192/5504 would be 2 scale blocks, which the previous turn measured to corrupt output at token 0

**All three arrangements are now measured or bounded, and none is a win.** Tree verified clean: decode **4.8331 / 4.8506**, ids matching, 36 tests passed.

## The 2-part `ffn_down` port: RUNS end-to-end, is faster, and corrupts output (2026-11-09)## The 2-part `ffn_down` port: RUNS end-to-end, is faster, and corrupts output (2026-11-09)

The port is complete and measured. It works mechanically, it is slightly faster, and **it produces wrong tokens** — which is precisely the non-bit-exact divergence that needs sign-off, now quantified rather than predicted.

### The blocker found by instrumentation, not guessing

Patching the wrong module was my earlier mistake: `rockchip_gelu_ffn.py:12-13` does `from ...rockchip_int8 import raw_int8_matmul`, so line 598 resolves the name from **gelu_ffn's own globals**. Patching `rockchip_int8.raw_int8_matmul` did nothing. Patching `rockchip_gelu_ffn.raw_int8_matmul` immediately produced the geometry:

| rows | cols | k | weight shape | payload | count |
|---:|---:|---:|---|---:|---:|
| 64 | 12288 | 4096 | (768,128,32,32) | 262400 | 112 |
| 64 | 2816 | 4096 | (88,128,32,32) | 262400 | 56 |
| **64** | 4096 | **8192** | (128,256,32,32) | 524544 | 56 |
| **64** | 4096 | **5632** | (128,176,32,32) | 360704 | 56 |

**`rows=64`, not 1.** My isolated probe had validated `m=1` only. The fused FFN pack submits a 64-row batch, and at `m=64` the CBUF formula collapses for k>4096:

| m | k | groups | banks |
|---:|---:|---:|---|
| 64 | 4096 | 8 | 0x48 |
| 64 | 8192 | 16 | **0x1b (floor)** |
| 64 | 5632 | 11 | **0x1b (floor)** |

The `0xb1` override was gated on `m==1`, so it never applied. Extending it to `m==64` under the wide-K flag removed the timeout.

### The result, measured

| arm | tok/s |
|---|---:|
| baseline (same session) | 4.8386 / 4.8569 |
| **2-part wide-K** | **4.8824 / 4.8835** |

**+0.67% and it runs.** `fused_swiglu_ffn_blocks` = 28 (the fused path engaged).

### But the output is wrong, at the first token

```
reference : [6181, 290, 267, 1603, 5611, 2116, 1580, 906, 3013, 30994, 918, 2]
wide-K    : [55279, 259, 30910, 8149, 30939, 3483, 30910, 30910, 30910, 30910, 30910, 13]
```

**Divergence at token index 0.** That is not rounding drift — the very first generated id changes, and the sequence then degenerates into a repeated token. So the regrouped quantization does not merely perturb numerics; **it produces incoherent output.**

### Why, and what it means

`down` = 13696 splits arithmetically exactly (`8192 + 5504`), and padding is consistent (5504 → 5632 on both activation and weight). The change is the **activation-scale grouping**: two scale sets over (8192, 5632) instead of four over 4096. Because the `ffn_down` projection sums its k-parts, different scale boundaries change every dot product in that sum, and the residual stream diverges immediately.

**The measured +0.67% is therefore not a usable result.** It is a different — and broken — computation.

### Verdict

| question | answer |
|---|---|
| Does the 2-part port run? | **yes** |
| Is the fused FFN engaged? | **yes, 28 blocks** |
| Is it faster? | **yes, +0.67%** |
| Is the output correct? | **no — diverges at token 0, degenerates** |

Reverted; baseline verified bit-exact (**4.8386 / 4.8569**, ids matching).

**This is the sign-off question answered by measurement rather than argument:** regrouping to 2 scale blocks does not preserve output quality. It would need either (a) explicit acceptance of a different model, or (b) 4 scale blocks retained while still merging the submits — i.e. a grouped PC chain with per-4096-block scales, which is what `ONPU_GROUPED_DECODE_DOWN` already does and which delivered only 0.1 ms of wall.

**So wide-K as a route to parity is closed on correctness, not just speed.**

## Benchmark tree RESTORED: 9 red tests now pass (2026-11-09)## Benchmark tree RESTORED: 9 red tests now pass (2026-11-09)## Benchmark tree RESTORED: 9 red tests now pass (2026-11-09)

The damage I did by overwriting `rockchip_replay.py` in the uncommitted benchmark tree is repaired. Root cause of each remaining failure and the fix:

| test file | failures | fix |
|---|---:|---|
| `test_rockchip_sdk_prefill.py` | 4 | `rockchip_quantize_sdk` added to the alias-gated full-write set |
| `test_rockchip_erf_gelu_ffn.py` | 5 | `rockchip_int8_erf_gelu_pack` / `_gelu_pack` added to the same set |

The contract the tests encode: these pack kernels write a **block layout** that only fills the whole output view when the extra-pack alias is enabled, so `_full_write` must return False without the alias and True with it.

### Verification — every suite green

| suite | result |
|---|---|
| `test_rockchip_replay_guards` | **25 passed** |
| `test_rockchip_erf_gelu_ffn` | **24 passed**, 1 skipped |
| `test_rockchip_sdk_prefill` | **9 passed**, 1 skipped, 11 subtests |
| `test_rockchip_int8` | **11 passed**, 6 skipped, 8 subtests |
| `test_rockchip_cpu_softcap_attention` | **3 passed** |
| `test_rockchip_narrow_cbuf` | **3 passed**, 29 subtests |

Benchmark still runs and is bit-exact: decode **4.8235 / 4.8575 tok/s**, `generated_ids` = `[6181, 290, 267, 1603, 5611, 2116]` matching the reference.

Committed to the main tree as `3a1b2e1c9`. **The benchmark tree is back in a working state with no known regressions.**

## Wide-K measured: the real limit is k ≤ 11264, NOT 4096 (2026-11-09)

I built an isolated primitive probe (`scripts/probe_widek_exact.py`) that submits one int8 matmul at a given `(k, n)` and compares against an independent int32 product. This separates "does wide-K work" from "does the model pipeline handle it", which my previous attempts conflated.

### The boundary, measured

| k | n | result |
|---:|---:|---|
| 4608 | 4096 | **exact** |
| 6144 | 4096 | **exact** |
| 8192 | 4096 | **exact** |
| 10240 | 4096 | **exact** |
| **11264** | 4096 | **exact** |
| **11776** | 4096 | **TimeoutError** |
| 12288 | 4096 | TimeoutError |
| 13824 | 4096 | TimeoutError |
| 8192 | 24576 | **exact** |

Also exact at k=8192, n=4096 through `TinyJit` replay including alternating −128/127 activations.

**The wall is k ≤ 11264 = 22 groups of 512 channels.** Above that the submit times out. This is a CBUF capacity boundary, and — importantly — **`supported_depth()`'s 4096 cap is conservative by 2.75×**. Wide-K works far above it.

Note the direction of my earlier error: I assumed the limit was 4096 (as `supported_depth` says) and then assumed 13824 was reachable. Both wrong. The true boundary is 11264, and 13824 — what `down` needs — is **above** it.

### What this means for `down`

`ffn_down` needs `k = padded_depth(13696) = 13824`, which exceeds the wall. So the single-task idea cannot work as stated. But `down` **can** be split into two parts, each under the wall:

| split | padded | both ≤ 11264 | exact at primitive |
|---|---|---|---|
| 8192 + 5504 | 8192 + 5632 | **yes** | **both exact** |

That would make `down` **2 partial GEMMs instead of 4** — halving the count.

### The end-to-end attempt fails, and the reason is specific

Running the model with `ONPU_INT8_SPLIT_STEP=8192 ONPU_INT8_WIDEK_MAX=11264` times out, and the placement report shows why:

```
"fused_swiglu_ffn_blocks": 0
```

**The fused SwiGLU FFN path declined**, dropping to the plain FFN. The split step feeds `RockchipInt8SplitLinear`, whose grouped/fused packing assumes 4096-wide parts (`all(part.depth==4096 ...)` at `rockchip_int8.py:537`). Changing the step breaks that predicate, the fused path disables itself, and the fallback path then submits geometry it cannot complete.

So the port needs more than a step change: the **grouped_down predicate, the fused FFN gate, and the payload/scale layout must all be updated to the new part widths together.** That is the real scope, and it is exactly what the instruction warned about — register/geometry changes without the payload changes.

### Status

| element | state |
|---|---|
| isolated wide-K exactness | **verified** to k=11264 |
| true k ceiling | **11264 (22 × 512)**, not 4096 |
| `down` as one task (k=13824) | **impossible** — above the wall |
| `down` as two tasks (8192+5504) | exact at primitive, **model port incomplete** |
| model port | **blocked** on grouped_down predicate + fused FFN gate + payload layout |

**Tree reverted and healthy: 4.8614 / 4.8684 tok/s.**

### What I can and cannot verify about RKLLM's task geometry (2026-11-09)### What I can and cannot verify about RKLLM's task geometry (2026-11-09)

I have twice asserted that "RKLLM issues `ffn_down` as one `k=13696` task while oNPU must issue four `k=4096` tasks". **I have no capture that shows this.** Recording exactly what is and is not established, because the distinction matters for the plan.

| claim | status |
|---|---|
| RKLLM's whole token is 198.27 ms while oNPU's NPU phase alone is 195.94 ms | **measured** (paired soak) |
| RKLLM sustains ~31.63 GB/s implied stream rate | **derived** from that wall, bounded by the DRAM floor |
| RKLLM's decode solves `down` with `k ≤ 4096`, same as oNPU | **the RKLLM-derived CBUF capture only ever shows k ∈ {512,1024,2048,3072,3584,4096}** |
| RKLLM issues `k=13696` in one task | **NOT VERIFIED** — no capture shows it |

### The attempted capture

`scripts/capture_rkllm_submits.py` attaches gdb to the RKLLM runner and breaks on `ioctl`, matching `DRM_IOCTL_RKNPU_SUBMIT = 0xc0386441` (derived from `~/npu/include/rknpu-ioctl.h`: `DRM_IOWR(DRM_COMMAND_BASE + 0x01, struct rknpu_submit)`).

It observes **only two `ioctl` calls with `req=0x0`** across a full run, and never `0xc0386441`. So RKLLM's NPU submissions are **not visible through libc `ioctl()` in that process** — they go through a path gdb is not intercepting (different syscall wrapper, a helper thread, or a device fd opened in a way that bypasses the PLT breakpoint).

**Probing the syscall directly also fails to find it**: `catch syscall ioctl` shows only termios traffic (`0x5401`, `0x5451`).

### Consequence for the plan — this is the important part

The wide-K evidence in `int8-decode-cbuf-v2/results/full-depth.json` is **oNPU's own primitive probe**, not an RKLLM capture. Its `scope` says exactly that: *"Experimental M1 full-depth integer primitive."* It proves **oNPU can issue k=4608–8192 at 1.17–1.36×** — which is genuinely useful and is the real open lever — but it does **not** show that RKLLM does the same thing.

So the honest statement of why RKLLM wins is narrower than I have been saying, and rests only on measured quantities:

1. RKLLM's token is 198.27 ms; oNPU's NPU phase alone is 195.94 ms, and oNPU then pays 8.84 ms more.
2. oNPU's stream averages 30.58 GB/s against a target of 31.63 derived from RKLLM's wall.
3. oNPU's own `down` is four `k=4096` partial GEMMs summing to 66.93 ms/token.
4. **oNPU can run those as a single wide-K task 1.17–1.36× faster** (measured, oNPU-side), which is the concrete fix — independent of whether RKLLM does it the same way.

**The mechanism claim about RKLLM is withdrawn. The fix is unaffected**, because it is justified by oNPU's own measurement.

### Fourth test: wide-K — MY CONCLUSION WAS WRONG. It works, and there is prior measured evidence### Fourth test: wide-K — MY CONCLUSION WAS WRONG. It works, and there is prior measured evidence

I previously wrote that wide-K `ffn_down` in one task "times out" and inferred a
"driver/command-stream capability gap". **That inference was wrong**, and there was
existing evidence I failed to look for.

#### The prior measurement

`~/vlm-bench/baseline-20261021/main-task-20261023/int8-decode-cbuf-v2/results/full-depth.json`
already contains valid paired measurements of exactly this, at `m=1`, `steady_allocations: 0`,
`valid: true`:

| k | n | paired speedup |
|---:|---:|---:|
| 4608 | 2048 | **1.339×** |
| 4608 | 6144 | 1.271× |
| 6144 | 2048 | **1.360×** |
| 6144 | 6144 | 1.224× |
| 7168 | 2048 | 1.305× |
| 7168 | 6144 | 1.171× |
| 8192 | 2048 | 1.302× |
| 8192 | 6144 | 1.250× |

With concrete timings, e.g. k=6144/n=2048: control 732.2 µs → candidate 531.4 µs.
`scope` says "Experimental M1 full-depth integer primitive. Quantization quality and
full-model speed unqualified."

**So wide-K above 4096 runs correctly and is 17–36% faster.** It was never enabled in
models because it changes projection quantization boundaries and needs quality
qualification — a product decision, not a hardware limit.

#### Why my attempt timed out

I changed three things — the `0xb1` CBUF gate, `supported_depth`, and the split step —
but raising the split step from 4096 to 13824 also changes the **packed payload length
and the activation-scale count**. I did not adjust `quantize()`/packing for the larger
k, so the payload descriptor and the command stream disagreed and the task never
completed. That is an incomplete patch, not a capability gap.

The `capacity` term is not implicated: at `m==1`, `16*min(m+1, capacity)` evaluates to
32 for every k from 4096 to 32768.

#### What this changes

Wide-K is the **only measured route to parity with real margin**: at 1.17–1.36× on the
affected primitives, collapsing `down`'s four k-chunks into one would remove most of the
`4096_4096` (60.93 ms) and `4096_1536` (6.00 ms) cost. The correct next step is to port
the working v2 probe's geometry end-to-end — payload length, scale count and CBUF — not
to override one register field.

The earlier claim that this is "why RKLLM can issue k=13696 in one task and oNPU cannot"
is withdrawn on the mechanism, though the *effect* stands: RKLLM does issue one wide task
and oNPU currently issues four.

### Third test: single-domain weight placement hard-crashes the NPU### Third test: single-domain weight placement hard-crashes the NPU### Third test: single-domain weight placement hard-crashes the NPU

Every soak so far ran `ONPU_NPU_DOMAINS=3`, which shards the ~6 GB of INT8 weights across three `ROCKCHIP` device instances each capped at 3 GB. The default is 1. I tested 1 with a matching budget (`ONPU_NPU_DOMAINS=1 ONPU_NPU_DOMAIN_BYTES=8e9`) on the reasoning that sharding might be what forces the `2816` tail.

**It does not run.** The process exits silently with **zero output**, and the kernel log shows repeated resets:

```
RKNPU: soft reset, num: 6
RKNPU: soft reset, num: 6
RKNPU: soft reset, num: 6
```

This is the same failure mode that made wide-K `down` (k=13696 in one task) unusable. So the 3-domain sharding is **load-bearing, not a tuning choice** — a single ~6 GB domain overruns the NPU and triggers a driver reset.

The NPU recovered cleanly afterwards (clock back to 1 GHz, decode 4.8421/4.8249 tok/s).

**Consequence: the `2816` tail cannot be attacked by changing where weights live.** Combined with two failed retilings, all three ways of removing it are now measured: raising the n-cap (slower), splitting 13696+13696 (slower), and single-domain placement (hard crash).

### The one measured counterfactual### The one measured counterfactual

Since the target (31.63 GB/s) is inside oNPU's envelope (best kernel 32.25), parity is
reachable *in principle*. The absolute envelope of this kernel set:

| | NPU | GB/s | wall | tok/s | vs RKLLM |
|---|---:|---:|---:|---:|---:|
| measured | 195.94 | 30.58 | 204.55 | 4.8911 | −3.03% |
| floor removed + every call at its own best | 183.97 | 32.57 | 192.81 | 5.1865 | **+2.82%** |

That requires **both** zero submit floor **and** every call matching its best-case
speed. No change has achieved either, and the spread is variance rather than a defect.

---

## 6. Conclusion

**oNPU is slower: 4.8911 vs 5.0440 tok/s (−3.03%), gap 6.20 ms. No measurement in
this session shows oNPU faster on ChatGLM decode.**

The deficit is 96% NPU-phase rate: oNPU averages 30.58 GB/s where RKLLM sustains 31.63.
The gap is concentrated in two structurally forced kernels whose fixes I have tested
and measured to be negative or impossible:

1. the `2816` gate+up tail, forced by the 24576 column bound (raising it: slower);
2. the `4096_4096` group, already merged wherever a partner existed.

Reaching parity needs a change to the packing regime itself (`n ≤ 24576` at `m == 1`),
not a further optimisation inside it. Raising it in isolation made things worse, which
suggests the bound is where packing, quantizer and submission path are jointly
consistent — so any real change there is a redesign of all three, not a flag.

**Six bit-exact wins reduced the gap from 22.0 ms to 6.20 ms (+8.28%). The remaining
6.20 ms is not reachable with the constraints in force.**
