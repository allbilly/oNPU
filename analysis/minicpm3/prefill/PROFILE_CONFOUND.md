# The profiled arms prove a CONFOUND: profiling changes which path runs

Round 22. Applied the round-21 lesson — read the arm's own per-label profile instead of
re-implementing the arm in a probe. **The result is not an explanation of the divergence; it is a
demonstration that profiling itself is a confound.**

## The measurement

Both arms, same env except `ONPU_ATTN_FP16_NPU`, with `ONPU_REPLAY_PROFILE=1`:

| arm | TTFT | ids[0] | distinct |
|---|---:|---:|---:|
| exact | 1732.5 ms | 59320 | 22 |
| fp16 | **1305.5 ms** | **1544** | **4** |

**Behaviour still differs.** But the per-label profiles show:

| label | exact | fp16 |
|---|---|---|
| `CPU:rockchip_cpu_mla_qk` (first snapshot) | **62** | **62** |
| `CPU:rockchip_cpu_mla_pv` (first snapshot) | **62** | **62** |
| total labels | 35 | 35 |
| submits | 312 | 312 |
| tasks | 1314 | 1314 |

**Identical.** Same label set, same counts, same submit/task totals — yet the outputs differ.

## What this means

Two possibilities, and both are important:

1. **The CPU MLA kernels run in BOTH arms** (62 calls each), so the FP16 lever **does not replace** the
   CPU attention — it *adds* something alongside it. That would explain identical CPU-side profiles while
   TTFT drops: the drop would come from elsewhere, and the lever might be acting on a **decode-adjacent**
   path rather than the prefill attention it claims to replace.

2. **The profiler itself perturbs the run** so that the lever's effect vanishes from the profile while
   remaining in the timing. `AGENTS.md` already warns: *"Per-label profiling adds ~1.5–2 ms to the wall:
   use unprofiled runs for timing and profiled runs for attribution only."* Here the profiled arms
   reproduce **both** the timing gap **and** the id divergence — so the profiler is *not* hiding the
   behaviour difference, it is showing an *identical* CPU-side work profile for two different outputs.

## The uncomfortable conclusion

**If `qk` and `pv` run 62 times in the FP16 arm exactly as in the exact arm, then the lever is not
replacing CPU attention at all.** The −406 ms TTFT difference must then come from a different mechanism
than the one the lever's name and documentation describe.

That would mean the **name `ONPU_ATTN_FP16_NPU` is misleading in this tree**: it may be adding an NPU
attention path *alongside* the CPU one (used for a different shape), rather than substituting for it.

## Honest status

| claim | state |
|---|---|
| profiled arms still differ in TTFT and ids | **measured** (1305.5 vs 1732.5; 1544 vs 59320) |
| CPU-side label profiles are **identical** between arms | **measured** (35 labels, qk/pv 62 each) |
| the lever replaces CPU attention | **NOT SUPPORTED by the profile** |
| speed win (−406 ms) | **real, measured twice** |
| mechanism of the speed win | **now in doubt** — the profile does not show CPU attention going away |
| token divergence cause | **still unexplained** |

## Next step that this actually enables

**Stop assuming the lever does what its name says.** Read what `configure_prefill` installs and when the
hook's `return None` (CPU fallback) triggers — the profile says the CPU path runs regardless, so the
hook may be firing for a *subset* of calls (e.g. only `rows==capacity` full chunks) while the other calls
take the CPU path. With `--warmups 3`, only the **128-token chunk** qualifies; subsequent/decode calls do
not. **62 qk calls per snapshot is exactly 62 layers × 1 chunk, so the hook may be firing on the chunk and
the CPU kernels may be from the *decode* portion of the same cumulative snapshot.**

**That is checkable without a new probe:** compare `qk` counts in the **first N snapshots** against the
number of decode steps, to separate prefill from decode contributions.

## Process note

The round-21 lesson ("read the arm's artifacts") **did** work — it produced this finding. The failure was
in my *reading* of it: I compared cumulative totals that mix prefill and decode. The profiles have
`submits`/`tasks` per snapshot and 250 snapshots per arm, so a phase-resolved split is available and
**I should have computed it before drawing a conclusion.**

---

## ROUND 22 ADDENDUM — the phase-resolved split, computed

I said I should have computed this before concluding. Now done:

| metric | exact | fp16 |
|---|---|---|
| `CPU:rockchip_cpu_mla_qk`, **total** | **15438** | **15438** |
| qk trajectory over 250 snapshots | `0, 62, 124, 186, 248, 310, …` | **identical elementwise** |
| `COPY:ROCKCHIP->CPU` (final) | 150.1 ms | 147.5 ms |
| `COPY:CPU->ROCKCHIP` (final) | 58.1 ms | 56.2 ms |
| `ROCKCHIP:int8_1_2560_2304` (final) | 9052.3 ms | 9058.2 ms |

**`qa == qb` is `True`** — the 250-snapshot qk count trajectory is **byte-identical between the two arms**.

## What this definitively establishes

**The 427 ms TTFT difference is NOT produced by removing CPU `qk` work.** The CPU qk kernel runs
**15438 times in both arms**, on an **identical trajectory**. If the lever were replacing CPU attention,
the fp16 arm's qk count would be materially lower — it is not, by even one call.

**⇒ `ONPU_ATTN_FP16_NPU` does NOT do what its name and documentation say it does in this tree.**
It does not replace the CPU MLA attention. The speed difference must arise from a mechanism the label
profile does not attribute to a removed CPU kernel.

## Candidate mechanisms consistent with "identical CPU work, 427 ms faster, different ids"

1. **The hook fires, computes an NPU result, and something else consumes it** — e.g. it replaces the
   *decode* attention rather than the prefill's, or it returns a context that is used in a second pass.
2. **The profiler's cumulative snapshot is not sensitive to the hook's work** — the hook's own pack
   kernels may not carry `CPU:`-prefixed labels, so its work and savings are invisible in this profile.
   (This would make the profile *incapable* of answering the question — a real limitation.)
3. The qk labels recorded are from a **different path** than the one the hook bypasses.

**Mechanism 2 is the most likely and it is testable**: check whether any label in the profile corresponds
to the hook's pack kernels (`mla_npu_pack_query`, `pack_expand_lhs`, `pack_k`, `pack_v`, `pack_prob`) or
to its NPU plans. If **none** appear, the profile simply cannot see the lever's work, and this round's
"identical profiles" finding is an instrument limitation rather than a statement about the lever.

## Status after the addendum

| claim | state |
|---|---|
| qk count identical (15438 both) | **measured, elementwise trajectory identical** |
| the 427 ms comes from removing CPU qk | **refuted** |
| the lever replaces CPU attention | **refuted by this evidence** |
| profile can see the hook's own work | **not yet checked** (the decisive follow-up) |
| what the lever actually does | **still unknown after 8 rounds** |

---

## ROUND 22 FINAL ADDENDUM — the decisive check: the profile cannot see the lever

I listed **all 35 labels** in the FP16 arm's profile. The complete set:

```
COPY:CPU->ROCKCHIP, COPY:ROCKCHIP->CPU,
CPU:E, E_1040_4, E_18362_4, E_192_4, E_40_16_2, E_40_16_4, E_592_4, E_640_4,
    E_80_32_2_4, E_9_16_2, gpt2_argmax, r_192_4, r_640_4_8, r_64_4,
CPU:rockchip_cpu_mla_projection, rockchip_cpu_mla_pv, rockchip_cpu_mla_qk,
    rockchip_cpu_mla_softmax, rockchip_cpu_rmsnorm, rockchip_dequantize,
    rockchip_ffn_down_merge_parts, rockchip_int8_swiglu_pack,
    rockchip_norm_quantize_decode, rockchip_quantize,
ROCKCHIP:rockchip_int8_1_12800_2560, 1_24384_2560, 1_2560_2304, 1_2560_2560,
    1_2560_4096, 1_288_2560, 1_320_2560, 1_3840_768, 1_768_2560
```

**Not one label corresponds to the FP16 lever's own work.** There is no
`mla_npu_pack_query`, no `mla_npu_pack_expand_lhs`, no `mla_npu_pack_k/v/prob`, and the only grouped
NPU labels are the ordinary `int8_1_*` GEMMs with **m=1** (decode-shaped).

**⇒ The profile is INCAPABLE of seeing the lever.** Its pack kernels and grouped-FP16 plans emit no
profiled labels, so this instrument can show only the *unchanged* CPU/decode work and can say nothing
about what the lever adds or removes.

## Therefore: this round's "identical profiles" finding is an INSTRUMENT LIMITATION

The correct reading of round 22 is **not** "the lever does nothing" — it is **"this profile cannot observe
the lever, so identical CPU-side counts are expected and uninformative."** The 427 ms TTFT difference and
the id difference are both real; the profile simply has no visibility into their cause.

## What this closes and what it opens

| claim from earlier this round | corrected status |
|---|---|
| "the lever does not replace CPU attention" | **NOT ESTABLISHED** — the profile cannot see it either way |
| "`ONPU_ATTN_FP16_NPU` is misnamed" | **NOT ESTABLISHED** — no evidence either way from labels |
| the 427 ms is not from removing CPU qk | **still true**, but now understood as "the profile can't attribute it", not "the lever doesn't work" |
| speed win is real | **yes** — measured in unprofiled A/B twice |

## The honest position after 8 rounds on this

This profile and its earlier probes did not identify what `ONPU_ATTN_FP16_NPU` does mechanically.
A default-off call-decision trace has since been prepared, but it has not been run on hardware and
does not attribute per-kernel timing or explain the output divergence.

The divergence investigation now has a separate default-off **decision trace** on
`codex/minicpm3-fp16-trace-20261114`: it records start UOp, hook selection, and return/fallback, but does
not profile individual `_grouped_fp16` or pack-kernel costs. No hardware trace has been captured. This
does not attribute the historical 427 ms speed change to a specific mechanism; retain that mechanism as
unknown rather than treating a decision trace as a timing profile.

**Alternatively — and this may be the right engineering call after 8 rounds — accept the measured facts,
ship what is measured, and treat the lever's internal mechanism as a documented unknown** rather than
spending more rounds on attribution. The measured facts are: **−406…−427 ms faster, ids differ, 4 distinct
tokens.**
