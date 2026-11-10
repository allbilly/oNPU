# bit-exact-b1 — MiniCPM3-4B prefill speedups that keep every token identical

Status: **PROVISIONAL bit-exact improvement (cross-window), measured on hardware 2026-11-10.**
Qualification (paired 55 °C soak, `../PREFILL_PAIRED_SOAK_PROTOCOL.md`) is still pending; the numbers
below are per-window and the box drifts ±10 % between windows. Three default-OFF levers cut prefill
TTFT by roughly **−115…−195 ms (≈ −7…−10 %)** against the matching flags-OFF baseline, with
`generated_ids` **bit-identical to the recorded reference on every trial** and decode algorithm /
submit count unchanged.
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
| **BE-FINAL** | **clean tree, row_fold + value_rowmajor + attn_rows** | **1576.8 ms** | **reference ✓** |
| **BE-FINAL2** | **clean tree, same flags (replicate)** | **1581.8 ms** | **reference ✓** |
| **BE-FINAL4** | **clean tree, same flags (replicate, later window)** | **1601.7 ms** | **reference ✓** |
| BE-OFF-CLEAN2 | clean tree, all new flags OFF | 1773.2 ms | reference ✓ |
| BE-OFF-CLEAN3 | clean tree, all new flags OFF (replicate) | 1736.8 ms | reference ✓ |

Arm home: `arms/BE-OFF`, `arms/BE-CLEAN2`, `arms/BE-FINAL`, `arms/BE-FINAL2`, `arms/BE-ALL2`
(diagnostic) are under this bundle's `arms/`; the later clean-tree baseline and replicate arms
(`BE-OFF-CLEAN2`, `BE-OFF-CLEAN3`, `BE-FINAL4`) and the round-2 qshare arms are under
`../bit-exact-b2/arms/` (reports + logs both git-tracked).
| BE-CLEAN2 | merged tree, row_fold + attn_rows (diagnostic) | 1625.8 ms | reference ✓ |
| BE-OFF | merged tree, all new flags OFF (diagnostic) | 1691.7 ms | reference ✓ |

Claim baseline of record is the **clean-tree flags-OFF arms** (same six pinned source hashes as the
bundle): **1773.2 / 1736.8 ms** (n=2, late window; the earlier 1691.7 ms merged-tree arm is the same
configuration in an earlier, faster window). Qualified: **1576.8 / 1581.8 / 1601.7 ms** (n=3).
Near-window pairs: FINAL4(21:54) vs OFF-CLEAN3(22:03) = **−135.1 ms**; OFF-CLEAN2(21:46)→FINAL(21:04)
is cross-window (−196.4 ms, flagged). Median of medians −173 ms. Session variance ±10 % (RKLLM's own
prefill moved 1447.3→1580.0 ms median between same-session cohorts), so **a paired 55 °C soak is
required before quoting any final percentage** (protocol: `../PREFILL_PAIRED_SOAK_PROTOCOL.md`). The merged-tree arms (`BE-OFF`, `BE-CLEAN2`, and the
exploratory `BE-ALL2` which additionally enabled the not-yet-bit-exact residual-fuse flag) are
diagnostic only and are **not** cited as the claim baseline.

In-session reference: local RKLLM warm **1440.1 / 1462.5 / 1579.1 ms** (median 1462.5); recorded
RKLLM 1461.6 ms. Decode algorithm + submit count unchanged (312 submits/token; single-trial decode
tok/s is noisy — 5.72–5.96 measured — and is not claimed); the 64 `generated_ids` match the reference
in every trial of every arm. Profile attribution: fused attention −91.6 ms, row-fold copy removal
−32 ms (label sums), value row-major −49 ms (wall A/B) — wall deltas are the claim, label sums are
profiled and overlap NPU/host.

## Contents

- `files/` — the six changed sources (copied from the clean tree) + three CPU tests; the third,
  `test_cpu_mla_attn_rows.py`, is the committed bit-exactness test for the row-paired fused
  attention kernel (flag OFF vs ON through the real `query_key_softmax_value` path: rows
  2,3,4,7,8,16,32,64,128 × start 0/64/128/384 × poisoned tail, uint32 equality; 13 cases).
- `diffs/` — unified diffs vs `/home/orangepi/tg-exp-stream` (the verified shipped stack).
- `SHA256SUMS` — hashes of everything above.
- `arms/BE-OFF|BE-CLEAN2|BE-FINAL|BE-FINAL2|BE-ALL2/` — this bundle's hardware arm reports + logs
  (BE-ALL2 = diagnostic); the clean-tree baseline/replicate arms (`BE-OFF-CLEAN2`, `BE-OFF-CLEAN3`,
  `BE-FINAL4`) and the qshare arms (`BE-QSHARE`, `BE-QSHARE2`) are under `../bit-exact-b2/arms/`.
- Reproduce: `bash ~/oNPU/scripts/probe_prefill_arm.sh <ARM> /home/orangepi/tg-exp-be-clean 64 \
  "ONPU_INT8_ROW_FOLD=1 ONPU_MLA_VALUE_ROWMAJOR=1 ONPU_MLA_ATTN_ROWS=2"`.
  CPU tests: `DEV=CPU ROCKCHIP_TEST=0 pytest test/models/test_rockchip_int8_row_fold.py \
  test/models/test_cpu_mla_value_rowmajor.py test/models/test_cpu_mla_attn_rows.py`
  (13 cases; the attn_rows test now sets the production `ONPU_MLA_HEAD_BLOCK=4`, asserts the
  rows-paired kernel define was generated, and is mutation-proved: a ×1.001f mutant in the paired
  kernel fails it 10+/13, while the previous version passed the mutant).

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

## Evidence pinning (audit C5)

- Tree pin: the six source files in `files/` are the exact qualified tree
  (`/home/orangepi/tg-exp-be-clean`); hashes are in `SHA256SUMS`. Any re-run must restore these six
  files before measuring (the tree is shared with teammate debug work; a restore step is included in
  the reproduce command).
- Reference pin: `generated_ids` gate is `~/oNPU/analysis/minicpm3/recorded_reference.json`
  sha256 `69d2b997…`; prompt tokens file sha256 `045dee77…` (both recorded in the arm JSONs'
  `input_ids`/`checkpoint_sha256` fields).
- Arm evidence: reports **and arm logs** are git-tracked under `arms/` (logs carry the exact env
  flags; reports carry `source_sha256`, `initial_clocks`, `generated_ids`). The cin arm logs carry the
  env flag lists; the round-2 arms (BE-QSHARE*) are under `../bit-exact-b2/arms/`.
- In-session competitor cohort (7 identical RKLLM runs, same session): prefill ms
  `[1463.2, 1560.4, 1432.9, 1431.8, 1429.2, 1459.7, 1447.3]`, median **1447.3** (recorded
  reference 1461.6, min 1429.2) — RKLLM prefill is noisy on this box, so the final claim needs a
  paired 55 °C soak, not a single-A/B.

Evidence chain: `../attn-npu/verify/QUALIFICATION.md` §10–§12 (FP16 lever CUT), `benchmark.md`
MiniCPM3-prefill section, `progress.md` §10, and `analysis/FUTURE_MODEL_SPEED_PLAN.md` M1.
