# Device-math certification from the successful v4 dump (`/tmp/minicpm3-attn-dump-v4`)

Independent post-processing (numpy only, no hardware) of the 27 stage `.npy` files the Lead's v4
arm produced for blocks 0/1/61. The v4 arm skipped the raw hook inputs (symbolic `toks` views) and
therefore the CPU reference; v5 captures padded operands + derives `ctx_npu` so the full A1 table
materialises — but the device math below is already certified from the existing dump.

Command:
```
python3 compare_attn_dump.py --dir /tmp/minicpm3-attn-dump-v4 --json-out artifacts/compare_v4_dump.json
```

| check | block 0 | block 1 | block 61 | verdict |
|---|---:|---:|---:|---|
| QK plan/layout: `scores` vs `qa @ deblock(ka)^T` (rms/ref_rms) | 4.79e-08 | 4.41e-08 | 4.42e-08 | device QK plan + pack layout correct |
| softmax pack: `prob` vs f32 exact softmax(`scores`) max_abs | 2.44e-04 | 2.44e-04 | 2.44e-04 | fp16-rounding class |
| softmax pack arithmetic: `prob` vs fp16(exact) | 0 | 0 | 0 | bit-identical to shipped order |
| PV plan/layout: `ctx` vs `prob @ deblock(va)^T` (rms/ref_rms) | 2.38e-08 | 3.76e-08 | 3.84e-08 | device PV plan + pack layout correct |
| all stages finite | yes | yes | yes | 0 NaN/Inf |

Stage table also shows `ctx_max_abs`/ref-based columns as n/a for this dump (inputs/reference were
skipped: `missing_stages` in `block*_meta.json`). Cross-block: no O(1) deviation; verdict HEALTHY
for all three blocks.

Interpretation: the individual FP16 device stages (expansions/pack, QK, exact-order softmax → fp16,
PV) are correct to fp16/fp32 class at blocks 0, 1 and 61. The remaining defect candidates are then
(i) the *inputs* reaching the hook in the real model (fused-query split / capacity padding /
rank-order) — what v5 dumps (padded operands + `ref_k_nope/ref_v_exp/ref_scores/ref_prob/ref_ctx`)
will localise, or (ii) cross-block/mixed-plan compounding below per-stage granularity.
