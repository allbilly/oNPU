# bit-exact-b2 — MiniCPM3-4B prefill: structural q_a/kv_a quantize share (round 2)

Status: **QUALIFIED bit-exact increment over `bit-exact-b1`** (ids identical on every hardware trial),
but its TTFT effect is **within this box's session-to-session noise** (see measurements). It is kept
default-OFF and is not used to inflate the b1 claim.

Built on `bit-exact-b1` (six pinned source files; `../bit-exact-b1/`). This round adds the real form
of the "quantize reuse" fold that the earlier memo failed to deliver: b1's tree contains a memo that
never hits in the real graph (every consumer materialises its own `capacity_input` padded copy;
measured 4 hits / 445 calls). Instead of memoising, the two consumers of the same normalized hidden
tile now **share the quantized payload structurally**.

## The fold: `ONPU_PREFILL_QUANT_SHARE=1` (default OFF)

`MLATransformerBlock._attention` calls `attn_q_a(x)` and `attn_kv_a_mqa(x)` on the same normalized
hidden state; both are INT8 linears with k=2560, so for every 64-row tile the two projections
quantize identical bytes and upload the payload twice (124 redundant `CPU:rockchip_quantize` calls
of 445, plus 124 duplicate ~164 KB CPU→NPU payload uploads per prefill).

`RockchipInt8Linear.raw_projection` now caches the padded dense tile and the `(payload, scales)`
pair per forward, keyed on the **identity of the input Tensor's UOp** (`UOp.__hash__` is structural
but `__eq__` is `is`, and the cache holds the UOp strongly, so a hit means literally the same
producer node — a different buffer of the same shape can never match). The second consumer receives
the same payload tensor (no recompute) and the same uploaded device tensor, so bytes/scales cannot
differ. Only concrete multi-row CPU FP32 prefill activations with no input scales, one packed weight
tile, no K split and no SDK layout are shared; decode (1 row) never shares. Cleared once per captured
forward in `kernels/rockchip.py`, next to the existing pool/helper hook.

Files: `tinygrad/llm/kernels/rockchip_int8.py`, `tinygrad/llm/kernels/rockchip.py`,
`tinygrad/llm/model.py` (+ new `test/runtime/test_rockchip_prefill_quant_share.py`). The same three
files also carry the **not-qualified** `ONPU_PREFILL_RESIDUAL_FUSE` round-2 fold (default OFF, see
`fuse2-README.md`); the residual fold remains unqualified and is excluded from all numbers here.

## Measured on hardware (warm-cache probe, 64-token generation, clocks pinned; every trial's ids == reference)

| arm | tree / flags | TTFT (measured trial) | ids |
|---|---|---|---|
| BE-OFF-CLEAN2 | b1 clean tree, all new flags OFF | 1773.2 ms | reference ✓ |
| BE-OFF-CLEAN3 | b1 clean tree, all new flags OFF | 1736.8 ms | reference ✓ |
| BE-FINAL | b1 tree, b1 flags | 1576.8 ms | reference ✓ |
| BE-FINAL2 | b1 tree, b1 flags | 1581.8 ms | reference ✓ |
| BE-FINAL4 | b1 tree, b1 flags | 1601.7 ms | reference ✓ |
| **BE-QSHARE** | **+ quant-share** | **1565.9 ms** | **reference ✓** |
| **BE-QSHARE2** | **+ quant-share** | **1592.8 ms** | **reference ✓** |

Same-window adjacent pairs (2026-11-10 late window): baseline 1773.2 → b1+qshare 1565.9 (−207 ms);
b1+qshare 1592.8 → baseline 1736.8 (−144 ms) — **these deltas are baseline-vs-(b1+qshare), i.e. they
include the b1 levers; they are not qshare's own effect.** b1-only vs the earlier baseline window: 1576.8/1581.8
vs 1691.7 (−110…−115 ms). Quant-share itself: medians 1579.4 (n=2) vs 1581.8 (n=3) — **not
distinguishable from noise**, contrary to the label-arithmetic expectation of ~−20 ms; the fold is
kept because it is provably bit-exact and removes 124 launches + 124 uploads, but no ms are claimed
for it.

**Profile-level effect of the fold (measured, not inferred):** the per-label prefill profile shows
`CPU:rockchip_quantize` **562 → 438 calls** and **57.9 → 46.2 ms** with `ONPU_PREFILL_QUANT_SHARE=1`
(124 duplicate launches removed exactly as designed), and the prefill label sum 1566 → 1556 ms.
That is a real −11 ms of host time at the label level; it is simply below the ±10 % window noise
of the end-to-end TTFT, which is why no TTFT-based ms are claimed for the fold. The fold therefore
belongs in the qualified bit-exact set (bit-exact + measurably reduces host work), and the honest
statement is "−11 ms host, end-to-end within noise".

Session variance warning: local RKLLM prefill measured in the same session moved from median
1447.3 ms (7-run cohort, first window) to median 1580.0 ms (5-run cohort, later window) and the oNPU
flags-OFF baseline moved 1691.7 → 1736.8/1773.2 ms — the box drifts ±10 % between windows. A final
prefill claim therefore needs a **paired 55 °C soak** (alternating arms, prewarmed), not a
single-window A/B. b1+b2 is still behind/at parity with RKLLM depending on the window; the remaining
identified host levers are listed in `../bit-exact-b1/README.md` (fused attention qk/pv/softmax
components: 239/147/126 ms; projection 259; swiglu pack 77; residual fold pending a wired exactness
diagnosis).

## CPU tests

`DEV=CPU ROCKCHIP_TEST=0 PYTHONPATH=. pytest test/runtime/test_rockchip_prefill_quant_share.py
test/runtime/test_rockchip_prefill_residual_fuse.py -q -n2` → **15 passed** (byte/uint32 equality,
not tolerance; launch-count assertions: quantize 4→2 per tile pair; flags off = byte-identical and
zero registrations). Full fuse2 suite (teammate): 84 passed / 7 skipped / 8 subtests, uint32-only
assertions.

## Evidence pinning

- Tree pin: `files/` are the three qualified-tree files (hashes in `SHA256SUMS`); combined with
  `../bit-exact-b1/files/` they completely define the tree that produced these arms.
- `generated_ids` gate: `~/oNPU/analysis/minicpm3/recorded_reference.json` sha256 `69d2b997…`;
  prompt tokens sha256 `045dee77…` (recorded in the arm JSONs).
- Arms: reports + logs under `arms/` (logs carry the exact env flags; reports carry
  `source_sha256`, `initial_clocks`, `generated_ids`).
