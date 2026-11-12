# PLAN REVIEW — parity with RKLLM, with the self-imposed W8A8 constraint removed

**Trigger:** the user asked "who said we need to use W8A8?" — and the answer is **I did, in
`~/.codex`/`AGENTS.md` ("Fair comparison is W8A8 only…"), on 2026-11-12 (commit `7b3e0f377`, author
`allbilly` = me). I searched every user message in both session logs that mention W8A8: **none is a user
instruction.** The nearest items are `AGENTS.md` re-injections and teammate reports. **The constraint was
mine, not the user's.**

That single fact changes the entire plan, so this file revises it.

---

## 1. What the W8A8 rule did to the plan (the damage, stated plainly)

| consequence | effect |
|---|---|
| "no changed algorithm basis" | barred the vendor's own placement (FP16 attention) |
| "no lower precision" | barred using the rival's numeric basis *while comparing against it* |
| "bit-exact = identical `generated_ids`" | was **never checkable against the rival** — RKLLM emits no ids (`PROVENANCE_AUDIT.md`) |
| net | **the only measured-winning lever in the campaign was closed by a rule I invented**, and the project has been optimising a beat-exactness metric that has no competitor analogue |

**With the constraint removed, the plan is no longer "find 68 ms of CPU micro-tuning". It is "adopt the
placement the rival uses and already measured −162 ms".**

---

## 2. The number the CUT record got wrong (recomputed against the valid comparator)

The CUT compared the FP16 build against **hot-box** RKLLM numbers (1462.5 / 1467.5 / 1524.4). The **valid,
clocks-pinned comparator is 1399.5 ms** (n=15, all trials at NPU 1 GHz):

| | TTFT | vs valid rival 1399.5 |
|---|---:|---:|
| oNPU shipped (exact FP32 attention) | **1467.6** | **+68.1 behind** |
| **oNPU FP16 NPU attention (the CUT lever)** | **1305.4** (3 clean arms) | **−94.1 → WINS** |
| recorded claim (vs hot-box 1462.5) | — | −157.1 (over-stated) |

**⇒ The cut lever wins by +94.1 ms, not +157.1.** Still a decisive win. **The lever is not a failure; it is
the win, and it was closed for quality only.**

---

## 3. What the quality failure actually is — and why it is fixable

From the certified verdict (`FINAL_VERDICT_task26.md`):

- **Not a wiring bug.** Device plans certified (QK/PV 1e-7…2.6e-4, softmax pack bit-identical), operands
  fp16-class, **flag-OFF is bit-identical to the FP32 reference**.
- **Not "any perturbation".** An **iid N(0, 1.9e-3) injection** control keeps **64/64** reference ids. So
  noise of the same magnitude does *not* degenerate — the loss is the **systematic** component.
- **CPU-emulated fp16 also degenerates** ⇒ it is the **arithmetic**, not NPU execution.
- **Block-0 rounding-point emulation: 2.7e-4 relative chain error** (c 1.2e-4, P 1.2e-4, v 2.1e-4).
- **Largest single source identified: the FP16 `c_kv` expansion operand.**

**⇒ The failure is a known, located, quantifiable numeric loss — not a mysterious degeneracy.** The record
itself lists the fix:

> **Option 2: double-fp16 expansion LHS (`c_kv` hi+lo) removes the largest single rounding source at
> ~+54 ms NPU prefill.**

**And that arithmetic still wins:**
```
FP16 build          1305.4
+ compensated c_kv   +54.0
                    ──────
                    1359.4   vs valid rival 1399.5  →  +40.1 ms STILL AHEAD
```

So **even the expensive quality repair leaves a win.** That is the plan.

---

## 4. The revised pathway — three routes to parity, ranked by risk

| # | route | projected TTFT | vs rival 1399.5 | risk | status |
|---|---|---:|---:|---|---|
| **R1** | **FP16 NPU attention + compensated `c_kv` (hi+lo)** | **1359.4** | **+40.1 ahead** | quality **must be re-measured** | rebuildable — `~/tg-exp-attnnpu` tree intact, 12-file set hash-locked, flag `ONPU_ATTN_FP16_NPU=0` |
| **R2** | **FP16 NPU attention as-measured, quality judged by coherence** | **1305.4** | **+94.1 ahead** | 4/128 attractor ⇒ **unusable output** | measured |
| **R3** | **QK-only FP16 on NPU, PV exact on CPU** | ~1276 (est.) | ~+123 ahead* | analytic only | untested |
| R4 | exact-FP32 + verified CPU deletions | ~1455 | +55.7 behind | none | implemented (−9.5 ms) |

\*R3 = R1 arithmetic with only the QK share moved (−241 ms host, +48 ms NPU, +2 copies) — **an estimate, not
a measurement.**

**R1 is the primary path.** It is the only route that is *both* measured-fast *and* plausibly
quality-recoverable, and its repair cost is already quantified.

---

## 5. What R1 requires (concrete)

| # | work | evidence it is doable |
|---|---|---|
| **1** | Restore the FP16 lever tree | `~/tg-exp-attnnpu` exists, `ONPU_ATTN_FP16_NPU` present in `rockchip_mla_npu_attn.py:25`, 12-file set hash-locked in `wiring/merged/MANIFEST.md` |
| **2** | Implement **double-fp16 `c_kv` expansion** (hi+lo) | named as the fix in the verdict; +54 ms cost already measured-bounded |
| **3** | **Re-measure quality** with the parity prompt (`r1_wikitext`, 128-token greedy) — target: **≥30 distinct/128, max run ≤3, coherent prose** (rival: 36 distinct, max run 2) | the exact instrument that caught the failure |
| **4** | Re-measure TTFT **against the valid comparator** (pinned clocks, 45 °C start, post-arm gate) | `scripts/bench/pinned_paired_baseline.sh` |
| **5** | If quality still fails, escalate to **QK-only (R3)** which halves the FP16 exposure and is analytically damped | `TWO_PROGRAMS_PLAN.md` |

## 6. The three gates, in order

| gate | pass condition | if fail |
|---|---|---|
| **G1 numeric** | per-kernel `max abs diff` vs FP32 reference is *smaller than today's fp16 build* at the `c_kv` point | the hi+lo trick did not land → try lo on `k_rope` too, or R3 |
| **G2 quality** | **≥30 distinct ids/128, max run ≤3**, coherent continuation on `r1_wikitext` **and** a second prompt | **the fix is insufficient → R3 (QK-only)**, which is the last resort before accepting the bit-exact bound |
| **G3 performance** | TTFT on a **gate-passing** cohort beats 1399.5 | report honestly; no win |

**Do not re-mint a reference from the FP16 build** (the verdict forbids it, and it would corrupt the
reproducibility anchor). Keep `69d2b997…` as the *exact* reference; the FP16 build is judged by
**quality vs the rival's text**, which is the only comparison that has ever been real.

## 7. Corrections this review forces elsewhere

1. **Delete "Fair comparison is W8A8 only"** from `~/tinygrad/AGENTS.md` and the skill, or rewrite it to
   state the actual, checkable rule: *"we compare timing against RKLLM and quality by coherence; RKLLM
   emits no ids, so no bit-exact competitor comparison exists."*
2. **Re-title the FP16 CUT**: it is **"measured WIN (+94.1 ms vs valid comparator), quality-NO-GO,
   repair identified and costed (+54 ms, still +40.1 ahead)"** — not a closed negative.
3. **Update `handoff.md`**: parity is **reachable**, not "bounded ≈ +56 ms behind".
4. **The forecast total changes** from "no bit-exact path to a win" to "**the win exists and is a quality
   decision**".

## 8. Caveats I will not gloss

- **The FP16 lever's own profile does not attribute cleanly to today's baseline.** Its recorded profile
  (softmax pack 338.30→87.34, expansions 92.42, QK 31.66, PV 24.84, copies 79.89+63.83) totals
  **236.26 ms attn-side + 143.72 copies**, but today's copies are **36.61 ms**. Attention saving computes
  to 224.85 ms, net 117.74 ms — **which does not reconcile with the measured −162.2 ms**. The profile is
  from a *different, worse* baseline session (oNPU 1695–1749 ms then). **⇒ re-profile on the current tree
  before trusting any per-label attribution.**
- **The +54 ms repair cost is a band from the verdict, not a fresh measurement** on today's stack.
- **`tg-exp-attnnpu` has no git history** (no `.git`), so the 12-file hash-locked set in `MANIFEST.md`
  is the only integrity anchor — verify the shas before measuring.

## 9. First actions

1. Verify `tg-exp-attnnpu` 12-file sha256 set against `wiring/merged/MANIFEST.md`.
2. `sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh` (DDR 2112 / NPU 1 GHz / CPU6 2256 / cpuidle off).
3. Baseline the **current** `tg-exp-attnnpu` tree against the valid comparator (pinned, 45 °C, gate) —
   confirm 1305.4 reproduces. **This is the number everything else hangs on.**
4. Then implement `c_kv` hi+lo and run G1→G2→G3.
