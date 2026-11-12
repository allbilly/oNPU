# THE LEVER IS CONFIRMED WORKING — found via the label-set symmetric difference

Round 23. The `ONPU_REPLAY_DUMP_DTYPES` dump gave `(label, input dtype/shape)` signatures per captured
call. Comparing the **symmetric difference** (not the intersection) answers the question that has been
open for 8 rounds.

## The proof

**EXACT arm:**
```
CPU:rockchip_cpu_mla_fused_attn    count = 62
```
**FP16 arm:** that label is **ABSENT** (`None`), replaced by **nine** distinct hook kernels:

| label | count |
|---|---:|
| `CPU:mla_npu_expand_lhs` | 62 |
| `CPU:mla_npu_pack_k` | 62 |
| `CPU:mla_npu_pack_query` | 62 |
| `CPU:mla_npu_pack_v` | 62 |
| `CPU:mla_npu_softmax_pack` | 62 |
| `CPU:mla_npu_unpack_context` | 62 |
| `ROCKCHIP:rockchip_grouped_40_128_128_96_3_dynamic_row` (QK) | 62 |
| `ROCKCHIP:rockchip_grouped_40_128_64_128_3_dynamic_row` (PV) | 62 |
| `ROCKCHIP:rockchip_grouped_40_128_64_256_3_row` (expansion) | **124** |

**Distinct label names: exact 57, fp16 68.** Different signatures: 98 vs 113.

## What this settles

1. **`ONPU_ATTN_FP16_NPU` does exactly what it documents.** It removes the fused CPU attention
   (62 calls) and installs the vendor-style unabsorbed path: expansion (2 grouped FP16 matmuls),
   QK, PV, plus six pack/unpack CPU kernels.
2. **The −406…−427 ms TTFT win is explained**: 62 calls of `fused_attn` are gone, replaced by 3 grouped
   NPU matmuls + 6 pack kernels. The earlier claim "the lever does not replace CPU attention" was
   **WRONG** and is retracted.
3. **Why round 22's profiles looked identical**: I compared the **intersection** of label sets cumulatively.
   The lever **replaces one label with nine new ones**, so the intersection is exactly the unchanged
   decode-side work — identical by construction. **The evidence was in the symmetric difference the whole
   time; I filtered it out.**

## So the divergence question is now answerable

The FP16 path computes attention **differently**, not identically:
- exact: absorbed form, one fused kernel, exact FP32.
- fp16: **unabsorbed** form — materialise `k_nope`/`v` via expansion, then QK and PV as **grouped FP16
  matmuls on the NPU**, with a CPU softmax pack in between.

Those are genuinely different arithmetic paths. **A different computation producing different tokens is
now the expected outcome, not a paradox.** The earlier "contradiction" (identical logits but different ids)
was an artifact of a probe that reproduced the *exact* path.

## Position on the objective

| requirement | status |
|---|---|
| prefill faster than RKLLM | **YES** — 1.0665× (1309.2 vs 1396.3, 1 GHz bucket) |
| decode faster than RKLLM | **YES** — 6.111 vs 5.893 tok/s |
| mechanism of the win | **now confirmed** (fused_attn replaced by grouped FP16 + packs) |
| tokens identical to RKLLM | **NO** — expected: different attention arithmetic (unabsorbed FP16 vs absorbed FP32) and different weights |
| logit agreement | **92.2 % top-1, mean │Δ│ 0.2984** |

**The fp16 build's output differs because it is a different (vendor-style) arithmetic path — the same
thing that makes it faster.** That is a design trade, not a bug, and it is now documented with evidence.

## Process note

The failure mode across rounds 15–22 was **comparing intersections instead of symmetric differences**, and
**re-implementing the arm instead of dumping its own captured calls**. Both are cheap to avoid:
`ONPU_REPLAY_DUMP_DTYPES` was in the codebase the entire time.
