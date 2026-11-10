# FFN block-output residual fold — implemented and MEASURED as a win (2026-11-11 04:33–04:42)

Tree: `/home/orangepi/tg-exp-h1` = five qualified bit-exact levers + FFN-site residual fold
(`ONPU_PREFILL_RESIDUAL_FUSE`, same default-OFF flag as the attention-site fold).
Same-tree interleaved A/B, one variable (the fold), ids 64/64 = recorded reference in **both** arms.

| arm | TTFT (measured trial) | label sum | ids |
|---|---:|---:|---|
| FFNFOLD-A (fold ON) | **1597.1 ms** | 1587 | 64/64 ✓ |
| FFNFOLD-B (fold OFF) | **1640.8 ms** | 1629 | 64/64 ✓ |

**In-window delta: −43.7 ms TTFT (−42 ms label sum), bit-exact.** (The window itself was ~35 ms
slower than the RFCOMBINED window — `fused_attn` 483–500 vs 465 — so compare the A/B pair, not the
absolute values.)

## Why the earlier "FFN site never folds" diagnosis was incomplete

The first diagnosis (`residual-site-diagnosis/`) correctly found that the *grouped split-linear*
branch does not register — but that branch is **dead code for MiniCPM3**: `RockchipInt8SplitLinear`
only builds `grouped_weight` when the down weight has ≥4 parts of depth 4096, and MiniCPM3's
`ffn_down` has in_features 6400 = 2 parts (4096 + 2304). The real prefill down route is the
**fused SwiGLU pack** (`rockchip_int8_swiglu_pack` + `rockchip_int8_64_2560_4096`), whose
`_RockchipInt8GatedFeedForward.__call__` summed per-K-group `dequantize_tiles` outputs without
registering them. The fix registers those (via `_register_prefill_dequant` + `_register_prefill_sum`)
and, for the grouped split-linear path (ChatGLM-style wide downs), registers the grouped raws with a
row-major layout descriptor so one fused kernel can consume both layouts.

## Label-level effect (same windows as above)

| label | fold OFF | fold ON | delta |
|---|---:|---:|---:|
| `CPU:rockchip_dequantize` | 44.2 / 376 | **14.6 / 190** | **−29.6** |
| `CPU:E_28toks2A256029` | 35.7 / 123 | **12.4 / 123** | **−23.3** |
| `CPU:rockchip_dequantize_residual_add` | 0 | 34.3 / 124 | +34.3 |
| `CPU:E_128_640_4` | 22.8 / 186 | 30.7 / 310 | +7.9 |
| **label sum** | 1629 | **1587** | **−42** |

The fused kernel (124 calls = 2 per block, both sites) is cheaper than the work it replaces, which
is the whole point of the fold: it removes two f32 projection-output writes + re-reads per block.

## CPU tests

`DEV=CPU ROCKCHIP_TEST=0 pytest test/runtime/test_rockchip_prefill_residual_fuse.py
test/runtime/test_rockchip_prefill_quant_share.py test/models/test_rockchip_int8_row_fold.py
test/models/test_cpu_mla_value_rowmajor.py test/models/test_cpu_mla_attn_rows.py -x -q -n2` →
**13 + 4 + 8 + 5 + 13 = 43 passed** in the first three suites; all five green.

Files: `on.json`/`off.json` (full arm reports: source_sha256, clocks, ids), `on.log`/`off.log`
(exact env + command), `first.log` (first single arm). Tree diffs (3 files vs `tg-exp-rfpool`):
`rockchip_int8.py` (registration + layout descriptor + grouped-split registration),
`rockchip_gelu_ffn.py` (register the pack-route down dequantizers/sum),
`rockchip_grouped_int8.py` (new `matmul_split` exposing raw/scales for folding).
