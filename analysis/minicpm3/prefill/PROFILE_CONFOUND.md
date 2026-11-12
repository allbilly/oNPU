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
