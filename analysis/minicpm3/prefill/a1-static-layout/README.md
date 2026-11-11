# `ONPU_SWIGLU_PACK_STATIC_LAYOUT` — measured NEGATIVE (+220…230 ms) and it breaks the residual fold

Row 2 of the forecast ("flag exists in-tree, never measured, 0…−10 ms"). **Measured: a large
regression.** Two arms in each order, all ids 64/64, single-owner precheck clean.

| order | arm | TTFT | label sum | swiglu pack label |
|---|---|---:|---:|---:|
| 1st | A1-STATIC | **1693.7** | 1683 | 76.69 |
| 1st | A1-CONTROL | 1475.2 | 1465 | 77.08 |
| 2nd | A2-CONTROL | 1469.4 | — | — |
| 2nd | A2-STATIC | **1699.3** | — | — |

Correct pairs: **STATIC − CONTROL = +218.5 ms** (order A1) and **+229.9 ms** (order A2).
**Consistent in both orders ⇒ a real regression, not an ordering artifact.**

## What it actually does: it breaks `ONPU_PREFILL_RESIDUAL_FUSE`

The label diff (A1-STATIC vs A1-CONTROL, both with the base env including
`ONPU_PREFILL_RESIDUAL_FUSE=1`):

| label | STATIC | CONTROL | Δ |
|---|---:|---:|---:|
| `CPU:rockchip_dequantize_residual_add` | **0.00** | 32.15 | **−32.15** |
| `CPU:E_28toks2A256029` (unfused residual) | **36.48** | 11.59 | **+24.89** |
| `CPU:rockchip_dequantize` | 38.83 | 13.80 | +25.04 |
| `CPU:E_128_40_16_4` (new) | 30.28 | 0.00 | +30.28 |
| `CPU:rockchip_quantize` | 58.26 | 45.69 | +12.57 |

**The fused residual kernel disappears entirely (`32.15 → 0`) and the unfused form appears
(`E_28toks2A256029` 11.59 → 36.48, dequantize 13.80 → 38.83).** So `static_layout` changes the pack's
output layout, the down-linear payload no longer matches what `_register_prefill_sum` recorded, and
`try_prefill_residual` refuses the fold — silently falling back to the unfused path. The flag also
shifts the pack label not at all (76.69 vs 77.08, i.e. the static layout saves **nothing** in the pack
itself).

(Attention +94.6 and projection +61.0 in the same diff are *not* attributable to this flag; they are
the same window-drift pattern seen all session. The two decisive, self-consistent facts are the
fold's disappearance and the +220…230 ms wall delta, both reproduced in two orders.)

## Verdict

**Row 2 is closed as a NEGATIVE.** It is not −10 ms; it is **+220…230 ms** *when the residual fold is
on*, because it silently disables the fold. It would be worth re-testing only with
`ONPU_PREFILL_RESIDUAL_FUSE=0`, but that configuration is itself ~32 ms worse than the shipped tree, so
there is no combination where this flag helps.

**This also removes the last "cheap, already-in-tree" row from the forecast.** What remains is only
work that must be discovered (pack asm, quantize dedupe, `E_128_640_4`).

Files: `A1-{STATIC,CONTROL}.json`, `A2-{STATIC,CONTROL}.json` (full arm reports with `source_sha256`,
clocks, ids). Logs in `/tmp/a1_*.log`, `/tmp/a2_*.log`.
