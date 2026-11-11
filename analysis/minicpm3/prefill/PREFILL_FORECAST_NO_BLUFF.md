# MiniCPM3 prefill — VALID baseline, decomposition tables, and forecast (rev 10, 2026-11-12 03:20)

Supersedes every earlier baseline. Built under the corrected protocol: **5 measured trials in ONE
process per arm**, 3 warmups, **page-cache pre-warm** of the 4.51 GB `.rkllm`, **cooldown before each
arm**, and the **decode-rate sentinel** as the validity gate.

## Validity — all gates passed on both arms

| gate | RKLLM | oNPU |
|---|---|---|
| decode sentinel ≥ 5.70 tok/s | 5.890–5.909 ✅ | 5.766–5.797 ✅ |
| NPU 1 GHz | 1.0 all ✅ | 1.0 all ✅ |
| sd across 5 trials | **3.8 ms** | **3.2 ms** (settled 4) |
| labels reconcile to wall | — | **99.5 %** |

## BASELINE

| engine | trials (TTFT ms) | median | sd | decode tok/s |
|---|---|---:|---:|---|
| **RKLLM** | 1409.9, 1401.9, 1401.3, 1400.8, 1401.4 | **1401.4** | 3.8 | 5.890–5.909 |
| **oNPU** | *1498.5*, 1497.2, 1499.6, 1504.8, 1501.2 | **1500.4** | 3.2 | 5.766–5.797 |

> **DEFICIT +99.0 ms — ratio 0.9340. oNPU is 6.6 % behind.**

Both arms are now tight (sd ≤ 3.8 ms), so **the measurement can resolve sub-1 % effects** — the
problem that invalidated soak v4/v5/v6 is fixed.

---

# TABLE 1 — CPU / host time, oNPU vs RKLLM

| host item | oNPU ms | calls | µs/call | RKLLM | cross-engine note |
|---|---:|---:|---:|---|---|
| **fused attention** (qk+softmax+pv) | **465.47** | 62 | 7510 | **absent** | RKLLM runs MLA QK+PV as **FP16 CNA matmuls on the NPU**; softmax on CPU. **This row is the entire structural difference.** |
| **MLA projection** | **195.01** | 124 | 1573 | **absent** | also on RKLLM's NPU |
| activation **pack** | 103.64 | 62 | 1672 | smaller | RKLLM's FFN packs on the NPU |
| **quantize** | 45.28 | 438 | 103 | | |
| **`E_*`/`r_toks`** elementwise+layout | 146.99 | ~1900 | — | | includes the q_nope handoff copy |
| **dequantize + residual fold** | 45.14 | 314 | — | | |
| **rmsnorm** | 15.31 | 125 | 122 | | |
| **query head / rope** | 13.75 | 62 | 222 | | |
| **CPU subtotal** | **986.74** | | | **UNKNOWN** | not decomposed from the vendor trace (see note) |
| **COPIES** | **38.80** | 1434 | | | `ROCKCHIP->CPU` 29.72 + `CPU->ROCKCHIP` 9.06 |
| **TOTAL (labels)** | **1492.66** | | | | **99.5 % of the 1500.4 wall** |

**RKLLM's host total is NOT in this table, and I will not invent one.** The vendor trace
(`rkllm-regs/vendor-timing/`) supports deriving `gap = t0(i+1) − t1(i)` on the same `core_mask` stream,
which previously gave **634.4 ms** — but that was a **different cohort**, and mixing cohorts is the
error that produced the retracted "−13 %". Stating the oNPU side fully and marking the rival side
`UNKNOWN` is the honest form. What the table *does* establish is decisive: **660.5 ms of oNPU's host
work (attention + projection) is work RKLLM does not do on the host at all.**

---

# TABLE 2 — NPU / device time, oNPU vs RKLLM

| device item | oNPU ms | calls | RKLLM | cross-engine note |
|---|---:|---:|---|---|
| `int8_64_12288_2560` (gate+up joint) | **214.37** | 124 | same op | oNPU beats vendor per-op (see below) |
| `int8_64_2560_4096` | 82.80 | 124 | same op | |
| `int8_64_2560_2560` | 45.03 | 124 | same op | |
| `int8_64_2560_2304` | 41.65 | 124 | same op | |
| `int8_128_3840_768` | 25.18 | 62 | same op | |
| `int8_64_768_2560` | 21.44 | 124 | same op | |
| `int8_64_512_2560` | 16.88 | 124 | same op | |
| `int8_64_288_2560` | 13.86 | 124 | same op | |
| `int8_1_24384_2560` (lm_head) | 5.89 | 3 | same op | |
| **device subtotal** | **467.1** | | **~777.5** (vendor, class Σ/3) | **oNPU is 1.67× faster on device** |
| **attention QK+PV on device** | **0** | — | **~406 EST** | **the asymmetry that decides the phase** |

**The device table says oNPU wins its own device phase by 310 ms — and still loses the request.**
That is only possible because the device phase is not the critical path: oNPU's host work (986.7 ms)
dwarfs its device work (467.1 ms), while the rival's host work is roughly *half* of its device time.

**Serialization check:** `CPU + NPU + COPY = 1492.7 ≈ wall 1500.4` ⇒ **the phases do not overlap.**
Recall async submission is impossible on this kernel (`CONFIG_ROCKCHIP_RKNPU_FENCE` unset;
`RKNPU_JOB_NONBLOCK` never fills `task_counter`; no completion-query ioctl).

---

# FORECAST — path to win

## The path I researched this round and had to reject

I read the shipped PV stage (`rockchip_mla_attention.c:116-134`) and hypothesised the latent-cache block
is **re-read 32 times** (once per c-iteration), i.e. 2,684 MB of L2 traffic per call, and that a
key-outer loop with 6–8 resident c-vectors would cut it 4–6× for **−80…−117 ms**. I checked the
register budget (rows=4, cvec=6 → 24 accumulators + 8 overhead = 32 regs, *just* fits).

**`pvbench.c` refutes it:**

| loop order | ms/call | vs shipped |
|---|---:|---:|
| **c-outer (shipped)** | **0.0132** | — |
| key-outer cv4 | 0.0211 | **+59.3 %** |
| key-outer cv6 | 0.0185 | **+40.0 %** |
| key-outer cv8 | 0.0129 | **−2.4 %** (noise, and cvec=8 does not fit) |

**Why it failed:** the c-outer body already has a favourable load:FMA ratio (each `p0[key]` feeds
**four** accumulators), and the 64 KB block is **L2-resident**, so logical re-reads are hits the OoO
engine hides behind the 4-row FMA work. Also, my L2 model predicted **4.65 ms/call** for a stage that
**measures 2.46 ms/call** — a 1.9× inconsistency that should have stopped the proposal before I ran it.

## The row table

| # | candidate | Δ ms | tag | counts? |
|---|---|---:|---|---|
| 0 | **current** | — | **MEASURED** | — ⇒ **+99.0 behind** |
| 1 | batched-pack lever (in `tree`) | built in | **MEASURED, banked** | already in 1500.4 |
| 2 | **PV loop-order (cache re-read)** | **0** | **REFUTED this round** | **no** — key-outer is slower at every fitting width |
| 3 | projection → 85 % of roofline | **0** | **WITHDRAWN** | no — 12 loads/32 FMA = 38 % of issue; `fcvtl` was the last deletable |
| 4 | attention → 70/80 % of floor | **0** | **WITHDRAWN** | no — 10 measured structural negatives |
| 5 | `E_*`/`r_toks` (147.0 ms) | **0** | **MEASURED-IRREDUCIBLE** | no — 24–28 GB/s ≥ 100 % of the measured 24.2 GB/s ceiling |
| 6 | kill 64 KB pack scratch | **0** | **DISPROVEN** | no — pack streams at 4.0 GB/s = 16 % of ceiling ⇒ issue-bound |
| 7 | quantize pass A | 0…−14 | **WITHDRAWN** | no — chunking is flat ⇒ L2-resident, production 1.46× the one-read floor |
| 8 | `static_layout=1` | **+220** | **MEASURED NEGATIVE** | no |
| 9 | direct-value / fast-causal | **0** | **MEASURED** | no |
| 10 | move float work to NPU | **0** | **IMPOSSIBLE** | no — INT32 order-independence is why the current matmuls are exact |
| 11 | port vendor registers | **0** | **NO UPSIDE** | no — we are 1.67× faster on device |
| 12 | dequantize dedupe | 0…−14 | **HYPOTHESIS** | **no** |
| 13 | rmsnorm | 0…−6 | **HYPOTHESIS** | **no** |
| — | FP16 NPU attention | **−157.1** | **MEASURED but CUT** | **no — quality (4 tokens/128)** |

## The arithmetic

```
deficit (measured, valid)     +99.0 ms
rows 12-13 optimistic          0 … −20
                              --------
best case remaining           +79.0 … +99.0 ms behind
banked lever                  already inside the 1500.4 baseline
```

## What would have to be true

| route | requirement | status |
|---|---|---|
| **A** delete ≥99 ms of host instructions | 660.5 ms of that host work is attention+projection, which the rival does **on its NPU**. No deletable instruction remains in either. | **closed** |
| **B** delete FLOPs | MLA absorption is already the cheap form; attention is dense causal | **none** |
| **C** change numerics — move attention/projection to the NPU as FP16 | **−157.1 ms MEASURED** and would win outright | **CUT: fails competitor parity (4 distinct tokens/128 vs 36 coherent)** |
| **D** overlap host and device | impossible on this kernel (no fence, no completion query) | **closed** |

## Honest verdict

**There is no bit-exact path from +99.0 ms to a win.** The gap grew from +50–66 ms to **+99.0 ms**
because the earlier baselines were measured with a **different runner configuration** (`--runs 1`,
missing seven replay/packing flags, no page pre-warm). The valid number is worse, and I am reporting it
as the baseline rather than keeping the flattering one.

**The structural fact the two tables make unavoidable:** oNPU spends **660.5 ms** of host time on
attention + projection that RKLLM executes on its NPU in ~406 ms of device time. That is the gap, it is
architectural, and the only mechanism that closes it is Route C — which is a **quality decision for the
user**, not an engineering one.

**5 of 6 phases remain genuinely won** (LFM2.5-VL both, ChatGLM3-6B both, MiniCPM3 decode). MiniCPM3
prefill is not one of them.
