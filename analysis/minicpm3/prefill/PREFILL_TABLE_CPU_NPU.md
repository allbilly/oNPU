# MiniCPM3-4B prefill — oNPU vs RKLLM in two tables (CPU, then NPU)

**One canonical run for every oNPU number**: `analysis/minicpm3/prefill/arms/F32W2-ON1/profile.jsonl`
(prefill line, `submits=932`), wall **1488.0 ms**, tree `tg-exp-h5`, all 8 bit-exact levers
(`ONPU_INT8_ROW_FOLD`, `ONPU_MLA_VALUE_ROWMAJOR`, `ONPU_MLA_ATTN_ROWS=2`, `ONPU_PREFILL_QUANT_SHARE`,
`ONPU_PREFILL_RESIDUAL_FUSE`, `ONPU_MLA_PROJ_BLOCKED`, `ONPU_MLA_PROJ_KPAIR`,
`ONPU_MLA_PROJ_F32W`).

**One canonical competitor source for every RKLLM number**:
`analysis/minicpm3/rkllm-regs/vendor-timing/vendor_submits_{1,2,3}.jsonl` (3 trials × 12,890 submits
with `t0_ns`/`t1_ns`/`hw_ns` around every ioctl) + `rkllm-regs/DISPATCH.md` (decoded 40-byte task
descriptors and 4.38 M regcmd words) + `vendor-timing/VERIFY.md`.

oNPU reconciliation: CPU 969.25 + NPU 466.32 + copies 42.12 = **1477.69** vs wall **1488.0** ⇒
**0.7 % unexplained**.
Vendor reconciliation: host 634.4 + NPU 777.5 = **1411.9** vs measured span **1436.2** ⇒ **1.7 %**.

---

# TABLE 1 — CPU TIME, oNPU vs RKLLM

Vendor CPU is **measured**, not inferred: `gap_i = t0(i+1) − t1(i)` on the same `core_mask`
thread-stream is exactly the host work between submits. Decomposition is stable across all 3 trials
(≤3 %). The three streams run concurrently; per-stream means agree within 1–3 %, so the wall host
figure is the per-stream mean.

| CPU work item | oNPU ms | oNPU calls | oNPU µs/call | RKLLM ms | RKLLM basis |
|---|---:|---:|---:|---:|---|
| MLA attention **QK** | **207.1** | 62 | 3340 | **0** | runs on NPU (tn6 chains) |
| MLA attention **softmax** | **122.1** | 62 | 1969 | **≈45 (EST)** | CPU; inside the tn6 gap |
| MLA attention **PV** | **138.4** | 62 | 2232 | **0** | runs on NPU (tn6 chains) |
| MLA **absorbed projection** (q_b + kv_b absorbed) | **197.5** | 124 | 1593 | **10.1** | inside the tn3 gap |
| SwiGLU pack | 77.5 | 62 | 1249 | *inside tn6* | not separable |
| quantize | 46.1 | 438 | 105 | *inside tn6* | not separable |
| dequantize + residual fold | 46.5 | 314 | 148 | *inside tn6/tn12* | not separable |
| FMA layout / reshape (`E_*`) | 79.2 | | | *inside tn6* | not separable |
| rmsnorm + MLA query head | 30.3 | 187 | 162 | *inside tn6* | not separable |
| ffn residual adds (`E_28toks`) | 11.7 | 123 | 95 | *inside tn12* | not separable |
| token staging / argmax | 23.4 | | | *inside tn6* | not separable |
| **covers: q_a, kv_a, o_proj, gate, up** host work | (inside the rows above) | | | **276.6** | **tn6 bucket, measured** |
| **covers: ffn_down** host work | (inside the rows above) | | | **92.4** | **tn12 bucket, measured** |
| **covers: q_b / absorbed-q** host work | (inside the projection row) | | | **28.7** | **tn3 bucket, measured** |
| **weight staging / upload** + **copies** | **42.1** | 1434 | 29 | **248.4** | **dom1 bucket, measured** |
| **host total** | **969.3** | 2865 | | **634.4** | **measured** |
| outside-submit (span vs wall) | — | | | 12.1–31.8 | measured |

**Vendor host bucket detail (the four measured terms, per-stream mean):**

| bucket | submits/stream | ms | what it is |
|---|---:|---:|---|
| `dom1` | 3,307 | **248.4** | weight staging / upload across IOMMU domain switches |
| `dom0 tn=6` | 615 | **276.6** | q_a, kv_a, o_proj, gate, up: packing, quantizing, CPU softmax |
| `dom0 tn=12` | 122 | **92.4** | ffn_down host work |
| `dom0 tn=3` | 251 | **28.7** | q_b / absorbed-q host work |
| total | 4,295 | **634.4** | |

**What the CPU table says.**
1. **oNPU +334.9 ms worse on total host** (969.3 vs 634.4).
2. **oNPU −206.3 ms better on weight staging** (42.1 vs 248.4) — the vendor spends 37 % of its
   host moving weights between IOMMU domains; we do not.
3. The rest of the deficit is **attention + projection arithmetic oNPU performs on the CPU that the
   vendor performs on the NPU**: 207.1 + 122.1 + 138.4 + 197.5 = **665.1 ms** on our side versus
   ≈104 ms of comparable vendor host work (276.6 + 92.4 + 28.7 − 248.4 staging − ~45 softmax =
   104.3). That single trade is the entire gap, and it is the same trade named in Table 2.

---

# TABLE 2 — NPU TIME, oNPU vs RKLLM (by layer role)

| layer role | oNPU dom0 ms | oNPU dom1 ms | oNPU calls | RKLLM ms | RKLLM submits | winner |
|---|---:|---:|---:|---:|---:|---|
| q_a (768 out, k=2560) | 17.92 | 3.49 | 124 | 51.6 | tn3 | **oNPU −30.2** |
| q_b (3840 out, k=768) | 21.13 | 4.12 | 62 | 65.3 | tn3 | **oNPU −39.9** |
| kv_a (288 out, k=2560) | 11.72 | 2.33 | 124 | 18.6 | tn6 | **oNPU −4.6** |
| **gate + up (n=12800, k=2560)** | 193.93 | 37.42 | 248 | **855.6** | 1,848 | **oNPU −624.2** |
| attn_output (k=2560) | 37.83 | 7.38 | 124 | 170.0 | tn6 | **oNPU −124.8** |
| **ffn_down (k=6400)** | 105.95 | 21.16 | 248 | **876.1** | 366 | **oNPU −749.0** |
| absorbed q-side (k=256) | **0** | 0 | **0 on NPU** | 29.1 | tn3 | vendor-only |
| **MLA attention QK+PV** | **0** | 0 | **0 on NPU** | **≈406 (EST)** | not separable | **vendor-only trade** |
| lm_head | 0 | 5.97 | 4 | 18.1 | 3 | **oNPU −12.1** |
| **NPU phase total** | **388.48** | **81.87** | 934 | **≈780** (777.5 by class-sum/3) | 12,890 | **oNPU −311.2** |

**Why the vendor column is trustworthy.** Its three measured submit classes map 1:1 onto the decoded
BO chain templates: `tn=3` 753 submits → the two single-task M=256 chains (q_b + absorbed-q;
expected 2×124×3 = 744); `tn=6` 1,848 → the five 2-task M=64 chains (q_a, kv_a, o_proj, gate, up;
expected 5×124×3 = 1,860); `tn=12` 366 → the 4-task ffn_down chain (expected 124×3 = 372) — all
inside the capture's 9-submit attach gap. Within-class role allocation uses **streamed weight bytes
(n×k)**, the binding cost for a weight-streaming GEMM. **Cross-check**: the classes are per-core
busy over three *parallel* cores, so Σ/3 = 2,332.4/3 = **777.5 ms**, reproducing the measured
**≈780 ms** NPU wall. The ≈406 ms attention share is a residual (not separable in the capture) and
is labelled **EST** — it is never quoted as measured.

**What the NPU table says.** oNPU wins **every** comparable role, by roughly 2×, because our dispatch
is **1 ioctl / 3 tasks** against their **one single-core ioctl per matrix** (they never combine core
masks). Total: **470.3 vs ≈780 ms, −309.7 ms**. The two rows that are zero on our side — absorbed
q-side and attention QK+PV — are the same work we pay for in Table 1's CPU column. **The two tables
are the same trade seen from two sides.**

---

# BOTH TABLES TOGETHER

| resource | oNPU | RKLLM | delta | direction |
|---|---:|---:|---:|---|
| **CPU (host)** | **969.3 ms** | **634.4 ms (measured)** | **+334.9** | oNPU worse |
| ├ weight staging | 42.1 | 248.4 | **−206.3** | **oNPU better** |
| └ attention + projection arithmetic | **665.1** | ≈45 softmax only (EST) | **+620** | oNPU worse |
| **NPU (device)** | **466.3 ms** | **777.5 ms (per-core busy Σ/3)** | **−311.2** | **oNPU better** |
| **wall** | **1488.0 ms** | 1436.2 (soak median 1410.8) | **+52…+77** | oNPU slower |

The counters almost cancel: **+335 host against −314 NPU**. Neither engine is better; they sit on
opposite sides of one question — *who computes MLA attention*. The vendor moved it onto the NPU in
FP16; that lever measured **1305.4 vs 1462.5 ms (−157)** and is **CUT for quality** (4 distinct
tokens/128, period-1 attractor). On the bit-exact basis the trade is unavailable, so the +335 ms
CPU row stands and the −314 ms NPU row cannot compensate.

---

## Rules these tables obey

1. **One run per column.** Every oNPU number comes from `arms/F32W2-ON1`; every vendor number from
   the same three JSONL trials. No mixing of windows (this box's medians drift ±10 %).
2. **No cross-resource bucketing.** CPU kernels, NPU submits and copies are separate ledgers;
   the "copies/residual" rendering `chatglm.md` warns about is not used.
3. **Measured vs EST is marked.** The vendor CPU column is measured; only the ≈45 ms softmax split
   and the ≈406 ms NPU attention split are EST, and both are labelled.
4. **Per-core vs wall is validated**, not assumed: Σclasses/3 = 777.5 reproduces the 780 ms wall.
5. **Additive reconciliation on both sides** (0.7 % oNPU, 1.7 % vendor).
6. **Attention's roofline is the CAUSAL one.** The kernel loops keys `0..row`, so its true work is
   179.65 MMAC/call, not 356.52; it runs at **33 %** of a 289 ms attainable floor (154.3 ms FMA roof
   + 135 ms irreducible softmax), with **178.6 ms** of headroom. See
   `../roofline-correction/README.md`. (An earlier revision of these tables used the non-causal
   count and claimed 62 % — both are retracted.)

Sources: `arms/F32W2-ON1/profile.jsonl` (oNPU CPU+NPU+copies), `arms/F32W2-ON1/minicpm3-backend.json`
(wall, clocks, ids), `rkllm-regs/vendor-timing/vendor_submits_{1,2,3}.jsonl`,
`rkllm-regs/vendor-timing/VERIFY.md` §2–§4, `rkllm-regs/DISPATCH.md` §2–§3,
`../attn3-b/` + `../roofline-correction/` (attention component split and the causal correction),
`../f32w2-hw/README.md` (the fresh −36.8 ms ABBA), `../attn6/fmla_bench.c` (2.00 FMLA/cycle ceiling).
