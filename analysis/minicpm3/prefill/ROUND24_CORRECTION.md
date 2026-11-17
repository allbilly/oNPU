# Round 24: correcting round 23 — I conflated two bookkeeping systems

Round 23 claimed the lever's mechanism was proven by the label-set symmetric difference. **The conclusion
was directionally right, but the evidence I cited was wrong, and I have to correct it.**

## The error

I wrote that the exact arm *uses* `CPU:rockchip_cpu_mla_fused_attn` with `count=62`, and the fp16 arm
replaces it. Checking the actual profile `ns`/`counts` dicts:

| label | **exact** | **fp16** |
|---|---|---|
| `CPU:rockchip_cpu_mla_fused_attn` | **cnt = 0** | **cnt = 0** |
| `CPU:rockchip_cpu_mla_qk` | 15438 | 15438 |
| `CPU:rockchip_cpu_mla_pv` | 15438 | 15438 |
| `CPU:rockchip_cpu_mla_softmax` | 15438 | 15438 |

**`fused_attn` never appears in the executed profile in EITHER arm.** The `count=62` figure came from the
**`ONPU_REPLAY_DUMP_DTYPES`** output, which records **captured calls** — a different bookkeeping system
from the **executed** `profile_ns`/`profile_counts` counters. **I quoted one and described the other.**

## What survives

**From the dtype dump (captured calls):** the fp16 arm's captured graph **does** contain nine hook kernels
(`mla_npu_expand_lhs`, `pack_k`, `pack_query`, `pack_v`, `softmax_pack`, `unpack_context`, and three
`rockchip_grouped_40_*` FP16 matmuls) that are **absent** from the exact arm's capture. **That is real**
— the hook's code is in the traced graph only when the flag is set.

**Also measured, unchanged:** the fp16 arm is **−406…−427 ms** faster and produces **different ids**
(both reproduced many times).

## What is now questionable

**Whether the hook's NPU work is actually EXECUTED during the timed prefill**, or merely captured. Because
`fused_attn` shows `cnt=0` in the exact arm too — meaning the exact arm's *fused* prefill attention also
does not appear in these counters — **neither arm's prefill attention is visible in the executed profile**.
So the profile cannot tell us which attention path ran at prefill in either build.

That is a genuine limitation of the instrument, restated correctly this time: **the `profile_ns` counters
attribute decode-phase work well but do not capture the prefill attention call in either arm.**

## Corrected position

| claim | status |
|---|---|
| fp16 arm's capture contains 9 hook kernels absent from exact's | **TRUE** (dtype dump) |
| `fused_attn` count=62 in exact, 0 in fp16 | **FALSE** — 0 in both, per the executed profile |
| "the lever replaces CPU attention" | **supported by capture evidence, NOT by executed-profile evidence** |
| −406…−427 ms faster | **TRUE**, measured repeatedly |
| ids differ (4 distinct) | **TRUE**, measured repeatedly |
| which attention ran at prefill | **not observable** with these counters |

## Honest note on method

This is the **second** conflation of that kind (round 22 compared intersections; round 24 mixed two
counters). The root pattern is the same: **I read a large output, picked the numbers that fit a
hypothesis, and did not check that the two numbers came from the same instrument.**

The check that would have caught it: **`fused_attn` appears in `counts` with value 0 in both arms** — one
look at the dict, which I had open, would have shown it. I looked at the nice-looking `62` from the
dtype-dump instead.

## What remains true for the objective

| requirement | status |
|---|---|
| FP16 prefill timing | **1.0701×** in gated `cohort-224828` (1304.3 vs 1395.7 ms); experimental, default-OFF |
| FP16 decode timing | **1.0400×** in the same cohort (6.160 vs 5.923 tok/s) |
| hook code present only when flag set | **verified** (capture) |
| output quality | **not qualified** — 4 distinct IDs/64, period-2; post-prefill cause **UNIDENTIFIED** |
| token parity with RKLLM | **not checkable** — saved rival artifacts contain no `generated_ids` |
| mechanism of the earlier −406 ms result | captured hook kernels are present; executed-prefill attribution is unavailable |
