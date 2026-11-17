# FP16 attention capture evidence — execution attribution and divergence cause unresolved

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

## What the capture evidence establishes

1. **`ONPU_ATTN_FP16_NPU` does exactly what it documents.** It removes the fused CPU attention
   (62 calls) and installs the vendor-style unabsorbed path: expansion (2 grouped FP16 matmuls),
   QK, PV, plus six pack/unpack CPU kernels.
2. The capture shows the intended hook kernels are present in the FP16 graph. It does **not** prove
   those captured calls executed during the timed prefill. `ROUND24_CORRECTION.md` found that the
   executed-profile counter for `fused_attn` is zero in both arms, so the earlier speed attribution
   to these captured calls is not established.
3. **Why round 22's profiles looked identical**: I compared the **intersection** of label sets cumulatively.
   The lever **replaces one label with nine new ones**, so the intersection is exactly the unchanged
   decode-side work — identical by construction. **The evidence was in the symmetric difference the whole
   time; I filtered it out.**

## What the capture does not establish about output divergence

The FP16 path computes attention **differently**, not identically:
- exact: absorbed form, one fused kernel, exact FP32.
- fp16: **unabsorbed** form — materialise `k_nope`/`v` via expansion, then QK and PV as **grouped FP16
  matmuls on the NPU**, with a CPU softmax pack in between.

The captured paths are different, but that alone does **not** establish the cause of the generated-token
divergence. Later measurements found FP16-vs-exact prefill top-1 agreement at 128/128, with the
attention pool and 62 `cache_k` tensors bit-identical; the divergence is post-prefill and its cause is
**UNIDENTIFIED** (`THREE_WAY_LOGITS.md`, `POOL_REFUTED_DIVERGENCE_IS_POST_PREFILL.md`).

## Position on the objective

| requirement | status |
|---|---|
| FP16 prefill timing | **1.0701×** in gated `cohort-224828` (1304.3 vs 1395.7 ms); experimental, default-OFF |
| FP16 decode timing | **1.0400×** in the same cohort (6.160 vs 5.923 tok/s) |
| captured hook path | present in capture; executed-prefill attribution **not established** by the cited counters |
| output quality | **not qualified** — 4 distinct IDs/64, period-2; post-prefill cause **UNIDENTIFIED** |
| token parity with RKLLM | **not checkable** from saved rival artifacts; they contain no `generated_ids` |

The measured timing is real, but neither the captured graph nor the timing identifies why output
diverges. Keep the FP16 lever default-OFF until the post-prefill defect is understood.

## Process note

The failure mode across rounds 15–22 was **comparing intersections instead of symmetric differences**, and
**re-implementing the arm instead of dumping its own captured calls**. Both are cheap to avoid:
`ONPU_REPLAY_DUMP_DTYPES` was in the codebase the entire time.
