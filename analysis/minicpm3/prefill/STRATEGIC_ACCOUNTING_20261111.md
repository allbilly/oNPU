# MiniCPM3 prefill — why a *bit-exact* win is arithmetically out of reach, and what that means

Written after soak v4 (`soak4-prefill-paired-20261111-065048`) returned a pre-registered, decisive
**LOSE** (median Δ **+91.1 ms**, 9/9 pairs, CI [+66.6,+92.8]).

## The two budget ledgers (all measured, same prompt/checkpoint)

| ledger | oNPU (7 levers, soak v4) | vendor RKLLM (measured 2026-11-10) |
|---|---:|---:|
| **prefill walls** | 1500.7 ms median | 1406–1449 ms median (1468 ms wall in the ioctl-shim measurement) |
| NPU phase (labels `ROCKCHIP:`) | ~465 ms | **~780 ms** (vendor runs MLA QK+PV as FP16 CNA matmuls) |
| host phase (CPU+COPY) | ~1035 ms | **~690 ms** |

The vendor's **NPU phase is 315 ms larger** and its **host phase 345 ms smaller**. Our host-side work
is 1035 ms against their ~690 ms; the bit-exact route has already removed 272 ms
(1773.2 → 1500.7) and the remaining *measured* headroom is the MLA projection kernel
(1903 µs/call vs a 1162 µs roofline ⇒ **92 ms**) plus unquantified swiglu-pack/copy slack.

## The arithmetic that closes the question

- To reach *parity* with RKLLM's median (1408 ms) we need **−92.7 ms** — almost exactly the projection
  kernel's entire measured headroom (92 ms to 100 % of the A76 2.00-FMLA/cycle ceiling). That means
  parity requires the projection kernel to be **perfect**, with nothing left for margin.
- To *win by ≥20 ms* (the campaign's own pre-registered standard) we need **−112.8 ms**, i.e. the
  projection kernel at 100 % **and** another ~20 ms from other levers whose headroom is unquantified
  and whose structural candidates are already measured negatives (attention 8-unit blocking,
  pointer-hoist, pv8, vector-max; NPU-projection move; shared host pool).
- **Conclusion:** the bit-exact path can plausibly reach *parity-ish* but **cannot produce a
  defensible win** on this stack, because the host phase is structurally 345 ms heavier than the
  vendor's and the only remaining ≥50 ms lever is already 61 % of its hardware ceiling.

## The one route that did win — and why it stays closed

The vendor-style FP16 NPU attention lever (`ONPU_ATTN_FP16_NPU=1`) measured **1305.4 ms** median
against RKLLM 1462.5 in the same window — a genuine −157 ms **win** — by moving the attention's
QK+PV to the NPU (host attention 465 ms → ~120 ms) while keeping the softmax exact on the CPU.
It is **CUT** as a quality NO-GO: 4 distinct tokens/128 with a period-1 attractor vs RKLLM's coherent
36; reproduced twice; a block-0-exact hybrid still degenerates; the cause is certified systematic
FP16-rounding accumulation over 62 layers (`attn-npu/wiring/gate/debug/FINAL_VERDICT_task26.md`).
**A speed win on MiniCPM3 prefill therefore requires a numerics change that fails competitor parity.**
That is a *result*, not a gap in the work: it is the boundary of the bit-exact basis the benchmark
was defined on (W8A8, identical `generated_ids`).

## What was actually delivered for MiniCPM3 (all bit-exact, ids 64/64)

| lever | gain | status |
|---|---:|---|
| row-fold, value-row-major, row-paired attention (b1) | −196 ms (1773.2 → 1576.8) | qualified |
| quantize share (b2) | −14 ms | qualified |
| FFN residual fold (b4, folded into the SwiGLU-pack route) | −6 ms reproducible (−43.7 in one window) | qualified, overstated by A/B |
| MLA projection k-pair kernel (`ONPU_MLA_PROJ_KPAIR`) | **−45 ms** reproducible | qualified, ABBA −25 ms single-window |
| **total** | **−272 ms (−15.3 %)** | 7 levers, 0 numerics changes |

Decode is already a **win** (6.02 tok/s vs RKLLM 5.83, soak-minicpm3-hb-v1 +3.89 %, bit-exact).

## Recommendation to the user (choose one)

1. **Publish the honest position**: MiniCPM3 decode wins; prefill is −91 ms (6.5 %) behind and
   structurally cannot win on the bit-exact basis; the FP16-attention lever that would win is a
   documented quality CUT.
2. **Authorise a second numerics basis** for MiniCPM3 prefill only (vendor-style FP16 attention),
   and report it under the competitor-parity protocol rather than the bit-exact one. That path
   measured −157 ms *but* fails the quality gate today; making it pass needs a numerical fix
   (e.g. compensated/error-feedback accumulation over layers), which is a research-sized task, not
   a tuning task.
3. Attack the vendor's host phase instead (their 690 ms): it implies their host kernels are ~345 ms
   cheaper than ours, which is the only non-numerics route to parity — worth a fresh decomposition
   of what they actually launch (the earlier ioctl-shim measurement exists but the host breakdown
   was never computed).

Recommended: **1 + 3** (publish honestly, then decompose the vendor's host phase); 2 only with
explicit authorisation and with the quality gate as the acceptance criterion.
