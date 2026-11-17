# THE TWO PROGRAMS — concrete construction for parity with RKLLM (not a replay)

The user's correction is accepted: **relocating the vendor's BOs is unnecessary and was a bad objection.
We already know how to submit NPU tasks. What we need is an EQUIVALENT CPU program + NPU program.** This
file specifies both, from the measured evidence, with the arithmetic that says it wins.

---

## 0. The measured opportunity, in consistent units

Reconciling the two unit systems that had been muddled (`DOM1_HELPERS.md` used **raw sums**, the newer audit
used **Σhw/3**):

| quantity | value | source |
|---|---:|---|
| vendor prefill NPU **wall** | **1436.2 ms** | full-trace `(last t1 − first t0)` |
| vendor per-core device busy | **780.8 ms** | `Σhw/3`, three `core_mask` streams concurrent, 769.3/790.7/782.4 |
| ⇒ vendor NPU utilisation | **54.4 %** | 780.8 / 1436.2 |
| **dom1 = ATTENTION**, raw sum over 3 cores | **268.8 ms** | dom1 tn6 250.2 + tn12 18.6 |
| **⇒ attention cost in NPU wall** | **≈ 90 ms** | 268.8 / 3 |
| dom0 = GEMMs, raw sum | 2073.6 ms | ⇒ **691 ms** per-core |
| **oNPU CPU attention** | **461.11 ms** | profile label `rockchip_cpu_mla_fused_attn`, 62 calls |

**The asymmetry in one line:** the vendor spends **≈90 ms of NPU wall** on attention; we spend **461 ms of
CPU** on the same attention. QK is 53 % of attention MMAC ⇒ freeing the CPU costs us ~241 ms of host work
for ~48 ms of device time. **Net ≈ −193 ms, versus a +68.1 ms deficit.**

**This is the pathway. It is not a forecast invention — it is the vendor's own measured placement.**

---

## 1. THE NPU PROGRAM (build it, don't replay it)

### 1a. What the vendor actually emits, decoded

From `DOM1_HELPERS.md` §3, four byte-identical FP16 CNA matmul geometries, 12 programs = 4 geometries ×
3 per-core scratch sets, submitted 9,920 times (62 layers × 2 chunks × 40 heads × (QK+PV)):

| program | (m,n,k) | 0x1020 (w,h) | 0x1024 k | 0x1030 wbytes | 0x1034 bytes/kernel | math |
|---|---|---:|---:|---:|---:|---|
| QK ctx64 | (64, 64, 96) | 1,64 | 96 | 12,288 | **192 = 2·96 ⇒ FP16** | q @ Kᵀ |
| QK ctx128 | (64, 128, 96) | 1,64 | 96 | 24,576 | 192 | q @ Kᵀ |
| PV ctx64 | (64, 64, 64) | 1,64 | 64 | 8,192 | 128 = 2·64 | P @ V |
| PV ctx128 | (64, 64, 128) | 1,64 | 128 | 16,384 | 256 | P @ V |

Other CNA words: `0x100c=0x20000120, 0x1010=0x410, 0x1028=1, 0x102c=64, 0x1040=0xb1, 0x1044=3,
0x107c=12, 0x1084=(1<<16)|64, 0x1088=k, 0x400c=0x1e4, 0x4010=0xa8000002, 0x4084=1, 0x40c0=0x40`.

Each matmul is preceded by a **DPU-only 69-word staging task** (pure layout/format move, `EW_CFG=0x383`
= all bypass, `OUT_CVT_SCALE=0x00010001` = pass-through). That chain is what `npu-fuse` already proved
chainable, and the staging class is **bit-exact**.

### 1b. oNPU's starting point — it already owns the *mechanism*

`tinygrad/runtime/ops_rockchip.py:183-192` already selects an emit path per shape:

```python
if self.sdk_prefill:
    bodies = int8_sdk_bodies(self.m, n, self.k, lhs.dma+..., rhs.dma+..., out.dma+..., n)
elif self.m==1 and getenv('ONPU_INT8_SDK_DECODE', 0):
    bodies = int8_sdk_decode_body(...)          # m=1 A16/C4 recipe
else:
    bodies = int8_body(...)                     # the current default
```

and `rockchip_int8.py` holds the A16/C4 override set as a **pure function of geometry** — e.g. the M64 one-task
case:

```python
values.update({(0x201,0x100c):0,(0x201,0x1010):32,(0x201,0x1020):(m<<16)|1,
  (0x201,0x1028):m,(0x201,0x1044):m*k//64,(0x201,0x107c):m*4,
  (0x201,0x1080):(-3*m)&0xfffffff,(0x201,0x1084):(m<<16)|1,
  (0x801,0x3014):m-1,(0x1001,0x4024):m*16,(0x1001,0x4030):m-1,
  (0x1001,0x4034):0,(0x1001,0x4038):0,(0x1001,0x405c):m-1,(0x1001,0x40c0):m*128})
```

**So the NPU-program work is NOT "invent a new tiling"** — it is:

| step | work | where |
|---|---|---|
| **N1** | add an **FP16 CNA body builder** `cna_fp16_body(m,n,k,lhs,rhs,dst,wbytes_per_kernel)` — the recipe is already decoded above; `int8_body` cannot be reused because the weight stride is 2 B/elem, not 1 | `tinygrad/runtime/support/rockchip_int8.py` (new function) |
| **N2** | add the **4 vendor geometries** to a supported-shape table, with the DPU-staging chain prepended: `[(DPU staging 69w), (CNA FP16 108w)]` | same file |
| **N3** | wire a planner option `ONPU_MLA_ATTN_NPU=1` that emits, per layer/chunk, **40 heads × QK-only** chains for **4b**, or QK+PV for the already-CUT 4a | `rockchip_mla_attention.py` |
| **N4** | scratch: 3 per-core sets of ~15–16 MB (vendor: `0xefe9e000/0xeff6a000/0xefd8e000`, plus a 46 MB internal buffer). oNPU already allocates per-domain BOs; reuse `ONPU_NPU_DOMAINS=3` | `ops_rockchip.py` |

**Golden data for validation exists**: `~/oNPU/analysis/minicpm3/dispatch/vendor_body_sample.txt` and the
captured `bo/gem5.bin` + `bo/gem6.bin` give the exact expected bytes for the 4 geometries × 3 scratch sets.
**Use them as golden — compare our emitted body word-for-word, exactly as we do for `int8_sdk_bodies`.**

### 1c. Why QK-only (row 4b) and not full FP16 attention (row 4a)

- **4a (QK+PV FP16) is MEASURED at −157.1 ms and CUT/withheld for output** — 4 distinct ids/128,
  max run 123, period-1 attractor vs the rival's coherent 36 / max run 2. The later 64-token cohort
  reproduces 4 distinct ids with longest run 2; post-prefill divergence is **UNIDENTIFIED**. Do not
  rebuild it until that cause is found.
- **4b (QK on NPU in FP16, PV exact on CPU)** is the untested middle: QK's error enters the **softmax**, where
  `exp()` is **contractive/saturating**, so it is **damped**; PV feeds the next residual and its rounding
  **compounds across 62 layers** — that is the path 4a exercised. The codebase already separates them:
  `_run(..., qk:bool)` and the FP16 gate is `... and not qk`.

**The NPU program for 4b is strictly simpler than 4a**: only the two **QK** geometries (ctx 64 and 128), and
it needs **no PV staging** at all. So N1–N4 shrink: 2 geometries instead of 4.

---

## 2. THE CPU PROGRAM

Under 4b the CPU program keeps the exact FP32 path for softmax + PV, and **deletes the QK dot products**,
replacing them with: pack the K tile to the FP16 surface layout the vendor's DPU staging produces, submit the
QK chain, read back scores.

| step | work | detail |
|---|---|---|
| **C1** | split `mla_qk_part_*` out of `mla_execute_qk_softmax` so the fused kernel can run "scores supplied" mode | `rockchip_mla_attention.c` — the executor already takes `qk:bool`, so add a third mode `qk=-1 ⇒ scores provided` |
| **C2** | emit the QK **input** packs: q_nope/q_rope → the CNA LHS surface, c_kv/k_rope → RHS, in the vendor's format. The DPU staging task does the layout move, so C2 is just "write the same bytes in the staging source layout" | reuse `_vector_exp2_source`-style generator; the pack is already a `E_*`-class move |
| **C3** | the softmax and PV kernels stay **byte-identical** to today | guaranteed bit-exact by construction — same code, same inputs |
| **C4** | per-call sequencing: pack → submit QK (blocking ioctl) → softmax+PV. 62 calls, each adding ~48/62 = **0.77 ms of device time** while removing **241/62 = 3.9 ms of CPU** | net **−3.1 ms per call**, ≈ **−193 ms per prefill** |

**Serialisation is not a problem for 4b**: the phases already serialize at 99.42 %, and 4b *moves* work from
CPU to an NPU that is **only 54 % utilised** during prefill. It does not need overlap to win — it needs
deletion of CPU work.

### C-side risk to check first
The scores must come back to the CPU for softmax, i.e. a `ROCKCHIP→CPU` copy of 40 heads × 128 keys × 4 B =
**20.5 KB per call ⇒ 1.27 MB per prefill**. Today's `ROCKCHIP→CPU` is 29.69 ms over 934 calls; these copies
are **+62 calls**, at today's per-call cost ≈ 31.8 µs ⇒ **≈ +2.0 ms**. Not fatal, but must be counted, not
forgotten. **Recorded as a real cost, not zero.**

---

## 3. Honest arithmetic for the pathway

```
current deficit (valid cohort, clocks pinned)          +68.1 ms
QK→NPU: CPU work deleted   −241 ms host
        device time added   +48 ms NPU (54.4%-utilised silicon)
        score copy added    +2.0 ms copies
                                                  ─────────
                             net                    −191 ms
```

Even at **half** the projected QK share (if QK is 26 % of attention rather than 53 %), the net is
**−95 ms**, which still clears +68.1. **But this is a PROJECTION built on measured MMAC shares and the
vendor's measured 90 ms attention placement — it is NOT a measured result, and it must not be counted
until it runs.**

## 4. What must be proven, in order (each gate is decisive)

| gate | test | if it fails |
|---|---|---|
| **G1 — body identity** | our emitted 4 (or 2) CNA FP16 bodies are **word-for-word identical** to the captured `bo/gem5.bin`/`gem6.bin` programs | the recipe decode is wrong; fix N1 before anything else |
| **G2 — device timing** | one QK chain on hardware reproduces ~2.0 ms/chunk (vendor) | port has wrong geometry/scratch; no timing win |
| **G3 — numeric** | QK-on-NPU vs QK-on-CPU scores: **max abs diff** and the resulting **64 generated_ids vs our recorded reference** | QK FP16 damps or it does not — **this is the decisive quality gate** |
| **G4 — end-to-end** | full prefill TTFT on a gate-passing cohort (clocks pinned, 45 °C start, post-arm validity PASS) | no win, report honestly |

**G3 is the crux.** The hypothesis "softmax damps QK error" is *reasoned, not measured*. If G3 shows id drift,
4b dies exactly like 4a, and the bit-exact conclusion (**bounded ≈ +56 ms behind**) stands.

## 5. Why this is the right next move rather than more CPU micro-tuning

- The CPU levers are **exhausted by measurement**: attention-remainder deletions total ~12 ms (verified
  zeroing −9.5, transpose −2.3, causal scan −0.6), and every large row is closed (memory floors, issue
  budget, `fdiv` already vector, no idle cores).
- The **NPU has headroom**: 54.4 % utilised, and attention there costs ~90 ms of wall.
- The **hardware path is identical** (same `DRM_IOCTL_RKNPU_SUBMIT`, same `REG_CNA_*`/`REG_PC_*`, confirmed),
  so nothing new needs inventing — only the FP16 body builder, which is already decoded register-by-register.
- **Golden data exists** for word-for-word validation.

## 6. What the user must decide

**QK-only FP16 changes the attention numeric basis.** It is *less* change than the CUT lever (which changed
QK and PV), and it is on the **same basis as the rival** (whose attention is FP16 anyway). Under the corrected
provenance (`PROVENANCE_AUDIT.md`), the rival emits **no token ids**, so "bit-exact vs RKLLM" was never the
real bar; the real reference is **our own recorded oNPU ids** (`69d2b997…`).

**So the decision is:** do we accept FP16 QK (damped through softmax) to move from **+68.1 ms behind** to a
projected **win**, or do we keep exact FP32 attention and accept a **bounded ≈ +56 ms** deficit?

If yes → G1 is a same-day task: the recipe is decoded, the builder pattern exists, the goldens are on disk.
