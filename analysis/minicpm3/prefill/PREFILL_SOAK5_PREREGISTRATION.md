# Pre-registration — MiniCPM3 prefill paired soak v5 (written BEFORE any data)

Written 2026-11-11 16:47 (+08), committed in the same commit as this file, with no arm of this
cohort yet run. Supersedes soak v4's cohort (which returned a decisive LOSE on the 7-lever config).

## The one question this cohort must answer, and why it is worth a window

Soak v4 measured the **7-lever** config at **1500.7 ms**. Since then two things changed:
1. `ONPU_MLA_PROJ_F32W` was implemented and measured **−36.8 ms** by a 2-vs-2 ABBA on four arms
   (OFF 1521.1/1549.3, ON 1488.0/1508.8) — but that was **not a soak**, and the FFN fold taught us
   that an in-window delta of that size does not always survive a paired soak (its −43.7 became −6).
2. `ONPU_MLA_ATTN_DIRECT_VALUE` was added and **measured to deliver 0 ms** (label unchanged
   28.31→29.11 ms); it changes nothing and is carried only for completeness.

So the baseline is either **1463.9** (soak v4 + the f32w ABBA, cross-window extrapolation) or
**1498.4** (the in-window measurement). **This cohort settles which.** That matters because the
forecast's win threshold depends on it: on 1463.9, attention at 70 % suffices for a rule-clearing
win; on 1498.4 it needs 80 %.

## Candidate (one variable vs soak v4)

Tree `/home/orangepi/tg-exp-h5`. Env = soak v4's env + **`ONPU_MLA_PROJ_F32W=1`**
(and `ONPU_MLA_PROJ_BLOCKED=1 ONPU_MLA_PROJ_KPAIR=1`, which the A/B itself used, so they are part
of the same single change from the soak-v4 tree). Explicitly **NOT** enabled:
`ONPU_MLA_ATTN_DIRECT_VALUE` (measured 0 ms), `ONPU_ATTN_FP16_NPU` (CUT), any numerics change.

```
ONPU_INT8_ROW_FOLD=1 ONPU_MLA_VALUE_ROWMAJOR=1 ONPU_MLA_ATTN_ROWS=2
ONPU_PREFILL_QUANT_SHARE=1 ONPU_PREFILL_RESIDUAL_FUSE=1
ONPU_MLA_PROJ_BLOCKED=1 ONPU_MLA_PROJ_KPAIR=1 ONPU_MLA_PROJ_F32W=1
```
plus the shipped prefill env used by soaks v2–v4 (`probe_prefill_arm.sh`'s `WIN_ENV`).

## Design (fixed)

- **n = 7 ABBA pairs** (odd, balanced order 4 ABBA / 3 BAAB), 2 discarded warm arms before pair 1.
- Per-arm artifact preload, 55 °C target, start gate 54–56 °C with ≤ 2 °C pair gap, clock gate
  (CPU6 2256000, NPU min 1e9), oNPU ids gate (64/64 vs `recorded_reference.json`).
- **Single-owner gate, logged per arm**: `pgrep -af 'pytest|clang|cc1|sqlite3'` must be empty and
  1-min load ≤ 2.0; the record is appended to `pairs.log` as `owner=<nprocs> load=<l1>`. The two
  contaminations in earlier cohorts (a CPU subagent's compile in v3, a 13 GB cache scan in the
  decoder session) are the reason this gate exists. If it fails, wait up to 10 min then abort.
- **Memory note**: f32w costs +310 MiB RSS (packed weights 162.5 → 487.6 MB, peak RSS 9.30 → 9.72 GB).
  The soak holds ~14 GB, so `mem_before/mem_after` is logged to detect eviction pressure.

## Statistics (fixed in advance)

Per accepted pair: `Δ_i = onpu_ttft − rkllm_ttft`, `r_i = onpu/rkllm`.
1. Primary: median Δ + paired bootstrap 95 % CI (**B = 20000, seed 20261111**).
2. Sign test: count of Δ_i < 0, two-sided exact binomial p.
3. **Decision rule** (identical to v3/v4 so cohorts stay comparable):
   **WIN** iff median Δ < −20 ms **and** sign ≥ 6/7 **and** CI upper bound < 0;
   **PARITY/INCONCLUSIVE** if CI contains 0 or |median| ≤ 20;
   **LOSE** if median Δ > +20 ms and sign ≤ 1/7; else INCONCLUSIVE.
4. Clock bucketing reported, not gating.
5. Contamination rule: a pair is excluded **only** if its `owner=`/`load=` record shows a failed
   single-owner check, or a trial stalled > 2× the warmup median. Exclusions listed with evidence;
   no exclusion may be invented after seeing Δ.

## What this cohort can and cannot establish

- It **updates the baseline** with pair-consistent data covering the f32w lever.
- It **cannot** claim a win: at 1463.9 the deficit is still +53.1 ms, so the pre-registered rule
  will return PARITY/LOSE unless the tree surprises us. A WIN here would mean the f32w delta is
  larger in a soak than in the ABBA, which is unlikely and would need the sign/CI gates to hold
  anyway.
- Whatever it returns, the next lever is the same: projection to 85 % or attention restructuring.

## Reporting requirements

Raw per-pair TTFTs both engines, Δ/r, medians, sign+p, both CIs, temperature starts/ends, clocks,
ids gates, `owner=`/`load=` per arm, `mem_before/after`, tree pins (h5 sha256s incl.
`rockchip_mla_cpu.{c,py}`, `rockchip_mla_attention.py`), and any excluded pair with its record.
Nothing dropped silently.

## Non-goals

No optional stopping; no statistic switching; no pooling with soaks v1–v4 (different configs);
no claim beyond what the rule above accepts.
