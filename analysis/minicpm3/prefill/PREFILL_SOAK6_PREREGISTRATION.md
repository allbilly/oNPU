# Pre-registration — MiniCPM3 prefill paired soak v6: validating the batched-pack lever

Written 2026-11-12 00:08 (+08), committed **before** any arm of this cohort is run.

## The question

The batched-exp2 pack lever (`ONPU_SWIGLU_BATCHED_PACK=1` + `ONPU_SWIGLU_CHANNEL_SCRATCH=1`, with the
`ONPU_EXP2_*` flags already in the base env) was measured **−5.91 ms** by a 4-arm ABBA
(`batched-pack-ab/README.md`: BASE 1466.16/1471.85, BATCHED 1460.82/1465.38, sign 2/2, pack label
76.30/76.65 → 71.55/72.27, all ids 64/64), and its output was proven **byte-identical**
(`batched-pack-ab/BITEXACT_PROOF.md`: path live 0 → 5 `exp2_batch4` calls, 623,616-byte payload with
0 differing bytes, scales identical).

**That was two pairs in one window, not a soak.** This project's rule is that a delta of this size must
survive a paired, pre-registered cohort before it counts. Soak v5 also established that an in-window
prediction does not always transfer (f32w predicted −36.8 by ABBA, delivered −23.3 in a soak), so the
prior for the batched lever is **some fraction of −5.91**, possibly zero.

**Question: does the batched-pack lever hold up in a pre-registered paired soak, and what is the new
measured baseline?**

## Candidate — one change from the soak-v5 tree

Tree `/home/orangepi/tg-exp-h5` (unchanged since soak v5; the lever is flags-only, **no source edit**).

- BASE (soak-v5 candidate): `ONPU_INT8_ROW_FOLD=1 ONPU_MLA_VALUE_ROWMAJOR=1 ONPU_MLA_ATTN_ROWS=2
  ONPU_PREFILL_QUANT_SHARE=1 ONPU_PREFILL_RESIDUAL_FUSE=1 ONPU_MLA_PROJ_BLOCKED=1
  ONPU_MLA_PROJ_KPAIR=1 ONPU_MLA_PROJ_F32W=1`
- **+ `ONPU_SWIGLU_BATCHED_PACK=1 ONPU_SWIGLU_CHANNEL_SCRATCH=1`** (`ONPU_EXP2_FAST_PATH=1` and
  `ONPU_EXP2_SCALE_BITS=1` are already in the shipped prefill env)

`ONPU_MLA_ATTN_DIRECT_VALUE` is **excluded** — it measured 0 ms (no-op) and would only muddy
attribution. No numerics change of any kind.

## Design (fixed)

- **n = 7 ABBA pairs** (odd, balanced 4 ABBA / 3 BAAB), 2 discarded warm arms before pair 1.
- Per-arm artifact preload, 55 °C target, start gate 54–56 °C with ≤ 2 °C pair gap, clock gate
  (CPU6 2256000, NPU min 1e9), oNPU ids gate (64/64 vs `recorded_reference.json`).
- **Single-owner gate logged per arm**: `pgrep -af 'pytest|clang|cc1|sqlite3'` empty and 1-min load
  ≤ 2.0, recorded in `pairs.log` as `owner=<nprocs> load=<l1>`; `mem=` recorded per arm.
- Per-label profiling is **off** for the timing arms (profiling adds ~1.5–2 ms); attribution comes
  from a separate profiled arm if needed.

## Statistics (fixed in advance)

Per accepted pair: `Δ_i = onpu_ttft − rkllm_ttft`, `r_i = onpu/rkllm`.
1. Primary: median Δ + paired bootstrap 95 % CI (**B = 20000, seed 20261112**).
2. Sign test: count of Δ_i < 0, two-sided exact binomial p.
3. **Decision rule** (identical to v3/v4/v5 so cohorts stay comparable):
   **WIN** iff median Δ < −20 ms **and** sign ≥ 6/7 **and** CI upper bound < 0;
   **PARITY/INCONCLUSIVE** if CI contains 0 or |median| ≤ 20; **LOSE** if median Δ > +20 and
   sign ≤ 1/7; else INCONCLUSIVE.
4. A second, pre-declared statistic answers the *lever* question rather than the *model* question:
   compare this cohort against soak v5's **1477.5 ms** oNPU median and **+54.7 ms** median pair delta.
   Declare the lever **VALIDATED** iff this cohort's oNPU median is lower than soak v5's by ≥ 4.0 ms
   **and** its median pair delta is lower by ≥ 4.0 ms. Declare **NOT VALIDATED** otherwise. Both
   thresholds are set now, before data, so the ABBA's −5.91 is not simply re-asserted.
5. Contamination rule: a pair is excluded **only** if its `owner=`/`load=` record shows a failed
   single-owner check, or a trial stalled > 2× the warmup median — listed with evidence; no exclusion
   may be invented after seeing Δ.

## What this cohort can and cannot establish

- It can **validate or refute the batched-pack lever** and **update the baseline** with pair-consistent
  data.
- It **cannot** claim an overall win: even if the full −5.91 transfers, the deficit is ~+44 ms, so the
  model-level rule will return LOSE. A model-level WIN here would mean the lever is far larger than its
  ABBA, which is not expected and would need the sign/CI gates to hold anyway.
- It does not re-test the f32w lever (already carried by soak v5).

## Reporting requirements

Raw per-pair TTFTs both engines, Δ/r, medians, sign+p, both CIs, temperature starts/ends, clocks, ids
gates, `owner=`/`load=`/`mem` per arm, tree pins (h5 sha256s incl. `rockchip_mla_cpu.{c,py}`,
`rockchip_mla_attention.py`, `rockchip_gelu_ffn.py`), and any excluded pair with its record.

## Non-goals

No optional stopping; no statistic switching; no pooling with v1–v5 (different configs); no claim
beyond what the two rules above accept.
