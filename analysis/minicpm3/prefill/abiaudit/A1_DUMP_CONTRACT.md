# A1 dump-parsing contract (block-dump harness -> gate A1) — exact field/tag names

Owner of the harness: minicpm-prefill (task-27). Proposed by stream-diag for verifier
`FIX_GATE_v2_1_AMENDMENT.md` A1 parsing; npu-fuse to bless. No tree change implied; this is the
on-disk/JSON schema of `attn-npu/debug-dump/run_attn_dump_arm.py` +
`compare_attn_dump.py` as currently staged.

## 1. Dump directory layout

`run_attn_dump_arm.py ... --out <DIR> --blocks 0,1,61` writes, per block N:

```
block{N}_meta.json
block{N}_<tag>.npy          # float32, C-order, numpy .npy
```

`block{N}_meta.json` fields (exact):
`block` (int), `start` (int; dump arm supports start==0 only), `rows` (int),
`flags` {"ONPU_ATTN_FP16_NPU": str|None, "JIT": "0"},
`stages` {tag: {"shape": [..], "dtype": "float32", "call": int}},
`tree_sha256` {path: sha256} over model.py, rockchip_mla_npu_attn.py,
rockchip_mla_attention.py, rockchip_mla_npu_pack.py.

`<tag>` set (exact strings):
- hook inputs: `q_nope`, `q_rope`, `c_kv`, `k_rope`, `ctx_npu` (`ctx_npu` = hook output
  reshaped to `(rows, 40*64)` token-major),
- hook stages (in call order): `k_nope`, `v_exp`, `scores`, `ctx` (head-major `(40,rows,*)`),
- packed operands: `qa`, `exp_lhs`, `ka`, `va`, `prob`,
- exact FP32 references from the same operands: `ref_k_nope`, `ref_v_exp`, `ref_scores`,
  `ref_prob`, `ref_ctx_heads` (head-major), `ref_ctx` (token-major), `cache`.

## 2. Comparator JSON (`compare_attn_dump.py --dir <DIR> --json-out <DIR>/compare.json`)

Top level:
```
{ "dir": str, "blocks": [BLOCK...], "verdict": "HEALTHY"|"OUTLIER",
  "cross_block": {"blocks": [XB...], "rationale": [str...]} }
```

`BLOCK` keys:
```
block:int, verdict:"HEALTHY"|"OUTLIER", flags:[str], decisive:bool,
stages:{ STAGE: METRICS, ... },
k_nope_per_head?: [[head:int, rms_ratio:float, max_abs:float], ...],   # 40 entries
v_exp_per_head?:  [[head:int, rms_ratio:float, max_abs:float], ...],
ctx_per_head?:    [[head:int, rms_ratio:float, max_abs:float], ...],
ctx_per_row?:     [[row:int,  rms_ratio:float, max_abs:float], ...]
```
`METRICS` keys (exact order/name): `max_abs`, `max_rel`, `rms`, `rms_ratio`, `rms_rel`,
`ref_rms`. **`rms_ratio` is the "rel-rms" = rms / reference-rms; use this one.**

`STAGE` keys (exact):
```
k_nope_vs_ref_k_nope
v_exp_vs_ref_v_exp
scores_vs_ref_scores
prob_vs_ref_prob
ctx_vs_ref_ctx_heads
ctx_npu_vs_ref_ctx
prob_vs_exact_softmax_of_npu_scores
```
(`scores_vs_ref_scores` is the raw-QK comparison; the NPU scores are compared against the
absorbed-FP32 reference scores, scale applied later in softmax.)

`XB` keys (cross-block summary, one row per block):
```
block:int, verdict:str, ctx_rms_ratio:float|null, ctx_max_abs:float|null,
ctx_ref_rms:float|null, k_nope_max_abs:float|null, v_exp_max_abs:float|null,
scores_max_abs:float|null, prob_vs_softmax_max_abs:float|null, flags:[str]
```
Plus `cross_block.rationale[]` strings, whose expected healthy clause is
"all sampled blocks are fp16-class (ctx rms/ref_rms <= 3e-03)" (or the >5e-2
"wiring/stage bug" clause, or the between-classes clause).

`flags` strings currently carry the diagnosis; exact prefixes:
`CONTEXT: ...`, `PER-HEAD outlier: ...`, `PER-ROW outlier: ...`,
`SOFTMAX/MASK: ...`, `ORIENTATION/LAYOUT: ...`, `missing <tag>/<ref>`,
`<tag>: shape ... vs ...`.

## 3. Mapping to gate A1 (verifier amendment)

For each sampled block (0, 1, 61):
- per-block **attention rel-rms** = `blocks[i].cross_block`-style value
  `blocks[i].stages["ctx_npu_vs_ref_ctx"].rms_ratio` (identical to
  `cross_block.blocks[i].ctx_rms_ratio`); A1 band: 2e-4..3e-3, hard fail >=1e-2.
- per-block hard outlier = `blocks[i].stages["ctx_npu_vs_ref_ctx"].max_abs >= 1.0`
  (comparator's O1_ABS) or any `CONTEXT`/`PER-HEAD`/`PER-ROW` flag → OUTLIER.
- per-stage rel-rms = `blocks[i].stages[STAGE].rms_ratio` for
  `k_nope_vs_ref_k_nope`, `v_exp_vs_ref_v_exp`, `scores_vs_ref_scores`,
  `ctx_npu_vs_ref_ctx`; softmax exactness = `blocks[i].stages["prob_vs_exact_softmax_of_npu_scores"].max_abs`
  (expect <=2e-2; healthy is 0/bit-class up to fp16 packing).
- per-head/per-row rel-rms = element **[1]** of each `ctx_per_head` / `ctx_per_row` triple
  (positional today: `[index, rms_ratio, max_abs]`). A1 "no per-head/row O(1) outlier" =
  `max(rms_ratio) < 1e-2` and no 10x-of-median outlier (already flagged by the comparator).
  *Recommendation:* minicpm-prefill emit dicts `{"head":h,"rms_ratio":v,"max_abs":m}` (same for
  rows) so A1 parsing is not positional; verifier/npu-fuse can bless either.
- block verdict = `blocks[i].verdict == "HEALTHY"`; overall = `report["verdict"] == "HEALTHY"`.
  A1 pass = overall HEALTHY on all sampled blocks AND rationale contains the fp16-class clause
  AND no flags.

## 3b. Blessed consumer contract (verifier `a1_check.py`, commit a243bbd) + npu-fuse additions

Consumer: `verify/a1_check.py` sha256 `2456dc3c…` — required blocks **0,1,61**; PASS(0) / FAIL(1) /
INCOMPLETE-missing-required-blocks(2), per-block JSON table; accepts per-head/row dicts
`{"head":h,"rms_ratio":v,"max_abs":m}` (same for rows) and legacy positional triples.

Verifier rules implemented (must match the JSON):
- per-block rel-rms = `blocks[i].stages["ctx_npu_vs_ref_ctx"].rms_ratio`, contractually equal to
  `cross_block.blocks[i].ctx_rms_ratio`; required blocks band **2e-4..3e-3**, every reported block
  `<= 1e-2`;
- `ctx_npu_vs_ref_ctx.max_abs >= 1.0` => hard outlier;
- no flags with prefixes `CONTEXT:`, `PER-HEAD outlier:`, `PER-ROW outlier:`, `SOFTMAX/MASK:`,
  `ORIENTATION/LAYOUT:`, `missing <tag>/<ref>`, `<tag>: shape ...`;
- `cross_block.verdict == "HEALTHY"` and rationale contains the fp16-class clause;
- per-head/row `max(rms_ratio) < 1e-2` and no 10x-median outlier;
- `blocks[i].stages["prob_vs_exact_softmax_of_npu_scores"].max_abs <= 1e-3`.

npu-fuse-requested additions (blessed for the consumer; adopt in the first successful dump if cheap):
1. define `cross_block.blocks[].ctx_rms_ratio := rms(ctx_npu - ref_ctx) / rms(ref_ctx)` and add a
   plain `ctx_rms` alongside `ctx_ref_rms` so both forms are recomputable (the metric dict's
   `rms`/`ref_rms` already give it per stage; the cross-block row needs the explicit pair);
2. `block{N}_meta.json` also carries `start`, `rows`, `pool_address` used for the prob pack
   (0 = serial, non-zero = parked-pool dispatch active — H3 correlation), plus the
   capture/runner hash (`capture_script_sha256` / `runner_sha256`);
3. `prob_vs_exact_softmax_of_npu_scores` emits both `max_abs` and `rms_ratio`, plus
   `prob_vs_softmax_max_abs_by_row` = top-5 `(row, max_abs)` [distinguishes a mask/tail bug
   (early rows O(1)) from uniform fp16 rounding].

## 4. Harness state / command

The earlier dump-arm failure (`usage of device CPU disallowed`) was `.numpy()` inside a
tinygrad `@function`; the staged runner already has the diagnosis fix (`_flush_dumps` wraps the
post-forward reads in `Context(ALLOW_DEVICE_USAGE=1)`), so a rerun should produce dumps. The
comparator is pure numpy (no tinygrad import) and can be run as soon as the `.npy` files land:

```
python run_attn_dump_arm.py --tree <tree> --checkpoint <gguf> --input <tokens> \
  --out /tmp/minicpm3-attn-dump --blocks 0,1,61 --report /tmp/.../report.json   # hardware arm
python compare_attn_dump.py --dir /tmp/minicpm3-attn-dump --json-out /tmp/minicpm3-attn-dump/compare.json
```

stream-diag can run the comparator and produce the A1 table as soon as the dump directory
exists (numpy-only; no hardware, no tinygrad).
