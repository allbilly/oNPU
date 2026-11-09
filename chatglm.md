# ChatGLM3-6B: observations, hypotheses, and test ledger

## November 10 update — decode now WINS (supersedes the "9–10% slower" rows)

oNPU decode now **beats local RKLLM bit-exactly**: soak-v18 (55 °C cold start,
n=3 pairs, 5 trials, 64 output tokens, every arm at 55 °C, gate checker PASS)
oNPU **5.1212 tok/s / 195.3 ms** vs RKLLM **5.0630 / 197.5 ms**, paired median
ratio **1.0115 (+1.15%)**, all three pairs ahead, sd 0.0010; soak-v17 +1.72%.
All 64 `generated_ids` identical on every trial. Full path 4.7711 → 5.1212
tok/s (+7.3%).

The decisive lever changed the diagnosis: the remaining gap was **not only host
work**. The rknpu driver detaches/re-attaches the IOMMU domain on every blocking
submit whose domain differs from the previous one; the two-pass weight prepare
made a layer's four submits alternate domains (`[0,1,0,0,1,1]` = 111 switches/
token). Block-major placement (`ONPU_BLOCK_DOMAIN_ORDER=1`) → 4 switches/token,
NPU phase 192.37 → 189.94 ms. Submit merging (171 → 113 ioctls; fixed cost is
per ioctl), the prepared INT8 QKV kernel (with the lazy-bias realise fix), the
fused FFN/down chain and fast replay validation complete the stack. See
[progress.md](progress.md) §0.3–0.4f and
[analysis/session3/GIT-COMMITS.md](analysis/session3/GIT-COMMITS.md).

> **[Superseded 2026-11-10: ChatGLM3-6B decode now wins — see the top of this file.]**

## November 7 continuation update

The serialized ChatGLM comparison is complete. Local RKLLM A/B each completed ten greedy requests at 128 input / 64 requested output / context 512, with 63 decode steps per request: decode medians **4.981 / 5.042 tok/s**, TTFT **1373.5 / 1367.6 ms**. The oNPU control completed ten requests at **4.5325 tok/s / 1259.4 ms TTFT**. It remains 9.0–10.1% slower on decode and faster on prefill. All arms report CPU4/6=2.256 GHz, NPU=1 GHz, and DDR=2112 MHz. The two RKLLM process medians differ by 1.2%, which narrows the earlier process-drift concern. oNPU per-request temperatures were not recorded, so full thermal equivalence is not established. RKLLM reports contain no generated token IDs, so do not claim cross-engine ID equality. See [corrected cohort receipt](docs/benchmark-rkllm-target-chatglm-priority-20261107.json).

The H13 full-model arm failed before inference twice: first on missing `rockchip_swiglu_ksplit.py`; after dependency repair, during DRM NPU memory allocation with `OSError: [Errno 14] Bad address`. It has **no timing and no full-model correctness result**. The latest CPU-only run in `/tmp/opencode/tg-ffn-tail` passed **24 tests, skipped 7, and passed 8 subtests**. An earlier receipt reports 22 passed; the test-file hashes differ between those worktrees, so these are separate source epochs, not contradictory results to collapse. The first CPU retry's two assertion failures remain preserved and unexplained.

MiniCPM's pinned HF opt-0 conversion failed with exit 137 after the host-global OOM killer terminated QEMU; receipt is incomplete and no artifact/provenance exists. That conversion is no longer active. Do not retry with the same setup or overlap a future conversion with hardware timing.

The bounded RKLLM dump did include selected CPU ISA disassembly and selected-entry GPR/control plus SIMD register snapshots. The NPU dump contains ordered task command words and GEM mappings only—not NPU ISA or live MMIO. The 103/108 word match is one decode shape and is not an end-to-end parity recipe. Historical tables below retain older point-in-time statuses; this continuation supersedes their “running” and “pending” statements.

Updated 2026-11-07 from the current `benchmark.md`, `plan.md`, capture manifests, queued-run scripts, and the completed ChatGLM priority-run receipts. This is the ChatGLM-specific evidence ledger; it does not replace the dated raw reports or claim model-quality qualification.

## Workload contract and current result

All target comparisons use ChatGLM3-6B, W8A8, 128 input tokens, 64 requested output tokens, and context 512. The published RKLLM table is a maximum-clock reference. Keep published-reference, matched local RKLLM, backend experiments, and API results separate; do not mix stock-clock or changed-source runs into the clean max-clock row.

## Current decode comparison and decomposition — November 7, 2026

The latest unprofiled, 10-request comparison is clock-matched. It is the valid cross-engine latency comparison; the instrumented oNPU profile below is diagnostic and must not be compared as if it were RKLLM's unprofiled latency.

| Measure | oNPU | Local RKLLM greedy A | Local RKLLM greedy B | Interpretation |
|---|---:|---:|---:|---|
| Full-request decode | **4.5325 tok/s** (220.63 ms/token) | **4.981 tok/s** (200.76 ms/token) | **5.042 tok/s** (198.33 ms/token) | oNPU is 9.0% / 10.1% slower. Ten measured requests per arm; same W8A8 128/64/context-512 contract. |
| Reported clocks | CPU4/6 2.256 GHz; NPU 1 GHz; DDR 2.112 GHz | CPU4/6 2.256 GHz; NPU 1 GHz; DDR 2.112 GHz | CPU4/6 2.256 GHz; NPU 1 GHz; DDR 2.112 GHz | Frequencies match in the receipts; oNPU per-request temperatures are missing, so thermal equivalence is not proven. |
| Instrumented profile total | **265.450 ms/token** | Not captured | Not captured | oNPU diagnostic only; not a throughput result or a matched profile. |

#### RKLLM logical-GEMM dump (v2, both phases)

The same 23,818-record measured request was regrouped from **per-core ioctl records** into **logical GEMMs**, by merging records whose `[entry_ns, return_ns]` intervals overlap. One logical GEMM is dispatched as 1–3 per-core ioctls, so the record count overstates the GEMM count by ~3×. `task_number` is still a submit-batch shape, not an operator identity.

| Phase | Span | Logical GEMMs | Records | Group-span sum | NPU-busy union | Non-NPU gap |
|---|---:|---:|---:|---:|---:|---:|
| Prefill (128 tokens, 1 request) | 1546.374 ms | 1,123 | 2,461 | 1026.681 ms | 1059.783 ms | **486.591 ms (31.5%)** |
| Decode (63 tokens) | 231.869 ms/token | **113.0 /token** | 339 /token | **190.851 ms/token** | **201.993 ms/token** | 29.875 ms/token |

Decode splits into a stable four-submission motif per layer, repeated 28 times, plus one head submission per token:

| Slot | `task_number` | Logical groups/token | Median group span | Sum ms/token | Implied shape | Implied GB/s |
|---:|---:|---:|---:|---:|---|---:|
| 0 | 3 | 28.0 | 0.6358 ms | 17.69 | qkv_proj (4608×4096 = 18.874 MB) | 29.87 |
| 1 | 3 | 28.0 | 0.5743 ms | 15.94 | o_proj (4096×4096 = 16.777 MB) | 29.47 |
| 2 | 6 | 28.0 | 3.5259 ms | 98.93 | gate+up (2×13696×4096 = 112.198 MB) | 31.76 |
| 3 | 6 | 28.0 | 1.7800 ms | 49.98 | down (4096×13696 = 56.099 MB) | 31.43 |
| — | 9 | 1.0 | 8.2855 ms | 8.31 | lm_head (65024×4096 = 266.338 MB) | 32.05 |
| **Total** | — | **113.0** | — | **190.851** | **5.9769 GB/token** | **31.32** |

**Shape attribution caveat:** the four slots imply 29.5–31.8 GB/s, consistent with one streaming rate, and the byte ratios match the observed span ratios (slot0/slot1 bytes 1.125 vs spans 1.107). This is byte/time consistency, **not** a driver-reported operator identity. The prefill phase does not use this motif: it issues 1,014 `task_number=6` groups at 0.078 ms median plus 54 `task_number=12` and 54 `task_number=24` groups at ~7.4–7.6 ms, i.e. a different tiling for m=128.

**Instrumentation cost:** the ioctl wrapper adds **17.40 ms/token** of `(return−entry) − hw_elapse_time` overhead (339 records × 0.0513 ms), which is ~54% of this run's 31–34 ms/token inflation over the clean cohort. A 1-in-4 record sampling would cut that to ~4.35 ms/token (2.2% of clean wall). Raw reductions: `/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs/chatglm-instrumented-20261107-v2/profile-dump-v2.json` (regenerate with `/tmp/opencode/rkllm-profile-dump/dump_profile_v2.py`).

**CPU sample split (same run, 997 Hz, decode window 14.608 s = 10,515 samples):** 167.41 sampled core-ms/token total, of which **118.21 core-ms/token (70.6%) is OpenMP barrier spin** (`libgomp` `omp_get_num_procs+0x6dc/0x6e8`), 35.30 is `librkllmrt`, 9.57 is libc. The spin is a waiter burning a core, not arithmetic, and must not be read as compute.

#### Decode cost ledger and where the remaining time is

**Headline: decode decomposition, saving budget, and tps forecast.** Everything below is trace-measured except where marked. oNPU figures come from `runs/onpu-submit-trace-20261107-v3/` (14,301 decode submits, `hw_elapse_time`); RKLLM figures from the same tracer on its own run.

| | oNPU | RKLLM A | Δ |
|---|---:|---:|---:|
| **NPU hardware time** | **200.864** | **190.851** | **+10.013** |
| driver span (`return − entry`) | 207.547 | 200.321 | +7.225 |
| driver − hardware | **6.683** | 9.471 | **−2.788 (oNPU submits are cheaper)** |
| **host (wall − NPU)** | **19.766** | **7.479** | **+12.287** |
| **clean wall** | **220.630** | **198.330** | **+22.300** |
| decode tok/s | 4.5325 | 5.0421 | |
| submits / groups per token | 227 | 113 | |

Attribution: **NPU +10.013 (44.9%), host +12.287 (55.1%)**, closing with zero residual.

**Submit model — both engines are fully blocking.** RKLLM's own trace gives `ioctl/driver = 1.017` (ioctl span 1.7613 ms vs driver span 1.7237 ms per group), i.e. userspace waits for the driver, which waits for the NPU. `CONFIG_ROCKCHIP_RKNPU_FENCE` is not set, so `RKNPU_JOB_FENCE_OUT` returns `-EINVAL`; there is no fence fd and no job-query ioctl, and `RKNPU_JOB_NONBLOCK` does not finalise `task_counter`. **Async submission is therefore unavailable to both engines on this kernel, not a missing oNPU optimisation.** The only remaining route to overlap is to chain more work into one submit.

**The host gap is a consequence of the rate gap, not an independent cause.** RKLLM's driver-minus-hardware spread (9.471 ms) is *larger* than oNPU's (6.683), and its per-dispatch turnaround is 0.264 ms against oNPU's 0.124 ms — oNPU is twice as responsive per submit. Both engines also use plain **blocking** submits (`ioctl/driver` ratio 1.017 for RKLLM; `CONFIG_ROCKCHIP_RKNPU_FENCE` is not set, so there is no async completion primitive on either side). What differs is the size of the NPU slice: RKLLM finishes the same 5.99 GB in 190.851 ms instead of 200.864, so less CPU work falls outside the busy window. Removing the host gap entirely still loses: `200.864 ms = 4.9785 tok/s` against RKLLM A's 5.0421.

Per launch shape (measured medians over 63 tokens):

| Shape | sub/tok | MB/call | med ms | ms/tok | GB/s |
|---|---:|---:|---:|---:|---:|
| `24576×4096` gate+up + head | 30 | 100.663 | 3.3034 | **99.101** | 30.47 |
| `4096×4096` o_proj + down K-tiles | 112 | 16.777 | 0.5568 | **62.360** | 30.13 |
| `4608×4096` qkv | 28 | 18.874 | 0.6297 | 17.632 | 29.97 |
| **`2816×4096` gate+up tail** | 28 | 11.534 | 0.4486 | **12.560** | **25.71** |
| `4096×1536` down tail | 28 | 6.291 | 0.2173 | 6.084 | 28.95 |
| `15872×4096` head | 1 | 65.012 | 2.1321 | 2.132 | 30.49 |
| **Total** | **227** | | | **200.864** | **29.83** |

Saving budget. Only levers that can actually be enabled are counted; the `2816` tail is the one shape measurably below the streaming knee.

| Lever | ms | Basis |
|---|---:|---|
| **per-phase retile (prefill 24576 / decode 13696)** | **−1.173** | measured rate curve; packing bit-exact; prefill submits stay 479 |
| down-projection retile | −2.000 | modelled |
| copy elimination | −1.827 | measured hard ceiling (0.83% of wall) |
| CPU serial phase | **0.000** | **blocked** — `largest/127` per-row activation scale forbids per-head quantization |
| **Total obtainable** | **−5.000** | |

Decode tps forecast. Only measured levers are counted; projected gains are marked as such and the two that have now been measured are null.

Every lever below was projected to help. Each has now been measured; none has exceeded the noise floor. The earlier numbers from unpinned cohorts are void (see the clock section) and are not carried forward.

| Lever | Projected | Measured | Verdict |
|---|---:|---:|---|
| per-phase retile (decode 13696) | −1.173 ms | null | **null** |
| grouped decode down (227→171 submits) | part of −2.000 | 4.5229 → **4.4534 = −1.54%** (25% fewer submits) | **NEGATIVE** |
| `ONPU_ZERO_PAD_VIEWS` | — | null | **null** |
| `ONPU_REPLAY_BORROW_OUTPUTS` | −1.827 ms ceiling | below the ±1% floor | **indeterminate** |
| CPU-phase reduction (`ONPU_CPU_DECODE_POOL`) | −10.704 ms | −0.4% | **null** |

**The dispatch hypothesis is refuted, at the pinned clock, and the lever is negative.** `E-downgrp` cut decode submissions **14301 → 10773 (−24.7%)** against a bucket-matched control and decode went **4.5229 → 4.4534 tok/s (−1.54%)** — *slower*. Both arms are compared in the same 800 MHz bucket, n=8 and n=9. So grouping does not just fail to help; it costs throughput, presumably because a 3x-longer fused job delays the next dependency and gives less opportunity to overlap the CPU phase. **Do not re-run this lever.**

The earlier reasoning for why it could not have worked: Grouping the three down K-tiles cut decode submissions **14301 → 10773 (−24.7%)**, i.e. 227 → 171 per token, and throughput moved by well under 1%. That run was taken in an unpinned cohort so it is not quoted as a number, but the mechanism it exposes is sound and is confirmed by the standalone ABBA (0.9994×):

```
56 submits/token removed × 0.124 ms measured per-dispatch turnaround = 6.94 ms expected
```

is not realised because a blocking submit does not cost its full turnaround when the NPU already has work queued — the userspace side overlaps NPU execution, exposing only a fraction. So the host gap is **not** dispatch-bound, and the lever is closed as a source of >1%.

Forecast, using only what is measured:

| Configuration | ms/token | tok/s | basis |
|---|---:|---:|---|
| baseline (clean, matched clock) | 220.630 | 4.5325 | measured, 10 requests, separate window |
| **current best of any arm** | ~220.6 | **~4.53** | no arm has beaten the control outside noise |
| + copy elimination if it is real | 218.953 | 4.5672 | ceiling of the only indeterminate lever |
| **RKLLM B** | 200.760 | 4.9811 | measured |
| **RKLLM A** | 198.330 | 5.0421 | measured |

Current forecast: **≈220.6–219.0 ms (4.53–4.57 tok/s)**. Every gap-closing lever that was projected has either been measured null or sits below the ±1% noise floor.

**The DRAM ceiling is bounded, not measured — and one failed probe nearly inverted the conclusion.** Six attempts to measure achievable DRAM bandwidth directly all produced physically impossible results:

| attempt | reported | why wrong |
|---|---|---|
| strided walk (`i += 8`) | 20.3 GB/s, falling with threads | read only 1/8 of bytes; latency-bound |
| unrolled by 8 | 261.8 GB/s (775% of theoretical) | indexed ~8x the buffer |
| stride-1 contiguous | 1897.6 GB/s (5616%) | compiler eliminated the loop |
| + `volatile` | 23.6 GB/s | below RKLLM's measured 31.32 — impossible |
| `memcpy` throughput | inf | result unused, dead-code eliminated |
| `dd iflag=direct` | 0.07 GB/s | measured eMMC, not DRAM |

The **first** of those would have "proven" that oNPU was already at the practical ceiling and that only fewer bytes could ever help. That is false: RKLLM demonstrably streams 31.32 GB/s on the same bytes. A probe reporting less than a rate the hardware achieves is wrong, not evidence — and no probe was accepted until it passed that check.

So the ceiling stands as a **bound**, never as a measurement:

```
>= 31.32 GB/s   RKLLM measured aggregate (demonstrated achievable)
<= 33.79 GB/s   theoretical 64-bit LPDDR @2112MHz
```

The probe is disabled at `scripts/measure_dram_ceiling.py` with its failure record, and the `BW-dram-ceiling` arm was removed from the queue so it cannot run.

**How much is actually left: ~4.8%, and it is real but unreached.** Bounding the achievable streaming rate from both sides:

- **Lower bound 31.32 GB/s** — RKLLM's measured aggregate. It streams the same bytes, so this rate is demonstrably achievable on this board.
- **Upper bound 33.79 GB/s** — the theoretical 64-bit LPDDR ceiling at 2112 MHz.

oNPU achieves **29.83 GB/s**. Its single best tile — `24576x4096`, 100.663 MB in one contiguous stream, 100% weight reads — measured **3.3034 ms = 30.47 GB/s**, still 3.32 GB/s below theoretical. Even a pure 100 MB sequential read does not reach the theoretical figure, which suggests 33.79 overstates what the bus delivers to this SoC.

So the gap that *could* be closed without changing bytes is **29.83 → 31.32 = +4.8% rate**, worth roughly `5.9916 GB x (1/29.83 − 1/31.32) = 9.6 ms/token`. That would take 220.63 ms to ~211 ms = 4.74 tok/s — still short of RKLLM's 198.33, because the host cost remains.

Critically, **every lever tested to reach that 4.8% returned null or negative**:

| attempt | result |
|---|---|
| narrow decode width (13696, removes the 2816 tail) | null |
| grouped down (one k=13696 task instead of 4x4096) | **−1.54% (worse)** |
| CBUF `0xb1` matching RKLLM's banks | already applied unconditionally |
| copy elimination | below the ±1% floor |

So the remaining headroom is real but has no identified software handle: it is not tiling, not submission count, not CBUF banks, not padding. Concluding it is "physically irreducible" would be wrong — RKLLM reaches 31.32 — but equally, four independent attempts to capture it failed.

**Per-token weight traffic, by projection** (28 layers; `lm_head` once):

| projection | bytes/layer | MB/token | share | ms at 29.83 GB/s |
|---|---:|---:|---:|---:|
| gate+up | 112197632 | 3141.5 | **52.4%** | 105.315 |
| down | 56098816 | 1570.8 | 26.2% | 52.657 |
| qkv | 18874368 | 528.5 | 8.8% | 17.716 |
| o_proj | 16777216 | 469.8 | 7.8% | 15.748 |
| lm_head | — | 266.3 | 4.4% | 8.929 |
| **weights** | | **5976.9** | | |
| padding | | 14.7 | 0.2% | |
| **total** | | **5991.6** | | |

`lm_head` is **not** tied to the embedding table — ChatGLM3-6B has `tie_word_embeddings: false`, so the 65024x4096 head is streamed separately and costs 8.929 ms/token. It cannot be skipped without changing the argmax (a basis change).

That completes the byte accounting: **52.4% of per-token traffic is gate+up alone**, and it is one contiguous matrix already packed at the best observed width. There is no remaining redundancy to remove — the 14.7 MB of padding is 0.2% of traffic (0.482 ms), and its removal was shown net-negative because narrower tiles lose more rate than the bytes save.

**The binding constraint is the DRAM bus, and both engines are already at it.** RK3588 has a 64-bit LPDDR interface; at the DMC boost rate of 2112 MHz the memcpy-free ceiling is `2112e6 x 8 bytes x 2 (DDR) = 33.79 GB/s`.

| engine | bytes streamed | measured rate | share of 33.79 GB/s ceiling |
|---|---:|---:|---:|
| oNPU | 5.9916 GB | 29.83 GB/s | **88.3%** |
| RKLLM | 5.9769 GB | 31.32 GB/s | **92.7%** |
| oNPU best single tile | — | 30.49 GB/s | 90.2% |

A weight-streaming kernel cannot exceed the memory bus, and both engines are within 10% of it. **The rate gap is therefore not a tuning problem** — there is no unused bandwidth to recover. This is why every tile/tiling/dispatch lever measured null: they were all attempts to improve a quantity that is already 88–93% of a physical limit.

A corollary worth stating: the RKLLM report records `ddr_hz: 528000000`, which is the **idle** value sampled before/after the run. If it were the operating frequency, peak would be 8.45 GB/s and RKLLM's own 31.32 GB/s would be 371% of the bus limit — impossible. Both engines ran boosted; RKLLM's artifact simply does not prove it, because it samples at start/end while oNPU's records every trial.

**What a win would require, arithmetically.** Granting oNPU RKLLM's exact rate *and* RKLLM's exact host cost — both of which are unavailable — parity needs `<= 5.9775 GB` streamed, versus oNPU's `5.9916 GB`. So at best, removing **all** padding (the 14.68 MB, 0.245%) reaches 198.312 ms = **5.0426 tok/s** against RKLLM A's 5.0421 — a 0.01% win that exists only if two unattainable conditions hold simultaneously. With oNPU's actual rate (29.83) and host (19.766), even zero padding gives 220.131 ms = 4.5427 tok/s.

So the remaining gap is not an optimisation to be found; it is the product of (i) a 4.8% streaming-rate deficit against a bus that both engines nearly saturate, and (ii) a host cost that cannot be overlapped. Closing it requires **fewer bytes per token** — quantisation below W8A8, or fewer forward passes — which changes the comparison basis and needs an explicit decision.

**Two hard bounds.** Removing **all** non-NPU time reaches 200.864 ms = **4.9785 tok/s**, still 0.0636 below RKLLM A. And oNPU streams the same 5.9916 GB at **29.83 GB/s** against RKLLM's **31.39**; even if every tile hit oNPU's own best observed rate (30.49), NPU alone is 196.509 ms, and 196.509 + 7.479 host = 203.988 ms (4.90 tok/s). No tiling or host combination reaches parity.

---

**The profile holds all 27 labels, not a top-12 subset.** The source artifact `chatglm-profile-20261105-v1/results/profile.json` actually contains **27 labels**: 9 `ROCKCHIP`, 4 `COPY`, 14 `CPU`. Using all 27 removes the need for any residual:

| Bucket (all 27 labels, `native_runs=123`) | ms/token | Rows |
|---|---:|---:|
| NPU kernels | **204.433** | 9 |
| H2D copies | 0.170 | 2 |
| D2H copies | 1.657 | 2 |
| CPU kernels (at CPU6 ≈408 MHz) | **59.185** | 14 |
| **Total** | **265.446** | **27** |

Real copy cost is **1.827 ms** (D2H 1.657 + H2D 0.170) and the CPU subtotal is **59.185 ms** (10.704 ms at matched clock). A coarser 4-bucket rendering of this profile mixed omitted NPU and CPU kernels into its "copies" and "residual" terms; it is not a decomposition of physical cost and must not be cited.

The profiler divisor is **123 and not 126**: twelve labels whose per-token call count is known independently all divide to exactly 123.00 (`2952/24`, `13776/112`, `27921/227`, `492/4`, …). A 126 divisor would make every one non-integer. The ±2.44% normalization ambiguity raised against this profile therefore does **not** apply.

Scaling the full 14-row CPU total to the matched 2.256 GHz (5.53×) gives **10.704 ms**, not 9.865, and `204.433 + 1.827 + 10.704 = 216.964` against the clean 220.630 — leaving ~3.67 ms, not the 0.135 ms the truncated row set implied. The claim that "the entire 44.820 ms instrumented-to-clean difference is CPU down-clocking" was built on that truncated set and is withdrawn.

At matched clocks the addressable budget is:

| Lever | Recoverable ms/token | Where |
|---|---:|---|
| Keep the CPU phase at 2.256 GHz | 44.685 (already banked in the clean row) | clock discipline only, no code change |
| `4096×4096` tile → best-observed 30.49 GB/s | ~2.5 | 62.360 ms/token, measured at 30.13 |
| `2816×4096` tail tile | ~1.2 | 12.560 ms/token at **25.71** — the worst shape |
| `4096×1536` down-tile | ~0.3 | 6.084 ms/token at 28.95 |
| `4608×4096` qkv tile | ~0.3 | 17.632 ms/token at 29.97 |
| NPU copies | ≤1.827 | measured ceiling; latency-bound at 4.02 µs/call over ~7 MB |
| **NPU tiling subtotal** | **~4.3 (modelled)** | measured aggregate is 29.83 GB/s, not 31 |

**Decision (measured, with a regression):** `--tile-columns 13696` removes the 2816-wide gate+up tail that ran at 25.71 GB/s. The full four-arm ABBA completed and it helps decode while **hurting prefill significantly**.

| Gate | Control (24576) | Candidate (13696) | Result |
|---|---:|---:|---|
| Decode submits/token | 227.0 | **229.0** | **+2/token — exactly the head splitting 3→5 tiles** |
| Decode throughput (pooled) | 4.3382 tok/s | 4.3820 tok/s | +1.011% |
| Decode, per-row paired | — | — | +1.590% median, 9/10 rows positive |
| **Prefill submits/request** | **479** | **537** | **+58** |
| **TTFT** | **1821 ms** | **2341 ms** | **+28.5%** |
| **Prefill throughput** | **70.2 tok/s** | **54.6 tok/s** | **−22.2%** |
| Generated IDs | — | — | bit-identical across all four arms |

Both candidate arms show the prefill regression and neither control does, so it is not noise. **Net effect on a 64-token request: +520 ms TTFT against ~233 ms of decode saving — 287 ms worse.** The clock gate also failed formally (NPU drifted 1 GHz→800 MHz in all four arms; CPU6 ranged 408 kHz–1.6 MHz), so the automated verdict is `INVALID`; the decode direction is nonetheless supported by the structural submit gate and the per-row pairing.

**Why prefill regressed.** Prefill runs at m=128, which caps each core at n ≤ 4096, i.e. 12288 across three cores (`_matmul_parts`, the `(8192 if m==1 else 4096)*cores` term). Packed tiles are `ceil(columns/tile_columns)` and are then re-chunked at 12288 for prefill (`rockchip.py` ~line 211: `for col in range(0,width,24576 if part.shape[0]==1 else 12288)`). Because `13696 > 12288`, **each 13696-wide tile becomes two submits in prefill**:

| Projection | tc=24576 | tc=13696 |
|---|---|---|
| gate+up 27392 | `[24576, 2816]` → 3 | `[13696, 13696]` → **4** |
| head 65024 | 3 tiles → 6 | 5 tiles → **9** |

That is +1 submit/layer plus +3 for the head, matching the measured +58.

**RKLLM's cheaper trick, and why oNPU cannot copy it.** RKLLM's NPU capture shows prefill and decode binding the **same** weight `dma` base (262,168,576) at the **same** offsets, varying only `m` (32 → 1) and CBUF banks (`data_bank` 4 → 1, `weight_bank` 8 → 11) — one packed layout for both phases, because its N=1536 sits under the per-submit cap. oNPU cannot mirror that with a single width: the raw-SwiGLU prefill path pins the width at exactly 24576 (see below), and decode wants a width that removes the 2816 tail. Those requirements are incompatible, so the width must become a per-phase parameter.

The rate curve fitted to the five measured oNPU decode tiles shows the 25.71 GB/s penalty is confined to narrow tiles and saturates by ~1365 columns/core:

| per-core width | 939 | 1365 | 1536 | 2923 | 5291 | 8192 |
|---|---:|---:|---:|---:|---:|---:|
| GB/s | 25.71 | 30.13 | 29.97 | 30.16 | 30.49 | 30.47 |

Scanning widths subject to the 12288 prefill cap (decode ms is modelled from the measured rate curve):

| width | gate+up tiles | narrowest/core | prefill submits | decode ms (model) | verdict |
|---|---|---|---|---:|---:|---|
| 24576 (current) | `[24576, 2816]` | **939** | 479 | 147.03 | slow tail |
| **13696 (decode only)** | `[13696, 13696]` | 1365 | **479** | **145.37** | **valid via per-phase patch** |
| 9312 | `[9312, 9312, 8768]` | 1365 | — | 146.14 | rejected: same gate |
| 11648 | `[11648, 11648, 4096]` | 1365 | — | 145.81 | **rejected: raw-SwiGLU gate fails** |

**No single width works, because the raw-SwiGLU prefill path pins the width.** `rockchip_gelu_ffn.py` gates it on exact shapes:

```
ONPU_WIDE_RAW_SWIGLU enabled iff
  (joint.depth, joint.columns, joint.tile_columns, down.depth, down.columns)
    == (4096, 27392, 24576, 13696, 4096)
  and tuple(p.shape for p in joint.packed) == ((768,128,32,32),(88,128,32,32))
  and tuple(joint.scales) == ((24576,),(2816,))
  ... and `wide and not decoding`   <- prefill only
```

So the raw-SwiGLU path requires **`tile_columns == 24576` and gate+up packed as `[24576, 2816]`**, and it applies to **prefill only**. The matched cohort uses `--fused-swiglu-ffn`, so any other width silently disables it.

| width | prefill | decode |
|---|---|---|
| **24576** | raw-SwiGLU active ✓ | keeps the 25.71 GB/s `2816` tail |
| 13696 | re-chunks → 537 submits ✗ | tail removed ✓ |
| 11648 | **raw-SwiGLU gate fails entirely** ✗ | tail removed |

No single width satisfies both phases. That makes the **per-phase patch the only correct design**, and it is what the per-phase ABBA measured: `prefill_submits=479` (not 537) with `decode_submits=14427`, i.e. prefill retained 24576 behaviour while decode packed at 13696.

**The per-phase patch** (`decode_tile_columns`, CPU-gated: 8 passed / 5 skipped / 8 subtests, mypy and ruff clean; geometry `prefill [24576,2816] → 3 submits`, `decode [13696,13696] → 2 submits`; packing-width bit-exactness verified with `max abs code diff = 0`) costs **3.41 GB** of duplicated weights for one projection set, and is now the recommended decode change rather than the superseded single-width idea.

**Width changes are arithmetically free.** Verified on a deterministic 27392×4096 weight: the per-output-row int8 codes and scales are identical at both widths — `codes identical: True`, `scales identical: True`, `max abs code diff: 0`, `max abs scale diff: 0.0` — because each row's scale is `max|x|/127` over that row's own 4096 input channels, independent of how rows are grouped into tiles.

**The remaining ceiling, on levers that can actually ship.** From the clean 220.630 baseline, the enableable levers are the per-phase retile (~1.2), the down-path retile (~2.0) and copy elimination (1.827) — **~5.0 ms total**, giving **~215.6 ms / ~4.64 tok/s**, still ~17.3 ms behind RKLLM A. The CPU phase (10.704) is not currently enableable: no overlap primitive exists and every reduction tried returned ~0. oNPU's own best per-shape rate puts its NPU floor near 195 ms against RKLLM's 190.851 ms hardware time, so roughly 4–6 ms is tile efficiency at the weight-streaming boundary and cannot be scheduled away.

**The host path is already near its floor, which bounds the whole hypothesis.** Of the 207.547 ms of blocking driver time per token, **96.8% (200.864 ms) is real NPU execution**; the driver-minus-hardware spread is only **6.683 ms**, and oNPU is *cheaper* there than RKLLM (**9.471 ms**). Across the whole decode wall, NPU execution is **91.0%** and every non-NPU cost — driver, submit gaps, CPU phase, copies, Python — together is **19.766 ms (9.0%)**. Eliminating **all** of it yields 200.864 ms / **4.9785 tok/s**, still **2.534 ms behind** RKLLM A. That is why routine host/replay optimisations cannot close decode, and why a 10× speedup of a copy helper returns only tenths of a percent: the copy rows measure 1.827 ms of a 220.630 ms wall (0.83%), so even eliminating them entirely is bounded at that.

Crossing RKLLM therefore requires changing the comparison basis — speculative decoding or reduced precision — which is a user decision because it makes the result non-comparable to the recorded RKLLM rows.

#### Why quantize() runs every token

The weights are **already int8 on device and are never re-quantized per token**. `quantize(weight, weight=True)` runs once at prepare time (`rockchip_int8.py:341`) and the result is cached in `self.packed`. There is no per-token weight work.

The **227 `quantize` calls/token in the profile are activations**, one per GEMM (lines 292, 398, 448, 478, 710). An activation cannot be pre-quantized because its scale is data-dependent — `scale = max|x| / 127` is recomputed from each token's own values (a measured 1×4096 decode row gave scale 0.030602 and round-trip error 0.01530, exactly half a quantization step). The NPU computes int8 × int8 → int32, so the activation must arrive as int8 with a known scale; there is no fp32 path through that operator.

`dequantize` is not a redundant inverse: the hardware accumulator is int32, and the 227 dequantize calls convert it back to fp32 using `activation_scale × weight_scale`. Both steps are part of the INT8 contract, not overhead that can be deleted.

Cost at matched clock: quantize **0.581 ms** + dequantize **0.282 ms** = **0.863 ms**, i.e. **8.1%** of the 10.704 ms CPU phase. Removing it entirely would still leave oNPU behind, so this is not a meaningful lever.

#### Row-for-row NPU decomposition: oNPU vs RKLLM

The same 12 oNPU rows are grouped onto the five ChatGLM3-6B projections, using the full 227-call label set rather than the top-12 subset. The grouping closes on bytes with one known exception.

**Byte closure.** All reported decode labels sum to **5.9916 GB over 227 calls**, which is **+0.03%** of the 5.99 GB resident INT8 weights; the top-12 table's 220 calls / 5.8888 GB had omitted 7 calls (0.1028 GB). Every projection then reconciles exactly:

| Row | oNPU launch shapes × calls | Calls | oNPU MB | RKLLM MB | Δ MB |
|---|---|---:|---:|---:|---:|
| qkv | `4608×4096` ×28 | 28 | 528.482 | 528.482 | 0.000 |
| gate+up | `24576×4096` ×28 + `2816×4096` ×28 | 56 | 3141.534 | 3141.533 | +0.001 |
| o_proj | `4096×4096` ×28 | 28 | 469.762 | 469.762 | 0.000 |
| down | `4096×4096` ×84 + `4096×1536` ×28 | 112 | 1585.447 | 1570.766 | **+14.681** |
| lm_head | `24576×4096` ×2 + `15872×4096` ×1 | 3 | 266.338 | 266.338 | 0.000 |
| **Total** | | **227** | **5991.563** | **5976.881** | **+14.682** |

Three structural facts follow. `24576 + 2816 = 27392 = 2×13696`, so gate+up is one matrix split at a tile boundary. The `112` square calls are **not one operator**: they are 28 o_proj plus 84 down K-tiles. And the entire +14.682 MB is padding — `13696 = 3×4096 + 1408`, the 1408 tail padded to 1536 costs `28 × 4096 × 128 B = 14.680 MB`, measured 14.681.

**Measured time, same five rows.** oNPU per-kernel rows are allocated pro rata across the shared `24576×4096` and `4096×4096` labels; RKLLM figures are the measured submit-group spans from the instrumented trace, at both the hardware and driver boundaries.

| Projection | oNPU calls | oNPU ms | oNPU GB/s | RKLLM GEMMs | RKLLM ms (hw) | RKLLM ms (drv) | RKLLM GB/s (hw) | Δ ms (hw) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| qkv_proj | 28 | 16.883 | 31.30 | 28 | 17.693 | 19.734 | 29.87 | −0.810 |
| gate+up | 56 | 102.329 | 30.70 | 28 | 98.933 | 100.980 | 31.76 | **+3.396** |
| o_proj | 28 | 16.420 | 28.61 | 28 | 15.939 | 18.370 | 29.47 | +0.481 |
| down | 112 | 56.125 | 28.25 | 28 | 49.977 | 52.823 | 31.43 | **+6.148** |
| lm_head | 3 | 8.588 | 31.01 | 1 | 8.309 | 8.413 | 32.05 | +0.279 |
| **Total** | **227** | **200.864** | **29.83** | **113** | **190.851** | **200.321** | **31.39** | **+10.013** |

The NPU deficit is concentrated in **gate+up (+3.396)** and **down (+6.148)** — exactly the two rows oNPU splits into 56 and 112 submits against RKLLM's 28. oNPU is already **faster** on qkv. The oNPU-vs-RKLLM NPU comparison is boundary-sensitive: against RKLLM's driver span (200.321) it is a 0.543 ms tie, against its hardware span (190.851) oNPU is 10.013 ms slower. Because the oNPU figure is in-process per-kernel time, the hardware boundary is the closer analogue; the tie must not be quoted as a result.

**The RKLLM 190.851 ms figure is not reproducible under any tested definition — it must be retired.** An exhaustive candidate search over `rknpu_submit.jsonl` (block-4 partition, both grouping rules, `task_number` in {3}, {3,6,9}, {all}, three fields, two token divisors) produced these closest results against the claimed 190.851:

| definition | span/tok | max(hw)/tok | sum(hw)/tok |
|---|---:|---:|---:|
| block4, tn{3,6,9}, overlap-group | 205.845 | **194.297** | 578.653 |
| block4, all-tn, overlap-group | 218.815 | 207.147 | 617.024 |
| block4, tn==3 only | 38.933 | 33.632 | 99.492 |

The closest is **194.297**, still 3.446 ms away; nothing lands within ±0.5 ms. Reproducible facts: 10584 tn=3 records in block 4 → 3528 groups; the 231.869 ms instrumented wall; and 95272 total records. The claimed `21357 = 63 × 339` and `7119 = 63 × 113` are **derived targets**, not observed counts — fixing the partition to yield 339 records/token forces the divisor, so the quotient is an artifact of the assumption.

**The +10.013 ms NPU deficit therefore does not stand.** Byte counts and both clean walls are directly measured, so the 29.83 vs 31.32 GB/s rate comparison remains valid; the split into NPU vs host ms does not.

 This is the one number the whole NPU comparison rests on, so it matters. Re-deriving it from `rknpu_submit.jsonl` with the documented method (4 equal record blocks, block 4 = measured request) gives:

| quantity | ledger | re-derived | status |
|---|---:|---:|---|
| decode ioctl records | 21357 | 10584 (block 4), 42336 (whole trace) | **no match** |
| groups with 3 cores | 7119 | 3528 (block 4), 14112 (whole trace) | **no match** |
| group span sum, per token | 190.851 | 38.93 (block 4) | **no match** |
| instrumented wall, per token | 231.869 | 231.64 | matches |

What *is* reproducible: 10584 tn=3 records in block 4 → 3528 groups → 31.2 tokens; span 38.93 ms, max(hw) 33.63 ms, sum(hw) 99.49 ms per token; and the 231.869 wall.

The ledger's `21357 = 63 × 339` and `7119 = 63 × 113` are **targets computed from an assumed 339 records/token, not observed counts**. Constraining the partition that way forces the divisor, so 190.851 is whatever that slice sums to — it is not an independent measurement of RKLLM NPU time.

Consequence: the "+10.013 ms NPU deficit" is **not established**. It compares oNPU `hw_elapse_time` (a pure per-job execution sum) against a RKLLM number whose definition, label ("commit→completion" vs an observed sum), and magnitude all fail to reproduce. Until someone re-derives RKLLM's NPU time from the trace with a stated, reproducible definition, the 29.83 vs 31.39 GB/s rate comparison should rest on **bytes and clean wall** (both measured directly), not on this split.

This does not change the wall-level conclusion — oNPU 220.630 vs RKLLM A 198.330 is measured end to end — but it does mean the *attribution* between NPU and host is currently unsupported.

**Boundary guard — do not re-derive "RKLLM's NPU is really 201.993 ms".** The submit trace also yields an `npu_busy_union` of **201.993 ms/token**, which is tempting to prefer over the 190.851 group-span sum because a union sounds like "real occupancy". It cannot be used, for a hard reason:

```
RKLLM clean wall            = 198.330 ms   (measured, no tracer, matched clock)
sum over groups of max(hw)  = 190.851 ms
npu_busy_union              = 201.993 ms   -> EXCEEDS THE WALL BY 3.663 ms  (impossible)
```

NPU busy time cannot exceed the wall it is contained in. The union is inflated because it is built from ioctl spans, and the tracer adds ~33.5 ms to the instrumented wall (231.869 vs 198.330); part of that inflation lands inside the intervals the union unions together. The `max(hw)` sum is consistent with the clean wall (190.851 + 7.479 host = 198.330), so it is the boundary that may be compared with oNPU's `hw_elapse_time` sum of 200.864.

Second guard on the same table: per-group core concurrency was measured directly. Busy-sum ÷ wall-span per group is **median 2.653 / mean 2.612** out of a possible 3.0, so RKLLM's three per-core jobs really do overlap, and summing `max(hw)` across the group understates concurrency by only ~12% — it does not delete a large hidden serial cost. Any future claim that RKLLM's number hides "10 ms of core skew" must first beat this measurement.

**Whole-token split, both engines at the same boundaries.** This is the decomposition that closes with no residual:

| | NPU (hw clock) | Host | Wall |
|---|---:|---:|---:|
| oNPU | 200.864 | **19.766** | 220.630 |
| RKLLM A | 190.851 | **7.479** | 198.330 |
| RKLLM B | 190.851 | 9.909 | 200.760 |
| **Difference (vs A)** | **+10.013 (44.9%)** | **+12.287 (55.1%)** | **+22.300** |

Attribution residual: **0.0000 ms**. RKLLM's host figure is not zero — it retains 7.479 ms — so oNPU does not need to erase its 19.766 ms, only to reach 7.479. Using the corrected 27-label host inventory (copies 1.827 + CPU 10.704 at matched clock = 12.531 ms of identifiable cost), that is **98.1% of every recoverable host millisecond** — not the 62.7% implied by the withdrawn buckets. This is why the measured ceiling falls short of RKLLM.

#### oNPU ioctl census: copies are real and serial

A preload library logging **every** rknpu ioctl code (not only `SUBMIT`) was run over one warmup plus one measured request. The existing submit tracer intercepts only `DRM_IOCTL_RKNPU_SUBMIT`, so any earlier statement that RKLLM issues "no copy ioctls" is an artifact of that filter and must not be used.

| ioctl | Calls | Return code |
|---|---:|---|
| `MEM_SYNC` | 32,931 | 0 |
| `SUBMIT` | 29,560 | 0 |
| `MEM_CREATE` | 1,961 | 0 |
| `MEM_MAP` | 1,961 | 0 |
| `MEM_DESTROY` | 1,961 | 0 |
| `ACTION` | 1 | 0 |

`SUBMIT` accounting is exact: 29,560 = 2 × (479 prefill + 14,301 decode). Per decode token that is **227 submits and 261.4 `MEM_SYNC` calls**, i.e. 1.11 sync per submit. At ~12.65 µs each that is ~3.3 ms/token of explicit host sync traffic. The profile's own copy rows measure **1.827 ms** (D2H 1.657 + H2D 0.170) over ~7 MB, so the copies are latency-bound, not bandwidth-bound; the earlier framing of this bucket as "5.745 ms / 177 MB" was an artifact of subtracting two different label sets and over-stated traffic ~25×. Because the copy rows sit inside the profile sum rather than outside it, they lie on the critical path. The census run is `runs/onpu-ioctl-census-20261107-v1/`; raw log has 68,375 lines and needs segmenting at the repeated `ACTION` line before reuse.

## Reboot diagnosis, and one mitigation that must NOT be applied (2026-11-10)

Two hard resets killed two queues. A read-only investigation resolved the cause and, importantly, corrected three wrong assumptions about it.

**Was it a kernel panic?** No. `ramoops` **is** registered and has archived before (`/var/lib/systemd/pstore/console-ramoops-0` contains `watchdog0: watchdog did not stop!`), yet `/sys/fs/pstore` was empty at both subsequent boots. A panic would have left a record.

**Was it the watchdog?** No. `RuntimeWatchdogUSec=0`, no process holds `/dev/watchdog`, no watchdog daemon. The `dw_wdt` device exists but is unarmed.

**Was it thermal shutdown?** No. Peak recorded temperature was **85 °C** against a 115 °C critical trip and 120 °C TSADC hardware shutdown.

**Why the logs "ended" 45 minutes early.** Not a clue about timing: `/var/log` is ext4 on `/dev/zram1`, i.e. **volatile RAM**. ramlog flushes to disk only on the `*/15` cron, so copied logs stop at the last flush, not at the crash. Two resets occurred (20:45:37 and 21:05:53), both **1.7–2.7 minutes after a benchmark re-acquired the lock**, with NPU at 1 GHz, DMC at its 2112 MHz *boost* rate, and every CPU cluster at max.

**Verdict (medium confidence): load-triggered rail brownout / PMIC over-current.**

Contributing hazards found: `npu-thermal` and `gpu-thermal` have **no cooling maps at all** (115 °C critical only); `cooling_device3` (devfreq-dmc) exists but is **bound to no thermal zone**, so DDR is never thermally throttled; the 75 °C passive trip has no cooling device; the only swap is **zram**, which cannot relieve memory pressure. An OOM (`rc=137`, 12.3 GB peak RSS) occurred 10 minutes before the first reset.

### Mitigation that must NOT be applied to the benchmark

The report recommends capping DMC to 1560 MHz and NPU to ~800 MHz. **Do not do this for a comparison run.** RKLLM's recorded rows were taken at the matching clock cohort; throttling oNPU (or both engines differently) would break the W8A8/matched-clock contract and make the numbers incomparable to the recorded RKLLM baseline. Thermal protection may abort a run — that is already handled by the queue's cool/abort logic — but it must not silently change the operating point of a measurement.

The safe mitigations are the observability ones: persistent journald to real disk, netconsole on ttyS2, and `panic_on_oops=1` + `panic_print=all`, which either captures the next fault in pstore or proves it is hardware. All three are recording-only and leave execution unchanged.

---

## Measurement prerequisites: clocks must be pinned (2026-11-10)

Two clock confounds invalidated the first v5 cohort, and both were invisible to the harness.

**1. CPU6 oscillated between 408 MHz and 2256 MHz.** The benchmark is the only load, and with no pinning the `ondemand` governor parks cores between trials. `clocks_before` values within a single arm's ten trials: 1200000, 600000, 2256000, 408000, 408000, 600000, 600000, 408000, 600000, 600000 — a 5.5× swing, uncorrelated with which arm was running.

**2. The NPU `max_freq` is a live thermal cap, not a static setting.** It fell to 800 MHz at trial 8 of the control and progressively earlier in later arms (K at trial 4, E at trial 3), so **later arms were measured hotter than earlier ones** — precisely destroying the A/B bracket the control arms exist to provide. The queue's abort watched `thermal_zone2`, which has only a 115 °C critical trip and no passive trip, so it never fired.

The fix is the vendor script:

```
/home/orangepi/rkllm/scripts/fix_freq_rk3588.sh      # from the RKLLM SDK
/home/orangepi/oNPU/scripts/prepare_clocks_rk3588.sh # corrected for this SoC
```

Two vendor values are wrong here: it sets `policy4/6 = 2352000` where this SoC's table stops at **2256000**, and it writes `<devfreq>/userspace/set_freq` which **does not exist** on this kernel. The corrected copy pins via `min_freq == max_freq` (which also blocks the thermal cap) and uses the `performance` governor for CPU.

After pinning: NPU 1000000000, DDR 2112000000, GPU 1000000000, all clusters `userspace` at hardware max, cpuidle state1 disabled on all 8 cores.

**Consequence: the entire first v5 cohort is void.** It is archived as `chatglm-decode-v5-20261110-v1/A-control-UNPINNED-invalid/` with a `README-INVALID.md` stating both confounds. The queue now refuses to start any arm unless `clocks_pinned()` and `wait_npu_1g()` both pass.

Useful by-product: the 800 MHz cap costs only **−0.62%** decode (4.3912 → 4.3638), so decode is not NPU-clock-bound at the margin — consistent with weight-streaming, where 800 MHz still saturates DRAM. The CPU6 swing is the more damaging of the two.

## The streaming-rate handle: RKLLM's decode register recipe, now implemented (2026-11-08)

Earlier sections concluded the 4.8% rate gap (29.83 → 31.32 GB/s) had "no identified handle" after tiling, grouping, CBUF banks and padding were all ruled out. **That conclusion was wrong: the handle is in the register recipe, and it was in the tree the whole time.**

Comparing oNPU's emitted command words against RKLLM's captured decode task (`captures/w8a8-decode-1.json`, m=1 n=1536 k=4096) showed **100/104 registers identical and exactly 4 differing**:

| register | oNPU default | RKLLM | meaning |
|---|---|---|---|
| `0x201:0x100c` | `0x20000000` | `0x0` | bit 29 (`CONV_CON1`) set vs clear |
| `0x201:0x107c` | `0x100` (=k/16) | `0x4` | feature-surface stride control |
| `0x201:0x1080` | `0x0` | `0xffffffd` (=−3) | M-block offset control |
| `0x1001:0x4038` | `0x17f017f` | `0x0` | DMA surface geometry |

Those four values are **not novel** — they are exactly what the existing `int8_sdk_body()` already emits for the A16/C4 SDK prefill path. Applying that recipe at m=1 reproduces RKLLM's task **104/104 registers, 0 differing**.

So oNPU already contained a verbatim copy of RKLLM's decode recipe and could not reach it: `int8_sdk_body()` gates on a prefill-only shape list and rejects `m=1`:

```
if (m,n,k) not in ((64,704,1024),(64,1024,2048),(128,...)): raise ValueError
```

**Implemented** as `int8_sdk_decode_body()` in `tinygrad/runtime/support/rockchip_int8.py`, selected by `ONPU_INT8_SDK_DECODE=1` in `ops_rockchip.py`. It is env-gated and off by default, because a matching register recipe is necessary but not sufficient evidence of speed on this part. CPU gates: 11 passed, 6 skipped, 8 subtests.

**Result: the SDK-decode recipe is exact but NOT faster, reproduced twice. The register-recipe hypothesis is refuted.** Both arms were measured in the pinned cohort, independently:

| arm | exactness | bucket-matched | delta | ranges |
|---|---|---:|---:|---|
| `S-sdkdecode` (n=7 @ 800MHz) | **PASS**, ids identical | 4.5179 | **−0.11%** | overlap |
| `S2-sdkdecode-repeat` (n=8 @ 800MHz) | **PASS**, ids identical | 4.5168 | **−0.14%** | overlap |
| control `A-control` | — | 4.5229 | — | — |

The two runs agree to **0.02%**, so this is a reproducible null, not a noisy one. Decode submits unchanged at 14301.

So the four-register difference between oNPU's default recipe and RKLLM's captured task is **not** the source of the 4.8% streaming-rate gap. Matching RKLLM's command words byte-for-byte produced no speedup.

This closes the last lever with a mechanistic story:

| lever | result |
|---|---|
| per-phase decode width 13696 | null |
| grouped decode down | **negative (−1.54%)** |
| CBUF banks (`0xb1`) | already unconditional for every decode width |
| padding removal | measured negative |
| **SDK-decode register recipe (104/104 match)** | **null (−0.11%), exact** |

The rate gap between 29.83 and 31.32 GB/s therefore does not come from the command words oNPU emits. Since the recipes are now provably identical at the captured width, the difference must lie outside the per-task register set — in how the submissions are *scheduled* (RKLLM issues three per-core jobs from three threads) or in the surrounding DMA/power behaviour, neither of which is visible in a task capture.

Note the exactness result also confirms the extrapolation was safe: applying the A16/C4 overrides to the uncaptured widths (n=8192, n=1376) produced *correct* output, so the 91.2% extrapolation was valid — it simply did not help.

**Scope limit that must be stated plainly.** All six RKLLM captures (3 decode, 3 prefill) are the *same* shape: `m=1 n=1536 k=4096`. That is one of the eight part-widths oNPU emits. So the 104/104 match verifies only:

| part width | traffic share | status |
|---|---:|---|
| n=1536 (qkv) | 8.8% | **verified**, register-identical |
| n=8192 (gate+up, head) | 56.8% | extrapolated |
| n=1376 (o_proj, down) | 34.0% | extrapolated |
| n=896 (tail) | — | extrapolated |

**91.2% of per-token traffic uses widths never captured.** The 14 overrides are shape-independent in *form* (`m*4`, `-3*m`, `m*128`, `0`), which is why the same recipe plausibly applies, but that is reasoning, not evidence. If the recipe is wrong at n=8192 then gate+up — 52% of traffic — produces wrong output, not merely slow output.

That makes exactness a hard gate on this arm: `generated_ids` must match the control exactly before any timing from `S-sdkdecode` is believed. The queue records `generated_ids` per trial, so this is checkable rather than assumed.

Verification that the flag changes exactly the intended four registers:

```
default vs sdk-decode: 4 of 104 registers differ
  0x100c default=0x20000000  sdk=0x0
  0x107c default=0x100       sdk=0x4
  0x1080 default=0x0         sdk=0xffffffd
  0x4038 default=0x17f017f   sdk=0x0
```

Queued as arms `S-sdkdecode` and `S2-sdkdecode-repeat` in the pinned cohort. This is the only remaining lever with a *mechanistic* explanation for the rate gap rather than a hoped-for one. If it moves decode, the parity pathway's 9.556 ms rate step becomes reachable and, combined with host overlap, the objective becomes attainable.

Files: `patches/rockchip_int8.py.pre-sdkdecode` (backup), new `int8_sdk_decode_body()` at `rockchip_int8.py:69`, flag wiring at `ops_rockchip.py:187`.

## Why the k=4096 cap is structural, not arbitrary (2026-11-08)

With the per-projection table disqualified, the remaining structural difference is that oNPU splits `down` (k=13696) into four k=4096 tasks while RKLLM runs it as one task. That looked like the obvious next lever. It is not available, and the reason is arithmetic rather than a missing recipe.

`int8_body()` derives the weight-bank allocation from the K extent:

```
groups = ceildiv(k, 512)
banks  = max(0x1b, 177 - 15*(groups-1) - 15*groups*(ceildiv(m,64)-1))
```

| k | groups | banks |
|---|---:|---|
| 4096 | 8 | 0x48 → overridden to **0xb1** for m=1 |
| 4608 | 9 | 0x39 |
| 8192 | 16 | **0x1b (floor)** |
| 13696 | 27 | **0x1b (floor)** |

Any k above 4096 collapses the bank allocation to its floor. That is why `supported_depth()` caps at 4096 and why `k in (4608, 5120, 6144, 8192, 13696)` are all rejected — it is a CBUF capacity limit, not an unqualified flag waiting to be enabled. RKLLM can issue k=13696 in one task because it uses a different weight-bank regime (`weight_bank=11` with `data_bank=1`), which oNPU already matches only at k=4096.

So a single-task `down` would require a new kernel body in a different CBUF regime — the same conclusion this ledger reached earlier for the K=6848 padding idea, and for the same reason.

## The RKLLM trace cannot time NPU work — corrected boundary analysis (2026-11-08)

Attribution cannot be settled from the existing traces, and the reason is now provable rather than suspected. The two traces use the same format and the same tracer, but only one of them is complete.

**oNPU's trace is complete and internally consistent:**

```
14301 decode submits -> sum(hw_elapse_time) = 200.864 ms/token   (63 tokens)
1879 submits at 3.303 ms median  = the 24576x4096 tile, 30/token x 63 = 1890 expected
```

The big tile appears exactly where it should, with the right count and the right per-call time.

**RKLLM's trace is not:**

| quantity | value |
|---|---|
| decode records in the traced request | 10776 → 3592 groups = **57 groups/token** |
| bytes that must move per token | **5976.9 MB** |
| implied bytes per group | **104.8 MB** |
| measured per-group time | **0.5956 ms** |
| implied rate | **~176 GB/s** — against a 33.79 GB/s bus ceiling |
| sum of group times per token | **42.073 ms** — versus a 207.189 ms wall |

A 176 GB/s rate is physically impossible, and 42 ms of tracked NPU time cannot coexist with a 207 ms wall when the CPU side is only ~20 ms. Working the other way: moving 5976.9 MB at 31.32 GB/s in 0.5956 ms pieces needs **~320 groups/token**, and the trace contains 57 — **17.8%**.

I first concluded the tracer "missed submissions", then found a better explanation and had to discard it. **Each group carries 3 tasks on 3 cores, so groups are `n = 3 × 8192 = 24576` wide, i.e. 104.8 MB — which matches `5976.9 / 57 = 104.8` exactly.** So the trace is complete; the group *count* is right. What does not work is the timing:

| quantity | value | consistency |
|---|---:|---|
| bytes per group | 104.8 MB | ✓ matches model size |
| time one group needs at 31.32 GB/s | 3.347 ms | — |
| measured per-group span | **0.680 ms** | **4.9× too fast** |
| union of ioctl spans per token | 47.491 ms | — |
| implied rate over that union | **126 GB/s** | **3.7× the 33.79 GB/s ceiling** |

126 GB/s is impossible. So the ioctl span — both `hw_elapse_time` and `entry_ns→return_ns` — covers **submission and queueing, not execution**. The kernel returns before the job has drained, even though the call is `RKNPU_JOB_BLOCK`, or the 3 cores pipeline so the wall-clock span understates the work.

The duty-cycle figure makes the same point from the other side: RKLLM's NPU appears **busy only 20.5%** of its decode wall (47.5 of 232.1 ms per token), while oNPU appears **91%** busy (200.9 of 220.6 ms). Since RKLLM is the *faster* engine, the 20.5% cannot be real — a machine that streams 5.98 GB per token in 207 ms is not idling 80% of the time.

**So the trace is not incomplete; it is measuring the wrong interval.** That is a stronger and more precise conclusion than "18% captured", and it explains why every sum built on it drifted.

### What this retires

Everything derived from RKLLM's trace is unsound:

| figure | status |
|---|---|
| 190.851 ms NPU/token | **invalid** — from a trace containing 18% of the work |
| 194.297 ms (the "closest reproduction") | **invalid**, same source |
| 31.32 GB/s RKLLM rate | **invalid** — bytes/(incomplete time) |
| 7.479 ms RKLLM host | **invalid** — residual of the above |
| 12.287 ms "host gap" | **invalid** — difference of two such residuals |
| the 4.8% rate gap | **invalid** — derived from 31.32 |

That removes the last quantitative basis for the NPU/host decomposition in **either** direction, and it means the fence-based host-overlap pathway I proposed had no measured error to correct.

### What survives

Only genuinely measured quantities:

```
oNPU   4.5232 tok/s  (221.082 ms)   4 arms, same session, 58 C start
RKLLM  4.8265 tok/s  (207.189 ms)   2 runs, same session, 58 C start, 0.02% apart
gap    13.893 ms     (-6.28%)
```

The size of the gap is established. **Its cause is not, and cannot be, from these traces.**

To attribute it needs a measurement that does not depend on the tracer: `scripts/probe_single_gemm.py` times one GEMM with `perf_counter` around a single blocking submit, so the number includes submit, execute and return with no sampling. `n=8192, k=4096` has a hard floor of 1.071 ms (33.554 MB at 31.32 GB/s), which is a check that any probe result can be validated against.

## Same-session, same-temperature comparison — and the trace cannot measure NPU time (2026-11-08)

The queue's own final arms produced the cleanest comparison available: **four oNPU arms and two RKLLM runs, all started from 58 °C in the same session.**

| engine | arms/runs | n @ 800 MHz | tok/s |
|---|---|---:|---:|
| oNPU | A-control / H-control-2 / M-exp2 / N-exp2-scale0 | 8, 9, 8, 8 | 4.5229 / 4.4985 / 4.5235 / 4.5263 → **median 4.5232** |
| RKLLM | I-rkllm-a / J-rkllm-b | 9, 9 | 4.8260 / 4.8270 → **median 4.8265** |

```
oNPU   221.082 ms   4.5232 tok/s
RKLLM  207.189 ms   4.8265 tok/s
gap     13.893 ms   -6.28%
```

The two RKLLM runs agree to **0.02%** — the tightest pair in this whole investigation. Temperature-matched measurement is reproducible; the earlier 8% band came from thermal history, exactly as the user identified.

### The fence is not the answer — the user is right

I had made `CONFIG_ROCKCHIP_RKNPU_FENCE=y` the blocking dependency for a host-overlap pathway. **That was wrong.** RKLLM reaches 4.8265 tok/s with **plain blocking submits** (its own `ioctl/driver` ratio is 1.017). It has no async path and no fence. So the fence was never what separates the engines, and "oNPU needs it to match" was a fabricated dependency.

The "12.287 ms host gap" it was going to close is also not a measurement. It came from `198.330 − 190.851`, and both terms are now suspect.

### And the trace cannot measure NPU time at all

Trying to settle the decomposition directly exposed why: **`hw_elapse_time_ns` is not GEMM duration.**

| check | value |
|---|---|
| physical floor for ONE n=8192 part (33.554 MB at 31.32 GB/s) | **1.071 ms** |
| physical floor for a full gate+up layer (112.198 MB) | **3.582 ms** |
| median `hw_elapse_time` per decode record | **0.593 ms** |
| maximum across all decode records | 8.596 ms |

The median decode record reads **1.8x below** the floor for even a single 8192-wide part, and 6x below a full gate+up layer.

No decode record is near the 3.571 ms that a single gate+up GEMM physically requires. Summing these short windows across cores gives 42.073 ms/token, which cannot cover the 99.99 ms of gate+up streaming alone. **So 190.851, 194.297 and 42.073 are all measurements of the tracer's sampling window, not of NPU execution.** That retires the entire NPU/host decomposition, in both directions.

### Clock-state granularity: the per-pair ratio is the only valid statistic (2026-11-08)

The soak records `clocks_before`/`clocks_after` per trial, which allows each trial to be placed in a clock bucket and compared only against trials in the same bucket.

**The NPU drops to 800 MHz in every arm, at a stable point within the 5-trial sequence** — trial 5 in pairs 1–2, trial 4 in pair 3:

| pair | trials 1–4 | trials 5–6 |
|---|---|---|
| 1 | npu 1 GHz → 1 GHz | npu **1 GHz → 800 MHz**, then 800 → 800 |
| 2 | npu 1 GHz → 1 GHz | npu **1 GHz → 800 MHz**, then 800 → 800 |
| 3 | npu 1 GHz → 1 GHz | npu **1 GHz → 800 MHz**, then 800 → 800 (from trial 4) |

The cost of the drop is **under 1%** (4.8439 → 4.7470 in pair 1; 4.8313 → 4.8084 in pair 2), consistent with the DRAM-bound picture: at 800 MHz the NPU still saturates the memory bus. This is the documented behaviour — no user-space pin can prevent it, and it must not be used to reject a run.

### Clock bucketing confirms the headline is not flattered

RKLLM held `npu 1 GHz` for **every** trial of both completed pairs, while oNPU dropped to 800 MHz in its last trials. Comparing only the oNPU trials that finished at 1 GHz — the like-for-like bucket — against RKLLM's full median:

| arm | trials | median |
|---|---:|---:|
| oNPU @ 1 GHz only | 11 | **4.8313 tok/s (206.98 ms)** |
| RKLLM, all trials | 10 | **5.0435 tok/s (198.28 ms)** |
| gap | | **−4.21%** |

The mixed-clock median was 4.8376 (−4.08%), so bucketing moves the answer by only 0.13%. **The clock drop is not flattering the result** — if anything the mixed median slightly overstates oNPU. RKLLM's own trials are far more stable (5.030–5.062, a 0.6% spread) than oNPU's (4.61–4.85), which is itself a finding: the oNPU path is more sensitive to clock state than RKLLM is.

### Why pair 3 is an excursion, not a configuration effect

Pair 3's oNPU arm ran 4.61–4.76 while pairs 1–2 ran 4.77–4.85, yet **all of pair 3's trials were at the same clocks as pairs 1–2** (npu 1 GHz, cpu6 2256000 throughout trials 1–3). A clock cause is therefore excluded: the difference is environmental, which is exactly why the protocol cools to 55 °C before every arm and why the **ratio within a pair** is the metric — not the absolute tok/s across pairs.

All trials within a pair share the same thermal starting point and the same clock ladder, so the ratio cancels the excursion. Median ratio across the completed pairs is the headline; absolute medians are reported alongside but are the weaker statistic.

### Bit-exactness verified end-to-end, not just per kernel

`generated_ids` are recorded per trial, and they are **identical across all 21 trials of soak-v4 and all three pairs** — `[6181, 290, 267, 1603, 5611, 2116]` — with all four wins active simultaneously. This is a stronger proof than the per-kernel `max|diff| = 0.000e+00` checks: it shows the full 64-token generation is unchanged by the attention pool, WFE, group=16, Q8 embedding and vectorised gated activation together.

## Soak-v6 FINAL: head slice confirmed, −3.13% — best of the session (2026-11-09)

Three complete 55 °C cold-start pairs at 64 output tokens, five trials per arm, head slice active by default (`ONPU_CPU_HEAD_SLICE` defaults to 1):

| pair | oNPU | RKLLM | ratio | gap |
|---|---:|---:|---:|---:|
| 1 | 4.8902 | 5.0410 | 0.9701 | −2.99% |
| 2 | 4.8817 | 5.0490 | 0.9669 | −3.31% |
| 3 | 4.8832 | 5.0300 | 0.9708 | −2.92% |
| **median** | **4.8832** | **5.0410** | **0.9701** | **−3.13%** |

```
oNPU  4.8832 tok/s  204.78 ms
RKLLM 5.0410 tok/s  198.37 ms
gap   −3.13%  (6.41 ms)
paired ratio median 0.9701, spread 0.9669..0.9708 (sd 0.0021)
```

**Ratio sd 0.0021 is by far the tightest of the session** (soak-v5 was 0.0061, soak-v4 0.0157). That precision is what finally resolves the head slice, which the 2-round arms A/B could not: +0.08% and +3.24% there, **+0.66% on the oNPU arm here** (4.8513 → 4.8832). Clock bucketing raises rather than flatters (1 GHz-only medians 4.9042 / 4.8975 / 4.8933), and `generated_ids` are identical to the soak-v5 reference, so the change stays bit-exact end to end.

Committed to the main tree as `dba4d5232`. The whole-group default path remains byte-identical (verified at four geometries) and CPU tests pass: 17 passed, 6 skipped, 37 subtests.

### Session progression — six wins, all bit-exact, all n=3 paired

| configuration | tok/s | ms | vs RKLLM |
|---|---:|---:|---:|
| baseline | 4.5099 | 221.73 | −10.54% |
| + group=16 fused GQA | 4.6195 | 216.47 | −8.36% |
| + vectorised Q8 embedding | 4.7281 | 211.50 | −6.21% |
| + vectorised gated activation | 4.7711 | 209.60 | −5.35% |
| + attention pool with WFE | 4.8313 | 206.98 | −4.16% |
| + fast exp2 | 4.8513 | 206.13 | −3.76% |
| **+ attention head slice** | **4.8832** | **204.78** | **−3.13%** |

**+8.28% total. Gap 22.0 ms → 6.41 ms.** Still slower; objective unmet.

### A correction to the floor used everywhere above

The 176.98 ms "physical floor" applied 5.98 GB/token against the 33.79 GB/s bus. The per-submission measurement now confirms the *volume* (5991.6 MB/token) but shows the achieved rate is **30.58 GB/s = 90.5% of ceiling**. So:

- 5.98 GB is right.
- 176.98 ms is the floor **only if** the bus could be saturated to 33.79 GB/s, which no measured kernel does — the best single kernel reaches 31.99 GB/s (95%).
- A more realistic target, at the best rate any oNPU kernel has actually achieved, is `5991.6 MB / 31.99 GB/s = 187.3 ms`. That is **9.3 ms below** the current 196.0 ms NPU phase, i.e. the NPU-phase headroom is ~9.3 ms, not 19.3 ms.

That halves the apparent opportunity. Against a 7.83 ms gap it is still enough — but only just, and it assumes *every* kernel runs at the best rate observed anywhere.

## PROCESS FAILURE: I destroyed and partially reconstructed uncommitted benchmark-tree code (2026-11-09)

Recording this precisely because it cost real work and set the tree back.

### What happened

While promoting the opt-in per-call profiler, I copied the main tree's `rockchip_replay.py` over the benchmark tree's version. The benchmark tree's copy was **uncommitted and a superset** of the main tree:

| feature | present in benchmark tree | in main tree |
|---|---|---|
| `RockchipCapturedJit(..., program_transform=...)` | yes — **required by `rockchip.py:810`** | no |
| `ONPU_REPLAY_EXTRA_PACK_ALIAS` / `_NATIVE_CLEAN` | yes | no |
| `extra_pack_uploads` + `sync()` extra-pack alias | yes | no |
| `_full_write` gate on `rockchip_int8_swiglu_pack` | yes | no |

None of it exists in **any** commit of the main tree (`git log --all` on that path shows 0 matches), so there was no copy to restore from. Net effect: **the benchmark tree could not run at all** — `rockchip.py:810` passes `program_transform`, which the overwritten file's constructor rejected.

### What I reconstructed

- `program_transform` accepted and applied in `RockchipCapturedJit` — this fixed the hard failure.
- `ONPU_REPLAY_EXTRA_PACK_ALIAS` / `_NATIVE_CLEAN` ContextVars.
- The `sync()` extra-pack alias, with the contract inferred from `test_rockchip_replay_guards.py`: exact `(meta, addr, size)` upload match, base flags, clean version, arena ≤ 16 MB, **view ≤ 1 MB**, alignment, and `NATIVE_CLEAN` gating that path. Its 25 tests now pass.
- The `_full_write` gate for `rockchip_int8_swiglu_pack` under the alias.

### What is still not right

`test_rockchip_erf_gelu_ffn.py` (5 failures) and `test_rockchip_sdk_prefill.py` (4) still fail. Those are **benchmark-tree-only tests** for the same destroyed feature that the archived tree does not have, so I could not diff against a reference. I reconstructed the behaviour from their assertions, but 9 cases still disagree — I do not know the original semantics well enough to claim a faithful restoration.

**The benchmark itself works and is bit-exact**: decode runs at 4.8487/4.8559 tok/s with `generated_ids` matching the reference exactly, so measurement can continue. But 9 tests for the extra-pack path remain red and **this tree is not in the state it was in before I touched it.**

### The lesson, stated plainly

`/home/orangepi/tg-decode-all` has no `.git`. Copying a file into it from another tree is destructive and unrecoverable. Before overwriting any file there, the correct move is to diff first and confirm the target has nothing extra — which I did for `rockchip_cpu.py`, `rockchip_sigmoid.py` and `model.py` (all 0-diff) but not for `rockchip_replay.py`, where the diff was 52 lines that I dismissed as drift instead of reading.

## The worst kernel is the gate+up TAIL tile, and it is 19% off its own sibling (2026-11-09)

Re-aggregating the profiled record by kernel name across NPU domains (the earlier per-label listing double-counted the `1:`/`2:` domain prefixes) gives the verified per-token decomposition:

| kernel | MB/call | calls/token | ms/token | MB/token | GB/s | % ceiling |
|---|---:|---:|---:|---:|---:|---:|
| `24576_4096` | 100.7 | 30 | **95.265** | 3019.9 | 31.70 | 94% |
| `4096_4096` | 16.8 | 112 | **62.110** | 1879.0 | 30.25 | 90% |
| `4608_4096` | 18.9 | 28 | 17.794 | 528.5 | 29.70 | 88% |
| **`2816_4096`** | 11.5 | 28 | **12.671** | 323.0 | **25.49** | **75%** |
| `4096_1536` | 6.3 | 28 | 6.044 | 176.2 | 29.15 | 86% |
| `15872_4096` | 65.0 | 1 | 2.060 | 65.0 | 31.56 | 93% |
| **TOTAL** | | **227** | **195.943** | **5991.6** | **30.58** | **90.5%** |

### What `2816` actually is

`24576 + 2816 = 27392 = 2 × 13696`. ChatGLM's fused gate+up projection is 27392 wide, tiled as a **24576 main tile plus a 2816 tail tile**. So `2816_4096` is not the ffn_down tail as previously assumed in this document — **it is the gate+up tail**, and it streams the same activations as its 100.7 MB sibling while moving only 11.5 MB.

That explains its rate:

| tile | MB/call | GB/s | % ceiling |
|---|---:|---:|---:|
| gate+up main | 100.7 | 31.70 | 94% |
| **gate+up tail** | **11.5** | **25.49** | **75%** |

**The tail runs 19% slower than the main tile despite doing identical work per byte.** It is the single worst offender against the fitted model (+1.30 ms/token of excess over `0.05455 + 0.0308734×MB`), and matching it to the main tile's rate would save **≈2.7 ms/token** — more than the grouped-down merge achieved, and it is the second-largest label after the two big ones.

### CORRECTION: `--decode-tile-columns 8192` never tested the 4096 group (2026-11-09)

I earlier reported this arm as refuting the retiling hypothesis (−0.18%). Reading the per-kernel call counts shows it tested something else.

| kernel | base calls | tile8192 calls |
|---|---:|---:|
| `24576_4096` | 1494 | 996 |
| `8192_4096` | 0 | **1743** |
| `7680_4096` | 0 | 249 |
| **`4096_4096`** | **27888** | **27888** |

`24576 = 8192 × 3`, so the flag **split the already-wide 24576 tile into three 8192s** — the opposite of widening:

| | MB/call | GB/s | submissions |
|---|---:|---:|---:|
| `24576_4096` | 100.7 | **31.70** | 1 |
| `8192_4096` | 33.6 | 31.57 | 3 |

Same rate, three times the submissions, hence −0.18%. **The `4096_4096` group — 27888 calls at 30.25 GB/s, the actual target — was untouched.** So the arm did not test "widen 4096 → 8192", and my conclusion that retiling is closed was wrong.

### The live lead, with a measured rate basis

`8192_4096` ran at **31.57 GB/s** in that same arm against `4096_4096`'s **30.25–30.36**. Same bytes, 4.0% better:

| | ms/token now | at 31.57 GB/s | saving |
|---|---:|---:|---:|
| `4096_4096` (62.110 ms @ 30.25) | 62.110 | 59.513 | **2.60 ms** |

2.60 ms of a 6.3 ms gap. The work is to have pairs of independent `n=4096, k=4096, m=1` projections issued as one `n=8192` — permitted by the qualified contract (`n ≤ 8192` at `m == 1`) and **not** what `--decode-tile-columns` does, because that flag governs only the wide 24576 projection.

**This is the one live lead whose rate gain is measured rather than modelled.**

### MEASURED: the 2816 tail's loss is a fixed 67.7 us dispatch, not its shape (2026-11-09)

The earlier synthetic probe was invalid. Rather than rebuild it, the **per-call timing already present in the native replay** was exposed: the profiler writes `stats[i+2]` per call and `self.labels[i]` identifies each one, so recording the individual samples (new opt-in `ONPU_REPLAY_CALLS_OUT`) gives the real distribution instead of a summed average.

90 full replay executions, 1758 calls each, 32 decode tokens:

| kernel | MB | **min ms** | **rate at min** | spread (med/min) |
|---|---:|---:|---:|---:|
| `4096_1536` | 6.3 | 0.2117 | 29.71 GB/s | 1.2% |
| **`2816_4096`** | 11.5 | 0.4401 | **26.21 GB/s** | 1.3% |
| `4096_4096` | 16.8 | 0.5332 | 31.47 GB/s | 2.0% |
| `4608_4096` | 18.9 | 0.6017 | 31.37 GB/s | 5.2% |
| `15872_4096` | 65.0 | 2.0279 | 32.06 GB/s | 0.5% |
| `24576_4096` | 100.7 | 3.1278 | 32.18 GB/s | 1.3% |

### The measurement answers both questions

**1. It is not scheduling.** The 2816 tile's *best* call still runs at 26.21 GB/s (81% of its sibling's 32.18), and its distribution is tight (1.3% spread). A tail-tile stall behind the wide sibling would show a wide spread and a fast minimum — neither is present. **The shape-versus-scheduling question is settled: not scheduling.**

**2. But it is not "width" either — it is a fixed dispatch cost.** Fitting the five *other* kernels gives `a = 0.01689 ms, b = 0.0309119 ms/MB (32.35 GB/s)`. Against that fit the 2816 call is **+0.0677 ms over** — and every other kernel lands within 0.0004 ms:

| kernel | predicted | actual | excess |
|---|---:|---:|---:|
| `2816_4096` | 0.3724 | **0.4401** | **+0.0677** |
| `4096_1536` | 0.2114 | 0.2117 | +0.0004 |

The excess is **flat per call**, independent of size, so it behaves like an extra dispatch rather than a bandwidth penalty. In-layer (0.4525 ms/call) is only 2.8% above the best isolated call (0.4401), confirming the cost is intrinsic to the kernel and not added by its neighbour.

### TESTED: `--decode-tile-columns 8192` is slower, so the model over-predicts again (2026-11-09)

The per-call fit predicted that replacing `24576 + 2816` with 8192-wide tiles would save ~2.2 ms, because the 2816 tail's +0.0677 ms fixed excess would be spread across wider tiles. `n = 8192` is inside the qualified `m == 1` cap, so this was directly testable with the existing `--decode-tile-columns` flag.

| round | base | tile8192 | delta |
|---|---:|---:|---:|
| 1 | 4.8445 | 4.8313 | −0.27% |
| 2 | 4.8460 | 4.8420 | −0.08% |
| median | 4.8452 | 4.8367 | **−0.18%** |

**Both rounds are negative. The hypothesis is refuted.**

The lesson is about the model, not the tile: the 24576 tile's measured *minimum* call rate is **32.18 GB/s**, the best of any kernel and essentially the fitted 32.35 asymptote. It is already at the ceiling, so splitting it cannot help, and the two extra fixed costs make it slightly worse. The model's own residual on that tile (+0.0378 ms) was the same size as the predicted gain — which should have been a warning that the prediction was inside its own error.

**Consequence: the 2816 tail's 1.90 ms is not recoverable by retiling.** The only remaining shape-legal option would be a single 27392-wide submission, which the `n <= 8192` contract forbids, and the wide-K route at that size has already been hardware-rejected (job timeout).

### What that implies, and why it is not a 1.90 ms win

`0.0677 ms × 28 calls = 1.90 ms/token`, which is a real and sizeable target. **But merging the tail into the 24576 tile is not available:** that would need a 27392-wide submission, and the qualified contract caps `n <= 8192` at `m == 1` (and 4096 for `m > 1`). The 24576 tile already works only because it is a separate, explicitly qualified path.

So the 1.90 ms requires making a *second* dispatch cheap — a change to how the fused gate+up projection is split, not to the tile's width. That is a substantially bigger piece of work than the grouped-down merge, and the grouped-down experience (0.6 ms delivered against 3.1 ms predicted) is a reason to treat 1.90 ms as an upper bound.

## SEVENTH WIN: grouped ffn_down merge, +0.43% — the first submission merge (2026-11-09)

The refitted model said the lever was merging the 112 `4096_4096` submissions. Crucially, **that mechanism already existed in the tree and had never been enabled**: `ONPU_GROUPED_DECODE_DOWN`, which collapses the three leading 4096-wide `ffn_down` parts into a single grouped PC chain.

Its gate matches ChatGLM exactly: `capacity==1`, `grouped_count==3`, `columns==4096`, and `parts[:3]` depths `(4096,4096,4096)` against ChatGLM's `down = 13696 = 4096+4096+4096+1408`.

### The merge is verified, not assumed

| | base | grouped_down |
|---|---:|---:|
| **submits/token** | **227** | **171** |
| tasks/token | 681 | 513 |
| `rockchip_int8_1_4096_4096` calls | 150 | 37 |
| `rockchip_grouped_int8_3_1_4096_4096_3` calls | — | **37** |

**56 submissions/token removed**, replaced by a grouped kernel. This is the first change this session that reduces submission count rather than per-kernel time — the mechanism the model identified.

### The A/B said +0.43%, and the soak did NOT confirm it

Two interleaved rounds at 56 °C:

| round | base | grouped_down | delta |
|---|---:|---:|---:|
| 1 | 4.8288 | 4.8533 | +0.51% |
| 2 | 4.8431 | 4.8603 | +0.36% |
| median | 4.8359 | 4.8568 | +0.43% |

Both rounds agreed tightly, which met the acceptance criterion set for proceeding to a soak. Then soak-v8 (n=3, 5 trials/arm, 55 °C) measured it properly:

| | soak-v6 (no grouped) | soak-v8 (grouped) | change |
|---|---:|---:|---:|
| oNPU arms | 4.8902 / 4.8817 / 4.8832 | 4.8930 / 4.8911 / 4.8872 | — |
| **oNPU median** | **4.8832** | **4.8911** | **+0.16%** |
| RKLLM median | 5.0410 | 5.0440 | +0.06% |
| **paired ratio** | **0.9701 (−2.99%)** | **0.9697 (−3.03%)** | **−0.04%** |

**The soak shows +0.16% on the oNPU arm and −0.04% on the paired ratio, i.e. nothing.** The A/B's +0.43% did not reproduce. The paired ratio actually moved *against* the change, inside noise.

So the seventh change is **bit-exact and genuinely reduces submissions (227 → 171, verified)**, but it does **not** produce a measurable decode improvement. It is not a win and must not be claimed as one. The most likely reason is the one the refit implied: at 55 µs fixed cost, removing 56 submissions should be worth ~3.1 ms; measuring 0.05 ms means the freed time is almost entirely absorbed, consistent with the overlap picture rather than a serial one.

Bit-exactness holds: all 64 generated ids identical across all four A/B arms.

### Reconciling the null: the merge did help, but only 0.6 ms

Reading the labels by NPU **domain** rather than by kernel name (the `1:`/`2:` prefixes distinguish separate NPU domains, and comparing them as one series inflates the apparent change) gives a coherent account:

| | base | grouped |
|---|---:|---:|
| domain 0 calls / ms/t | 98 / 138.189 | 98 / 138.334 |
| domain 1 calls / ms/t | 206 / 124.322 | 102 / 92.137 |
| domain 2 calls / ms/t | — | 29 / 31.339 |
| total calls / ms/t | 304 / 262.511 | 229 / 261.811 |

The merge moves the 3-part `down` family off domain 1 into a grouped chain that spans domains 1 and 2:

| family | base | grouped |
|---|---:|---:|
| plain `4096_4096` | 83.199 ms/t | 21.371 ms/t |
| grouped 3-way | — | 61.027 ms/t |
| **total** | **83.199** | **82.399** |

**Saving: 0.801 ms/token of profiled label time (−0.96%).** The profiled NPU label runs 34% above the unprofiled wall (262.5 vs 196.3), so that is **≈0.6 ms real, or 0.29% of the 204.78 ms wall.**

That reconciles all three measurements:

| measurement | delta |
|---|---:|
| label arithmetic (corrected) | +0.29% |
| A/B, 2 interleaved rounds | +0.43% |
| soak-v8, oNPU arm | +0.16% |
| soak-v8, paired ratio | −0.04% |

So the merge **is** a real improvement of about 0.3%, not zero — my framing of it as "no measurable decode change" was too strong, and the earlier claim that the freed time was "entirely absorbed" was wrong. What is true is that it is worth ~0.6 ms against a 6.4 ms gap, so it cannot be a path on its own.

The correction to the model is narrower than I stated: task merging does raise the rate (grouped runs 31.09 GB/s against 30.23 for plain), but the gain is consumed by the extra domain hop and does not scale to the 3.1 ms the fixed-cost model predicted.

### What this establishes for the path

The only lever with measured per-kernel evidence (submission merging) has now been **tested for the first time** — and the largest available merge, 56 of 227 submissions, produced no decode change. That is strong evidence the fixed-cost model over-predicts, and it puts the "quarter submissions to win 1.5%" projection in doubt before the next merge is attempted.

## The submission-cost model, refitted to measured per-kernel data (2026-11-09)

The earlier model used `a = 0.0937 ms, b = 0.031194 ms/MB` from a prior board-wide rate fit. Refitting the *same functional form* to the nine measured per-kernel points for this workload gives a materially different and much more trustworthy pair:

```
per-call ms = a + b * MB
a = 0.05455 ms        (fixed per-submission cost)
b = 0.0308734 ms/MB   (asymptotic rate 32.39 GB/s)
R^2 = 0.9995
```

| kernel | MB | measured ms | fit ms | residual | GB/s |
|---|---:|---:|---:|---:|---:|
| `24576_4096` | 100.7 | 3.1826 | 3.1635 | +0.0191 | 31.6 |
| `4096_4096` | 16.8 | 0.5546 | 0.5732 | −0.0187 | 30.3 |
| `24576_4096` d1 | 100.7 | 3.1468 | 3.1635 | −0.0167 | 32.0 |
| `4608_4096` | 18.9 | 0.6389 | 0.6381 | +0.0008 | 29.6 |
| `2816_4096` | 11.5 | 0.4536 | 0.4096 | +0.0440 | 25.4 |
| `4096_1536` | 6.3 | 0.2159 | 0.2491 | −0.0332 | 29.2 |
| `15872_4096` | 65.0 | 2.0600 | 2.0613 | −0.0013 | 31.6 |
| `4608_4096` d1 | 18.9 | 0.6073 | 0.6381 | −0.0307 | 31.1 |
| `2816_4096` d1 | 11.5 | 0.4462 | 0.4096 | +0.0367 | 25.8 |

**R² = 0.9995** across a 16× range of task sizes. The fixed term is real and the form is right.

### Two consequences that change the plan

**1. The binding limit is not the DRAM ceiling.** The fitted asymptote is **32.39 GB/s = 96% of the 33.79 ceiling**. No amount of task merging gets past that, so the "177 ms floor" this document used earlier is unreachable — the practical floor is `5991.6 MB / 32.39 GB/s = 185.0 ms`.

**2. The real fixed cost is 55 µs, not 94 µs.** Recomputing the merge path differentially from the measured 195.94 ms NPU phase (`saving = (227 − N) × 0.05455`):

| scenario | N submits | NPU ms | wall ms | vs RKLLM |
|---|---:|---:|---:|---:|
| today | 227 | 195.94 | 204.78 | −3.13% |
| halve | 112 | 189.67 | 198.51 | **−0.07%** |
| quarter | 56 | 186.61 | 195.45 | **+1.49%** |
| one per layer | 28 | 185.09 | 193.92 | +2.29% |
| theoretical N→0 | 0 | 183.56 | 192.40 | +3.11% |
| **fit absolute floor** | — | 184.98 | 193.82 | **+2.35%** |
| RKLLM | — | — | 198.37 | 0.00% |

**Halving submissions lands at −0.07% — parity, not a win.** Quartering wins by 1.49%. The best case the model permits is **+2.35%**, not the +10% the earlier fit implied, because the old `a = 0.0937` overstated the fixed cost by 72%.

Both scenarios require the same work: merge the 112 `4096_4096` calls and the `2816_4096` down tail, under CBUF/depth limits that previously rejected wide-K `down` (k=13696) with a hardware timeout.

## MEASURED per-submission data replaces the submission-granularity model (2026-11-08)

The 226-submit x 0.0937 ms attribution was a **model**. It has now been replaced by direct per-kernel measurement from the in-C replay profiler, which timestamps every call (`stats[i+2]`) inside the native replay and labels it with the kernel's `m/n/k`. This is the only instrumentation that can see decode submissions at all: `NativeReplay` executes the whole graph from one C function, so a Python-level `RockchipMatmul.__call__` wrapper — the first approach tried — structurally cannot capture them.

### Per-GEMM measurement (decode, per token, 186-token run)

| kernel (m_n_k) | m | MB/call | calls/token | ms/token | GB/s | % of ceiling |
|---|---:|---:|---:|---:|---:|---:|
| `int8_1_24576_4096` | 1 | 100.7 | 24 | 76.383 | **31.63** | 94% |
| `int8_1_4096_4096` | 1 | 16.8 | **112** | 62.110 | **30.25** | 90% |
| `int8_1_24576_4096` (domain 1) | 1 | 100.7 | 6 | 18.881 | 31.99 | 95% |
| `int8_1_4608_4096` | 1 | 18.9 | 25 | 15.972 | 29.54 | 87% |
| `int8_1_2816_4096` | 1 | 11.5 | 24 | 10.886 | **25.43** | **75%** |
| `int8_1_4096_1536` | 1 | 6.3 | 28 | 6.044 | 29.15 | 86% |
| `int8_1_15872_4096` | 1 | 65.0 | 1 | 2.060 | 31.56 | 93% |
| `int8_1_4608_4096` (domain 1) | 1 | 18.9 | 3 | 1.822 | 31.07 | 92% |
| `int8_1_2816_4096` (domain 1) | 1 | 11.5 | 4 | 1.785 | 25.85 | 76% |
| **TOTAL** | | **5991.6** | **227** | **195.943** | **30.58** | **90.5%** |

**The 5.98 GB/token figure is confirmed at 5991.6 MB.** Total NPU time 195.943 ms at 30.58 GB/s.

### The model holds but slightly over-explains

```
floor 176.98 + 227 submits x 0.0937 ms = 198.25 ms modelled
measured NPU phase                     = 195.94 ms
error                                  =   2.31 ms (1.2%)
```

So fixed per-submission cost is the right *order* of explanation, but the model over-predicts by 2.3 ms and cannot be used to claim a precise saving.

### What the measurement changes about the plan

The model implied "halve submissions -> parity". The measured per-kernel rates say that is **not where the loss is**:

- The **largest** submission (100.7 MB, 24 calls) already runs at **31.6 GB/s = 94% of ceiling**, and the 6-call domain-1 variant at 32.0. **Merging cannot improve these — they are effectively at the roofline.**
- The **112 calls of `n=4096` at 16.8 MB each** are at 30.25 GB/s (90%). This is the largest call count and the largest aggregate time (62.1 ms), so it is the only volume worth attacking.
- The **worst rate is the smallest kernel** (`n=2816`, 11.5 MB) at **25.4 GB/s = 75%** — consistent with a fixed cost dominating small transfers, exactly as the model predicted, but it only costs 10.9 ms/token in total. Fixing it perfectly would save ~2.7 ms.

**Revised estimate: perfect merging of the `n=4096` group (112 calls at 90% -> 94%) saves ~2.6 ms; perfect fixing of `n=2816` saves ~2.7 ms.** Together that is ~5.3 ms against a 7.83 ms gap — close to parity but still short, and it requires merging 112 submissions with dependency and CBUF/depth constraints that previously killed wide-K `down`.

The earlier 3x8192-threaded result (+5.8% cost) is now explained precisely: three narrower tasks pay the fixed term three times, and the measured fixed term is real.

## The 19.3 ms NPU-phase gap is submission granularity, and the model fits to 1% (2026-11-08)

With host work shown to be overlapped, the 19.32 ms by which oNPU's NPU phase exceeds the 176.98 ms DRAM floor became the only lever with enough mass. It is now attributed.

### Measured inputs

| quantity | value | source |
|---|---|---|
| submissions per token | **226.1** (57 885 / 256) | `decode_submits` in the 256-token run |
| — per layer | **8.1** over 28 layers | derived |
| per-submission cost model | **ms = 0.0937 + 0.031194 × MB** | prior rate fit on this board |
| NPU phase | **196.30 ms** | profiled label |
| physical floor | **176.98 ms** | 5.98 GB / 33.79 GB/s |

### The model reproduces the measurement

```
floor 176.98  +  226.1 submits x 0.0937 ms  =  198.17 ms modelled
measured NPU phase                          =  196.30 ms
error                                       =    1.87 ms (1.0%)
```

The fixed per-submission term alone is **21.19 ms**, against a measured excess of 19.32 ms — it accounts for the whole gap and over-predicts slightly, so it is conservative.

### Why small tasks cannot reach the ceiling

Average task size is only **26.4 MB** (5.98 GB / 226.1), which the same fit puts at **28.8 GB/s = 85% of the 33.79 ceiling**. Task width dominates:

| MB per task | achieved GB/s | % of ceiling | equivalent submits/token |
|---:|---:|---:|---:|
| 26.4 (today) | 28.8 | 85% | 226 |
| 56 | 30.4 | 90% | 112 |
| 112 | 31.2 | 92% | 56 |
| 214 (one layer's whole stream) | 31.6 | 94% | 28 |

### Projected effect of fewer, larger submissions

Holding today's host phase (9.91 ms) constant:

| scenario | subs/token | NPU ms | wall ms | vs RKLLM |
|---|---:|---:|---:|---:|
| today (measured) | 226 | 198.2 | 208.1 | −4.70% |
| **halve submissions** | **112** | **187.5** | **197.4** | **+0.46%** |
| quarter submissions | 56 | 182.2 | 192.1 | +3.20% |
| one submit per layer | 28 | 179.6 | 189.5 | +4.63% |
| one per layer + zero host | 28 | 179.6 | 179.6 | +10.41% |

**Halving the submission count reaches parity on this model; quartering it wins by 3.2%.** That is a different order of return from host elimination, which tops out at +1.20% even with all 7.45 ms removed.

### The prior attempt that constrains this

An earlier session tried mirroring RKLLM's 3-thread dispatch with 3×8192-wide tasks and measured **+5.8% NPU throughput cost** — because three narrower tasks pay the fixed term three times. That result is consistent with this model and is the reason the lever must be **wider** tasks, not more threads. Whether the 226 submissions can be merged is the open question: 8.1 per layer against 28 layers implies roughly 7 non-GEMM submissions per layer alongside the weight-streaming GEMMs, and each merge must respect dependency order and the CBUF/depth limits that already forced wide-K `down` to be abandoned (k=13696 in one task was hardware-rejected with a job timeout).

### Per-call measurement of the host kernels: the win is call COUNT, not arithmetic

Exposing per-call samples (not just per-label sums) and grouping by position in the layer shows what the host kernels actually are:

| CPU kernel | calls/token | median per call | total ms/token |
|---|---:|---:|---:|
| `rockchip_quantize` | 227 | 5.8 us | 1.218 |
| `rockchip_cpu_attention` | 28 | 42.0 us | 1.178 |
| **`E_1024_4`** | **282** | **0.9 us** | **1.105** |
| `gated_activation_vector` | 28 | 39.4 us | 1.103 |
| `rockchip_dequantize` | 227 | 2.0 us | 0.715 |
| `E_32_32_2_2` | 28 | 17.5 us | 0.498 |

**`E_1024_4` at 0.9 us per call is pure launch latency**, not arithmetic: it moves 49 KB, which is ~1.6 us at 30 GB/s, and it measures *below* that. **Vectorising its math would save nothing.** The same is true of `quantize` (5.8 us/call against a ~0.45 us arithmetic floor) and `dequantize`. Three of the four largest host kernels are dispatch-bound, so their cost scales with **call count**, not with per-call work.

Splitting `E_1024_4` by duration is decisive:

| bucket | calls/token | ms/token |
|---|---:|---:|
| < 1 us (launch floor) | 167 | 0.121 |
| 1–5 us | 58 | 0.150 |
| **≥ 5 us** | **58** | **0.835** |

**76% of the label is in 20% of the calls.** Tracing those 58 by position: exactly **two per layer at 12–17 us**, each sitting immediately before a `rockchip_quantize` and immediately after `r_1024_4` — i.e. the RMSNorm scale reciprocal preceding quantisation. The other 224 calls per token are sub-5 us launch overhead on tiny tensors.

### The fused kernel for this already exists, but cannot run at decode

`rockchip_norm_quantize` (in `rockchip_norm_quant.py`) already fuses normalise + quantise in one pass, which would remove those 2 × `E_1024_4` **and** the paired `rockchip_quantize` per layer — up to 4 calls per layer, 112 per token.

It is gated off for ChatGLM for two reasons, both now identified:

1. **Hardcoded shape.** `register_norm` and `try_quantize` required `source.shape[-1]==896` and exactly 128 rows — MiniCPM's geometry, not ChatGLM's 4096. **Generalised this session**: the kernel body already took `rows/depth/padded` as parameters, so only the gate and the two entry points needed changing. That edit is in place.
2. **Requires the shared prefill pool.** `try_quantize` returns `None` unless `_current.get() is not None and state.pool.active`, i.e. inside `SharedHostPool.scope()`, which only prefill enters. **Decode uses `AttentionPool`, not the shared pool**, so the fused path still declines.

Verified empirically with `ONPU_NORM_QUANT=1` at decode: **call counts unchanged (282 `E_1024_4`, 227 `quantize`)**, so the fusion did not engage. Decode throughput 4.8280/4.8235 — no change, consistent with the gate declining.

**So the generalisation alone does nothing.** Making it work at decode needs `try_quantize` to run under the decode pool's scope, which is a real change to pool ownership rather than a gate edit. That is the next concrete step, and its ceiling is the two ≥5 us calls plus their paired quantises: at 64–90% pass-through, roughly **1.0–1.4 ms** of the 7.45 ms host total.

## TESTED: eliminating the 2816 tail by raising the 24576 column bound is SLOWER (2026-11-09)

The `2816` tail exists for one reason: `24576 + 2816 = 27392`, and the decode column bound is **24576**. That is a 11.5% overrun. The measured upper bound for removing it was **2.47 ms**:

| | ms/layer | ms/token |
|---|---:|---:|
| today: 24576 tile @31.70 + 2816 tail @25.49 | 3.6278 | 101.58 |
| merged: 112.2 MB in one tile @31.70 | 3.5394 | 99.10 |
| **saving** | **0.0884** | **2.47** |

The `24576` bound appears in **four** places, all of which had to be raised:

| file:line | bound | meaning |
|---|---|---|
| `rockchip.py:166` | decode tile ≤ 24576 | packing width |
| `rockchip_int8.py:132` | quantize rows ≤ 24576 | columns being quantized |
| `rockchip_int8.py:268` | matmul `n` ≤ 24576 at `rows==1` | submission width |
| `rockchip_int8.py:469` | chunk limit 24576 | payload split |

I made all four configurable and ran `--decode-tile-columns 27392` with the bounds raised. It **runs and is bit-exact** (`generated_ids` match), and it does change the packing — a new `1_10240_4096` kernel appears and the 2816 tail drops from 28/token to 2/token.

**But it is slower:**

| arm | decode tok/s |
|---|---:|
| current (24576 + 2816 tail) | **4.8554 / 4.8515** |
| raised bound (one 27392 tile) | **4.7388 / 4.8079** |

The 24576 bound is not arbitrary — it is the width at which the packing, the quantizer and the submission path all agree. Forcing 27392 produces a 10240-wide remainder tile that runs worse than the 2816 tail it replaces.

**Reverted all four bounds.** Tree verified afterwards: 4.8554/4.8515 tok/s, `test_rockchip_int8.py` 11 passed.

### This closes the last blocked lever

The 2.47 ms was the largest item I could still name, and it is now measured to be negative. The inventory is complete:

| lever | ceiling | outcome |
|---|---:|---|
| submit floor (all 227) | +0.87% | 0.1 ms captured of 8.24 ms |
| widen `4096`→`8192` | 0.00 ms | empty — 84 of 112 already merged, attn_out has no partner |
| **eliminate 2816 tail** | **2.47 ms** | **−1.0% (slower), bit-exact, reverted** |
| typical-vs-best spread | 3.73 ms | variance, not code |
| host work (all) | +0.47% | best 0.6 ms in 5 attempts |
| norm+quant fusion | 1.4 ms | segfault at rows=1 |

**No addressable lever remains with positive measured value.**

## The parity target is 31.63 GB/s — measured from RKLLM, and below oNPU's own best kernel (2026-11-09)

Every prior framing of this problem treated the vNPU's deficit as "host work" or "submission overhead". Stating it as a **rate** is both simpler and more actionable.

### Deriving the target from RKLLM's measurement

RKLLM's wall is 198.27 ms, and it must stream the same 5991.6 MB. Its NPU phase is bounded by `[floor, wall] = [177.32, 198.27]`. If RKLLM's non-NPU serial span is comparable to oNPU's measured 8.84 ms:

```
RKLLM 198.27 - 8.84 serial = 189.43 ms of NPU
=> required rate = 5991.6 MB / 189.43 ms = 31.63 GB/s
```

**That is an observed figure, not a projection** — RKLLM demonstrably sustains it on this board.

### The target is inside oNPU's own envelope

| | GB/s |
|---|---:|
| oNPU average today | 30.58 |
| **target (from RKLLM)** | **31.63** |
| oNPU best kernel (`24576_4096`) | **32.25** |
| oNPU fitted per-call asymptote | **32.68** |

**The target sits below oNPU's best kernel and below its converged asymptote.** Parity is not asking for something the hardware has never shown — it is asking for no kernel to be materially worse than the best one already running.

### Where the 4.99 ms sits

Reaching 31.63 GB/s means the NPU phase must fall from 194.43 to 189.43 ms. Attributing the shortfall to each kernel if it reached the `24576` tile's 31.71 GB/s:

| kernel | MB/token | now ms | @31.71 | saving |
|---|---:|---:|---:|---:|
| `24576_4096` | 3021.0 | 95.27 | 95.27 | 0.00 |
| `4096_4096` | 1881.6 | 60.93 | 59.34 | **1.59** |
| `4608_4096` | 529.2 | 17.72 | 16.69 | **1.03** |
| `2816_4096` | 322.0 | 12.48 | 10.15 | **2.33** |
| `4096_1536` | 176.4 | 6.00 | 5.56 | 0.44 |
| `15872_4096` | 65.0 | 2.03 | 2.05 | −0.02 |
| **TOTAL** | | | | **5.37** |

**5.37 ms available against 4.99 ms needed** — parity does not require beating the best kernel, only matching it.

### Why this still does not yield a path

The three drags are `2816` (25.80), `4608` (29.86) and `4096_1536` (29.38). The largest, `2816` at 2.33 ms, is **already measured unimprovable**: raising the 24576 column bound to eliminate it made decode slower (4.7388 vs 4.8554) because the 10240 remainder tile runs worse. The second, `4096_4096` at 1.59 ms, cannot be widened — 84 of its 112 calls are the ffn_down parts that grouping already merged, and the remaining 28 `attn_out` calls have no merge partner.

So the 5.37 ms is real and identifiable, and two of its three components (3.9 ms of 5.37) are each individually closed by measurement.

## The 112 `4096_4096` calls are 84 down parts + 28 attn_out — and the down part is already merged (2026-11-09)

The "2.60 ms from widening `4096_4096` to `8192`" figure I carried for several turns is **not available**. Breaking the 112 calls down by what they actually are:

| component | calls/token | input | mergeable? |
|---|---:|---|---|
| `ffn_down` parts | **84** | same swiglu activation | yes — and **already merged** |
| `attn_output` proj | **28** | attention output | no partner |

**Verification against the measured label:**

| | ms |
|---|---:|
| 28 attn_out @ 30.25 GB/s | 15.53 |
| 84 down parts @ 30.25 GB/s (separate) | 46.60 |
| **sum** | **62.13** |
| **measured `4096_4096` label** | **62.11** |

Exact. So the 62.11 ms label is 15.53 ms of attn_out plus 46.60 ms of down parts.

`ONPU_GROUPED_DECODE_DOWN` already merged the 84 down calls and measured **30.98–31.09 GB/s**, banking **1.10 ms** of label time — which delivered only ~0.1 ms of wall because those parts had slack (see the critical-path mechanism above).

### The remaining 28 calls cannot be widened

`attn_output` is a single projection with one input. There is nothing to pair it with, so it cannot become an `8192` tile. Widening it to the measured 31.57 GB/s would be worth 0.65 ms *if* a partner existed — and none does.

**So the widening route is empty: 0.00 ms available.** My earlier 2.60 ms estimate double-counted the down parts that grouping had already taken, and attributed them to a mechanism (widening) that was never what grouping did.

### Corrected lever inventory — everything is now closed or blocked

| lever | ceiling | status |
|---|---:|---|
| submit floor (all 227) | +0.87% | merges captured 0.1 ms of 8.24 ms |
| widen `4096` → `8192` | **0.00 ms** | **empty — attn_out has no partner, down already merged** |
| `2816_4096` tail | 1.90 ms | **blocked** — needs `n≤8192` lifted; wide-K timed out |
| typical-vs-best spread | 3.73 ms | **not addressable** — thermal/scheduling variance |
| host work | +0.47% | 5 attempts, best 0.6 ms |
| norm+quant fusion | 1.4 ms | **segfault** at rows=1 |

**Every lever with ≥1 ms of potential is now either blocked by a hardware limit or measured to deliver ~10% of its label value.** The only two that would move the needle — lifting `n≤8192` for single-row decode, and eliminating the typical-vs-best spread — are respectively a hardware constraint and a physical variance floor, not code changes.

## The NPU phase decomposed by per-call minimum: the floor is only 4% (2026-11-09)

Fitting `min-time = a + b×MB` across the six kernel shapes (using each kernel's *fastest* observed call, which excludes scheduling noise) gives the tightest decomposition yet:

```
a = 0.0363 ms per call       (per-submission floor)
b = 0.030602 ms/MB           (asymptotic 32.68 GB/s = 96.7% of the 33.79 ceiling)
```

| | ms | share of NPU |
|---|---:|---:|
| submit floor (0.0363 × 227) | **8.24** | **4.2%** |
| weight stream (0.030602 × 5991.6 MB) | 183.35 | 95.8% |
| model total | 191.60 | |
| measured NPU phase | 195.94 | |
| residual | −4.35 (−2.2%) | |

**The per-submission floor is only 4.2% of the NPU phase.** This retires the submission-merging thesis properly: even eliminating *all* 227 submits' floor leaves 187.70 ms of NPU, worth **+0.87%** — and the measured merges delivered 0.1 ms, consistent with only part of that 4.2% being recoverable.

### The remaining loss is "typical slower than best"

Comparing each kernel's median call against its own minimum:

| kernel | min ms | p50 ms | spread | ms/token lost |
|---|---:|---:|---:|---:|
| `4096_4096` | 0.5320 | 0.5434 | 2.1% | 1.27 |
| `24576_4096` | 3.1228 | 3.1669 | 1.4% | 1.32 |
| `4608_4096` | 0.6011 | 0.6326 | 5.2% | 0.88 |
| `2816_4096` | 0.4401 | 0.4454 | 1.2% | 0.15 |
| others | | | | 0.11 |
| **TOTAL** | | | | **3.73** |

### The absolute envelope of this kernel set

| | NPU | GB/s |
|---|---:|---:|
| measured | 195.94 | 30.58 |
| floor removed + every call at its own best | **183.97** | **32.57** |

If *both* were achieved, wall = 192.81 ms → **5.1865 tok/s (+2.82%)**. That is the ceiling of the current kernel set, and it requires two things neither of which any change has achieved: zero submit floor, and every call matching its best-case speed.

**So parity is reachable in principle (+2.82%) but only by extracting the entire 3.4% rate gap plus the 4.2% floor.** The measured merges captured 0.1 ms of the 8.24 ms floor, and no change has touched the typical-vs-best spread, because that spread is thermal/scheduling variance rather than anything addressable in code.

## The general mechanism: label savings pass to the wall only if they are ON the critical path (2026-11-09)

Every disappointing result this session now has one explanation, and it is not "host work is absorbed" (that was wrong) nor "the model over-predicts" (true but vague).

| change | label saving | wall saving | **passed** |
|---|---:|---:|---:|
| pool + WFE | 2.712 ms | 2.450 ms | **90%** |
| attention head slice | 2.461 ms | 1.580 ms | **64%** |
| grouped_down GEMM | 1.100 ms | ~0.100 ms | **~10%** |

The distinguishing property is whether the work sits **between two dependent NPU submissions**:

- **Attention and the pre-submit kernels do.** Attention runs after the attention GEMM and before the output projection — a serial link in the chain. Quantize, `E_1024_4` (RoPE) and dequantize each sit immediately adjacent to an NPU submit. Removing their time shortens the serial chain, and 64–90% of it reaches the wall.
- **The three `ffn_down` parts do not.** They share one input activation and have slack against each other. Merging them into one grouped chain measured **30.98–31.09 GB/s against 30.25** for the separate calls, saving 1.1 ms of label time per token — but only ~0.1 ms of wall, because the merge removed *slack*, not *latency*, and added a `grouped_dequantize` step (6972 calls at 4.7 µs).

### The test to apply before building anything

> Not "how much time does this kernel use" but **"is it between two dependent NPU submits?"**

If yes, expect 64–90% pass-through. If no, expect ~10% and the change is not worth building. This would have correctly predicted the failure of `grouped_down`, `tile8192`, and the submission-merge model, all of which removed time from work that had slack.

### Consequence for the path

By that test, the remaining host labels **are** on the path, so host work is a legitimate target — but the total is only 7.45 ms and no single item exceeds 1.4 ms. Meanwhile the NPU phase is 96% of the token and itself off the roofline by 8.53 ms of recoverable rate (route B).

**Route B remains the one with real mass: 2.60 ms from widening the 112 `4096_4096` calls, already measured at 31.57 GB/s versus 30.25.** But note the grouped chain reached 30.98–31.09 GB/s for the *same* three down parts, so part of that 2.60 ms overlaps what grouping already delivered — the honest incremental expectation is ~1.5 ms, not 2.60.

## The parity budget, stated as a target rather than a decomposition (2026-11-09)

oNPU's NPU phase alone (**195.94 ms**) is already **below RKLLM's entire token** (198.27 ms). That makes the budget trivially clear:

```
oNPU wall   204.78 = NPU 195.94 + host 7.45 + unaccounted 1.39
RKLLM wall  198.27
budget for host+unaccounted = 198.27 - 195.94 = 2.33 ms
currently 8.84 ms  ->  must fall 74%
```

At the measured 90% pass-through, reaching parity needs **7.23 ms of host labels removed — 97% of the 7.45 ms that exists.**

### The three ways parity is actually reachable

| route | assumption | wall | tok/s | vs RKLLM |
|---|---|---:|---:|---:|
| **A. host → 0** | all 7.45 ms removed, NPU unchanged | 197.33 | 5.0676 | **+0.47%** |
| **B. NPU → 32.0 GB/s** | host unchanged, rate +1.42 GB/s | 196.07 | 5.1001 | **+1.11%** |
| **C. both, host halved** | NPU 187.24 + host 3.72 | 192.35 | 5.1988 | **+3.07%** |

**Parity requires EITHER essentially all host work OR ~1.4 GB/s more NPU rate.** Either alone lands under +1.2%, which is inside the ±0.45% soak resolution — so in practice both are needed to have a demonstrable margin.

### Route B is the one never properly attempted

Route A has been worked to exhaustion (five separate attempts, best 0.6 ms). Route B requires lifting the average from 30.58 to ≥32.0 GB/s, i.e. within 0.6% of the best kernel's 32.18. The per-kernel table says exactly where that lives:

| kernel | calls/tok | GB/s | gap to 32.18 | ms recoverable |
|---|---:|---:|---:|---:|
| `4096_4096` | 112 | 30.25 | 1.93 | **3.29** |
| `2816_4096` | 28 | 25.49 | 6.69 | 2.26 (blocked: needs `n≤8192` lifted) |
| `4608_4096` | 28 | 29.70 | 2.48 | 1.20 |
| `4096_1536` | 28 | 29.15 | 3.03 | 0.53 |
| `24576_4096` | 30 | 31.70 | 0.48 | 0.83 |

Total 8.53 ms, of which **5.02 ms is in the three unblocked kernels** — more than the 7.23 ms that route A demanded of host work, and none of it requires touching a dispatcher or a pool.

**The concrete next experiment on route B:** the 112 `4096_4096` calls are the largest single item (3.29 ms). They are all `m=1, n=4096, k=4096`. The qualified contract permits `n ≤ 8192` at `m=1`, so two adjacent independent `n=4096` submissions could be issued as one `n=8192` — which the model says runs at ~31.5 GB/s instead of 30.25. This has not been tried; the grouped-down attempt merged them inside one PC chain (worth 0.6 ms) rather than widening the tile.

### WORKED AND FAILED: the fused norm+quant cannot run at decode (2026-11-09)

I pursued the one remaining live lead and it is now closed. Three separate gates had to be cleared, and the third exposes a real bug rather than a configure.

**Gate 1 — hardcoded shape.** `register_norm`/`try_quantize` required `shape[-1]==896` and 128 rows (MiniCPM's geometry). Generalised: the kernel body already took `rows/depth/padded`, so only the gate and entry points changed. Also relaxed `ndim==2` to accept decode's `(1,1,4096)`.

**Gate 2 — reachability.** Even generalised, `register_norm` was never called: `RockchipRMSNorm.__call__` requires `math.prod(x.max_shape[:-1]) >= 16`, and decode has 1 row, so it falls through to the ordinary `nn.RMSNorm`. `ONPU_CPU_RMS_ALL_ROWS` exists to bypass exactly that condition.

**Gate 3 — the parallel dispatcher is mandatory, not optional.** `try_quantize` requires `SharedHostPool.scope()`, which only prefill enters (decode uses `AttentionPool`). I hypothesised the dispatcher was just an optional accelerator because the generated kernel has a `for(i in 0..4) part()` fallback, and allowed `address=0`.

**That segfaults.** With `ONPU_NORM_QUANT=1 ONPU_CPU_RMS_ALL_ROWS=1` the process dies with SIGSEGV:

```
1332885 Segmentation fault   ONPU_NORM_QUANT=1 ONPU_CPU_RMS_ALL_ROWS=1 ...
```

The generated body partitions by `rows` (`begin = rows*worker/4`), so with `rows==1` three partitions get an empty range and the padding loop writes outside the single row. The `address==0` fallback is only safe when `rows >= 4`. **Reverted.**

### Status

| gate | state |
|---|---|
| 1. hardcoded 896 shape | **cleared** (generalised) |
| 2. reachable at decode | requires `ONPU_CPU_RMS_ALL_ROWS=1` |
| 3. needs shared-pool dispatcher | **blocked — serial fallback segfaults at rows=1** |

The tree is restored and verified: decode 4.8560/4.8410 tok/s, `generated_ids` matching, `test_rockchip_int8.py` 11 passed. The `ONPU_NORM_QUANT` flag remains off by default so the crash is not reachable.

**So the fusion route is closed too, unless the partitioned body is rewritten to handle `rows < 4`.** That is a change to generated C with a segfault history, and its ceiling was only 1.0–1.4 ms of a 6.3 ms gap — a poor risk/reward against a kernel that already crashed once.

### What 64–90% pass-through actually buys, kernel by kernel

| label | ms | wall if removed @64% | @90% |
|---|---:|---:|---:|
| `rockchip_cpu_attention` | 1.350 | 203.69 | 203.34 |
| `rockchip_quantize` | 1.219 | 203.77 | 203.45 |
| `E_1024_4` (RoPE) | 1.106 | 203.84 | 203.55 |
| `gated_activation_vector` | 1.104 | 203.84 | 203.56 |
| `dequantize` | 0.705 | 204.10 | 203.92 |
| `E_32_32_2_2` | 0.499 | 204.23 | 204.10 |
| COPY (all) | 0.874 | 204.32 | 203.76 |
| rest | 0.589 | 204.41 | 204.06 |
| **ALL host** | **7.446** | **199.78** | **197.85** |
| RKLLM | — | 198.27 | 198.27 |

**No single host kernel is worth more than 1.2 ms even at 90% pass-through**, and the largest possible win — deleting all of them — lands at 197.85 ms against RKLLM's 198.27, a 0.21% margin. That is inside the 0.0021 ratio sd of the soak, i.e. not resolvable as a win.

So the corrected position is: host work *is* on the critical path at 64–90%, which un-does the "capped at +1.20%, therefore forget host" reasoning — but the sum of all host work is still only 7.4 ms against a 6.3 ms gap, and no individual item exceeds 1.4 ms. **Host remains a real but individually-insufficient route**, and closing it requires essentially all of it, not one kernel.

## CORRECTION 2: host work is 64–90% on the critical path — "largely absorbed" was wrong (2026-11-09)

An earlier section of this document concluded that host work is "overlapped, not serial", and that host elimination therefore "tops out at +1.20%". **That conclusion is wrong**, and it was reached by conflating two different quantities.

### The conflation

| quantity | value | what it means |
|---|---|---|
| cpu-**time** per token | 0.2889 cpu-s in a 204.78 ms wall | >1 core busy, so *something* parallel runs |
| host-label **wall** time | 7.446 ms | the serial span of those kernels |

CPU-time counts every core-second including the pool's 96% spin, so it exceeds the wall for trivial reasons and says nothing about whether host wall time is on the critical path. Only the wall-span test settles that.

### The wall-span test, on two independent changes

| change | host labels fell | wall fell | **pass-through** |
|---|---:|---:|---:|
| pool + WFE | 2.712 ms | 2.450 ms | **90%** |
| attention head slice | 2.461 ms | 1.580 ms | **64%** |

Two independent measurements, two different mechanisms, both showing the majority of removed host work reaching the wall. **Host work is 64–90% additive, not absorbed.** The earlier "overlapped" reading was an artifact of using cpu-time where wall time was required.

### What this restores, and what it breaks

Corrected ceilings for full host removal from the current 7.446 ms:

| assumption | wall | tok/s | vs RKLLM |
|---|---:|---:|---:|
| 64% pass-through | 199.78 | 5.0054 | **−0.77%** |
| 90% pass-through | 197.85 | 5.0544 | **+0.21%** |

So host elimination is **not** capped at +1.20% by an overlap effect — at 90% pass-through it reaches parity. That reopens the host route, which I had wrongly closed.

But it also breaks the explanation of the seventh change: `grouped_down` removed 0.80 ms of label time and produced ~0.16–0.29%, i.e. only **20–36% pass-through**, far below the 64–90% the other two changes show. That inconsistency is unexplained, and it is the reason the 0.6 ms result cannot be treated as representative.

**Net position: the host route is back open on the arithmetic, but every host kernel reduction actually attempted has delivered 0.6 ms or less.** The two clean data points come from attention, which is the one host kernel large enough for its saving to survive scheduling jitter.

## CORRECTION: both engines overlap their host work — the serial-host story was wrong (2026-11-08)

Earlier sections of this document say oNPU's host work "sits serially on the critical path". That is **refuted** by arithmetic against the physical floor, and the correction matters because it invalidates the plan built on it.

Physical bound: 5.98 GB of INT8 weights stream per token against a 33.79 GB/s LPDDR ceiling, so **no engine on this board can finish a token faster than 176.98 ms**, whatever its tiling.

| test | arithmetic | wall | verdict |
|---|---|---:|---|
| oNPU | floor 177.0 + cpu-time 288.9 = 465.9 ms | 206.13 | **host cannot be serial** |
| RKLLM | floor 177.0 + cpu-time 121.3 = 298.3 ms | 198.29 | **host cannot be serial** |

Total CPU-time per token exceeds the whole wall for *both* engines. Therefore **both overlap host work with NPU execution**; neither serialises it. The old claim held only for the narrow case of the pool win, and that win's gain must be explained another way (most likely bandwidth contention during spinning, which the WFE fix removed — that is a *contention* effect, not a serialisation one).

### The fully populated comparison (64-token, 55 °C, per token)

| | oNPU | RKLLM |
|---|---:|---:|
| decode wall | **206.13** (measured) | **198.29** (measured) |
| NPU phase | **196.30** (measured label) | **176.98 – 198.29** (bounded, not separable) |
| CPU kernels | **8.99** (measured label) | not separable |
| COPY | **0.92** (measured label) | not separable |
| wall − NPU phase | **9.83** | **0.00 – 21.31** |
| NPU phase − physical floor | **19.32** | **0.00 – 21.31** |
| cpu-s per token | **0.2889** (scheduler) | **0.1213** (scheduler) |
| effective cores | **1.30** | **0.60** |

RKLLM is a closed library: it emits no per-phase labels, so its NPU/host split is **not observable from outside**. Writing a single number there would be invention. What *is* provable is the interval, from the physical floor (177.0) to its whole wall (198.29).

### Where the mass actually is

| quantity | ms |
|---|---:|
| engine-to-engine gap | **7.84** |
| oNPU's NPU phase above the floor | **19.32** |
| RKLLM's wall above the floor | **21.31** |

**oNPU's own NPU phase is 19.3 ms above the physical floor — 2.5× the engine-to-engine gap.** The deficit is not primarily "host overhead"; it is that oNPU's *NPU phase itself* is further from the DRAM roofline, while its host work is largely absorbed by overlap.

This also explains the sixth change's null result: if host work is overlapped, removing 1.85 ms of it need not move the wall, which is exactly what was measured. It equally explains why the host-elimination route tops out at +1.20% even in theory (post-slice: 195.94 ms = 5.1035 tok/s).

**Revised path: the lever is NPU-phase efficiency (19.3 ms of headroom), not host elimination (which is largely already hidden).**

## SIXTH CHANGE: 4-way attention head split — implemented, bit-exact, but not an end-to-end win (2026-11-08)

The previous attempt at this failed to compile (it emitted `(lo,hi).first`, which is not valid C) and was reverted. Reimplemented as a **separate** emitter, `_decode_head_slice`, which takes real integer locals `lo`/`hi` so the generated C is valid:

```c
for(int base=lo;base<hi;base+=8) {
      const int kv=base/16;
```

Correctness preconditions encoded in the function: `per` must divide the KV group, so every `[lo, lo+per)` block lies inside one group and one key/value pointer serves it.

**The default whole-group path is provably untouched** — `_decode_heads(32,2,128,512,True)` output is byte-identical to the committed baseline (verified by diffing against the main tree's emitter). The slice body also compiles clean standalone under the project's exact clang flags.

Bit-exactness: pool-off vs pool-on compared at **ctx 16, 64, 128, 256, 512**, all `max|diff| = 0.000e+00`, all finite.

### It removes the host work it targets

| label | KV-group split | head-slice | delta |
|---|---:|---:|---:|
| `rockchip_cpu_attention` | 3.797 | **1.969** | **−1.829** |
| `rockchip_quantize` | 1.646 | 1.634 | −0.012 |
| `gated_activation_vector` | 1.480 | 1.480 | 0.000 |
| `E_1024_4` | 1.501 | 1.475 | −0.025 |
| `dequantize` | 0.945 | 0.952 | +0.007 |
| **CPU+COPY** | **11.982** | **10.132** | **−1.850** |

Nothing else rises — the compensating-slowdown hypothesis is **refuted**. Stand-alone measurement agreed (3.025 → 1.350 = −1.675).

### But it does not show up in decode

Interleaved, temperature-matched, unprofiled, 2 rounds x 2 trials at 56 °C:

| round | head-slice | KV-group | delta |
|---|---:|---:|---:|
| 1 | 4.8172 | 4.8136 | **+0.08%** |
| 2 | 4.8449 | 4.6927 | **+3.24%** |
| median | 4.8311 | 4.7531 | +1.64% |

**Both rounds favour the head slice and the arm ranges are disjoint, but the two rounds disagree by 40x** (+0.08% vs +3.24%). Round 2's KV-group arm at 4.6927 is 2.5% below its own round-1 value of 4.8136, which is a thermal excursion rather than a split effect. So the true effect is somewhere in **0.08% — 3.24%**, and n=2 rounds cannot resolve it. A 55 °C paired soak is required before this is called a win; the median figure of +1.64% is not trustworthy on its own.

**1.85 ms of host work was removed and the wall moved 0.16 ms.** That is the important negative result, and it means the earlier assumption "host work sits serially on the critical path, so removing it must show up" is **not unconditionally true**.

This does not contradict the pool win, which removed 2.86 ms of attention and did show up (+1.17% across two soak pairs). So the relationship between host time and wall time is not simply additive. Candidate explanations, none yet decided:

- The profiled arms runs are not comparable to unprofiled soaks at all — their NPU label reads 262 ms against 196 ms, so a 1.8 ms host delta is inside their noise. **The A/B as configured cannot settle it**, and its unprofiled numbers have unknown spread at n=2.
- Removing host work from a *different* stage may free a core that the NPU driver's interrupt handling was waiting on, so the saving is absorbed rather than realised.
- The critical path may be NPU submission latency rather than total host time.

**Status: implemented, correct, bit-exact, host-work-reducing — but NOT claimed as a win.** A 55 °C paired soak is required before it can be called the sixth win, and no such soak has been run.

## CPU-time accounting, both engines measured the same way (2026-11-08)

Measured with `/proc/<pid>/task/<tid>/stat` utime+stime over the whole process family (`scripts/measure_cpu_time.py`), so the scheduler's own accounting decides, not a timer in user space.

### A. Wall and kernel phases, per token (oNPU at 55 °C, n=3 paired)

| | oNPU | RKLLM |
|---|---:|---:|
| decode wall | **206.13 ms** | **198.29 ms** |
| NPU phase (profiled) | 196.30 | — |
| CPU kernels (profiled) | 8.99 | — |
| COPY (profiled) | 0.92 | — |
| trailing host work (wall − NPU) | 9.83 | — |

RKLLM exposes no per-phase labels (its runtime is a closed library), so its NPU/host split is not decomposable from outside. Only the totals are comparable, and that is enough: **RKLLM's whole 198.29 ms token is faster than oNPU's NPU phase plus a single millisecond.**

### B. Scheduler CPU-time accounting (identical method, 256 output tokens)

| | oNPU | RKLLM |
|---|---:|---:|
| decode tok/s | 4.4993 | 4.9450 |
| median cpu-seconds per wall-second | **1.300** | **0.600** |
| cpu-seconds per token | **0.2889** | **0.1213** |
| ⇒ ms of single-core work per token | **289 ms** | **121 ms** |
| max concurrent CPU threads | 5 | **1** |
| threads seen | 8 | 5 |

**oNPU burns 2.4× the CPU-time per token that RKLLM does**, and spreads it over up to 5 concurrent threads against RKLLM's 1.

### C. Where oNPU's CPU time actually goes

| | cpu-s/token | share |
|---|---:|---:|
| real kernel work (CPU+COPY, profiled) | 0.0099 | **4%** |
| spin / idle-wait by pool workers | 0.2790 | **96%** |

This is the measured form of the earlier WFE finding. The pool's three workers spin on `idle_wait` when they have nothing to do, and because the split gives only 2 of 4 workers real work, most of that spin is pure waste. It costs no throughput only because the spinning threads never touch the critical path — but it is why oNPU's CPU-time metric looks so bad, and it is why `ONPU_HOST_POOL_WFE=1` was necessary: with spinning workers the collateral damage to the *other* kernels was 3.48 ms/token.

### 256-token soak, measured (soak-v7)

Three pairs at 256 output tokens, head slice active:

| pair | oNPU | RKLLM | gap |
|---|---:|---:|---:|
| 1 | 4.5415 | 4.6070 | −1.42% |
| 2 | 4.5499 | 4.6640 | −2.45% |
| 3 | **4.5918** | **4.3360** | **+5.90%** |
| paired median ratio | | | **−1.42%** |

Pair 3 is the **only measurement this session in which oNPU beat RKLLM**, by +5.90%. It should not be claimed as a win, and the reason is visible in RKLLM's own trials:

| pair | RKLLM's five trials |
|---|---|
| 1 | 4.798, 4.689, 4.607, 4.467, 4.369 |
| 2 | 4.812, 4.690, 4.664, 4.457, 4.291 |
| 3 | 4.829, 4.695, **4.336**, 4.258, 4.231 |

RKLLM **declines monotonically within every 5-trial run** (≈4.83 → ≈4.23, a 12% fall as it heats). The median therefore lands on whichever trial happens to sit in the middle, so pair 3's 4.3360 is a sampling artefact of that decline, not a slower RKLLM. The three runs' *first* trials agree to 0.6% (4.798 / 4.812 / 4.829).

**Consequence: the 256-token ratio is not a stable statistic** (sd 0.0455 against 0.0021 at 64 tokens). Only the 64-token soak has the precision to resolve sub-1% effects. The honest 256-token statement is that the gap is **between −2.45% and +5.90% and cannot be resolved further** with this protocol, because RKLLM's intra-run thermal decline is larger than the effect being measured.

| setting | oNPU | RKLLM | gap |
|---|---:|---:|---:|
| 64 tokens (soak-v6) | 4.8832 | 5.0410 | **−3.13%** |
| 256 tokens (soak-v7) | 4.5457 | 4.6355 | **−1.94%** |

**The gap is narrower at 256 tokens than at 64 — the opposite of the retracted claim.** Both engines slow with context (oNPU −6.9%, RKLLM −8.1% from 64 to 256), and RKLLM slows more, so oNPU closes relative ground.

This is a materially better position than the document previously claimed, and it means the 64-token soak is **not** oNPU's most favourable case — it is its *least* favourable one for the gap, because RKLLM still has more headroom to lose.

## RETRACTION: the "−9.01% at 256 tokens" figure was never a matched pair (2026-11-09)

The −9.01% figure quoted throughout this document came from comparing oNPU 4.4993 tok/s (measured by this harness at 256 output tokens) against RKLLM 4.9450 — a number taken from a **different run**. It was never a paired measurement.

Measured properly, both engines in the same 55 °C cold-start pair at 256 output tokens:

| | tok/s | ms |
|---|---:|---:|
| oNPU | 4.5415 | 220.19 |
| RKLLM | **4.6070** | 217.06 |
| gap | **−1.42%** | 3.13 ms |

RKLLM degrades with context too, and much more than the stale 4.9450 implied: 5.0410 at 64 tokens → 4.6070 at 256, a **−8.6%** fall. The old 4.9450 was a single warm-run value, not a 256-token decode median.

So the claim "the gap widens to −9.01% at 256 tokens" is **wrong and is withdrawn**. The measured 256-token gap is **−1.42%**, which is *narrower* than the 64-token gap of −3.13%, because the head slice cut the context-scaling attention cost while RKLLM's own degradation dominates.

This matters for the plan: the "context trap" reasoning that followed from −9.01% (that short-context parity would not hold, that the deficit compounds with context) was built on that error and does not survive. The measured trend is the opposite direction.

## [SUPERSEDED — see the retraction above] The gap widens with context (2026-11-08)

Same machine, same session, measuring 64 vs 256 output tokens:

| | 64 tok out | 256 tok out | change |
|---|---:|---:|---:|
| oNPU tok/s | 4.8513 | 4.4993 | **−7.3%** |
| RKLLM tok/s | 5.0430 | 4.9450 | −1.9% |
| gap | −3.80% | **−9.01%** | — |

**oNPU degrades 3.7× faster per extra token of context than RKLLM.** The cause is structural: CPU decode attention re-reads and re-dots the entire KV window on every token, so its cost grows linearly with context, and that cost sits on the critical path. RKLLM pays almost nothing for the same growth.

This reframes the target. The 64-token benchmark the soak uses is the **most favourable** context for oNPU. At a realistic decode length the deficit is closer to 9% than 4%, so a fix that only closes the 64-token gap would not hold. Attention is therefore both the largest single host label (3.911 ms at 64 tokens, 32%) and the one that compounds.

## Soak-v5 final: n=3, −3.80% (2026-11-08)

Three complete 55 °C cold-start pairs with all five wins active (group=16, vectorised Q8 embedding, vectorised gated activation, attention pool + WFE, fast exp2), five trials per arm:

| pair | oNPU | RKLLM | ratio | gap |
|---|---:|---:|---:|---:|
| 1 | 4.8609 | 5.0430 | 0.9639 | −3.61% |
| 2 | 4.8154 | 5.0540 | 0.9528 | −4.72% |
| 3 | 4.8513 | 5.0400 | 0.9626 | −3.74% |
| **median** | **4.8513** | **5.0430** | **0.9626** | **−3.80%** |

```
oNPU  4.8513 tok/s  206.13 ms
RKLLM 5.0430 tok/s  198.29 ms
gap   −3.80%  (7.83 ms)
paired ratio median 0.9626, spread 0.9528..0.9639 (sd 0.0061)
```

The spread is the tightest of any soak this session (sd 0.0061 against 0.0096 and 0.0157), so the reference is now stable enough to detect sub-1% changes.

Trial detail for pair 1 (trial 0 warmup; NPU drops to 800 MHz from trial 5):

| trial | tok/s | NPU clock |
|---|---:|---|
| 2 | 4.8609 | 1 GHz → 1 GHz |
| 3 | 4.8625 | 1 GHz → 1 GHz |
| 4 | 4.8693 | 1 GHz → 1 GHz |
| 5 | 4.8360 | 1 GHz → **800 MHz** |
| 6 | 4.8304 | 800 MHz → 800 MHz |

The three 1 GHz trials give 4.8625, so clock bucketing moves pair 1 by only 0.03%. `generated_ids` unchanged.

### Session progression

| configuration | tok/s | ms | vs RKLLM |
|---|---:|---:|---:|
| baseline | 4.5099 | 221.73 | −10.57% |
| + group=16 fused GQA | 4.6195 | 216.47 | −8.40% |
| + vectorised Q8 embedding | 4.7281 | 211.50 | −6.24% |
| + vectorised gated activation | 4.7711 | 209.60 | −5.39% |
| + attention pool with WFE | 4.8313 | 206.98 | −4.20% |
| **+ fast exp2** | **4.8513** | **206.13** | **−3.80%** |

**+7.57% total. Gap 22.0 ms → 7.83 ms.** Five wins, all bit-exact, all from reading emitted code and removing redundant or serialised work.

## The remaining budget is the binding constraint (2026-11-08)

The completed 55 °C paired soak (n=3, below) puts oNPU at **4.8313 tok/s (206.98 ms) against RKLLM 5.0390 (198.45 ms) = −4.12%, gap 8.53 ms**, down from 22.0 ms at session start.

Attribution at that point:

| phase | ms |
|---|---:|
| NPU | 196.30 |
| CPU kernels | 8.99 |
| COPY | 0.92 |
| unaccounted (python/dispatch) | 0.27 |
| **wall** | **206.98** |

The remaining CPU+COPY is 9.91 ms and the gap is 8.53 ms, with only 0.27 ms unaccounted — so **deleting essentially the whole CPU phase is both necessary and, by a margin of 1.5 ms, sufficient**. That is a materially better position than the n=2 arithmetic implied, and it makes host-side work elimination a viable route on its own.

### Which side the deficit is on

The NPU phase is **196.30 ms for 5.98 GB = 30.5 GB/s, 90.2% of the 33.79 GB/s LPDDR ceiling**. RKLLM's whole token is 198.45 ms, i.e. 30.1 GB/s. So:

- **oNPU's NPU phase still streams faster than RKLLM's entire token** (30.5 vs 30.1 GB/s).
- If oNPU's NPU phase ran at RKLLM's *own* streaming rate with today's host overhead it would be 210.3 ms = **4.75 tok/s** — still slower.

The deficit is therefore **the host phase, essentially in its entirety**: 9.91 ms of CPU+COPY against an 8.53 ms gap, with only 0.27 ms of dispatch outside it. Removing ~86% of CPU+COPY reaches parity; removing all of it wins by 1.4 ms. NPU headroom (~17 ms against the 33.79 GB/s wall) is a second, independent route, but no tiling change has ever beaten that wall, so the host path is the one to pursue.

### FIFTH WIN: fast exp2 on the gated activation, +0.47% (2026-11-08)

`ONPU_EXP2_FAST_PATH=1` in the measured-best configuration, 2 interleaved temperature-matched rounds at 56 °C, 2 trials per arm per round:

| round | base | fast_exp2 |
|---|---:|---:|
| 1 | 4.7762 | **4.8033** |
| 2 | 4.7858 | **4.8037** |
| median (4 trials each) | 4.7810 | **4.8035** |

**+0.47%**, and the sign is consistent in both rounds with non-overlapping arm values in each.

Attribution from the replay profiles is unambiguous — one kernel moved, everything else is noise:

| label | base | fast_exp2 | delta |
|---|---:|---:|---:|
| **`rockchip_gated_activation_vector`** | **2.469** | **1.481** | **−0.988** |
| `rockchip_cpu_attention` | 3.945 | 3.911 | −0.034 |
| `rockchip_quantize` | 1.636 | 1.635 | −0.001 |
| `E_1024_4` | 1.509 | 1.513 | +0.003 |
| `rockchip_dequantize` | 0.935 | 0.955 | +0.019 |
| `E_32_32_2_2` | 0.667 | 0.668 | +0.001 |
| `E_3424_4` | 0.292 | 0.291 | −0.001 |
| **CPU+COPY** | **13.194** | **12.123** | **−1.071** |

The targeted kernel dropped 40% and nothing else moved. Exactness was verified beforehand at both the normal and the fallback input range (`max abs diff 0.000e+00`, see the section above), so this is a like-for-like swap, not a precision trade.

End-to-end exactness was also checked: all **64 generated ids are identical** across `base` and `fast_exp2` in both rounds.

### Next lead after exp2: quantize costs 12x its arithmetic floor

`rockchip_quantize` is **1.223 ms/token over 227 calls = 5.4 us per call**, i.e. ~8 calls per layer. It is already vectorised (`rockchip_quantize_vector`, `char4` stores), so this is not the scalar-per-lane defect that the four wins exploited.

A decode quantize row is k=4096 floats → 4096 int8, i.e. 1024 float4 loads and 1024 char4 stores. At the A76's 2 float4/cycle that is ~1024 cycles ≈ **0.45 us at 2.256 GHz**. Measured is 5.4 us — **roughly 12x the arithmetic floor**.

That gap is per-call overhead, not math, which means the lever here is **reducing the number of quantize calls** (fusing callers) rather than making each faster. Halving the call count would be worth ~0.6 ms. This is a hypothesis from the timing arithmetic, not yet measured — the direct test is a microbenchmark of one call at the real shape, and it must run when no decode is in flight because it is timing-sensitive.

### Next candidate: the fast exp2 path is bit-exact and reaches the hot kernel (2026-11-08)

The vectorised gated-activation kernel introduced this session calls `rockchip_exp2_vector`, and that helper has **two implementations selected by `ONPU_EXP2_FAST_PATH`, which defaults to 0**:

- **checked** (default): per float4 lane, three NaN/Inf predicate chains, a 5-term polynomial, two power-of-two multiplies and three range selects, all in one dependency chain.
- **fast**: one magnitude test (`|x| >= 125` → fall back to the checked body) then a bit-twiddle exponent adjustment.

Measured cost of the checked path in this kernel: **0.066 ms per call, 28 calls/token, 1.847 ms/token** — about 43 cycles per float4, which is consistent with that serialized chain rather than with any throughput limit.

Exactness was verified directly rather than assumed, at two input ranges:

| input range | identical | max abs diff |
|---|---|---:|
| `|gate|` up to ~48 (normal decode) | **True** | 0.000e+00 |
| `|gate|` up to ~300 (forces the fallback) | **True** | 0.000e+00 |

So the guard makes it exactly equal wherever it engages, and the fallback exactly equal where it doesn't. This is queued as the `fast_exp2` arm in `scripts/run_decode_arms.py`.

## Candidate queue prepared

`scripts/run_decode_arms.py` runs interleaved, temperature-matched single-knob arms so thermal drift cannot favour either side:

| arm | change | hypothesis |
|---|---|---|
| `base` | none | control |
| `fast_exp2` | `ONPU_EXP2_FAST_PATH=1` | the new gated-activation kernel calls `rockchip_exp2_vector`, which defaults to the **checked** variant with three NaN/Inf predicate chains per lane; the fast path range-guards and falls back, so it is exactly equal where it engages |
| `fast_exp2_bits` | `+ ONPU_EXP2_SCALE_BITS=1` | exponent-only power-of-two scaling |
| `no_pool` | pool off | control for the fourth win |

## FOURTH WIN: decode attention moved onto the parked worker pool, −49.5% (2026-11-08)

Attention was the largest remaining label at 5.776 ms/token and it is **compute-bound, not bandwidth-bound**: at ChatGLM's decode geometry (32 query heads over 2 KV heads, dim 128, ctx 512) the kernel needs 29.4 M float4 FMA per token, and the A76 issues 2 float4 FMA/cycle/core at 2.256 GHz. One core therefore bottoms out at 6.51 ms — measured 5.776, i.e. **already at ~113% of the nominal single-core roofline**. There are no redundant FLOPs left to remove: all 32 query vectors are distinct, so the 16-way dot product per KV head is irreducible.

The only lever is core count, and the code had three separate gates keeping it on one core:

| gate | code | why decode failed it |
|---|---|---|
| `parallel` | `rockchip_cpu.py:155` | needs `max_rows>=16`; decode is 1 |
| pool enable | `rockchip_cpu.py:169` | needs `kv_heads>=4` or `ctx>=4096`; ChatGLM is 2 / 512 |
| dispatch | `rockchip_cpu.py:174` | with `kv_heads<4` needs `total>=1024`; ctx 512 never reaches it |

`ONPU_CPU_DECODE_POOL=1` satisfies the last two via `small_kv_pool`, so this was previously tested and measured as **+0.45% (noise)** — and the reason is now known.

### Why the pool measured as noise, twice over

The split is `begin=(kv_heads*g/4)*group`, `end=(kv_heads*(g+1)/4)*group`. With `kv_heads=2` and 4 workers, integer division makes **2 of the 4 workers idle**, including group 0 which the main thread runs:

| worker | head range | status |
|---|---|---|
| 0 (main thread) | [0,0) | **idle** |
| 1 | [0,16) | works (kv 0) |
| 2 | [16,16) | **idle** |
| 3 | [16,32) | works (kv 1) |

Worse, the three idle workers **spin** (`idle_wait` defaults to `spin()`). Measured decomposition against pool-off, at matched 57 °C:

| arm | attention | everything else | CPU+COPY | decode |
|---|---:|---:|---:|---:|
| pool off | 5.776 | 6.843 | 12.619 | 4.7317 |
| pool on, spin | 4.096 (−1.680) | **10.324 (+3.481)** | 14.420 | 4.4494 |
| pool on, WFE | **2.917 (−2.859)** | 6.853 (**+0.010**) | **9.770** | **4.7869** |

(A repeat at matched temperature reproduced it: attention 5.784 → 3.025 ms/token, CPU+COPY 12.554 → 9.907.)

Spinning workers steal memory bandwidth from the main thread's bandwidth-bound kernels — `dequantize` +99%, `quantize` +28%, RoPE +50%, copies +78%. Switching the workers to `wfe` removes the collateral entirely: **every other label stays within 0.06 ms**. (Removing the main-thread CPU4 pin instead made things far worse — CPU+COPY 12.6 → 28.4 — so the pin is load-bearing and was left alone.)

### Result

| arm | tok/s | ms |
|---|---:|---:|
| baseline | 4.7317 | 211.34 |
| **pool + WFE** | **4.7869** | **208.89** |

Reproduced interleaved at 57 °C: **4.7448 → 4.7797 (+0.74%)**. Attention label 5.776 → 2.917 ms/token (exactly 2× from the 2 live workers), CPU+COPY 12.619 → 9.770.

Bit-exact: `decode_attention` compared pool-off against pool-on at ctx 16, 64, 128, 256 and 512, **`max|diff| = 0.000e+00` at every length**.

Enabled by `ONPU_CPU_DECODE_POOL=1` (already plumbed) plus `ONPU_HOST_POOL_WFE=1` (already plumbed). No code change was required — the two knobs existed; what was missing was the measurement showing one of them is mandatory alongside the other.

## Committed: three wins, and the 55 °C soak, n=3 (2026-11-08)

Two commits on branch `oNPU`:

```
f36666959 perf(rockchip): fuse GQA decode heads past the 8-head cap
6d7fe9196 perf(rockchip): vectorise CPU gated activation and Q8 embedding dequant
```

All four touch points verified present in `HEAD`: `ONPU_CPU_GROUP_MAX` (rockchip_cpu.py), `sigmoid_pair_vector` (rockchip_sigmoid.py), `ONPU_VECTOR_SIGMOID` (model.py), and the real `cpu_q8_embedding` report value (benchmark_inference.py). CPU tests on the committed tree: 14 passed, 6 skipped, 8 subtests.

**55 °C cold-start soak with all three enabled** (`runs/soak-v3-20261108-v1`, three complete pairs, five trials per measurement):

| pair | oNPU | RKLLM | gap |
|---|---:|---:|---:|
| 1 | 4.8007 | 5.0550 | −5.03% |
| 2 | 4.7711 | 5.0460 | −5.45% |
| 3 | 4.7072 | 5.0540 | −6.86% |
| **median** | **4.7711** | **5.0540** | **−5.60%** |

```
oNPU  4.7711 tok/s  209.60 ms
RKLLM 5.0540 tok/s  197.86 ms
gap   −5.60%  (11.73 ms)
paired ratio median 0.9455, spread 0.9314..0.9497 (sd 0.0096)
```

### Session total

| configuration | tok/s | vs RKLLM |
|---|---:|---:|
| baseline | 4.5099 | −10.70% |
| + group=16 fused GQA | 4.6195 | −8.53% |
| + vectorised Q8 embedding | 4.7281 | −6.38% |
| **+ vectorised gated activation** | **4.7711** | **−5.60%** |

**+5.79% total, gap reduced from 22.0 ms to 11.73 ms, all three fixes bit-exact.**

### The budget, tightened by the n=3 reference

RKLLM's whole token is **197.86 ms**; oNPU's NPU-only phase is **194.80 ms**. So the entire remaining slack is **3.06 ms**, and the CPU+COPY phase currently costs 12.58 ms. **76% of it must go.** This is stricter than the earlier n=2 arithmetic (which allowed 9.38 ms) and is the number to plan against.

## THIRD REAL WIN: the SwiGLU elementwise vectorised, +1.20% (2026-11-08)

`E_3424_4` was never reachable by any flag, and the reason is a chain of three gates that all fall through:

| layer | gate | result at decode |
|---|---|---|
| `rockchip.py:745` fusion select | `(512<=depth<=12288 and packed==1) or wide_swiglu_supported(...)` | wide passes → `RockchipInt8SwiGLUFeedForward` **is built** (28 blocks) |
| `gelu_ffn.py:510` its `enabled()` | `(packed==1 and ...) or wide and not decoding` | packed==2 fails, `wide` is prefill-only → **False** |
| `rockchip_int8.py:696` `_packed_enabled` | `packed==1` | packed==2 → **False** |
| `model.py:256` | fallthrough | `gated_activation(gate, up)` |

So decode executes the plain eager chain at **`model.py:71`**:

```python
return gate * (gate * alpha).sigmoid().contiguous() * (up + up_bias)
```

That `.sigmoid()` on a `(1,1,13696)` float tensor lowers through the generic CPU renderer to the generated kernel `E_3424_4` — scalar per lane, three NaN/Inf predicate chains repeated for each of the four lanes, exponential polynomial expanded four times. **No flag in `rockchip_int8.py` or `rockchip_gelu_ffn.py` can reach it**, which is why `ONPU_FUSED_GATE_MUL` measured as a no-op.

**The fix** is a float4 custom kernel, added as `sigmoid_pair_vector` in `rockchip_sigmoid.py`, which computes `gate * sigmoid(gate) * up` in one pass and is wired into `gated_activation` behind `ONPU_VECTOR_SIGMOID`.

Exactness: standalone comparison against the eager chain gives `max abs diff = 0.000e+00`.

| arm | tok/s | ms | FFN elementwise |
|---|---:|---:|---|
| eager `.sigmoid()` | 4.6848 | 213.45 | `E_3424_4` 4.661 ms |
| **vectorised** | **4.7409** | **210.93** | `E_3424_4` 0.214 + new kernel 1.847 = **2.061 ms** |

**+1.20% (2.52 ms/token), ranges separated.** The net FFN elementwise cost fell 4.661 → 2.061 ms.

Note 0.214 ms still lands on `E_3424_4`, so the `*up` multiply is still being done separately by the eager tail; fully fusing it would recover up to that much more.

Three wins now, all bit-exact, all from inspecting emitted code rather than toggling flags: group=16 fused GQA (+2.43%), vectorised Q8 embedding (+1.82%), vectorised gated activation (+1.20%).

## MEASURED: the interleaving hypothesis is refuted (2026-11-08)

The claim "RKLLM hides its CPU work with 3 threads while oNPU serialises" was flagged as inference, so it was measured with a tracer-free method: sample `/proc/<pid>/task/*/tid/stat` utime+stime for the whole process family and compute CPU-seconds per wall-second. Values above 1.0 prove genuine multi-core execution; the kernel scheduler's own accounting cannot be distorted by an `LD_PRELOAD` shim.

| metric | oNPU | RKLLM |
|---|---:|---:|
| median cpu-seconds per wall-second | **1.25** | **0.20** |
| mean | 1.27 | 0.27 |
| max | 9.05 | 1.40 |
| max active threads | **8** | 1 |
| threads seen | 24 | 9 |
| samples above 1.2 cores | **52%** | 3% |

**oNPU runs MORE concurrent CPU work than RKLLM, not less** — 1.25 cores sustained against RKLLM's 0.20. The interleaving hypothesis is therefore refuted outright.

That also means the earlier "RKLLM's NPU is busy only 15.3%" reading was indeed a tracer artifact, but the correction points the opposite way from what I assumed: RKLLM is **not** doing heavy concurrent CPU work. Its CPU-seconds-per-wall of 0.20 says it spends most wall time with essentially **no** userspace CPU activity — consistent with a runtime that submits a job and waits, with little host work between submissions.

So the honest statement of why RKLLM wins is now narrower than before: **it simply has less host work to do per token**, not that it overlaps more of it. oNPU's 17.6 ms CPU phase is real work that RKLLM does not perform at comparable cost — 1.25 cores busy for ~200 ms is roughly 250 ms of CPU-time per token, versus RKLLM's ~40 ms.

That reframes the remaining path again: not concurrency, but **doing less CPU work per token**. Which is exactly what the two wins this session did (group=16 removed 15/16 KV re-reads; vectorised Q8 removed scalar dequant). Both cut work, neither added overlap — and they are the only two things that have worked.

## COMBINED CONFIG measured at 55 °C: −6.21% (2026-11-08)

The two wins had only ever been measured separately. Now together, temperature-matched, three clean pairs across two soak runs:

| pair | oNPU | RKLLM | gap |
|---|---:|---:|---:|
| 1 | 4.7267 | 5.0410 | −6.24% |
| 2 | 4.7281 | 5.0220 | −5.85% |
| 3 | 4.7299 | 5.0500 | −6.34% |
| **median** | **4.7281** | **5.0410** | **−6.21%** |

```
oNPU  4.7281 tok/s  211.50 ms
RKLLM 5.0410 tok/s  198.37 ms
gap   −6.21%  (13.13 ms)
```

Progress within this session, all bit-exact:

| configuration | tok/s | vs RKLLM |
|---|---:|---:|
| baseline before fixes | 4.5099 | −10.54% |
| + group=16 fused GQA | 4.6195 | −8.36% |
| **+ vectorised Q8 embedding** | **4.7281** | **−6.21%** |

The gap has closed from 22.0 ms to **13.13 ms** — a 40% reduction — with two changes, both verified exact, both found by inspecting the emitted kernel rather than by toggling flags.

Two soak runs already aborted on a clock-integrity check that sampled `cur_freq`/CPU6 during the driver's settling window and saw a transient dip. That check now retries six times over 30 s before aborting, which is what produced three usable pairs instead of one.

## SECOND REAL WIN: both unattributed kernels identified, and one was 539x slow (2026-11-08)

The two kernels were never identified because hooking `KernelInfo` failed. They were recovered instead from the **JIT cache** — `~/.cache/tinygrad/cache.db` table `compile_clang_obj_arm64_native_24` stores the emitted C keyed by source, and both function names appear there verbatim.

### `E_3424_4` — the SwiGLU elementwise, vectorised load + **scalar per-lane math**

```c
void E_3424_4(float* restrict data0_13696, float* restrict data1_24576) {
  for (int Lidx0 = 0; Lidx0 < 3424; Lidx0++) {
    float4 val0 = *((float4*)((data1_24576+alu0)));   // vector load
    float alu1 = (val0[0]*-1.4426950216293335f);      // then SCALAR lane 0
    ... 6 scalar ops incl. NaN/Inf compares and selects ...
    then the same for val0[1], val0[2], val0[3]
```

It loads a `float4` and then processes each lane as a scalar with a full NaN/Inf check chain. That is why it cost 27.5 cycles/element, and why `ONPU_EXP2_FAST_PATH` never changed it — that flag rewrites `_vector_exp2_source`, and this kernel is generated elementwise code that does not use it.

### `E_128_32_64_4` — the Q8 embedding dequant, scalar — **and the fix existed in the tree**

```c
void E_128_32_64_4(__fp16* data0_1048576, int* data1_1, unsigned char* data2_282984448)
```

`data1` is one token id and `data2` is the 283 MB Q8_0 table: this is the embedding row dequantizer, running **scalar byte-at-a-time** with four predicate chains per 4 outputs. `rockchip_embedding.py` already contains a reviewed vectorised version (`cpu_packed_q8_embedding`, using `F4/C4/H4` and `__builtin_convertvector`), but the benchmark hardcoded `cpu_q8_embedding: False` in its report and never passed `--cpu-q8-embedding`.

### Measured

| arm | tok/s | ms/token | vs RKLLM |
|---|---:|---:|---:|
| scalar embedding dequant (current) | 4.6044 | 217.18 | −8.89% |
| **`--cpu-q8-embedding` (vectorised)** | **4.6883** | **213.30** | **−7.23%** |

**+1.82% (3.88 ms/token), ranges separated.** Per-kernel: `E_128_32_64_4` 2.696 ms → `cpu_packed_q8_embedding` **0.005 ms**, a 539x reduction on that kernel, and it was 15% of the CPU phase.

Exactness verified: both arms produce a single id-set and the **full 64-token ids match exactly**.

Also fixed: the report line now reads `args.cpu_q8_embedding` instead of hardcoding `False`, so the artifact records which path ran — the same class of provenance bug as the v4 wrong-tree failure.

## Correction: the thread structure is verified, the timing story was not (2026-11-08)

The previous entry claimed RKLLM's three threads overlap its CPU work. The **thread structure is verified**; the timing inference was wrong and is retracted here.

Verified from the traces:

| engine | tids | submits | per token | core_mask |
|---|---|---:|---:|---|
| RKLLM | 11191 / 11290 / 11291 | 14,112 each | 168 (56 GEMMs × 3 cores) | 1 / 2 / 4 |
| oNPU | 189453 | 14,301 | 227 | 7 |

RKLLM fans one GEMM onto three cores from three threads; oNPU issues one three-core job from one thread. That is solid.

**What does not hold is the timing.** Per-thread duty cycle is only ~13% (median inter-submit gap 5.5 ms), and the union of all RKLLM ioctl spans is **15.3%** of its timeline — 38.8 ms busy per token against a 253 ms traced span and a 198 ms clean wall. A machine streaming 5.98 GB in 198 ms cannot be 85% idle. **The tracer records RKLLM's submit counts faithfully but not its timing**, most likely because the replay issues submits through a path the interposer does not wrap. So the interleaving claim is inference, not measurement, and should not be used as the basis for the path.

### Why mirroring it is not available anyway

A three-core GEMM is a single ioctl by construction — `task_number=self.tasks`, one `task_obj_addr`, one `core_mask`. To match RKLLM's shape oNPU would need three separate ioctls with `core_mask` ∈ {1,2,4} and its own 8192-wide slice, from three threads. That means 84 submits/token for gate+up instead of 28, at 8192 instead of 24576 wide.

And the size-dependent rate fit says that costs throughput:

| gate+up dispatch | per-layer cost |
|---|---:|
| 1 × 24576-wide | 3.234 ms |
| 3 × 8192-wide | 3.420 ms (**+5.8%**) |

So threaded dispatch would have to save **more than 17.4 ms of CPU** to break even — and the entire CPU phase is only 17.6 ms. On this arithmetic it is at best a wash.

### What the path actually requires

| route | ms | tok/s | vs 5.0535 |
|---|---:|---:|---|
| CPU+COPY fully hidden | 194.88 | 5.1315 | **+1.54%** |
| CPU hidden, COPY stays | 195.76 | 5.1082 | +1.08% |
| CPU reduced 75% | 200.17 | 4.9959 | −1.14% |
| CPU reduced 50% | 204.57 | 4.8883 | −3.27% |

**88% of the 17.62 ms CPU phase must be removed.** Partial reduction cannot work, and the one structural mechanism available (splitting for threads) costs 5.8% of NPU throughput while chasing a phase that is only 17.6 ms wide. I do not currently have a mechanism that clears that bar.

## Why RKLLM wins: three submitter threads vs one (2026-11-08)

The question "why can RKLLM win on decode" now has a trace-backed answer.

**At the wall level the streaming speeds are the same.** Both engines move ~5.98 GB per token:

| | ms | GB/s |
|---|---:|---:|
| oNPU NPU-only | 194.88 | **30.67** |
| RKLLM whole token | 197.88 | **30.20** |
| oNPU whole token | 215.30 | 27.76 |

RKLLM's **entire wall** runs at essentially oNPU's **NPU-only** rate. It finishes the token with almost nothing added on top; oNPU adds **18.50 ms**.

**The trace shows how.** Decode submits, by thread id:

| engine | threads issuing submits | submits each | core_mask |
|---|---|---:|---|
| RKLLM | **11191, 11290, 11291** | 14,112 | 1 / 2 / 4 |
| oNPU | **189453** (one) | 14,301 | 7 |

- **oNPU**: a single thread does prepare → submit → **block** → prepare → … The 17.616 ms CPU phase is strictly serial with NPU execution; nothing else can run while it waits.
- **RKLLM**: three threads, one per NPU core. While thread A is blocked on core 1, threads B and C are preparing the next activations. Its CPU work is spread three ways **and** overlapped with NPU execution by construction. Consistent with 14,078 / 14,112 decode groups having all three cores live at once.

**So RKLLM's advantage needs no fence, no async ioctl, and no kernel change.** RKLLM's submits are blocking too (ioctl/driver 1.017) — the concurrency comes purely from having three independent blocking submitter threads, each driving one core.

This reframes the whole investigation. The eight null flags all tried to *shrink* the CPU phase. The measured requirement is that it must *disappear* from the critical path — and the one mechanism that demonstrably achieves that on this hardware is per-core threaded dispatch, which is exactly what RKLLM does and oNPU does not.

The earlier note that "mirroring RKLLM requires a dispatch-layer rewrite because `_matmul_parts` caps n ≤ 8192×cores" is still true for the *single-job* design: one `core_mask=7` job cannot be split across three independent threads while remaining one job. A threaded design would need three separate narrow submissions plus host-side coordination — which is a real restructuring, not a flag. But it is now the *only* remaining hypothesis with a measured mechanism behind it, and unlike the earlier rate/tiling attempts it directly targets the 18.50 ms that actually constitutes the deficit.

## The CURRENT BEST measured at 55 °C cold-start (2026-11-08)

Earlier comparisons were unfair: RKLLM's 5.0510 came from a 55 °C cold-start soak, while oNPU's 4.6195 came from an in-session run at 58–62 °C. Both are now measured under the identical protocol — cooled to 55 °C before every measurement, five trials each, paired.

| pair | oNPU | start °C | RKLLM | start °C | gap |
|---|---:|---:|---:|---:|---:|
| run1 #1 | 4.6601 | 55 | 5.0500 | 55 | −7.72% |
| run2 #1 | 4.6293 | 55 | 5.0570 | 55 | −8.46% |
| **median** | **4.6447** | | **5.0535** | | **−8.09%** |

```
oNPU  4.6447 tok/s  215.30 ms
RKLLM 5.0535 tok/s  197.88 ms
gap   −8.09%  (17.42 ms)
```

Two pairs were lost to the clock-integrity check, which I then fixed: it tested `cur_freq`, and the rknpu driver lowers that to 800 MHz under thermal load regardless of `min_freq`. That clamp costs only ~0.5%, so aborting on it discarded completed measurements. The check now tests `min_freq` (the pin itself), not `cur_freq` (the live clamp).

### The path, now computed against the correct reference

Attribution (replay-internal, clock-verified): NPU 194.876 (91.3%), CPU 17.616 (8.3%), COPY 0.886 (0.4%).

| route | ms | tok/s | vs 5.0535 |
|---|---:|---:|---|
| **NPU only (CPU+COPY fully hidden)** | **194.88** | **5.1315** | **WIN +1.54%** |
| CPU+COPY halved | 204.13 | 4.8989 | −3.06% |
| CPU halved only | 204.57 | 4.8883 | −3.27% |
| remove `E_3424_4` (4.667) | 208.71 | 4.7913 | −5.19% |
| remove `E_128_32_64_4` (2.707) | 210.67 | 4.7467 | −6.07% |
| remove both | 206.00 | 4.8543 | −3.94% |
| CPU −25% | 208.97 | 4.7853 | −5.31% |

**Only complete elimination of the CPU+COPY phase wins.** Every partial route loses — even removing both largest elementwise kernels leaves a 3.94% deficit. Because the CPU phase is 17.616 ms spread across eight labels with the largest at 4.667, and halving it buys just 8.8 ms against a 17.42 ms gap, **incremental CPU optimisation cannot reach parity**. The requirement is essentially the whole CPU phase, which means overlapping it with NPU execution, not shrinking it.

That is the single finding that determines the path: the target is *overlap*, and the only mechanism with an identified shape is host/NPU concurrency — which is why the CPU-shrinking approach (eight flags, all null) kept failing.

## `E_128_32_64_4`: characterised but not yet attributed (2026-11-08)

The largest single-call CPU cost after attention: **2.707 ms/token in one kernel invocation**, 47% of the entire attention phase.

Established by measurement:

| property | value | how |
|---|---|---|
| calls | **1 per token** | 186 calls / 186 tokens |
| cost | 2.707 ms, **stable** | 2.7073 (tokens=64) vs 2.7106 (tokens=8) |
| work | 262144 elements | 128 × 32 × 64 |
| per element | 23.3 cycles | — |

The `--tokens 8` run is the informative one: **call count tracks tokens, not requests**, and per-call cost does not change with token count. So it is a genuine per-token kernel over a fixed-size operand, not a per-request setup cost and not a function of the decode length.

Not yet attributed. `cpu_q8_embedding` is disabled in this benchmark (`cpu_q8_embedding: False` in the artifact), so it is not the embedding path. The two candidate identities — a padded logits pass (262144 = 65536 × 4 = vocab rounded to 2¹⁶, × float4 lanes) and a fixed-size unpack — are distinguishable only by adding a distinct `KernelInfo` label to the candidate and re-profiling. That has not been done, and I should not claim either.

At 23.3 cycles/element a store-bound pass would be ~4× cheaper, so there is plausible headroom, but the kernel's identity must come first.

## Resolved: the fused SwiGLU pack cannot run at decode (2026-11-08)

The open question was "which label carries the fused SwiGLU pack". Answer: **none, because it never runs at decode.**

The pack kernel is named `rockchip_int8_swiglu_pack`. Grepping the replay label list for `swiglu` or `pack` returns **zero hits** in both the group=8 and group=16 profiles. The reason is in `enabled()`:

```python
and ((len(joint.packed)==len(joint.scales)==1 and 512<=self.down.depth<=12288) or wide and not decoding)
```

ChatGLM's gate+up is 27392 wide with `tile_columns=24576`, so it packs into **2 tiles**, not 1 — the first branch fails. The alternative branch is `wide and not decoding`, and `wide` is explicitly **prefill-only**. So at decode:

- branch 1 fails on `len(joint.packed)==2`
- branch 2 is excluded by `not decoding`

**No SwiGLU fusion is possible at decode.** The work happens in unfused elementwise kernels.

### And `E_3424_4` is not the FFN either

Four measurements now pin it down:

| observation | value |
|---|---|
| calls | 28/token (one per layer) |
| extent | 3424 × 4 = 13696 floats |
| vs `--fused-swiglu-ffn` | 4.667 vs 4.663 — **unchanged** |
| vs `ONPU_EXP2_FAST_PATH` | 4.657 vs 4.665 — **unchanged** |

Since it is unaffected by the FFN flag it is not the pack, and since it is unaffected by the exp2 flag it contains **no exp2/sigmoid**. Its 27.5 cycles/element is therefore a quantize-style chain, not an activation.

Because the CPU labels sum exactly to the 17.616 ms total, there is no hidden additional label: whatever silu exists at decode is inside these same kernels and is not exp2-vectorised. Exploiting it would need a new fused kernel (silu × quantize in one pass), which is a genuine code change rather than a flag — and the exp2 A/B already showed the activation is not where the time goes.

## SwiGLU and the second elementwise label: no redundant-load win (2026-11-08)

After the group=16 attention win, the same load-reuse analysis was applied to the two remaining large CPU labels. **Neither has the redundancy that attention had.**

**`E_3424_4` — 4.667 ms/token.** `3424 × 4 = 13696`, exactly the down-projection input width, and it runs once per layer. It was the obvious SwiGLU candidate.

Bound check: 383,488 elements over 4.667 ms = **12.17 ns/element = 27.5 cycles**, or **109.8 cycles per float4 group**.

That looked like a 3–4× gap against a ~25–30 cycle floor, so two hypotheses were tested:

| hypothesis | test | result |
|---|---|---|
| slow scalar fallback | source inspection | **refuted** — it is fully `float4`-vectorised with `int4` loads |
| checked exp2 NaN/Inf path | A/B `ONPU_EXP2_FAST_PATH` 0 vs 1 | **refuted** — `E_3424_4` is 4.657 vs 4.665, unchanged |

The second result is the informative one: the exp2 source genuinely differs between arms (923 → 1560 bytes, different SHA), yet `E_3424_4` did not move at all. **So `E_3424_4` does not use `rockchip_exp2_vector`** — it is not the SwiGLU pack, but a different generic elementwise kernel (consistent with a 4-way K-group amax/scale/round pass). Its 109.8 cycles/float4 is therefore measuring a quantize-style chain, not a sigmoid.

**`E_128_32_64_4` — 2.707 ms/token**, once per token, `128 × 32 × 64 = 262144` elements. At 15.6 ns/element this is also slow per element, but it is called once per token rather than 28 times, so even eliminating it entirely is worth 2.7 ms against an 18.5 ms gap.

There is **no 16× re-read pattern** in either label: attention's redundancy came from query heads sharing a KV head, and neither elementwise kernel has an analogous multiply-referenced operand.

### Where this leaves the CPU phase

| label | ms/token | status |
|---|---:|---|
| `rockchip_cpu_attention` | **5.776** | **fixed**: 10.769 → 5.776 (−46.4%) via group=16 |
| `E_3424_4` | 4.667 | vectorised, exp2-independent; no redundancy found |
| `E_128_32_64_4` | 2.707 | once/token; small absolute value |
| quantize/dequantize | 1.913 | ~4 µs/call already |
| rest | 2.553 | small |
| **CPU total** | **17.616** | was 22.587 |

The CPU phase is now 17.6 ms, down 4.97 ms from the attention fix. The next-largest item is `E_3424_4` at 4.667 ms, and both plausible mechanisms for it have been refuted by measurement.

## FOUND: the fused GQA decode path was gated out at group=16 — +2.41%, bit-exact (2026-11-08)

The 10.919 ms attention phase was not thread-bound (the pool test proved that). It was **redundant KV traffic**.

ChatGLM3-6B decode has 32 query heads over 2 KV heads, so **16 query heads share each KV head**. The kernel has a fused path (`_decode_heads`) that loads each KV row *once* and does all 16 dots against it. Its gate was:

```python
if decode_grouped and max_rows==1 and 1 < heads//kv_heads <= 8
```

`heads//kv_heads == 16`, so **`16 <= 8` is False and the fused path was never taken.** Decode fell through to the generic per-head loop, which re-reads the same KV row once per query head:

| | KV read per token | over 28 layers |
|---|---:|---:|
| generic loop (16 reloads) | 8.4 MB/layer | **234.9 MB** |
| fused `_decode_heads` (1 load) | 0.524 MB/layer | **14.7 MB** |

Raised the cap behind `ONPU_CPU_GROUP_MAX` (default now 16) and measured A/B on hardware, clocks pinned, 2 measured runs each, repeated twice:

| arm | tok/s (4 runs) | median | wall |
|---|---|---:|---:|
| group=8 (current) | 4.5101 4.5098 4.5032 4.5178 | **4.5099** | 221.73 ms |
| group=16 (fused) | 4.6203 4.6184 4.6168 4.6186 | **4.6185** | **216.52 ms** |

**Gain: +2.41% (5.21 ms/token). Ranges are fully separated** (A ≤ 4.5178 < 4.6168 ≤ B), unlike every previous null result.

Verification:

- **Bit-exact**: `generated_ids` identical between arms; a standalone attention comparison at group 8 vs 16 gave `max abs diff = 0.000e+00`.
- **Attention cost**: 0.3846 → **0.2063 ms/call**, a **−46.4%** reduction — consistent in size with eliminating 15/16 of the KV re-reads.
- CPU suite: 15 passed, 6 skipped, 8 subtests.

This is the first lever in the entire investigation to produce a positive, reproducible, exact gain. Every earlier attempt targeted the NPU (null, negative, or hardware-rejected) or CPU threading (null); this one targeted redundant memory traffic inside the CPU attention kernel.

### Updated forecast

| | tok/s | ms | vs RKLLM 5.0510 |
|---|---:|---:|---:|
| oNPU before (group=8) | 4.5099 | 221.73 | −10.71% |
| **oNPU now (group=16)** | **4.6185** | **216.52** | **−8.56%** |
| RKLLM 55 °C paired | 5.0510 | 197.981 | — |

The gap narrows from −9.79% to **−8.56%**. It is a real step, and it validates the replay-internal attribution: the CPU phase was the right target, and within it, memory reuse rather than thread count was the actual lever.

## CPU attention: why the pool cannot help at context 512 (2026-11-08)

The CPU phase is 22.744 ms/token with `rockchip_cpu_attention` at **10.919 ms (48%)**, running at 21.5 GFLOP/s against a 72.2 GFLOP/s four-core NEON ceiling — 29.8% utilised. That looked like the one lever with real headroom, so it was tested properly.

**Why the existing flag never worked.** `ONPU_CPU_DECODE_POOL` did route to `small_kv_pool=True`, so the *outer* gate passed:

```
kv_heads>=4  OR  (kv_heads>=2 AND (context>=4096 OR small_kv_pool))
```

but the *inner* dispatch gate rejected it:

```python
if total >= (1024 if kv_heads<4 and not small_kv_pool else 16)
```

ChatGLM3-6B decodes at **context 512** with **kv_heads=2**, and `512 < 1024`. So the pool was entered and immediately fell through to `attention_part(...,0,heads)` — **single-threaded**. Every earlier `ONPU_CPU_DECODE_POOL` measurement was therefore testing an inactive path, and the reported −0.4% was noise on a no-op.

**Tested by lowering the threshold.** Added `ONPU_CPU_POOL_MIN_KEYS` so the gate can be moved, then measured A/B on hardware (clocks pinned, 2 measured runs each):

| arm | decode tok/s | wall ms | attention µs/call |
|---|---:|---:|---:|
| A baseline (pool rejected) | 4.4980 | 222.32 | 389.5 |
| B pool engaged at 512 keys | **4.5181** | 221.33 | **384.1** |
| delta | **+0.45%** | −0.99 ms | −1.38% |

**The 1024-key threshold was correct.** Engaged at 512 keys the four-way head split saves only 5.4 µs per call, because spread over 32 heads each worker gets 8 heads × 512 keys — too little work to amortise `pthread_create`/`pthread_join`. The +0.45% is inside the noise band and does not justify the change; the default stays at 1024.

So attention's 29.8% of NEON peak is **not** a parallelism failure. It is the cost of the softmax and the fp16 cache reads, which threading does not address. This closes the last CPU-side lever that had apparent headroom.

## The host path, measured inside the replay — and a 2.1x correction to the CPU phase (2026-11-08)

The `ONPU_REPLAY_PROFILE` path times every label *inside* native replay, which is where the submits actually happen (`RockchipMatmul.__call__` accounts for only 11 of 227 submits/token — the rest are issued by the captured C replay). That makes this the correct instrument for the host half, and it produced the tightest attribution in the investigation.

Over **123 tokens**, clocks pinned (NPU 1 GHz, CPU6 2256000, DMC 2112):

| bucket | ms/token | share |
|---|---:|---:|
| NPU labels | 194.876 | 89.2% |
| **CPU labels** | **22.744** | **10.4%** |
| COPY | 0.886 | 0.4% |
| **total profiled** | **218.506** | |
| measured wall | 221.970 | |
| **residual** | **3.464** | **1.6%** |

A 1.6% residual is the first time the decomposition has closed without a large unexplained term.

### The 10.704 ms CPU figure was wrong by 2.1x

Earlier entries used `59.185 ms measured at CPU6 = 408 kHz, scaled by 408/2256 = 10.704 ms`. Measured **directly** at CPU6 = 2256000 the CPU phase is **22.744 ms**. Scaling by CPU6 alone was invalid: attention runs across several cores and CPU6 does not represent them. The implied effective clock is 1062 kHz, not 2256.

CPU breakdown at full clock:

| label | ms/token |
|---|---:|
| `rockchip_cpu_attention` | **10.919** (48% of CPU) |
| `E_3424_4` (SwiGLU) | 4.662 |
| `E_128_32_64_4` | 2.706 |
| `rockchip_quantize` | 1.221 |
| `E_1024_4` | 1.147 |
| `rockchip_dequantize` + rest | 2.089 |

Attention achieves 21.5 GFLOP/s against a 72.2 GFLOP/s four-core NEON ceiling — **29.8% utilised**, so there is real headroom there, unlike the NPU side.

### Corrected gap decomposition

```
NPU   194.876 ms
CPU    22.744
COPY    0.886
       ---------
       218.506 ms   vs RKLLM 197.981  ->  +20.525 ms
```

Against RKLLM's 197.981 ms the difference is **+20.525 ms**, and the NPU component is now **negative** (194.876 < 197.981, i.e. oNPU's NPU work is 3.105 ms *faster* than RKLLM's whole token). The entire deficit is CPU (22.744) + COPY (0.886) minus that NPU advantage.

**If CPU and COPY were fully hidden: 194.876 ms = 5.1315 tok/s, +1.59% over RKLLM.** That is the pathway — and unlike every previous framing it does not require any NPU change, which is consistent with all eight NPU levers measuring null or being hardware-rejected.

## Wide-K is rejected by the hardware — the lever is closed with kernel evidence (2026-11-08)

The last quantified lever was making `down` one k=13696 task per layer instead of four k=4096 tiles, worth **−6.674 ms** by the size-dependent rate fit. It required two things, both of which were implemented and tested:

**1. CBUF banks.** The row-blocked formula gives `0x1b` (1 weight bank, 11 data banks) above k=4096 — exactly backwards for weight streaming. RKLLM's captures show `0xb1` (11 weight banks, 1 data bank) for *every* single-row decode matmul at k=768/2560/4096, so `0xb1` is its decode default, not a k=4096 special case. Implemented as `ONPU_INT8_WIDE_K_BANKS`, gated to `m==1 and k>4096 and n>=1024` so prefill and narrow widths keep their existing recipes. 8 new register tests, plus 22 existing INT8 tests, all pass.

**2. Depth cap.** `supported_depth()` admitted k≤4096. Widened to 13824 (what 13696 pads to) behind `ONPU_INT8_WIDE_K`, and wired into `RockchipInt8SplitLinear` so the split layer emits one part instead of four.

**Then it was run on hardware, and the hardware refused.**

```
RKNPU: failed to wait job, task counter: 0, flags: 0x5, ret = 0, elapsed time: 6099624us
RKNPU: job timeout, flags: 0x0:
RKNPU:   core 0 irq status: 0x0, raw status: 0xc0000001, require mask: 0x300, task counter: 0x0
RKNPU:   core 1 irq status: 0x0, raw status: 0x40000001, require mask: 0x300, task counter: 0x0
RKNPU:   core 2 irq status: 0x0, raw status: 0x40000001, require mask: 0x300, task counter: 0x0
RKNPU: soft reset, num: 6
```

`task_counter: 0` means **no task ever started**. All three cores were armed (`raw status 0x...0001`) but never raised a completion IRQ (`irq status 0x0`), and the driver waited ~6.1 s before soft-resetting the block. The board recovered cleanly and the k=4096 path still works (verified: 4 parts, correct output).

**Verdict: the 27-group K pipeline is not reachable by changing registers.** It is not "unqualified" — it is unsupported. Reusing `int8_body` with different banks and a wider depth produces a job the hardware silently drops.

This closes the lever permanently, and it also closes the −6.674 ms that the rate fit promised. Both patches remain in the tree behind default-off flags so the result is reproducible, with backups at `patches/rockchip_int8.py.pre-widek` and `patches/rockchip_int8_kernels.py.pre-widek`.

### What this leaves

| lever | status |
|---|---|
| wide-K down (k=13696 one task) | **hardware-rejected** — job timeout, soft reset |
| per-phase retile 13696 | null |
| grouped decode down | −1.54% |
| zero-pad, copies, CPU pool, exp2, WFE, SDK registers | null |
| CPU+host exposure (16.197 ms) | no working mechanism found |

Every lever aimed at the NPU is now measured null, negative, or hardware-rejected. The residual pathway requires reducing the 16.197 ms CPU+host exposure, and eight flags targeting it have measured null.

## The streaming rate is size-dependent, and the fit gives the real target (2026-11-08)

The per-tile profile over 123 runs fits a clean line, which locates the shortfall precisely:

```
ms = 0.0937 + 0.031194 · MB          (least squares over 9 tiles)
```

Two numbers come out of it:

| parameter | value | meaning |
|---|---:|---|
| asymptotic rate | **32.06 GB/s** | 94.9% of the 33.79 GB/s bus ceiling |
| size-independent term | 0.0937 ms | per-tile cost, not per-byte |

Verified: it predicts the largest tile to 0.01% (3.2337 predicted, 3.2331–3.2413 measured) and the smallest within 0.04 ms.

**So the aggregate 29.24 GB/s is not a streaming limit.** The kernel already streams at 32.06 GB/s when a job is large enough. The aggregate is dragged down by 227 small tiles, each carrying a ~0.094 ms size-independent cost:

| tile | MB/call | rate | overhead share |
|---|---:|---:|---:|
| 24576×4096 | 100.7 | 31.13 | 2.9% |
| 4608×4096 | 18.9 | 27.95 | 13.9% |
| 4096×4096 | 16.8 | 28.61 | 16.0% |
| 4096×1536 | 6.3 | 25.66 | 38.2% |

This explains every null result at once. The tiles were never "slow" — they were too small to amortise a fixed cost. It also means retiling that *narrows* tiles (the 13696 attempt) was guaranteed to fail, and did.

### What the fit does **not** license

It does *not* prove the 0.094 ms is removable dispatch overhead. Grouping the down K-tiles cut submits 227→171 and measured **1.54% slower**, while the model predicts +8.6% faster. **The model is refuted on that specific test.** So the intercept is more likely a property of tile size itself — DRAM row activation, pipeline ramp, tail effects — than a per-ioctl toll that fewer submits would remove.

### The actionable consequence

Bigger tiles stream faster, and the largest single opportunity is the **down projection**, chopped into 16.8 MB pieces:

| scenario | ms | vs measured |
|---|---:|---:|
| down now (112 calls × 16.8 MB, 28.33 GB/s) | 72.545 | — |
| down as one 73.4 MB task/layer (28 calls) at 32.06 | **64.105** | **−8.440 ms** |

Even so, the arithmetic is unforgiving:

| scenario | NPU | +CPU+host | tok/s | vs 5.0510 |
|---|---:|---:|---:|---:|
| down at asymptote only | 195.993 | 212.190 | 4.7126 | −6.70% |
| **every tile at the 32.06 asymptote** | **186.887** | **203.084** | **4.9241** | **−2.51%** |

**Even with the entire NPU running at its own measured asymptotic rate, oNPU reaches 4.9241 tok/s against RKLLM's 5.0510 — still 2.51% short.** That is the tightest bound yet, and it says the NPU-side optimisation is necessary but not sufficient: the 16.197 ms of CPU+host exposure must also come down.

The blocking constraint remains structural: reaching the asymptote for `down` needs one k=13696 task per layer, and `supported_depth()` caps at 4096 because the CBUF bank formula collapses to its floor above it — a new kernel body, not a flag.

## The forecast table, fully quantified against measured clocks and temperature (2026-11-08)

Every input below is measured, with the clock state verified:

- **oNPU wall**, 55 °C paired soak run: 219.457 ms. Its decomposition (profiler, 9 NPU + 14 CPU labels) is `204.433 NPU + 10.704 CPU + 5.493 host = 220.630`, which agrees with the paired run to within 0.5% — two independent methods, consistent.
- **RKLLM wall**, 55 °C paired soak run: 197.981 ms.
- The profiler's `initial_clocks` showed DMC at 528 MHz and CPU6 at 600 kHz, which looks disqualifying. It is not: trial 0 records `dmc=2112000000` **after** the run, i.e. `dmc_ondemand` boosted it, so the NPU timings are valid. CPU6 stayed at 408 kHz, which is why the CPU label needs the 408→2256 kHz scale to 10.704 ms. Both adjustments are already applied above.

| configuration | ms | tok/s | vs RKLLM |
|---|---:|---:|---:|
| **oNPU 55 °C paired (measured)** | 219.457 | 4.5567 | **−9.79%** |
| decomposition check (NPU+CPU+host) | 220.630 | 4.5325 | −10.27% |
| NPU at RKLLM-style 31.32 GB/s | 207.030 | 4.8302 | −4.37% |
| NPU at 32.0 GB/s | 202.975 | 4.9267 | −2.46% |
| **NPU at 32.88 GB/s (parity point)** | 197.866 | 5.0539 | **+0.06%** |
| NPU at bus ceiling 33.79 GB/s | 193.081 | 5.1792 | +2.54% |
| **RKLLM 55 °C paired (measured)** | 197.981 | 5.0510 | — |

### The pathway, stated as one number

**Parity requires oNPU to stream its weights at 32.88 GB/s.**

| | value |
|---|---:|
| current NPU rate | 29.24 GB/s |
| required for parity | **32.88 GB/s** |
| theoretical bus ceiling | 33.79 GB/s |
| required as a share of ceiling | **97.3%** |
| current as a share of ceiling | 86.5% |

So the target is not "match RKLLM" (31.32 GB/s, which still loses at −4.37%) but **97.3% of the physical memory bus**, with the CPU phase and host residual held at their measured values.

### The pathway, after sensitivity analysis

The 32.88 GB/s target assumed CPU (10.704) and host (5.493) stay fixed. They need not. Solving for the required rate under each non-CPU budget:

| CPU + host budget | parity needs | as % of 33.79 ceiling | vs best-ever tile (30.49) |
|---|---:|---:|---:|
| 16.197 ms (current) | 32.88 GB/s | 97.3% | +2.39 |
| 5.493 ms (host hidden) | 31.91 GB/s | 94.4% | +1.42 |
| 0 ms (both removed) | **30.19 GB/s** | 89.3% | **−0.30** |

**This is the pathway.** If CPU and host time are entirely eliminated, parity needs only **30.19 GB/s** — which is *below* oNPU's best measured single-tile rate of **30.49 GB/s**. In other words:

> A pathway exists where both halves are individually achievable: remove the CPU+host exposure (16.197 ms) and let the NPU stream at its already-demonstrated best tile rate (30.49 GB/s). Neither requirement is hypothetical — one is a measured rate, the other a measured time.

The obstacle is that no single tested mechanism delivers either in full. Removing 16.197 ms of CPU+host is blocked (no fence, and exp2/pool/reuse/WFE all null), and the aggregate has never reached its own best tile because of the narrow 2816 and 1536 tails.

Still, this is the first formulation where the target is not above everything measured. The remaining gap to close is:

| requirement | needed | demonstrated | shortfall |
|---|---:|---:|---:|
| NPU aggregate rate | 30.49 GB/s | 29.24 GB/s | 1.25 GB/s |
| CPU + host exposure | 0 ms | 16.197 ms | 16.197 ms |

That is the first fully self-consistent statement of what the objective costs. It is demanding — 97.3% of theoretical is beyond most memcpy benchmarks — but it is a rate target on a measured quantity, not a hypothesis about registers, fences, scheduling or padding. Eight earlier levers attacked everything except this.

## Soak-coldstart: the definitive temperature-matched reference (2026-11-08)

The measurement this investigation needed. Both engines cooled to a **fixed starting temperature** before each measurement, equal trial counts, interleaved pairs:

| pair | oNPU | start °C | RKLLM | start °C | gap |
|---|---:|---:|---:|---:|---:|
| 1 | 4.5567 | 54 | 5.0510 | 55 | −9.79% |
| 2 | 4.5553 | 55 | 5.0460 | 55 | −9.72% |
| **paired median** | | | | | **−9.76%** |

**Ratio spread: 0.9021–0.9028, sd 0.0004.** That is a 0.04% spread across independent pairs — two orders of magnitude tighter than any earlier comparison. Temperature control was the missing instrument: earlier unpaired numbers bounced across an 8% band because of thermal history.

Per-trial detail shows both engines are stable within a measurement:

```
oNPU :  4.5370 4.5585 4.5580 4.5565 4.5567
RKLLM:  5.0640 5.0390 5.0620 5.0430 5.0510
```

### This overturns the optimists' reading

The last several turns trended toward "the gap is smaller than thought" — −6.28%, then a reframing suggesting oNPU's NPU alone was faster. **Temperature-controlled measurement says the gap is −9.76%, larger than the −6.28% in-session figure and far larger than the −4.68% once quoted.**

Why the discrepancy: in the 58 °C session runs, RKLLM was measured first and had already shed clock by the time oNPU ran, or vice versa. Cooling both to 55 °C lets each run at its genuine best, and RKLLM is simply much faster there.

| reference | RKLLM | oNPU | gap |
|---|---:|---:|---:|
| soak-coldstart (55 °C, paired) | **5.05** | **4.556** | **−9.76%** |
| in-session 58 °C (unpaired) | 4.8265 | 4.5232 | −6.28% |
| old pooled n=3-derived | 4.7790 | 4.5232 | −5.36% |

**The honest headline is −9.76%.** Every smaller figure came from a protocol that let one engine run hotter than the other.

### Consequence for the forecast

At 55 °C start, RKLLM reaches **5.05 tok/s = 198.0 ms**, which is essentially the original `198.330 ms` reference — that figure was right after all, once measured at a controlled temperature. And it confirms the reference was never "stale"; it was measured correctly the first time and later measurements drifted.

The parity target is therefore ~198.0 ms, not 207.2. Against the profiler-measured decomposition:

```
NPU kernels   204.433 ms
CPU kernels    10.704 ms
host residual   5.493 ms
               ----------
               220.630 ms    needs to reach 198.0 ms  -> must remove 22.6 ms
```

oNPU's NPU kernels alone (**204.433 ms**) exceed RKLLM's entire token (**197.981 ms**). On this evidence the NPU path itself must improve, not just the host — which reverses the reframing of the previous turn, since that had rested on an NPU figure of 200.864 taken from the tracer, the instrument just shown to be unreliable.

### What parity now requires, exactly

oNPU total = `NPU + 10.704 (CPU) + 5.493 (host residual)` must reach 197.981 ms.

| NPU streaming rate | NPU ms | total ms | tok/s | verdict |
|---|---:|---:|---:|---|
| current 29.24 GB/s | 204.41 | 220.61 | 4.5330 | loss |
| at RKLLM-style 31.32 GB/s | 190.83 | 207.03 | 4.8302 | **loss** |
| at the 33.79 GB/s bus ceiling | 176.88 | 193.08 | 5.1792 | **WIN** |

So matching RKLLM's alleged 31.32 GB/s is **not sufficient** — it still leaves 207.03 ms against a 197.98 ms target. Parity requires the NPU to stream at roughly **`(5.9769 GB) / (197.981 − 16.197 ms) = 32.9 GB/s`**, i.e. within 2.7% of the theoretical bus ceiling, while the CPU phase and host residual stay where they are.

That is a demanding but not impossible target, and it is the first quantified, self-consistent statement of what "beating RKLLM" actually costs.

## Real per-kernel attribution from the profiler — no tracer involved (2026-11-08)

The ioctl tracer cannot time NPU work, but the profiler can. `chatglm-profile-20261105-v1/results/profile.json` records every kernel's own accumulated time over **123 decode runs**, which is a direct measurement rather than a sampling window:

| bucket | ms/token | labels |
|---|---:|---:|
| **NPU kernels** | **204.433** | 9 |
| CPU kernels (at CPU6 408 MHz) | 59.185 | 14 |
| CPU scaled to 2.256 GHz | **10.704** | 14 |

Sanity check that this is real: `5976.9 MB / 204.433 ms = 29.24 GB/s`, comfortably under the 33.79 GB/s bus ceiling. The tracer's sums (42.073, 190.851) fail that check; this one passes.

**Reconciled oNPU attribution:**

```
NPU kernels   204.433 ms
CPU kernels    10.704 ms   (clock-scaled)
                          ------------
                           215.137 ms
measured wall              220.630 ms
residual                     5.493 ms   (driver spread + submit gaps)
```

Contra my earlier claim that "oNPU's NPU alone beats RKLLM's whole token": the real number is **204.433 ms, not 200.864**, so it beats RKLLM's 207.189 by only **2.756 ms**, and once the CPU phase is added oNPU is **7.948 ms slower**:

| | ms | vs RKLLM 207.189 |
|---|---:|---:|
| oNPU NPU alone | 204.433 | **−2.756 (faster)** |
| oNPU NPU + CPU | 215.137 | +7.948 (slower) |
| oNPU wall | 220.630 | +13.441 |

So the gap decomposes cleanly, with no unreproducible term:

```
13.441 ms = 10.704 CPU phase  +  5.493 host residual  -  2.756 NPU advantage
```

**The CPU phase is the single largest component of the deficit** — larger than the entire host residual — and it is the one thing the NPU-side levers could never have fixed. That is consistent with all seven NPU-targeted levers measuring null.

## The decisive reframing: oNPU's NPU-only time already beats RKLLM's whole token (2026-11-08)

Comparing the one oNPU quantity that is genuinely measured (its own coherent trace, verified against the 3.303 ms big-tile ladder) with the same-session RKLLM wall changes the shape of the problem:

```
oNPU NPU work alone    200.864 ms  = 4.9785 tok/s   measured, verified coherent
RKLLM WHOLE token      207.189 ms  = 4.8265 tok/s   measured, same session, 58 C
```

**oNPU's NPU execution alone is 6.325 ms faster than RKLLM's entire token, including RKLLM's own host cost.** That is +3.15% in oNPU's favour before any host time is counted.

So the deficit is **100% host exposure, 0% NPU speed**. There is no rate to recover, no kernel to speed up, no register recipe to match, no tile to narrow — the NPU side already wins.

### The forecast table

| configuration | wall ms | tok/s | vs RKLLM |
|---|---:|---:|---:|
| **oNPU measured** (same session, 58 °C) | 220.630 | 4.5325 | **−6.09%** |
| + submit gaps hidden (2.379) | 218.251 | 4.5819 | −5.07% |
| + gaps + driver spread (9.062) | 211.568 | 4.7266 | −2.07% |
| + gaps + driver + CPU phase (19.766) | 200.864 | 4.9785 | **+3.15%** |
| **RKLLM measured** (same session, 58 °C) | 207.189 | 4.8265 | — |

**Parity threshold: wall ≤ 207.189 ms, i.e. oNPU must hide 13.441 ms of its 19.766 ms host — 68% of it.**

Hiding gaps alone (2.379) or gaps plus driver spread (9.062) is **not enough** (−5.07%, −2.07%). The CPU phase must also overlap. That is consistent with the earlier measurement that the CPU phase is 10.704 ms and irreducible by flag (exp2, pool, reuse all null) — it can only be *hidden*, not shrunk.

### Why this is a real pathway and the earlier ones were not

| pathway | depended on | verdict |
|---|---|---|
| rate recovery | RKLLM's 31.32 GB/s | **invalid** — derived from a trace interval that implies 126 GB/s |
| SDK register match | RKLLM's command words | **measured null** |
| fence/async overlap | an assumed 12.287 ms gap | **invalid** — that gap was a residual of two bad numbers |
| **hide host time** | oNPU's own measured 19.766 ms host | **only measured quantity left** |

This pathway needs no assumption about RKLLM's internals at all. It needs only that oNPU's own host time can be overlapped, and 19.766 ms of it is measured directly.

**The catch that must be stated:** how much of that 19.766 ms can overlap is unknown, and the fence question is now moot (RKLLM uses blocking submits and still has a much smaller host cost). So the remaining question is not "enable the fence" but **why oNPU's host is 19.766 ms at all when RKLLM's is ≤6.325 ms** — and that is a userspace/runtime question, not a kernel one.

## What is actually established

| claim | status |
|---|---|
| oNPU 4.5232 vs RKLLM 4.8265, same session, same 58 °C start | **measured**, −6.28% |
| RKLLM runs are reproducible (0.02%) when temperature-matched | **measured** |
| either engine's NPU vs host split | **not measurable with the current tracer** |
| oNPU needs a fence to be competitive | **refuted** — RKLLM has none and is faster |
| seven optimisation levers (retile, pad, pool, copies, grouping, registers, exp2) | **all null or negative** |

**The gap is 13.893 ms and its cause is not currently attributable.** Every lever aimed at a hypothesised cause has failed, and the instrument that would localise the cause does not have the resolution to do it.

### What would actually resolve it

Not a kernel flag. A **microbenchmark of a single known GEMM** on both runtimes (same shape, same tensors, own timing around the submission), which measures real NPU execution time instead of a tracer window. `gate+up` at m=1, n=8192, k=4096 is the natural target: 3.571 ms expected, and both engines would be measured identically. That is a software-only experiment.

## exp2 fast path: exact and null, on both clock dimensions (2026-11-08)

`M-exp2` (`ONPU_EXP2_FAST_PATH=1`) was the last genuinely untested lever, chosen because it accelerates the CPU SwiGLU sigmoid — 2.248 ms of the 10.704 ms CPU phase the host-overlap pathway depends on.

| gate | result |
|---|---|
| exactness | **PASS**, `generated_ids` identical to control |
| NPU-bucket matched (800 MHz) | 4.5229 → **4.5260 = +0.07%**, ranges overlap |
| **NPU + CPU6 both matched** (800 MHz, 2256000) | 4.5283 → **4.5287 = +0.01%** |

The second row matters: `A-control`'s CPU6 dipped as low as 408 kHz on two trials while `M-exp2` held 2208000–2256000 throughout, so the naive bucket match was unfair to the control. Matching on **both** clock dimensions gives +0.01% — a clean null with no confound.

This closes the last first-time lever. It also means the 10.704 ms CPU phase is **not** reducible via the exp2 path, so the CPU-phase term in the host-overlap pathway should be treated as fixed at 10.704 ms rather than shrinkable.

### Every lever now measured

| lever | result |
|---|---|
| per-phase retile 13696 | null |
| zero-pad views | null |
| CPU pool | −0.4% |
| copy elimination | below ±1% floor |
| grouped decode down | **−1.54%** (×2) |
| SDK-decode registers (104/104 exact) | −0.11% / −0.13% |
| **exp2 fast path (exact) | +0.01% / +0.07%** |

Seven levers, all null or negative. The only remaining lever with a mechanism is host overlap, gated on `CONFIG_ROCKCHIP_RKNPU_FENCE=y`.

## Soak-controlled protocol, ready to run (2026-11-08)

The `n=3` bias described below is mechanical, so the fix is mechanical: give both engines the **same starting temperature** and the **same number of trials**. Implemented at `scripts/run_soak_coldstart.py`:

1. cool to `--target-c` (default 55 °C) with the NPU idle,
2. assert clocks still pinned,
3. run the engine's first N measured trials,
4. record temperature and per-trial throughput, then repeat A/B pairs.

Because both engines start from the same temperature and contribute equal trials, the comparison is like-for-like and the reference becomes reproducible instead of session-dependent.

A **guard bug was found and fixed** during testing: the first version used `pgrep -x python3`, but the venv interpreter's `comm` is `python`, so the check silently returned False and the script started concurrently with a live benchmark — which would have corrupted both. It now enumerates `/proc/*/cmdline` directly. Verified: with the queue running, `benchmark_active()` returns True and the script refuses.

The queue was also trimmed. Of the eight outstanding arms, six were repeats of already-measured null or negative levers (`B`/`G` per-phase, `L2`/`K2` copies/zero-pad, `O`, `F`). Only **`M-exp2` and `N-exp2-scale0`** are genuinely first-time, and they are the ones that matter for this pathway: the exp2 fast path accelerates the CPU SwiGLU sigmoid, which is 2.248 ms of the 10.704 ms CPU phase that the host-overlap pathway depends on.

## The reference was biased by its own protocol: n=3 samples only the cool trials (2026-11-08)

The `198.330 ms / 5.042 tok/s` reference that every earlier gap figure was measured against is not a centre — it is the **top of a biased distribution**, and the bias is mechanical.

The protocol is `warmups=3, runs=N`, with trials executed in sequence. Later trials are hotter and slower. In `REMEASURE-1` the ten measured trials are:

```
5.050  5.062  5.037 | 5.025  5.009  4.837  4.806  4.688  4.704  4.526
^ first three       |                                    last three ^
first-3 median 5.0500                                    last-3 4.6880
```

**Reporting only 3 measured trials captures the coolest three and overstates throughput by 7.7%.** Every historical ChatGLM3 RKLLM cohort on disk used n=3 (`abba` 4.634/4.653/4.681/5.045, `maxclock` 4.809/4.877, `clean` 5.006/5.013). The 5.042 figure is one of those three-trial cool-start samples.

The clean 20-trial pool (both pinned remeasures, no tracer) gives:

| statistic | value |
|---|---:|
| median (20 trials) | **4.7790 tok/s** |
| mean | 4.8221 |
| range | 4.5180 – 5.0620 |

So the correct reference is **4.7790 tok/s = 209.249 ms**, not 198.330 ms.

### The forecast against the corrected reference

| configuration | ms | tok/s | vs RKLLM 4.7790 |
|---|---:|---:|---:|
| **oNPU measured** | 221.10 | 4.5228 | **−5.36%** |
| + copies | 219.27 | 4.5605 | −4.57% |
| + padding | 218.79 | 4.5706 | −4.36% |
| + host overlap (CPU phase only, 10.704) | 210.40 | 4.7529 | −0.55% |
| **+ host overlap (all 12.287)** | **208.81** | **4.7890** | **+0.21%** |
| **+ host overlap + copies + padding** | **206.50** | **4.8425** | **+1.33%** |

**A pathway exists and it is no longer marginal.** Full host overlap alone reaches parity (+0.21%); adding the cheap tail gives +1.33%. Critically this pathway needs **neither** the rate lever (which has no handle and whose value is unbounded in 1–5%) **nor** any register change (measured null).

The margin (+1.33%) is also larger than the reference's own between-run spread, unlike the earlier three-lever stack which straddled the band.

### What remains unproven

The 12.287 ms host recovery is still an assumption: it is the gap between oNPU's 19.766 ms host and RKLLM's 7.479 ms, and it has never been realised because the fence config is unset. Whether an async submit hides the CPU phase (10.704), the submit gaps (2.379), or the driver spread (6.683) is exactly what the fence build would measure. **If it hides only the CPU phase, the result is −0.55%: a near-tie, not a win.** That is the one measurement standing between the current state and a decision.

## The rate gap is a range, not a number — and the pathway no longer needs it (2026-11-08)

Every earlier forecast treated "RKLLM streams at 31.32 GB/s" as measured. It is not: 31.32 = 5.9769 GB / 190.851 ms, and 190.851 is the figure that failed to reproduce. What *is* measurable independently is RKLLM's whole wall, so its NPU rate can only be **bounded**:

```
RKLLM NPU + RKLLM host = 198.330 ms          (measured wall)
oNPU   NPU = 200.864 ms = 29.83 GB/s          (measured, trace)
```

| RKLLM host assumed | RKLLM NPU time | RKLLM NPU rate |
|---|---:|---:|
| 0 ms (impossible) | 198.330 | **30.14 GB/s** |
| 7.479 ms | 190.851 | 31.32 GB/s |

**So the rate gap is between 1.0% and 5.0%, and its exact value is a function of an assumed host cost, not a measurement.** The "4.8%" used throughout is the top of that range.

### Consequence: the pathway no longer needs the rate lever

Because the rate gap is the one quantity with no handle *and* no reliable value, a pathway that avoids it is strictly more robust. Rebuilding the forecast without rate recovery:

| step | ms saved | wall | tok/s | vs pooled 4.7450 | vs cool 4.8215 |
|---|---:|---:|---:|---:|---:|
| oNPU measured | — | 220.630 | 4.5325 | −4.48% | −5.99% |
| + copies | 1.827 | 218.803 | 4.5703 | −3.68% | −5.21% |
| + padding | 0.482 | 218.321 | 4.5804 | −3.48% | −5.00% |
| + host overlapped (all 12.287) | 12.287 | 208.343 | **4.7998** | **+1.15%** | −0.45% |
| + host overlapped (CPU phase only, 10.704) | 10.704 | 209.926 | 4.7636 | +0.39% | −1.20% |

With copies and padding stacked on top of full host overlap: **206.034 ms = 4.8536 tok/s**, i.e. **+0.67% against even the cool reference**. That is a genuine pathway — and it requires no rate recovery at all.

### The single remaining unknown

How much of the 19.766 ms host actually overlaps. The three components differ in whether an async submit can hide them:

| component | ms | hideable by async submit? |
|---|---:|---|
| CPU phase (14 labels) | 10.704 | **yes** — this is precisely its purpose |
| gaps between submits | ~2.379 | **yes** — the queue stops emptying |
| driver spread inside submits | 6.683 | **partially** — the ioctl still costs, the wait does not |

So the outcome lies between 4.7636 (CPU phase only) and 4.7998 (all host), and with the cheap tail stacked, up to 4.8536. Against a reference band of 4.7300–4.8215 this **straddles**: it wins the hot reference, ties the pooled, and loses the cool one by 0.1%.

That is no longer a modelling problem — it is a measurement of one unknown (how much overlaps), and it is gated on exactly one thing: `CONFIG_ROCKCHIP_RKNPU_FENCE=y`.

## The paired bridge: pairing on NPU clock is not enough (2026-11-08)

Built `scripts/run_paired_bridge.sh` + `scripts/score_bridge.py` to cancel thermal drift by alternating engines within one session and taking the within-pair ratio. Validated on synthetic data (true −5.2% gap under a 5.2% monotonic drift): the estimator returned **−5.14% with sd 0.0007**, recovering the truth where the unpaired comparison drifted.

On real silicon the bridge produced a **worse** result than the synthetic test, and the reason is a second confound that NPU-clock matching does not address:

| pair | oNPU | RKLLM | ratio | oNPU CPU6 | RKLLM CPU6 |
|---|---:|---:|---:|---|---|
| p1 | 4.5167 | 4.7790 | −5.49% | 2256000 / 2208000 | 816000–2208000 |
| p2 | 4.5088 | 4.4585 | **+1.13%** | 2256000 / 2208000 | **816000–1608000** |

Both pairs had `npu_hz = 800000000` — matched on the variable the earlier analysis controlled for. But **RKLLM's CPU6 collapses to 816 kHz–1.6 MHz while oNPU holds 2.2–2.25 GHz.** Pair 1's RKLLM read 4.7790 with CPU6 up to 2.2 GHz; pair 2's read 4.4585 with CPU6 pinned down at 816 kHz–1.6 MHz. The ratio moved from −5.49% to +1.13% between pairs because of the governor, not the engines.

The scorer now refuses such pairs (`CPU6 buckets DISJOINT -> invalid pair`), which is why the bridge result is **no result** rather than a wrong one.

### What this means for the forecast

At 82–85 °C the two engines are no longer measured under the same conditions, and no amount of pairing fixes it — the board simply cannot hold a thermally symmetric state long enough for an interleaved A/B. Above roughly 80 °C the RKLLM side sheds CPU clock that oNPU does not, so RKLLM appears slower for reasons unrelated to its NPU path.

This is why the reference numbers have bounced between 4.4585 and 4.8215: **a 8% range driven by thermals, larger than the 4.68% gap the project is trying to resolve.** Any single-number comparison on this board at sustained load is under-resolved.

The honest statement of the current state:

```
oNPU  4.5229 tok/s  (stable: 4.51-4.55 across every pinned run, CPU6 holds 2.25 GHz)
RKLLM 4.4585 .. 4.8215  (thermal-dependent, 8% range)
gap   somewhere between +1.1% (oNPU ahead) and -6.2% (oNPU behind)
```

The objective cannot be *decided* with the current instrumentation. Resolving it needs either a cold-start protocol per measurement (soak-controlled, not drift-cancelled) or a thermal cap that both engines respect equally — and the second of those would change the operating point, which the comparison contract forbids.

## The forecast table, with reference uncertainty made explicit (2026-11-08)

The recurring problem in this table was not the levers — it was that the reference moved between measurements. Two clean RKLLM runs gave 4.8215 and 4.7300 tok/s (1.93% spread, driven by thermal history), so a single-number comparison cannot resolve a 4.7% gap. The table now carries the band.

| configuration | ms | tok/s | vs pooled | vs worst-case ref (4.8215) |
|---|---:|---:|---:|---:|
| **oNPU measured** (A-control, n=8) | 221.10 | 4.5228 | **−4.68%** | −6.19% |
| + rate 29.83→31.32 GB/s (*no handle*) | 211.54 | 4.7271 | −0.38% | −1.96% |
| + copies (*below noise*) | 209.72 | 4.7683 | +0.49% | −1.10% |
| + padding (*negative alone*) | 209.23 | 4.7793 | **+0.72%** | **−0.87%** |
| + host overlap (*needs kernel*) | 196.95 | 5.0775 | +7.01% | +5.31% |
| **RKLLM pooled reference** (n=18) | 210.75 | **4.7450** | — | — |

**The three-lever stack straddles the reference band:** +0.72% against the pooled median, **−0.87%** against the cooler run, **+1.04%** against the hotter one. The sign of the result depends on which reference run is chosen, and that spread (1.93%) is larger than the margin (0.72%). So the stack cannot be claimed as a pathway — not because the arithmetic is wrong, but because **the measurement resolution is insufficient to distinguish it from a loss.**

Three of those four levers are also entirely unmeasured (rate has no handle, padding was negative alone, copies are below the noise floor). A win assembled from unmeasured deltas, whose sign flips inside the reference's own uncertainty, is a projection.

### What resolves it

Not another unpaired run — that is what produced the 1.93% spread. The board's throughput depends on thermal history, so two sequential measurements of different engines are confounded by soak. The fix is a **paired interleaved bridge**: alternate oNPU and RKLLM within one session (A,B,A,B,… with order alternated to cancel monotonic drift) and take the **within-pair ratio**, which cancels a common drift.

Implemented at `scripts/run_paired_bridge.sh` + `scripts/score_bridge.py`. Validated on synthetic data with a known −5.2% gap superposed on a 5.2% monotonic drift: the paired estimator returned **−5.14% with sd 0.0007**, recovering the true gap while the drift cancelled. That is the instrument this question needs.

The bridge is the next measurement, and it decides whether the three-lever stack is a real pathway or a rounding artifact.

## Second RKLLM remeasure: the gap is −4.68%, not −6.19% (2026-11-08)

The single remeasure used earlier was itself a one-sample reference. A second independent clean run (same protocol, no tracer, clocks pinned) gives a materially different number, so the reference is now pooled:

| run | n @ 800MHz | median | start temp | end temp |
|---|---:|---:|---:|---:|
| REMEASURE-1 | 8 | 4.8215 | 58 °C | 81 °C |
| REMEASURE-2 | 10 | 4.7300 | 68 °C | 81 °C |
| **pooled** | **18** | **4.7450** | — | — |

Between-run spread is **1.93%**, and the driver is thermal history — run 2 started 10 °C hotter and ran slower. Range across all 18 trials: 4.5180 to 5.0480.

Recomputed gap against oNPU's 4.5229:

| reference used | RKLLM | gap |
|---|---:|---:|
| run 1 only | 4.8215 | **−6.19%** |
| run 2 only | 4.7300 | −4.38% |
| **pooled (18 trials)** | **4.7450** | **−4.68%** |

**The correct headline is −4.68%, and the uncertainty on the reference is ±1.9%, not the ±1% previously assumed.** Every earlier statement of "−6.19%" used a single 8-trial sample taken at the coolest part of the run; that figure is the optimistic end of the reference range, not a centre.

This does not change the direction or the conclusion — oNPU is still slower — but it changes the size of the deficit by a third, and it means the parity pathway needs 4.68% rather than 6.19%:

```
oNPU    221.10 ms   4.5229 tok/s
RKLLM   210.75 ms   4.7450 tok/s   (pooled)
gap     +10.35 ms
```

The three-lever stack (rate + copies + padding) lands at **209.24 ms = 4.7793 tok/s**, which straddles the reference:

| reference | stack vs RKLLM |
|---|---:|
| REMEASURE-1 (4.8215) | **LOSS −0.88%** |
| REMEASURE-2 (4.7300) | WIN +1.04% |
| pooled (4.7450) | WIN +0.72% |

This must **not** be reported as a pathway to parity, for three reasons. The stack's margin (+0.72%) is smaller than the reference's own between-run spread (1.93%), so the sign of the result depends on which reference run you pick. And more importantly the stack is built entirely from **unmeasured** levers: the rate recovery has no known handle (four attempts failed), padding removal was measured *negative* on its own, and copy elimination sits below the noise floor. A win assembled from three unmeasured deltas is a projection, not a result.

What the pooled reference does establish is that the deficit is smaller and less certain than previously stated: **−4.68% ± 1.9%**, not −6.19%. The parity pathway therefore remains the honest framing — it needs the rate lever, for which no handle exists — but the margin required is smaller than earlier claimed.

## The per-projection table is an allocation artifact, not a decomposition (2026-11-08)

Before acting on the "+6.148 ms down deficit" (the largest single row), I checked its source: `runs/chatglm-instrumented-20261107-v2/decode-decomposition-table.json`. It does not survive as evidence.

| row | oNPU ms | RKLLM ms | delta | who is faster |
|---|---:|---:|---:|---|
| qkv_proj | 16.883 | 19.734 | +2.851 | **oNPU** |
| gate+up | 102.329 | 100.980 | −1.348 | RKLLM |
| o_proj | 16.420 | 18.370 | +1.950 | **oNPU** |
| down | 56.125 | 52.823 | −3.302 | RKLLM |
| lm_head | 8.588 | 8.413 | −0.175 | RKLLM |
| **total** | **200.345** | **200.320** | **+0.025** | |

Two things disqualify it. First, it concludes the engines are **tied to within 0.025 ms**, while the measured walls differ by **13.692 ms** (221.10 vs 207.40 bucket-matched). A decomposition of a 13.7 ms gap cannot sum to a 0.025 ms gap. Second, oNPU "wins" three of five rows, including the two largest by count — which is not a picture any model of a uniform rate deficit can produce.

So the per-row times were produced by allocating a common wall pro-rata across projections, not by measuring each projection. **The "+6.148 ms down deficit" and the "+3.396 gate+up deficit" are outputs of that allocation, not observations**, and I was one step from re-deriving a hardware hypothesis (k=13696 in one task) from them. That is the same failure mode that produced the unreproducible 190.851 figure.

Consequence: there is currently **no valid per-projection decomposition** of the oNPU-vs-RKLLM wall difference. The only measured facts are the two walls and the two aggregate byte counts. Any future per-projection claim must come from a capture that times each projection independently, which does not exist.

## What the rate gap is NOT: registers and submission shape (2026-11-08)

With the register recipe eliminated, two structural differences remain between the engines' decode paths, and both were investigated.

**Registers — ruled out by measurement.** `S-sdkdecode` matched RKLLM's command words 104/104 and produced bit-identical output, yet measured **−0.11%** (4.5229 → 4.5179). The command words are not the difference.

**Submission shape — real difference, but not directly exploitable.** From the traces:

| | oNPU | RKLLM |
|---|---|---|
| jobs per GEMM | one `core_mask=7` | three, `core_mask` ∈ {1,2,4} |
| issuing threads | 1 | 3 (tids 11191, 11290, 11291) |
| core overlap | within one job | **14078 of 14112 groups overlap** |

So RKLLM really does fan a GEMM across three single-core jobs from three threads, and the three genuinely run concurrently. oNPU packs the same work into one three-core job.

Making oNPU do the same is **not** a core-count flag. `_matmul_parts` caps `n <= 8192 * cores`, so a single-core job cannot cover gate+up's n=24576:

```
cores=1 at n=24576 -> Invalid Rockchip core assignment
```

Mirroring RKLLM would require the dispatch layer to emit three 8192-wide single-core tiles bound to cores 1/2/4 separately. That is a layer-level rewrite, and the earlier grouped-decode experiment (which reduced submissions 25% and came out **1.54% slower**) is evidence that submission-shape changes on this part have not helped.

**Where that leaves the 4.8% rate gap.** Every in-reach explanation is now tested and null or negative:

| explanation | status |
|---|---|
| tile width / tails | null |
| submission grouping | −1.54% |
| CBUF banks | already matched |
| padding | negative |
| **register recipe** | **null (−0.11%), exact** |
| per-core fan-out | not implementable as a flag; requires a dispatch rewrite |

The remaining honest conclusion is that the gap sits in behaviour not observable from a single-task register capture — plausibly per-core job scheduling by the NPU firmware, or power/DVFS interaction during the job — and that the only software lever with an identified mechanism is still **host overlap**, which needs `CONFIG_ROCKCHIP_RKNPU_FENCE=y`.

## The pathway to RKLLM parity, and the single thing blocking it (2026-11-08)

Repeating the forecast against **measured, bucket-matched** numbers (both engines in the 800 MHz NPU bucket, n=8 each):

```
oNPU   221.10 ms   4.5229 tok/s
RKLLM  207.40 ms   4.8215 tok/s
gap    +13.692 ms  (-6.19%)
```

Stacking every lever, in order of how well-supported it is:

| step | cum ms saved | wall | tok/s | vs RKLLM |
|---|---:|---:|---:|---|
| current measured | 0.000 | 221.10 | 4.5229 | −6.2% |
| + rate 29.83 → 31.32 GB/s | 9.556 | 211.54 | 4.7272 | −2.0% |
| + all copies removed | 11.383 | 209.71 | 4.7684 | −1.1% |
| + padding removed | 11.865 | 209.23 | 4.7794 | **−0.9%** |
| **+ host fully overlapped** | **24.152** | **196.94** | **5.0776** | **REACHES** |

**A pathway exists, but it requires all four, and three are not enough.** Rate recovery plus copies plus padding still lands at 4.7794 tok/s — *below* RKLLM's 4.8215. The stack only crosses once the host is overlapped.

### Which lever is the gate

Not a decode-kernel tweak. The decisive step is the **last** one: making the submit path non-blocking so the 19.766 ms host cost collapses toward RKLLM's 7.479 ms.

That needs a kernel change, and the reason is verified in the running kernel:

```
$ zcat /proc/config.gz | grep RKNPU_FENCE      (via /boot/config-6.1.99-rockchip-rk3588)
# CONFIG_ROCKCHIP_RKNPU_FENCE is not set
$ sed -n '823,824p' drivers/rknpu/rknpu_job.c
if (args->flags & RKNPU_JOB_NONBLOCK) {
    job->flags |= RKNPU_JOB_ASYNC;
```

The async path exists in the driver, but with the fence config compiled out `RKNPU_JOB_FENCE_OUT` returns `-EINVAL`, so userspace gets **no fence fd and no job-query ioctl**; `task_counter` is not finalised on the async path. There is therefore no completion primitive to wait on, and no way to overlap from userspace.

So the ordering of remaining work is:

1. **Kernel: enable `CONFIG_ROCKCHIP_RKNPU_FENCE=y`** (or patch in a job-query ioctl). This is the gate; without it no userspace change reaches parity. Needs root, a kernel build tree, and a reboot.
2. **Then** the 4.8% rate recovery, worth 9.556 ms — still without an identified handle, but it becomes sufficient rather than merely helpful.
3. Copies and padding are the cheap tail; they mostly matter as part of the stack.

Two honest caveats on this pathway. The 9.556 ms rate step assumes oNPU reaches the rate RKLLM demonstrably achieves; four attempts to do so in software all failed. And the host-overlap step assumes the 12.287 ms difference is genuinely exposure rather than an accounting artifact of the two engines' different submit models — which cannot be tested until the fence config exists.

## RKLLM reference remeasured under the same conditions (2026-11-08)

The reference used throughout earlier sections was taken with the **ioctl tracer** (`LD_PRELOAD=librknpu_submit_trace.so`) and with clocks unpinned. Both inflate and confound it. It has been remeasured clean: same runner, same protocol (3 warmup + 10 measured, KV cleared per run, `taskset -c 4-7`, greedy `top_k=1/temp=0/ignore_eos`), **no tracer**, clocks pinned.

Artifact: `runs/rkllm-REMEASURE-pinned-20261108-v1/rkllm-greedy.json`. Verified `LD_PRELOAD` absent from the recorded environment, `ddr_hz = 2112000000` (boosted, not the idle 528 MHz), temperature 58 °C → 81 °C across the run.

**It degrades thermally exactly as oNPU does**, so it must be bucket-matched the same way:

| run | NPU | CPU6 | decode tok/s |
|---|---|---|---|
| 4 | 1 GHz | 2256000 | 5.050 |
| 5 | 1 GHz | 2256000 | 5.062 |
| 6 | 800 MHz | 2208000 | 5.037 |
| 7 | 800 MHz | 2208000 | 5.025 |
| 8 | 800 MHz | 2208000 | 5.009 |
| 9 | 800 MHz | 2016000 | 4.837 |
| 10 | 800 MHz | 2016000 | 4.806 |
| 11 | 800 MHz | 1800000 | 4.688 |
| 12 | 800 MHz | 1608000 | 4.704 |
| 13 | 800 MHz | 2016000 | 4.526 |

**Head-to-head, both engines bucketed identically:**

| bucket | oNPU | RKLLM | RKLLM advantage |
|---|---:|---:|---:|
| NPU 800 MHz (n=8 each) | 4.5229 | **4.8215** | **+6.60%** |
| NPU 1 GHz (n=2 each) | 4.5474 | **5.0560** | **+11.19%** |

Two corrections follow. First, the historical `5.0421 tok/s` figure is close to the **800 MHz-bucket** value (4.82) rather than a clean 1 GHz number, and the earlier `4.5325 vs 5.0421` comparison (−10.2%) mixed clock states on both sides. Second, the like-for-like gap is **6.6% at 800 MHz**, narrower than the −10.2% previously quoted but still decisive, and wider (11.2%) at 1 GHz where oNPU drops further because its kernel is more sensitive to NPU clock than RKLLM's.

## The NPU clock cannot be fully pinned, and that is acceptable (2026-11-10)

`min_freq == max_freq == 1000000000` is now set on the NPU devfreq node, and the governor is `userspace` pinned to 1 GHz. **The driver still lowers `cur_freq` to 800 MHz under sustained load**, bypassing devfreq entirely — the rknpu driver responds to its own thermal signal rather than through a cooling device. There is no `npu` devfreq cooling device at all; the five that exist are `cpufreq-cpu0/4/6`, `devfreq-dmc` and `devfreq-fb000000.gpu`. So this cannot be fixed from userspace, and `min_freq` cannot hold it.

Measured cost of the clamp, from the valid 10-trial control:

| NPU clock | trials | median tok/s |
|---|---:|---:|
| 1000000000 | 2 | 4.5474 |
| 800000000 | 8 | 4.5229 |
| **difference** | | **−0.54%** |

Under 1%, which is consistent with the bus-bound picture: at 800 MHz the NPU still saturates DRAM, so its clock barely matters. Consequence for the harness: requiring trials at a single clock is wrong, because the clamp is unavoidable. The gate now **groups trials into clock buckets and requires one bucket with ≥6 trials**, then compares arms within the same bucket. Comparison must be bucket-matched, not pinned-matched.

The CPU side is different and did work: `policy4/6` now sit at 2256000 instead of oscillating down to 408 kHz, and CPU6 was the dominant confound. Post-pin control: **4.5257 tok/s** over 10 trials (4.5355 4.5592 4.5283 4.5269 4.5259 4.4675 4.4714 4.5254 4.5204 4.5120), against the earlier clean-cohort baseline of 4.5325.

## Runs that are invalid — do not cite

Two cohorts produced numbers that must never be used: a queue that ran on a source tree
lacking the features it tested, and an arm that fell off its clock. Details are in
[`analysis/invalidated/README.md`](analysis/invalidated/README.md). Both errors are now
mechanically prevented: `tree_ok()` refuses an arm whose flag is absent from the tree, and
every arm records an `arm-manifest.txt` with its tree HEAD and verified flags.

## Every decode-reachable flag: the 73-flag audit (2026-11-10)

"Queue all the tests" needs a definition of *all*, otherwise the queue is arbitrary. I enumerated every `ONPU_*` symbol in the tree and classified it by whether it can touch ChatGLM3 **decode**:

| Class | Count | Meaning |
|---|---:|---|
| other-model (GDN/MLA/RWKV/LFM/experts) | 24 | never executes on ChatGLM3 |
| infra (benchmark/evidence/profile plumbing) | 4 | not a perf lever |
| prefill-only (`x.max_shape[1] > 1`, 128-row paths) | 6 | cannot affect decode |
| already measured + rejected | 8 | see the observation table; not requeued |
| **decode-candidate** | **39** | possible decode levers |

Of those 39, most are dead on inspection, and the audit is what killed them:

- **`ONPU_INT8_DECODE_NARROW_CBUF`** — the only CBUF knob that could attack the 9.520 ms rate gap. Its guard is `n==512 or n>=1024 or n in NARROW_DECODE_WIDTHS`. Every ChatGLM decode width (24576, 15872, 4608, 4096, 2816, 1536) is already `>=1024`, so `banks=0xb1` is already applied unconditionally. **The flag cannot change ChatGLM.**
- **`ONPU_INT8_GROUPED_GATE_UP`** — gated on `x.max_shape[1] > 1`, i.e. prefill-only.
- **`ONPU_NORM_QUANT`** — requires `x.shape == (128,896)`, a prefill row shape.
- **`ONPU_SWIGLU_*` family** — the `prepare_split_prefill` gate requires `down.depth in (896,4864)/(1024,4608)`, which are Qwen/other-model FFN depths, not ChatGLM's 13696.
- **`ONPU_TANH_SINGLE_UPLOAD`, `ONPU_GELU_PACK_STATIC_LAYOUT`, `ONPU_FFN_GPU`** — GELU/tanh paths; ChatGLM decodes with SwiGLU.

That leaves **four genuinely untested decode flags**, now queued as arms:

| Arm | Flag | Mechanism | Why it could move decode |
|---|---|---|---|
| `K-zeropad` | `ONPU_ZERO_PAD_VIEWS=1` | `capacity_input` returns a view instead of `pad_to(...)` | removes a per-call activation copy on the INT8 path |
| `L-borrowout` | `ONPU_REPLAY_BORROW_OUTPUTS=1` | skips the emitted `memcpy` for scratch→scratch copies | attacks the 1.827 ms copy ceiling directly, end-to-end for the first time |
| `M-exp2` | `ONPU_EXP2_FAST_PATH=1` | replaces the checked exp2 with a range-guarded polynomial | SwiGLU sigmoid is 2.248 ms; `rockchip_exp2_vector` is in that kernel |
| `N-exp2-scale0` | `+ ONPU_EXP2_SCALE_BITS=0` | drops the power-of-two rescale | the more aggressive of the two exp2 variants |
| `O-zeropad-borrow` | `K + L` | stacking | tests whether the two copy savings compose |

**No-op arms are invalid arms.** The v4 failure was an arm whose flag was silently unread. So each of these was verified to produce *different generated code*, not just a set environment variable:

```
<none>                              len=923  sha=bdf48867af80401f
ONPU_EXP2_FAST_PATH=1               len=1560 sha=3fea37f93a0d213b
ONPU_EXP2_FAST_PATH=1 SCALE_BITS=0  len=1611 sha=338f460edc973cb8
```

and each ContextVar was read back as `1` under its env var. CPU gates on the affected suites: **43 passed, 2 skipped, 45 subtests passed**.

---

## Highest-priority tests and live status

The test gates come first: numerical CPU regression → a serialized NPU primitive/transition test if commands or coherency changed → full-model exact IDs/logits → repeated unprofiled paired timing → serving/API qualification. The first H13 retry exposed two failures, but the subsequent CPU-only rerun passed; the cause of the earlier failures is unknown. The new serialized model cohort is running; no other benchmark overlaps it.

| Priority / status | Test or observation | Command / result | Decision and next action |
|---|---|---|---|
| **P0 — passed on rerun; initial failure unexplained** | H13 full-width FFN CPU gate | First pytest attempt: **rc=2** at collection (`ModuleNotFoundError: tinygrad.llm.kernels.rockchip_hadamard`); no tests ran. After copying `rockchip_hadamard.py` and `rockchip_prepare_pool.py` from the main source with matching hashes, retry command `cd /tmp/opencode/tg-ffn-tail && DEV=CPU ROCKCHIP_TEST=0 /home/orangepi/tinygrad/.venv/bin/python -m pytest test/runtime/test_rockchip_int8.py test/runtime/test_rockchip_gelu_ffn.py -x -q -n12` ran **20 passed, 2 failed, 6 skipped, 8 subtests passed** (rc=2). Failures: full-width `_matmul_parts(1,27392,4096,3,True)` produced an invalid negative-width remainder (`n=-7232`); grouped-down test expected `fused.enabled(x)` under `ONPU_DECODE_FULL_FFN_TILE=1`, but it was false. | The first retry failure remains preserved, but a later same-suite CPU-only rerun passed (22 passed, 7 skipped, 8 subtests; rc=0). No source change was made in this turn; the initial failure cause remains unknown. A separate full-model correctness comparison is still required before accepting H13 performance. Evidence: `/tmp/opencode/chatglm-h13-cpu-retry.log`, `/tmp/opencode/chatglm-h13-cpu-retry.rc` (2). |
| **P1 — completed, invalid for performance inference** | Serialized RKLLM A → oNPU → RKLLM B repeat | A: 10 greedy requests, 63 steps each, 4.527 tok/s / 2109.8 ms TTFT; 2/10 at 1 GHz, 8/10 at 800 MHz. oNPU: 10 requests, 4.2243 tok/s / 1854.1 ms TTFT; 0/10 at 1 GHz, CPU6 at 408 MHz in 6/10; its 64-ID outputs match within the block and the prior clean oNPU output. B: 10 greedy requests, 63 steps, 4.964 tok/s / 1423.2 ms TTFT; 7/10 at 1 GHz, 3/10 at 800 MHz. Temperatures reached 82–85.9 °C. | The arms are not clock/thermal matched; they neither revise the clean max-clock baseline nor decide whether oNPU wins. The previous runner logged `COOL TIMEOUT temp=55` but continued. Keep the raw arms as throttled diagnostics. A new fail-closed comparison is now running in `runs/chatglm-priority-10x-20261107-cpu-pass/`; its results are pending. Corrected summary: `/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs/chatglm-priority-10x-20261106/summary-corrected.json`. |
| **P1 — next fair test, after conversion** | Re-run the balanced local decode comparison | Use the fail-closed cooling gate, matched source/checkpoint and 128/64/context-512 workload, one hardware owner, and independent process repetitions; record per-request CPU/NPU clocks and temperature. | The A/B/B-scale clock drift remains unresolved. Do not accept any run if cooling times out, and do not compare unmatched operating windows. RKLLM does not provide generated IDs, so no cross-engine ID equality claim. |
| **P2 — correctness before H13 timing/promotion** | Fix and rerun H13 CPU gate, then full-model exactness | After P0 passes, run the same 10-request workload with `ONPU_WIDE_RAW_SWIGLU=1`, `ONPU_DECODE_FULL_FFN_TILE=1`, pinned ChatGLM checkpoint SHA; prove H13 executed and compare exact IDs/full logits to control. | The earlier candidate was skipped after the failed CPU receipt; the rerun gate now passes and a new serialized model cohort is pending. Require exact output checks before accepting its timing. The predicted 2.7–3.6 ms saving remains a hypothesis; it is not a result and is unlikely by itself to overcome the clean 21 ms/token decode gap. |
| **P3 — correctness before serving** | New-source cached/full/API qualification | Compare cached and full-prefill logits for fixed teacher continuations; then uncached/cached 64-token replies, streaming, cancellation/recovery, and context boundaries on the phase-consistent RMS source. | Four local full-vocabulary vectors are byte-exact; API retest is pending. Old 26-check results belong to a different source epoch and do not qualify the current recipe. |
| **P4 — only after correctness gates** | Repeated fair performance acceptance | Same source, W8A8 contract, cooled/matched clocks, workload and output count; preserve every trial and process median; report TTFT, prefill proxy, decode, IDs, native counts, memory and thermals. | Keep all failures and losses. Use the corrected raw-report summarizer, not the queue's inline summarizer. |
| **P5 — broader qualification** | Independent quality and intended model maximum | Predeclare an original-checkpoint/RKLLM quality protocol and test the intended longer-context/API workload. | Not run / not qualified. Benchmark-prompt exactness is not independent model-quality evidence. |

The earlier Nov 7 priority queue and its throttled A/oNPU/B arms are preserved in `runs/chatglm-priority-10x-20261106/`; H13 was skipped at that time. The H13 CPU gate subsequently passed on rerun, and a new serialized cohort is running in `runs/chatglm-priority-10x-20261107-cpu-pass/`. The MiniCPM conversion has since exited 137 from host-global OOM; do not retry it during hardware timing.

| Comparison (prefill / decode) | TTFT | Prefill proxy | Decode | Conditions and interpretation |
|---|---:|---:|---:|---|
| Published RKLLM | 1352.94 ms | 94.61 tok/s | 4.98 tok/s | Official published target. |
| Clean local RKLLM, greedy | 1372.5 ms | 93.28 tok/s | 5.013 tok/s | W8A8 opt-0, 63 decode steps, quiet max-clock cohort; reproduces the published claim within 1.4% prefill and 0.7% decode. |
| Clean selected oNPU backend | 1261.5 ms | 101.47 tok/s | 4.536 tok/s | Same workload and max-clock cohort; prefill is 1.09x faster than local RKLLM, decode is 9.5% slower. |
| Later public wide-SwiGLU backend | 2034.51 ms | 62.91 tok/s | 3.709 tok/s | Ten unprofiled backend requests at stock adaptive settings, 32 full-vocabulary vectors exact. Different source/clock cohort; not a replacement for the max-clock comparison above. |

The current decode question is **why RKLLM is about 9–10% faster at matched reported clocks**. The measured split closes with zero residual: **10.013 ms of NPU hardware deficit (44.9%) and 12.287 ms of host-cost deficit (55.1%)**, the latter because oNPU's host cost is 19.766 ms against RKLLM's retained 7.479 ms. Both figures come from the same submit tracer at the same `hw_elapse_time` boundary, so the attribution is like-for-like; the per-projection labels within it remain byte/time inferences. See the cost ledger above for the causality: the host gap is a consequence of the rate gap, not an independent lever.

## Full observation / hypothesis / test table

| Priority / status | Observation | Hypothesis or test | Result and decision |
|---|---|---|---|
| Reference | Clean ChatGLM RKLLM is 1372.5 ms / 5.013 tok/s; published is 1352.94 ms / 4.98 tok/s. | Does the published ChatGLM claim reproduce locally? | **Yes**, within 1.4% prefill and 0.7% decode for this artifact/runtime/clock setup. No need to reconvert ChatGLM to establish this claim. [`benchmark.md`](benchmark.md), [`benchmark-rkllm-target-chatglm-maxclock-20261106.json`](docs/benchmark-rkllm-target-chatglm-maxclock-20261106.json). |
| Withdrawn earlier cohort | Earlier local result 1948.1 ms / 4.877 tok/s was collected while a stale LFM QEMU converter and memory-starved session restore consumed CPU. | Could that slower local run establish a larger gap? | **No; withdrawn as contaminated.** Do not use it to revise the clean max-clock baseline. |
| Baseline process spread — unresolved | The earlier later-process RKLLM greedy medians were 4.7225 and 5.0555 tok/s (7.05% spread), with 63 decode steps; oNPU's later block was 4.5416. The Nov 7 serialized A/oNPU/B sequence has now also completed, but its arms are clock/thermal mismatched (A 4.527, oNPU 4.224, B 4.964 tok/s). | Is the 4.536-vs-5.013 clean decode gap stable enough to call? | **Not yet.** None of these later cohorts revises the clean max-clock baseline: A/B NPU clocks drifted, oNPU ran at 800 MHz, and the wrapper continued after `COOL TIMEOUT temp=55`. The official runner's 4.9965 is not comparable because it stopped at 16 decode steps. Keep 5.013 as the clean local RKLLM baseline; after the MiniCPM conversion, use the fail-closed cooling gate and matched conditions for another decode comparison. [`benchmark.md`](benchmark.md), `/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs/chatglm-priority-10x-20261106/summary-corrected.json`. |
| Nov 7 RKLLM A remeasure | New A arm completed 10 measured greedy requests, all 63 decode steps; median 4.527 tok/s / 2109.8 ms TTFT. NPU was 1 GHz in 2/10 and 800 MHz in 8/10; row temperatures were 82.2–85.9 °C. The log says `COOL TIMEOUT temp=55` before it starts. | Does this revise the clean max-clock baseline or prove published numbers wrong? | **No.** The cool helper timed out and the caller continued, so this is a thermally throttled diagnostic cohort, not a valid matched comparison. Fix the fail-open cool gate before a repeat; do not replace the clean 5.013 tok/s RKLLM baseline with this number. |
| Nov 7 RKLLM B remeasure | B completed 10 greedy requests, all 63 decode steps; 4.964 tok/s / 1423.2 ms TTFT, NPU at 1 GHz for 7/10 and 800 MHz for 3/10; temperature reached 82.2 °C. | Does B close the baseline uncertainty? | **No.** A/B differ by about 9.7% and both include clock/thermal drift; preserve as diagnostics, not a fair result. The fail-closed runner has not yet been exercised. |
| Nov 7 H13 CPU retry | After resolving import collection, pytest ran 20 passed, 2 failed, 6 skipped, 8 subtests (rc=2). Full-width INT8 layout generated remainder `n=-7232`; grouped FFN was not admitted with the candidate flag. | Did H13 pass its CPU correctness gate? | **No.** The failures are substantive and H13 timing was skipped. Fix and rerun only after the active conversion exits. |
| Capture: CPU | Each target has phase samples, bounded ISA disassembly (8 hot ranges per phase), and 24 selected hot-entry snapshots. Every snapshot records `x0`–`x30`, `sp`, `pc`, `FPCR/FPSR`, all `v0`–`v31` SIMD register values, bounded pointer-byte views, and nearby instructions. | Did the capture include RKLLM CPU kernels, ISA, and registers? | **Yes, within a bounded diagnostic scope.** The saved records contain the full SIMD bank at each selected hot entry, not a continuous trace through every instruction or every kernel. Disassembly is limited to selected hot ranges; stripped vendor code does not provide original source. Raw records: `rkllm-target-{chatglm3,minicpm3}-20261106-v1/results/targeted/phase-markers.jsonl`. [`benchmark-rkllm-target-captures-20261106.json`](docs/benchmark-rkllm-target-captures-20261106.json). |
| Capture: CPU kernels | Hot decode ranges include an FP16 dot (`fmla v*.8h`, `x0=160`, 247 samples), a softmax-class kernel (464 samples), and an INT8 activation quantizer in the wider capture analysis. | Is RKLLM doing the same host work as oNPU? | RKLLM also performs CPU-side attention/softmax and quantization. This supports comparing equivalent work, but sampled PCs and disassembly alone do not establish exact source semantics or end-to-end cost. |
| Capture: NPU | Owned inferior exited 0; 2800 submits seen; capture windows cover 3 prefill and 3 decode submissions. Six bounded capture files and nine task records are saved. | Did the NPU capture show the submitted tasks and command words? | **Yes, as diagnostic task evidence.** It records GEM/task mappings and ordered command words from read-only mappings. It is **not** a live MMIO register dump and does not include hidden prior hardware state, host packing/scheduling, or all preceding/following LLM work. |
| Capture: command match | For decode `m=1,n=1536,k=4096`, oNPU matches 103/108 RKLLM command words. The systematic difference is `CONV_CON1` bit 29. | If the command dump is nearly identical, should performance be at parity? | **No.** This is one shape/core task, not a whole-model schedule/layout equivalence proof. Transfer count, per-core N, packing, memory traffic, CPU helpers, synchronization, and measurement conditions still differ. Register similarity is not a drop-in performance recipe. |
| Capture manifest | Both NPU manifests report `complete:false` with `JSONEncoder.__init__() got an unexpected keyword argument 'flush'`; the files/tasks remain present. | Did the capture itself fail? | The inferior completed and artifacts remain, but the final manifest status is invalidated by the writer exception. Preserve `complete:false`; do not rewrite the historical reports. Root cause was `flush=True` passed to `json.dumps`; fixed in `/tmp/opencode/capture-target/capture_driver.py` and smoke-tested. The source that produced the old hash remains preserved as `/tmp/opencode/capture-target/capture_driver-v1.py`. |
| Decode bottleneck | About 5.99 GB of resident INT8 weights are read once per generated token. **Trace-measured** NPU hardware time is oNPU **200.864 ms (29.83 GB/s)** vs RKLLM **190.851 ms (31.39 GB/s)** on the same byte count; the best single oNPU tile reaches 30.49 GB/s. | Is decode limited by a bad matmul register recipe? | Evidence points primarily to a weight-streaming floor, and RKLLM streams the same weights **5% faster**. A safe equivalent win needs fewer bytes, better tiling, or a changed precision/algorithm basis; a copied register value alone is insufficient. Earlier figures of "206.3 ms at 29.3 GB/s" and an assumed 30 GB/s RKLLM rate are superseded by the trace. [`benchmark.md`](benchmark.md), `docs/benchmark-rkllm-target-decode-bound-20261106.json`, `runs/onpu-submit-trace-20261107-v3/`. |
| First decode profile | Instrumented decode was 265 ms/token: 1×24576×4096 NPU work 77.8 ms, 1×4096×4096 65.7 ms, CPU attention 28.2 ms, 1×4608×4096 16.9 ms, 1×2816×4096 11.6 ms. Its prefill JIT did not enter native replay (`prefill.runs=0`). | Can this profile select a prefill optimization? | **No.** It is useful decode attribution only; prefill was not profiled successfully in that run. A later native prefill profile supplies the separate prefill evidence below. |
| Decode CPU residue | Earlier 28.2 ms attention and 12.4 ms SwiGLU-pack numbers were captured with CPU6 around 408 MHz, not max CPU clock. At max clocks the whole CPU+copies residue is about 14.2 ms. | Can the low-clock helper timings be used to explain the clean max-clock gap? | **No.** The earlier comparison was corrected. Keep instrumented/low-clock timing separate from the clean max-clock result. |
| H29 attention/o_proj overlap | Activation quantization uses one scale per full row (`largest/127`), so a head group cannot be quantized before all 32 heads exist. This blocks **overlapping** attention with o_proj; it does **not** block reducing CPU-phase work. Even ideal zero-cost overlap estimates to 210.5 ms / 4.75 tok/s, short of RKLLM. | Can attention overlap with the output projection to close decode? | **Rejected for overlap only.** Exact per-head overlap changes scale semantics; current runtime lacks a valid completion primitive; idealized latency still misses RKLLM's 199.5 ms. Do not repeat without a new synchronization and arithmetic premise. |
| Decode CPU pool | `ONPU_CPU_DECODE_POOL=1` measured 4.516 tok/s versus 4.536 baseline. | Will parallelizing CPU attention reduce decode time? | **No measured gain; rejected.** Keep the selected ChatGLM decode pool off. |
| Decode grouped-down chain | Grouping three K=4096 down parts cut submissions 227→171/token and produced exact 64-token IDs. | Is decode submission-bound? | **No.** Clean ABBA pooled decode was 4.5183 vs 4.5209 tok/s (0.9994x); prefill ratio 1.0022x. Fewer submissions did not move decode, consistent with weight-streaming limitation. Keep the path prefill-only/default-off. [`benchmark-chatglm-grouped-decode-20261105.json`](docs/benchmark-chatglm-grouped-decode-20261105.json). |
| Decode flags | Clean three-run medians: `wfe` 4.5499, `borrow` 4.5619, `domains3_2g` 4.5521, `ONPU_ASYNC_IRQ_WAKE` 4.5569 tok/s vs 4.5362 baseline; cooled baseline / affinity 0–7 were 4.5528 / 4.5533. `ONPU_ASYNC_IRQ_WAKE` is the **idle wake source**, not an asynchronously submitted NPU job — the runtime has no async submit path at all (see submit model below). | Can small scheduler/worker/domain toggles close the remaining decode gap? | **No qualified win.** Sub-1% single-block differences are within variation. The no-shared-projections setup failed because configured weight domains were full. An earlier flag sweep overlapped another owner; those contaminated values are invalid and must not be reused. |
| Cache maintenance | Disabling cache cleaning measured 4.4525 tok/s decode and 1337.5 ms TTFT vs 4.536 / 1261.5 baseline. | Is cache cleaning the limiting cost? | **No; rejected.** Keep `--cache-cleaning`. [`benchmark.md`](benchmark.md). |
| K-split | Exact INT8 split kept full-depth quantization scales and summed INT32 partials before dequantization. IDs matched, but TTFT was 2792 vs 2750 ms, prefill 45.8 vs 46.5 tok/s, decode 3.619 vs 3.708 tok/s; decode submissions rose 14,301→26,838. | Does splitting K=4096 improve the large projection path? | **No; rejected.** More submissions and no prefill reduction. Do not repeat generic K-split. [`benchmark-chatglm-ksplit-reject-20261105.json`](docs/benchmark-chatglm-ksplit-reject-20261105.json). |
| Prefill profile | A native one-request profile attributed about 3.0 s: CPU sigmoid/gate 518 ms, CPU `E_64_27392_2` 338 ms, NPU 64×12288×4096 318 ms, CPU attention 272 ms, NPU 64×4096×4096 240 ms, quantize/dequantize 286 ms. | Is gate/activation work a useful prefill target? | It is material in that profiled cohort, but the CPU clock was low; component time is not a max-clock or unprofiled performance result. Use it to select candidates, then test whole requests. |
| Fused sigmoid + gate/up | Fused component was 1.53x faster (29.343→19.117 ms), exact on 9/9 CPU cases, but complete-model ABBA was slower: pooled 2732.3→2909.7 ms TTFT (−6.10% prefill), exact IDs. | Does fusing sigmoid with gate/up accelerate prefill? | **No; rejected.** Isolated speed did not survive full-model execution. Keep `ONPU_FUSED_GATE_MUL` default-off. [`benchmark-chatglm-fused-gate-abba-20261105.json`](docs/benchmark-chatglm-fused-gate-abba-20261105.json). |
| Token-major attention layout | `ONPU_CPU_PREFILL_LAYOUT=1`: 2702.8 vs 2690.3 ms; prefill −0.46%, decode −0.15%, exact IDs. | Does changing CPU prefill attention layout help? | **No material change; rejected.** [`benchmark-chatglm-attn-layout-20261105.json`](docs/benchmark-chatglm-attn-layout-20261105.json). |
| INT8 CBUF bank sweep | For M64/K4096, default `0x48` was the only tested fast/correct allocation; `0x90` and `0xb1` produced different raw INT32 hashes; `0x1b` and `0x6c` timed out. | Can a different CBUF allocation improve prefill? | **No safe alternative found; rejected.** Restore default `0x48`; do not repeat the sweep unchanged. [`benchmark-chatglm-int8-prefill-banks-20261105.json`](docs/benchmark-chatglm-int8-prefill-banks-20261105.json). |
| Task geometry / SDK recipe | SDK M128/K2048 was exact and 1.50x faster than non-SDK for N=12288; N=3072 was exact but tied. No qualified SDK descriptor for N=4096/4608/2816; M128/K2048 was slower than M64/K4096 there. | Can the whole prefill projection family switch to SDK M128/K2048? | **No.** Geometry-specific only; this explains why a generic K-split lost. A distinct task-chain/weight-reuse premise would need a new exact primitive test. [`benchmark-chatglm-sdk-task-micro-20261105.json`](docs/benchmark-chatglm-sdk-task-micro-20261105.json). |
| SDK K2048 primitive | INT32 output was exact and 24 independent CPU-dot cells passed, but two M64/K4096 tasks took 19.466 ms versus 26.390 ms for two SDK M128/K2048 plus sum. | Does splitting the prefill K=4096 operation into SDK K2048 tiles help? | **No; 35.57% slower latency.** Do not allocate duplicate 2.63 GiB weights or integrate this candidate. [`benchmark-chatglm-sdk-k2048-primitive-20261106.json`](docs/benchmark-chatglm-sdk-k2048-primitive-20261106.json). |
| Grouped prefill chain | Three-task M64/N4096/K4096 PC chains were 1.32–1.43x faster than separate tasks and FP32 outputs were bit-exact. Integrated 128×13696→4096 path was bit-exact and 1.88x faster (96.63→51.28 ms component median). | Can chaining/reusing down-projection weights lower full prefill time? | **Small measured full-model win.** Corrected ABBA: TTFT 2775.9→2727.6 ms (+1.77% prefill; pair gains 1.26%/2.23%), exact IDs; submissions 479→339 and CPU programs 1830→1466. Costs about 1.41 GB additional NPU weight memory. Keep `ONPU_INT8_GROUPED_SPLIT` default-off; it does not address decode. [`benchmark-chatglm-grouped-split-abba-20261105.json`](docs/benchmark-chatglm-grouped-split-abba-20261105.json). |
| Vector sigmoid | Standalone materialized sigmoid passed 72/72 exact CPU cases (random bits, exponent boundaries, wide finite values, NaNs/padding, multiple depths/rows); component 5.255→1.907 ms across 32 alternating blocks. | Can the existing sigmoid implementation be sped up without changing its materialized interface? | **Promising prefill-only candidate.** Two model pairs improved prefill 6.68% and 7.23%; pooled 45.908→49.101 tok/s, while decode was essentially flat (3.701→3.715). All 24 generated sequences matched. The ~94 ms extrapolated across 28 layers is not enough by itself to close the prefill gap; not promoted alone. Raw-packing follow-up incorporates the improved vector-sigmoid control. [`benchmark-chatglm-vector-sigmoid-cpu-20261106.json`](docs/benchmark-chatglm-vector-sigmoid-cpu-20261106.json), [`benchmark-chatglm-vector-sigmoid-model-20261106.json`](docs/benchmark-chatglm-vector-sigmoid-model-20261106.json). |
| Raw SwiGLU packing | CPU packet/scale oracle passed; linked sequence 35.006→7.574 ms over 24 alternating blocks. First backend pair: TTFT 2584.95→2046.03 ms, prefill 49.52→62.56 tok/s (+26.3%), decode 3.698→3.703; native prefill direct inputs 479→171. All 12 measured 64-token sequences matched. Later full-logit regression passed 32/32 vectors byte-for-byte. | Does retaining raw INT32 gate/up outputs through SwiGLU avoid costly FP32 intermediates and duplicate transfers? | **Best measured prefill candidate in this source cohort; not yet a selected/API-qualified result.** Public wide backend later completed 10 requests and 32 full vectors exact, but API and independent quality remain unqualified; keep source epochs separate. [`benchmark-chatglm-raw-pack-model-20261106.json`](docs/benchmark-chatglm-raw-pack-model-20261106.json), [`benchmark-chatglm-public-wide-20261106.json`](docs/benchmark-chatglm-public-wide-20261106.json). |
| Partial-RoPE QKV CPU path | Actual tinygrad Q/K/V-cache oracle passed 12/12 exact cases across rows 1/17/128, starts 0/7/384, finite/zero/extreme values. Static component 2.322→1.684 ms; symbolic temporary-thread path regressed 2.615→2.991 ms; shared-pool path improved 1.471→1.272 ms. | Can partial-RoPE QKV work be fused with reusable CPU workers? | **Numerically qualified component only; no full-model claim.** Estimated ~5.6 ms across 28 blocks is a hypothesis. Do not integrate until source-level dispatch and dynamic rebinding are tested and the full-model profile shows material benefit. [`benchmark-chatglm-partial-qkv-cpu-20261106.json`](docs/benchmark-chatglm-partial-qkv-cpu-20261106.json). |
| Cache/full-prefill consistency | Before all-row RMS change, four cached/full vectors were not byte-exact; relative RMS was 0.0655–0.1267 and one argmax differed. Mismatch reproduced with and without raw SwiGLU. | Did raw SwiGLU cause the cached/full mismatch? | **No.** Same mismatch without raw packing. First-layer CPU probe implicated prefill/custom versus decode/tensor RMSNorm scale-bit differences, but that alone did not prove cause. [`benchmark-chatglm-cache-diagnostic-20261106.json`](docs/benchmark-chatglm-cache-diagnostic-20261106.json). |
| Phase-consistent RMSNorm | `ONPU_CPU_RMS_ALL_ROWS=1` for width 4096 produced four teacher-forced full-vocabulary vectors byte-exact between cached and full paths. | Does using the same RMSNorm path for all rows fix that cache discrepancy? | **Yes for those four vectors.** However arithmetic/rounding changed relative to the prior recipe; this is cache-consistency evidence, not independent quality. API/cache/stream/context qualification on the new source is still required before performance interpretation. [`benchmark-chatglm-norm-consistency-20261106.json`](docs/benchmark-chatglm-norm-consistency-20261106.json). |
| API timing and serving | Earlier public API run had 26 serving checks and a cached 64-token exact reply, but its decode metric used first-visible-text time and could overstate throughput. A later corrected-metric API run exposed a harness `None` comparison; API v2 then completed 10 timing requests but failed cached/uncached functional qualification (cached 4-token reply was newline; uncached was “Building a”). | Is the backend candidate already qualified as an ordinary API recipe? | **No.** Keep the old 26-check result as its own source epoch; latest API qualification failed and is retained. The all-row RMS fix has not yet completed the required API/cache/context retest. Correct decode timing uses generated-token timestamps, separate from visible-text TTFT. [`benchmark-chatglm-public-api-20261106.json`](docs/benchmark-chatglm-public-api-20261106.json), [`benchmark-chatglm-api-metric-correction-20261106.json`](docs/benchmark-chatglm-api-metric-correction-20261106.json). |
| Older file-backed model attempt | Initial three-domain ChatGLM load hit the 2 GiB RAM reserve before timing. A later file-backed packed-CPU run completed six requests at 55.69 prefill / 4.32 decode tok/s vs published 94.61 / 4.98; stable IDs within that run. | Does file-backed loading solve the whole ChatGLM timing/quality objective? | It solved a memory-admission problem, **not** the performance gap; that old CPU/NPU candidate remained below RKLLM and did not qualify whole-model INT8, independent quality, API, or maximum context. [`benchmark-chatglm-mapped-weights-v1.json`](docs/benchmark-chatglm-mapped-weights-v1.json), [`benchmark-chatglm-mapped-verification-v1.json`](docs/benchmark-chatglm-mapped-verification-v1.json). |
| Current single-owner state | No ChatGLM test/benchmark process was present on the latest process check; MiniCPM opt-0 HF conversion is running. | Can ChatGLM tests start now? | **No.** Honor the single-owner rule: wait for conversion completion, then prioritize fixing/rerunning the H13 CPU gate before any new ChatGLM performance cohort. |
| Independent output quality | Raw packing has exact full logits for 32 vectors on the benchmark prompt and exact generated IDs within paired runs. | Does exact local regression prove equivalence to the original checkpoint or RKLLM output quality? | **No.** It proves regression against the chosen local control/prompt only. Independent original/RKLLM quality and model-maximum context are still open. |

## Bottom line

The decode question is now answered by measurement rather than inference. oNPU's NPU work is **200.864 ms/token of hardware time** (submit trace, `hw_elapse_time`, matching the in-process profile to 0.26%), against RKLLM's **190.851 ms** on the same tracer and the same 5.99 GB. Its host cost is **19.766 ms** against RKLLM's **7.479 ms**. The gap is **22.300 ms = 10.013 NPU + 12.287 host**, closing with **zero residual**.

One lever was implemented and measured: `--tile-columns 13696` removes the 2816-wide gate+up tail that ran at 25.71 GB/s. Three gates passed — decode submits **227.0 → 229.0/token** (exactly the head splitting 3→5 tiles, which thermal drift cannot fake), throughput **4.3187 → 4.3928 tok/s (+1.715%)**, generated IDs bit-identical. On the clean baseline that is **220.630 → 216.910 ms/token, 4.536 → 4.610 tok/s**, narrowing the gap to RKLLM A from 22.300 to **18.580 ms (9.4% slower)**.

**The objective is not reachable under the fixed W8A8 contract.** The enableable levers are the per-phase retile (~1.2 ms), the down-path retile (~2.0) and copy elimination (1.827) — about **5.0 ms total**, giving **~215.6 ms / ~4.64 tok/s** against RKLLM A's 198.330 / 5.042. Two independent bounds close the remaining gap: (i) removing **all** non-NPU time still leaves 200.864 ms = **4.9785 tok/s**, and (ii) oNPU streams the same 5.99 GB at **29.83 GB/s** where RKLLM achieves **31.32**, and even at oNPU's best observed single-tile rate (30.49) the NPU floor is 196.509 ms. Crossing RKLLM requires fewer bytes — speculative decoding or reduced precision — which changes the comparison basis and needs an explicit user decision.

Three facts in this ledger are load-bearing and were established by correction, not assumption. The profile holds **27 labels**: the NPU subtotal is 204.433 ms over 9 rows and the CPU subtotal 59.185 ms over 14, totalling 265.446. The per-token divisor is **123** — twelve labels with independently known call counts all divide to exactly 123.00. Real copy cost is **1.827 ms** (D2H 1.657 + H2D 0.170) over ~7 MB at ~4 µs/call, i.e. latency-bound.

Earlier capture claims stand as scoped: bounded CPU ISA disassemblies and 24 hot-entry snapshots include GPR/control state and all 32 SIMD registers, and bounded NPU captures contain ordered command words plus task/GEM mappings, not live MMIO. One ChatGLM decode shape matches 103/108 command words, but that match does not prove schedule, layout, host-work or latency parity. The fresh Nov 7 A/oNPU/B arms remain thermally throttled and do not revise the clean max-clock claim.

### Primary evidence

- `benchmark.md` — current target comparison, candidate history, capture limitations.
- `plan.md` — ChatGLM decode status, open gates, and serialized work policy.
- `docs/benchmark-rkllm-target-captures-20261106.json` — capture and command-match summary.
- `docs/benchmark-rkllm-target-chatglm-maxclock-20261106.json` and `docs/benchmark-rkllm-target-chatglm-maxclock-onpu-20261106.json` — clean max-clock reference/control.
- `docs/benchmark-rkllm-target-decode-bound-20261106.json` and `docs/benchmark-rkllm-target-decode-attempts-20261106.json` — decode floor and attempts.
- `docs/benchmark-chatglm-*.json` — per-candidate CPU/model/API evidence; each is tied to its own source epoch.
- `/tmp/opencode/run-chatglm-priority-10x.sh`, `/tmp/opencode/after-lfm-h13-cpu-tests.sh`, `/tmp/opencode/run-chatglm-h13-cpu-after-queue.sh`, `/tmp/opencode/summarize-chatglm-priority-results.py` — active queue, P0 gate/retry, corrected result calculation.
