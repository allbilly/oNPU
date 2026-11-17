# "Why not FP16 NPU attention — isn't RKLLM doing the same?" — and the one middle path nobody tried

**Status (2026-11-14): the proposed route was implemented and timed, but is not quality-qualified.**
`cohort-224828` measures 1304.3 vs 1395.7 ms; the FP16 flag remains default-OFF because output
divergence is unexplained. See `FINAL_VALID_PAIRED_COHORT.md` and the current owner in `PUBLISH.md`.

The user's premise is **correct**: the vendor runs MLA QK+PV as FP16 CNA matmuls on the NPU. Our
`ONPU_ATTN_FP16_NPU` lever copies exactly that. The reason it is CUT is not that the vendor is wrong —
it is that **we copied one stage of the vendor's pipeline into an otherwise INT8 pipeline**.

## The evidence (same prompt, both engines)

| engine | distinct ids /128 | longest run | text |
|---|---:|---:|---|
| oNPU, all-attention FP16 on NPU | **4 / 128** | **123** | period-1 attractor |
| RKLLM W8A8, same prompt | **36 / 128** | **2** | coherent prose |

Speed was a genuine **−157.1 ms** win. Quality failed, so it is CUT as a *whole-attention* lever.

## THE UNTESTED MIDDLE PATH (this is the new finding)

The codebase **already separates QK from PV**: `_run(..., qk:bool)` and the executor dispatch on
`qk ? mla_qk_worker : mla_pv_worker`, and the FP16 gate is `ONPU_MLA_ATTN_FP16 and capacity==1 and **not qk**`
— i.e. FP16 is deliberately wired for the **PV** direction only today.

**The asymmetry that makes a QK-only move plausible:**

- **PV** output feeds the residual stream of the next layer and its FP16 rounding **accumulates across
  62 layers** — this is the compounding path the CUT lever exercised.
- **QK** output only feeds the **softmax**, and `exp()` of a slightly perturbed score is **contractive**
  (softmax saturates, and the subsequent normalisation is scale-invariant). A QK-side error is
  **damped**, not compounded. A QK-side error also cannot change *which* token the argmax picks unless it
  flips a near-tie, and near-ties sit exactly where softmax is flat.

So a plausible, precision-defensible ordering is:

| which | where | precision | why |
|---|---|---|---|
| **QK** | **NPU** | FP16 CNA | errors enter softmax and are damped |
| softmax | CPU | exact FP32 | unchanged, already exact |
| **PV** | **CPU** | exact FP32 | this is the one that compounds across layers |

**Mechanism and size:** QK is **95.11 MMAC** of attention's **179.65 MMAC** (53 %). Host attention is
454.5 ms, so QK ≈ **241 ms** of host work; softmax+PV ≈ 213 ms would remain exact on the host. If the
NPU does QK in 100–150 ms the net is **−91…−141 ms** — which clears the +64.4 ms deficit on its own.

**Why it is a real path and not a forecast row:** it is **bit-exact-unpreserving** (FP16 QK changes
scores), so it must clear the **competitor-parity** gate, exactly as the CUT lever had to. It has never
been tried in that direction. **I am not putting a number in the forecast** — the number above is an
arithmetic projection from measured MMAC shares, and the go/no-go test is a **quality test**, not a
timing test.

## Honest status of the whole question

- The project's fair-comparison contract is **W8A8 only, bit-exact = identical `generated_ids`**.
  Under that contract: **no path exists**, and the measured deficit is **+64.4 ms**.
- Under a **declared precision exception**, there are exactly **two** known-winning routes:
  all-attention FP16 (**−157.1 ms measured, quality FAIL**) and **QK-only FP16 (unmeasured)**.
- **QK-only is the only untested one**, and it is the one whose error path is analytically damped. That
  is where the next experiment should go — and it is a **decision for the user** (change the numeric
  basis?) before it is engineering.

**RKLLM's host time measured from its own trace for comparison: 304 ms**, against oNPU's **954.7 ms**.
That 650 ms asymmetry *is* the deficit, and it exists only because the vendor moved 650 ms of work onto
the NPU and we did not.
