# bit-exact-b1 — MiniCPM3-4B prefill speedups that keep every token identical

Status: **QUALIFIED bit-exact improvement, measured on hardware 2026-11-10.** Three default-OFF
levers now cut MiniCPM3 prefill TTFT from **1691.7 ms → 1576.8 ms (−114.9 ms, −6.8 %)** with
`generated_ids` **bit-identical to the recorded reference on every trial** and decode unchanged.
MiniCPM3 prefill is still ~115 ms behind local RKLLM (1461.6/1462.5 ms) — this bundle does not
close the last phase yet; it records the qualified progress and the remaining host budget.

This is the bit-exact fallback route after the FP16 NPU-attention lever was CUT for quality
(`../attn-npu/wiring/gate/debug/FINAL_VERDICT_task26.md`); it changes no arithmetic, only how the
same FP32 values are produced/moved.

## The three levers (all default OFF, independent)

| flag | what it removes | source |
|---|---|---|
| `ONPU_INT8_ROW_FOLD=1` | quantizes a row window of the shared dense activation buffer in place, so the per-tile 64-row slice temporaries are never materialised (`CPU:E_64_40_16_4`, 32 ms / 124 calls) | `e2/files/rockchip_int8.py` |
| `ONPU_MLA_VALUE_ROWMAJOR=1` | the CPU MLA value projection writes its `(rows, heads*v)` layout directly, so the model drops the transpose view and its downstream materialisation (measured −49 ms) | `e2/files/rockchip_mla_cpu.{c,py}`, `model.py` |
| `ONPU_MLA_ATTN_ROWS=2` | row-paired variant of the fused MLA qk+softmax+pv prefill kernel: a 2-head block processes two rows sharing each 16-key K tile, removing the 33 % pool imbalance (`CPU:rockchip_cpu_mla_fused_attn` 557.9 → 466.3 ms) | `attn3/attn_rows2*.patch` |

All three are no-ops with the flag unset; prefill and decode are byte-identical to the shipped
stack when off (verified: merged clean tree flags-off arm reproduced the 1691.7 ms baseline and
reference ids).

## Measured on hardware (warm-cache probe, 64-token generation, clocks pinned)

| arm | tree / flags | TTFT (measured trial) | ids |
|---|---|---|---|
| BE-OFF | merged tree, all new flags OFF | 1691.7 ms | reference ✓ |
| BE-CLEAN2 | row_fold + attn_rows | 1625.8 ms | reference ✓ |
| **BE-FINAL** | **clean tree, row_fold + value_rowmajor + attn_rows** | **1576.8 ms** | **reference ✓** |
| BE-ALL2 | merged tree, all four incl. quant-reuse (no-op) | 1579.7 ms | reference ✓ |

In-session reference: local RKLLM warm **1440.1 / 1462.5 / 1579.1 ms** (median 1462.5); recorded
RKLLM 1461.6 ms. Decode unchanged (5.9–6.0 tok/s; the 64 `generated_ids` match the reference in
every trial of every arm). Profile attribution: fused attention −91.6 ms, row-fold copy removal
−32 ms (label sums), value row-major −49 ms (wall A/B) — wall deltas are the claim, label sums are
profiled and overlap NPU/host.

## Contents

- `files/` — the six changed sources (copied from the clean tree) + the two CPU tests.
- `diffs/` — unified diffs vs `/home/orangepi/tg-exp-stream` (the verified shipped stack).
- `SHA256SUMS` — hashes of everything above.
- `../arms/BE-OFF|BE-CLEAN2|BE-FINAL|BE-ALL2/` — hardware arm reports + logs + profiles.
- Reproduce: `bash ~/oNPU/scripts/probe_prefill_arm.sh <ARM> /home/orangepi/tg-exp-be-clean 64 \
  "ONPU_INT8_ROW_FOLD=1 ONPU_MLA_VALUE_ROWMAJOR=1 ONPU_MLA_ATTN_ROWS=2"`.
  CPU tests: `DEV=CPU ROCKCHIP_TEST=0 pytest test/models/test_rockchip_int8_row_fold.py \
  test/models/test_cpu_mla_value_rowmajor.py`.

## Remaining budget to beat RKLLM (next work, in profile order)

From the BE-FINAL/ALL2 prefill profile (`~1569 ms` label sum, NPU phase ~462 ms):

| item | ms | status / next fold |
|---|---:|---|
| `CPU:rockchip_cpu_mla_fused_attn` | 466 | further row-pairing / blocking variants (`ONPU_MLA_ATTN_ROWS` 2→other) |
| `CPU:rockchip_cpu_mla_projection` | 259 | host projection; blocked already; vectorise/fuse |
| `CPU:rockchip_int8_swiglu_pack` | 77 | fold dequant+activation+quantize into the pack |
| `CPU:rockchip_quantize` | 58 | structural share: q_a and kv_a consume the same normalized tile — quantize once in the MLA block (the per-forward memo cannot hit because each consumer materialises its own padded copy) |
| `CPU:rockchip_dequantize` | 40 | residual fuse (below) |
| `CPU:E_28toks2A256029` + `E_128_640_4` | 36 + 22 | block-output residual adds — fold into the ffn_down dequantizer |
| copies + rmsnorm + misc | ~80 | |

Two host folds are staged but **not qualified yet** and stay default-OFF / excluded from the
1576.8 ms claim:

1. **`ONPU_PREFILL_RESIDUAL_FUSE=1`** (host-fold round 2): folds the block-output residual add
   into the ffn_down dequantizer. Expected ~−60…−90 ms. In the real symbolic prefill graph it now
   fires (symbolic-safe guards added in this session's work tree `/home/orangepi/tg-exp-be`) but
   its output is **not bit-exact** (ids diverge: `[2132, 1476, …]` vs reference) even though the
   kernel unit tests pass — likely FMA-contraction/expression-order between the fused C kernel and
   the two separately compiled kernels. Needs an exactness fix before it can be used.
2. **`ONPU_PREFILL_QUANT_REUSE=1`** (host-fold round 1): memo for duplicate quantize calls. In the
   real graph every consumer materialises its own `capacity_input` copy, so the memo key never
   matches (measured: 4 hits out of 445 calls) — the real version of this fold has to share the
   payload structurally in `MLATransformerBlock._attention`.

Evidence chain: `../attn-npu/verify/QUALIFICATION.md` §10–§12 (FP16 lever CUT), `benchmark.md`
MiniCPM3-prefill section, `progress.md` §10, and `analysis/FUTURE_MODEL_SPEED_PLAN.md` M1.
