# Should we move more prefill work to the NPU? Should we use the dumped vendor registers?

Answering both questions with the measured tables. Short answers first:

| question | answer |
|---|---|
| **Move more prefill work to the NPU?** | **Only via a numerics change.** The NPU sits **68.7 % idle** (1,022 ms of a 1,488 ms prefill) and all work is serialized, so the *headroom* is real — but **no remaining CPU work can move to the NPU and stay bit-exact**, and the single measured attempt that did it lost quality. |
| **Use the dumped vendor registers in oNPU?** | **Not for the GEMMs** — we already beat the vendor **1.67×** on the NPU phase (466.3 vs 777.5 ms). Porting their A16/C4 recipe has **no upside there**. The registers are valuable for one thing only: they are the **proof and recipe** that the vendor buys its host time by moving attention to the NPU. |

---

## 1. The opportunity is real: the NPU is idle 68.7 % of prefill

Measured (`arms/F32W2-ON1`): wall **1488.0**, CPU **969.3** (65.1 %), NPU **466.3** (31.3 %),
copies **42.1**. Label sum 1477.7 vs wall 1488.0 ⇒ **the phases are serialized, not overlapped**.
⇒ **NPU idle ≈ 1022 ms = 68.7 % of the prefill.** The device is not the bottleneck; the CPU is.

Why it cannot be overlapped instead (**measured, not assumed**):
- `CONFIG_ROCKCHIP_RKNPU_FENCE is not set` on this kernel ⇒ `RKNPU_JOB_FENCE_OUT` returns `-EINVAL`,
  so there is no fence fd to poll.
- `RKNPU_JOB_NONBLOCK` sets `RKNPU_JOB_ASYNC` and calls `rknpu_job_schedule`, **but** the driver
  only fills `args->task_counter` in the blocking branch (`rknpu_job.c:823-840`) and there is no
  completion-query ioctl. So a nonblocking submit cannot be waited on ⇒ **async overlap is
  unavailable on this kernel, for any engine.** (Same conclusion as `chatglm.md` §"both engines are
  fully blocking", now re-verified against the driver source.)

So the only way to use that idle 1022 ms is to **move work onto the device**.

## 2. But almost nothing can move and stay bit-exact — and that is structural

The one distinction that decides this: **NPU integer arithmetic is order-independent, NPU float
arithmetic is not.**

- Our existing NPU matmuls are **INT8 × INT8 → INT32**. Integer accumulation is exact and
  associative, which is *why* they are bit-exact regardless of tiling, core split or chaining order.
  That is also why we can beat the vendor's register recipe with impunity — the result is invariant.
- Every remaining CPU item is **float**: attention QK/PV (FP32 accumulate, ascending-k), softmax
  (transcendental polynomial), projection (FP16 weights × FP32 activations), rmsnorm, SwiGLU pack,
  quantize/dequantize, residual adds.
- On the NPU, FP16 CNA/DPU accumulation **differs in order and intermediate precision** from our
  ascending-k FP32. So **no float work can move to the NPU and stay bit-exact**, by construction.

**This is why the lever that would win is a numerics change**, not an engineering step:
moving MLA attention QK+PV to the NPU measured **1305.4 ms vs 1462.5 (−157.1 ms)** — a genuine
win — and produced **4 distinct tokens/128 with a period-1 attractor** against the vendor's coherent
36. Cause certified as systematic FP16-rounding accumulation over 62 layers, reproduced twice,
block-0-exact hybrid still degenerate. **CUT for quality.**

Cross-check on the projection: it is the other candidate (197.5 ms, 78–80 % of the A76 roofline,
so the CPU has only 53.4 ms left to give). Moving it to grouped FP16 NPU matmuls was **measured
net-neutral (+3.4 ms)** — the grouped op is task-bound (40 tasks/call, 0.911 ms/call for 124 calls)
and its pack materialised 95 ms — **and it also changed the ids**. So even the "cheapest" migration
fails both speed and exactness.

## 3. What the dumped registers are actually good for

The register/BO capture (`analysis/minicpm3/rkllm-regs/`) is not a source of speed for our GEMMs —
we already run the same matmuls **1.67× faster** (oNPU 466.3 vs vendor 777.5 ms wall), because our
dispatch is 1 ioctl / 3 tasks versus their one single-core ioctl per matrix, and our INT8 bodies are
already at the practical optimum. Porting the A16/C4 M64 recipe (surface M=64, rows split 14+50,
`0x107c=64`, `0x40c0=8192`, banks 132) would tune a phase where we are already ahead.

Its real value is **diagnostic**, and it delivered exactly two things:
1. **Proof of the trade**: the decoded plan shows 8 matmuls × 3 cores per layer-chunk, and the
   measured class split (`tn=6` 1,848 submits / 1,096.9 ms, `tn=12` 366 / 876.1, `tn=3` 753 / 94.4,
   dom1 9,920 / 246.9) accounts for the whole NPU wall once divided by 3 parallel cores
   (**777.5 ms ≈ 780 measured**). The residual — the vendor's attention on the NPU — is what makes
   their host phase only 634.4 ms against our 969.3 ms.
2. **The recipe for the option we cannot take**: their FP16 CNA attention bodies are captured
   (`vendor_body_sample.txt`), which is what made the −157 ms lever implementable in the first
   place — and what let us measure that it fails quality.

**Bottom line:** the registers already did their job. Using them to port GEMM recipes would spend
effort on the one phase where oNPU is already decisively ahead.

## 4. So what should we actually do?

The two options, stated as a decision:

| option | what it buys | what it costs | verdict |
|---|---|---|---|
| **A. Stay bit-exact, do not migrate** | nothing from NPU idle; keep chasing the CPU roofline (projection 53.4 ms + attention 178.6 ms of headroom) | requires attention restructuring at 33 % → ≥70 %, ten prior attempts failed | the current forecast: host+proj@85+attn@70 = **1375.7 ms, −35.1 vs RKLLM median** |
| **B. Migrate attention to the NPU (numerics change)** | measured **−157.1 ms** (1305.4 vs 1462.5): this *clears* the deficit on its own | fails competitor parity (4 distinct tokens/128); would need a numerical fix (compensated / error-feedback accumulation, or selective exact layers) — research-sized | not ship-able as measured |

**Recommendation: A, with one addition.** Do not port registers further and do not re-open the FP16
attention lever as-is. Instead:
1. Attack the **attention fixed-cost slice** (`attn9`: 0.69 ms/call of the 7.54 = 43 ms/prefill of
   pure loop/guard overhead at 33 % efficiency) — that needs no numerics change and no new
   register economics.
2. Then the **projection weight-stationary rewrite** (53.4 ms of headroom, and it has delivered
   twice already: kpair −25 ms, f32w −36.8 ms).
3. If and only if a soak then shows ≥85 % of roofline on both kernels and still a deficit, revisit
   option B under the competitor-parity protocol — with the dumped vendor bodies as the implementation
   reference (that is the one durable value of the capture).

**Correction to my own forecast:** an earlier revision of row 1 claimed −40 ms from two host folds.
Both were measured this round and **neither fires**: `E_40_128_64_4` is unchanged with
`ONPU_MLA_ATTN_DIRECT_VALUE` (28.31 OFF vs 29.11 ON, because the query reaches the attention as an
already-materialised `COPY`), and the worker's independent profile says `E_40960_4` does not
reproduce as a standalone kernel either. **Row 1 is −0 ms until re-profiled**, so the host+proj@85
path lands ≈1470 ms (+59), and the win rests entirely on attention work.

Sources: `arms/F32W2-ON1/profile.jsonl` + `minicpm3-backend.json` (oNPU CPU/NPU/copies/wall),
`rkllm-regs/vendor-timing/vendor_submits_{1,2,3}.jsonl` + `VERIFY.md` (vendor classes and wall),
`rkllm-regs/DISPATCH.md` (decoded plans), `rknpu-driver-fix-20260818/drivers/rknpu/rknpu_job.c`
(fence/nonblock source), `attn-npu/wiring/gate/debug/FINAL_VERDICT_task26.md` (the CUT lever),
`../npu-proj-hw/README.md` (the net-neutral projection migration),
`../attn9/README.md` (the attention attribution), `../PREFILL_FORECAST_CORRECTED.md`.
