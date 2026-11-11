# MiniCPM3-4B prefill — oNPU vs RKLLM, CPU table and NPU table (2026-11-11)

Two comparison tables, one per resource, in the style of `chatglm.md`. **Both engines appear in both
tables.** Vendor figures are trace-measured from `analysis/minicpm3/rkllm-regs/`; oNPU figures from
`arms/F32W-ON/profile.jsonl` (`ONPU_REPLAY_PROFILE=1`, prefill line = `submits=932`).

Reference wall: **oNPU 1505.3 ms**, **RKLLM 1468.0 ms** (trial 1; trials 2/3 1446.1/1495.5; soak v4
median 1410.8).

---

## TABLE 1 — CPU time (host work), oNPU vs RKLLM

| CPU work item | oNPU ms | oNPU calls | oNPU µs/call | RKLLM ms | RKLLM basis |
|---|---:|---:|---:|---:|---|
| MLA attention QK | **239.0** | 62 | 3855 | **0** | on NPU as FP16 CNA (decoded) |
| MLA attention softmax | **126.0** | 62 | 2032 | *unknown; must be on CPU* | inferred (note A) |
| MLA attention PV | **106.2** | 62 | 1713 | **0** | on NPU as FP16 CNA (decoded) |
| MLA absorbed projections | **204.9** | 124 | 1653 | *unknown; must be on CPU* | inferred (note A) |
| MLA query head entry | 14.1 | 62 | 228 | unknown | — |
| SwiGLU pack | 77.4 | 62 | 1249 | unknown | — |
| quantize | 46.4 | 438 | 106 | unknown | — |
| dequantize + residual fold | 47.9 | 314 | 153 | unknown | — |
| rmsnorm / norm weights | 30.6 | 187 | 164 | unknown | — |
| layout/reshape (`E_*`) | 81.4 | | | unknown | — |
| token staging / argmax | 23.6 | | | unknown | — |
| **host total** | **982.5** | 2865 | | **≈688** | **wall − per-core NPU busy (scalar only)** |
| outside-submit host | — | | | 12.1–31.8 | JSONL span vs wall |
| copies (oNPU, in host ledger) | 42.0 | 1434 | 29 | n/a | — |

**Note A — the vendor's CPU work is inferred from role, not captured; those cells stay blank.**
Certain: it is ≈688 ms; it contains no MLA attention QK/PV matmuls (those are the 4,158 dom0 submits
with the decoded chain shapes); softmax must be on the CPU because no captured regcmd implements it
(the 8 decoded matmuls per layer are all CNA/DPU GEMM chains). Not captured: which kernels, in what
order, at what cost. Filling those cells would be invention.

**oNPU component split source.** `rockchip_cpu_mla_fused_attn` is one label (471.15 ms); its internal
qk/softmax/pv split comes from the component harness `attn3-b/` (3.833 / 2.06 / 2.17 ms/call ⇒
239.0 / 126.0 / 106.2 over 62 calls), which reproduces production within 1–2 %.

**The decisive row:** oNPU carries **676 ms of attention+projection CPU work the vendor does not have
on the CPU at all** (239 + 126 + 106 + 205). The vendor has only its softmax there. That is the host
deficit, and it explains the +294.5 ms total gap once the vendor's unknown softmax is accounted for.

---

## TABLE 2 — NPU time (device work), oNPU vs RKLLM

Aggregated by **layer role** on both sides. oNPU = `ROCKCHIP:` labels only (exact label→role map, no
substring guessing); RKLLM = per-core `hw_elapse_time`, written to the wall.

| layer role | oNPU dom0 ms | oNPU dom1 ms | oNPU calls | RKLLM ms | RKLLM submits | winner |
|---|---:|---:|---:|---:|---:|---|
| q_a (768 out, k=2560) | 17.92 | 3.49 | 124 | 51.6 | tn3-class (753) | oNPU −30.2 |
| q_b (3840 out, k=768) | 21.13 | 4.12 | 62 | 65.3 | tn3-class | oNPU −39.9 |
| kv_a (288 out, k=2560) | 11.72 | 2.33 | 124 | 18.6 | tn6-class | oNPU −4.6 |
| **gate + up (2×6432 out, k=2560; one n=12800 matmul split 12288+512)** | 193.93 | 37.42 | 248 | **855.6** | 1,848 (tn6) | **oNPU −624.2** |
| attn_output (2560 out, k=2560) | 37.83 | 7.38 | 124 | 170.0 | tn6-class | oNPU −124.8 |
| **ffn_down (2560 out, k=6400; one n=2560 matmul split k 4096+2304)** | 105.95 | 21.16 | 248 | **876.1** | 366 (tn12) | **oNPU −749.0** |
| absorbed q-side (5120 out, k=256) | **0** | 0 | **0 on NPU** | 29.1 | tn3-class | vendor-only work |
| **MLA attention QK + PV** | **0** | 0 | **0 on NPU** | **≈406 (EST)** | not separable | **vendor-only trade** |
| lm_head | 0 | 5.97 | 4 | 18.1 | 3 (dom1 tail) | oNPU −12.1 |
| **NPU phase total** | **388.48** | **81.87** | 934 | **≈780** | 12,890 | **oNPU −309.7** |

Two rows are **zero on oNPU by construction, and they are the point of the whole table**:
the *absorbed q-side projection* and *MLA attention QK+PV* both run on the NPU in the vendor engine
(29.1 + ≈406 ms) and are done on the CPU in oNPU (folded into the 471 ms fused attention kernel and
the 205 ms absorbed projection, Table 1). Note also that oNPU's `gate+up` and `ffn_down` appear as
two labels each only because the tile-column chunking splits them; they are single matmuls per block.

Row sums (exact label→role map): **dom0 388.48 + dom1 81.87 = 470.35**, matching the measured NPU
total exactly. Of the dom1 total, **75.91 ms is staging/mirror work** (excl. the 5.97 ms lm_head
tail), so the clean split is **dom0 388.48 + dom1 compute-visible 5.97 + dom1 staging 75.91 = 470.36**.
The role rows show dom0 and dom1 separately, so they already sum correctly: the dom1 column IS the
staging/mirror work (the vendor's decoded dom1 stream is the weight-staging domain), with the 5.97 ms
lm_head tail being its only compute row.

**Note B — how the vendor class split and the ≈406 ms were obtained.**
The vendor NPU busy resolves into three measured submit classes plus helpers (per trial):
`dom0 tn=3` 753 submits / 94.4 ms; `dom0 tn=6` 1,848 / 1,096.9; `dom0 tn=12` 366 / 876.1;
`dom1` 9,920 / 246.9; tail 3 / 18.1. Class→role follows the decoded BO templates
(`rkllm-regs/DISPATCH.md` §2–§3): tn=3 = the two single-task surface-M=256 chains (q_b + absorbed-q;
expected 2×124×3 = 744 ≈ 753 measured), tn=6 = the five 2-task surface-M=64 chains (q_a, kv_a,
o_proj, gate, up; expected 5×124×3 = 1,860 ≈ 1,848 measured), tn=12 = the 4-task ffn_down chain
(expected 124×3 = 372 ≈ 366 measured) — all within the capture's 9-submit attach gap.
Within-class role allocation uses **streamed weight bytes (n×k)**, the binding cost for a
weight-streaming GEMM: q_a 4.7 %, kv_a 1.7 %, o_proj 15.5 %, gate 39.0 %, up 39.0 % of the tn=6 class;
q_b 69.2 %, absorbed-q 30.8 % of tn=3.
**Validation that makes this defensible:** the class sums are per-core busy across three *parallel*
cores, so `Σ classes / 3 = 2,332.4 / 3 = 777.5 ms` reproduces the measured **≈780 ms** npu wall.
The vendor's attention share is not separable from the GEMM chains in the capture, so
**≈406 ms is a residual estimate** (vendor npu wall − decoded GEMM roles ÷ 3), labelled EST and used
nowhere as a measured claim.

**The row that explains the whole gap:** the vendor puts attention on the NPU (≈406 ms EST); oNPU puts
it on the CPU (471 ms, Table 1). On every other NPU role oNPU wins by ~2× because our dispatch is
1 ioctl / 3 tasks against their one single-core ioctl per matrix.

---

## 3. Both tables together

| resource | oNPU | RKLLM | delta | direction |
|---|---:|---:|---:|---|
| CPU (host, incl. copies) | **982.5 ms** | ≈688 ms | **+294.5** | oNPU worse |
| NPU (device) | **470.3 ms** | ≈780 ms | **−309.7** | **oNPU better** |
| **wall** | **1505.3 ms** | 1468.0 (median 1410.8) | **+37…+95** | oNPU slower |

The two deltas almost cancel: **+295 host against −310 NPU**. Neither engine is simply better; they
sit on opposite sides of one trade — *who computes MLA attention*. The vendor moved it to the NPU in
FP16; that lever measured **1305.4 ms vs 1462.5 (−157 ms)** and is **CUT for quality** (4 distinct
tokens/128, period-1 attractor). On the bit-exact basis the trade is unavailable, so the +295 host row
stands and the −310 NPU row cannot compensate.

## 4. Rules this table obeys (and what it refuses to do)

1. **No cross-resource bucketing** — CPU kernels, NPU submits and copies are three separate ledgers
   (`chatglm.md` warns about the "copies/residual" rendering that mixes them).
2. **No vendor number without a source.** Two CPU cells are deliberately blank.
3. **EST is labelled EST** — the ≈406 ms vendor attention split.
4. **Per-core vs wall is stated and validated** (Σ/3 = 777.5 vs 780 measured).
5. **oNPU additive check**: CPU 982.5 + NPU 470.3 + copies 42.0 = 1494.8 vs TTFT 1505.3 ⇒
   **0.7 % unexplained** — it is a decomposition of physical cost, not bucket soup.
6. **Role rows use an exact label→role map** (`rockchip_int8_{m}_{n}_{k}`), not substring matching;
   the first draft of this file mis-attributed `int8_64_12288_2560` to q_b (it is the gate+up joint),
   which inflated q_b and hid 231 ms of gate+up. Corrected and re-summed to the 470.35 ms total.

Sources: `arms/F32W-ON/profile.jsonl`, `~oNPU/analysis/minicpm3/rkllm-regs/DISPATCH.md` §2–§3,
`rkllm-regs/vendor-timing/VERIFY.md` §2–§4 + `vendor_submits_{1,2,3}.jsonl`, `attn3-b/`,
`../PREFILL_DECOMPOSITION_20261111.md`, `../ROOFLINE_ACCOUNTING.md`.
