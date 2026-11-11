# MiniCPM3-4B prefill — CORRECTED path-to-win forecast (2026-11-11, supersedes PREFILL_FORECAST.md / `_MEASURED_TABLES_AND_PATH.md` §2)

The previous forecast used the **non-causal** MAC count for fused attention (356.52 MMAC/call),
which overstated the kernel's efficiency at 62 % and understated its headroom. The kernel is
causal-bounded: true work is **179.65 MMAC/call**, so measured efficiency is **33 %** and headroom
**178.6 ms**, not 165 ms. Evidence and the causal-OFF harness: `../roofline-correction/README.md`.
That correction **inverts the strategic conclusion**: attention — previously declared "structurally
closed at 62 %, near roofline" — is in fact the **largest single pool of measured headroom in the
stack**.

Baseline: **1498.4 ms** (oNPU, 8 bit-exact levers incl. `ONPU_MLA_PROJ_F32W`, fresh 2-vs-2 ABBA:
OFF 1521.1/1549.3, ON 1488.0/1508.8 ⇒ −36.8 ms). Competitor: RKLLM median **1410.8**, best **1406.0**.
**Deficit 87.6 ms (median) / 92.4 ms (best).**

## 1. Where the 1498.4 ms is (measured)

| component | ms | floor (measured or derived) | headroom |
|---|---:|---:|---:|
| **fused attention** (62 calls) | **467.6** | **289** = pure-FMA roof 154.3 + irreducible softmax 135 | **178.6 (33 % efficiency)** |
| **MLA projection** (124 calls) | **197.5** | **144.1** (100 % roofline) | **53.4 (78–80 % efficiency)** |
| other host (pack 77, quant 46, dequant 47, rmsnorm 31, layout 79, staging 24) | 304.2 | — | ~40 unquantified |
| NPU device | 466.3 | — | — (already beats vendor 780) |
| copies | 42.1 | — | ~10 |

Attention detail (depth scan, `../attn9/`): **qk = 0.689 + 0.01044·nope** ⇒ at nope=256
**3.362 ms/call (39 % of its 1.317 ms causal roofline)**, of which **0.69 ms (20 %) is fixed
overhead** (loops/guards/score writes; **43 ms/prefill**) and the marginal runs at **44 %** of the
FMA roof. **sm+pv is flat at ≈4.16 ms** across a 4× depth change (≈2.2 ms softmax transcendentals
+ PV over 128 keys) and is irreducible by any tiling. So of the 178.6 ms headroom: ~2.0 ms/call
qk, ~0.9 pv, ~0 softmax — and the fixed-overhead slice (43 ms) is the only part that needs no new
register economics.

## 2. Path table (corrected)

| # | lever | Δ ms | lands at | vs 1410.8 | basis |
|---|---|---:|---:|---|---|
| 0 | current, 8 levers | — | **1498.4** | **+87.6** | **MEASURED** |
| 1 | host: pack fusion + quant dedupe + copies | **−40** | 1458.4 | +47.6 | projected (labels 26.6 + 5.1 ms identified, staging pending) |
| 2a | projection → 85 % roofline | **−28.0** | 1470.4* | +59.6 | projected; each 15 % step has been worth 25–30 ms (kpair, f32w) |
| 2b | projection → 100 % (floor 144.1) | −53.4 | 1445.0* | +34.2 | no kernel here has ever hit 100 % |
| 3a | **attention → 60 %** of attainable floor (482 ms) | −14.1 | 1484.3* | +73.5 | — |
| 3b | **attention → 70 %** (413 ms) | **−54.7** | 1443.7* | +32.9 | the pivot: kernel runs at 33 %, register-bound at 16 accumulators |
| 3c | attention → 80 % (361 ms) | −106.4 | 1392.0* | −18.8 | projected |
| 3d | attention → 100 % (289 ms, includes 135 ms irreducible softmax) | −178.6 | 1319.8* | −91.0 | hardware floor |

\* rows 2a/2b and 3a–3d are **alternatives within their lever**, not cumulative with each other;
the lever's contribution adds to the *previous lever*, as in the combined table below.
(Equivalently: qk+pv together are 4.66 ms/call = 289 ms, of which the pure-FMA roof is 154.3 ms and
135 ms is softmax that no tiling can remove. "Attention → 70 %" means 289/0.70 = 413 ms, i.e. the
FMA half moving from 35 % to ~76 % of its own roof — the hardest requirement in this document.)

**Combined scenarios:**

| path | lands at | vs median | vs best | verdict |
|---|---:|---:|---:|---|
| host only (−40) | 1458.4 | +47.6 | +52.4 | LOSS |
| host + proj@85 % | 1430.4 | +19.6 | +24.4 | LOSS (closest yet) |
| **host + proj@85 % + attn@70 %** | **1375.7** | **−35.1** | **−30.3** | **WIN, clears the −20 ms rule** |
| host + proj@85 % + attn@80 % | 1324.0 | −86.8 | −82.0 | strong win |

## 3. What this changes about the plan

- **The bottleneck is attention, and it is 3× off the machine, not 1.5×.** Previous docs called it
  "issue-bound at 62 % of roofline ⇒ structurally closed". Both halves of that were wrong: it is
  33 %, so restructuring *should* pay; the reason ten attempts failed is that they all attacked the
  load-slot problem **within** armv8's 16-live-accumulator budget rather than changing the register
  economics (`attn6` proved 32 accumulators cannot be resident).
- **Projection at 100 % alone cannot win** (1445.0, +34.2 behind). **Attention at 70 % alone lands
  at 1443.7 (+32.9 behind)** — also short. Attention at 80 % *alone* lands 1392.0 (−18.8), which is
  a win but under the −20 ms rule threshold; only the combination clears it with margin. Only the *combination* of attention ≥70 % **and**
  projection ≥85 % **and** the host folds lands a rule-clearing win (−35.1 ms).
- The rule needs median Δ < −20 ms **and** sign ≥ 8/9 **and** CI UB < 0. −35.1 ms has the margin;
  −14.6 ms (my previous corrected-host-only estimate) did not.

## 4. Next actions, in order

1. **Host folds** (row 1, −40 projected): the two identified labels are
   `CPU:E_40_128_64_4` 26.64 ms/62 and `CPU:E_40960_4` 5.10 ms/124; producer→consumer chains being
   identified now (delegated, CPU-only). Lowest risk, purely bit-exact, and it is the only row
   needed to get *within* 20 ms of parity.
2. **Projection to 85 %** (row 2): weight-stationary rewrite — keep the FP32-converted weight vector
   live across a row sweep. Precedent: kpair −25 ms and f32w −36.8 ms took it 61 % → 78–80 %; one
   more step is plausible.
3. **Attention restructuring at fixed 16 accumulators** (row 4): the untried family is *issue-slot
   reduction* — reduce instructions per FMA (not accumulate more), because registers are the binding
   constraint. Concretely: the qk inner loop is 12 loads per 16 FMLA (attn6 asm census); a
   2-row × 2-head-block × 4-key tile with **fp16 weight pairs pre-packed into one 32-bit load** or
   **q-broadcast hoisted into a register reused across two k steps** are the two untried shapes.
   Target: 3.68 → 2.6 ms/call (qk at 50 % of its roof) ⇒ −66 ms.
4. Re-soak with a fresh pre-registration once rows 1–3 are in one tree.

## 5. Honest caveats

- Rows 1–3 are **projections**. Only row 0 is measured. Rows 4/5 rest on the assumption that a
  kernel at 33 % can be doubled — plausible in principle (the FMA roofline is measured, not
  extrapolated) but **unproven for this kernel**, and ten prior attempts failed.
- Attention's "attainable floor" (289 ms) includes 135 ms of softmax that cannot be removed by any
  tiling; a 70 % target therefore means moving the *FMA part* from 35 % to ~76 % of its roof, which
  is the hardest single requirement in this document.
- The competitor median (1410.8) carries its own spread (soak v4: 1406–1449); the win margins
  above are quoted against both median and best.

Sources: `../roofline-correction/README.md` (the correction + causal-OFF evidence),
`../arms/F32W2-ON1/profile.jsonl` (host budget), `../attn3-b/{attn_r2,attn_i_qkonly,attn_i_smonly}`
(component split), `../attn6/fmla_bench.c` (2.00-FMLA/cycle ceiling), `../f32w2-hw/README.md`
(the fresh ABBA), `../../../rkllm-regs/vendor-timing/` (competitor measurement).
