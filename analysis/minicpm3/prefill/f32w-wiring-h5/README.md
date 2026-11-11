# f32w wiring in tg-exp-h5 (FP32-prepacked MLA projection table, default-OFF)

Files: `files/rockchip_mla_cpu.c`, `files/rockchip_mla_cpu.py`, `files/test_cpu_mla_projections.py`
(install into `tg-exp-h5/tinygrad/llm/kernels/` and `tg-exp-h5/test/models/`).

Flag: `ONPU_MLA_PROJ_F32W` (default 0). Selector `tiling=3` = k-pair tile over an FP32 table.
`CPUMLAProjections.prepare()` realises ONE `.float().contiguous()` copy per packed table when
the flag is set at prepare time; `_run` picks the fp32 table and `tiling=3`, and emits
`const float *weight` in the wrapper. Flag off ⇒ fp16 table, `tiling=2`, `const __fp16 *weight`
(byte-identical source to h4).

Safety: selector 3 is only chosen when `columns%8==0 and depth%2==0`; partial row tiles
(`rows%8!=0`, including `rows==1`) are handled inside `project_part_f32w8`, which defers to the
guarded `project_part_f32w` over the SAME fp32 table. The decode-only FP16 kernel
(`ONPU_MLA_CPU_FP16`, capacity 1) indexes the table as `__fp16`, so the fp32 table is never
selected for it. `mla_project` takes `const void *weight` so neither mode warns.

Measured (real tree kernel, 4 workers pinned to CPU4-7, interleaved A/B, min-of, 4 sessions):
| shape | kpair fp16 | f32w8 | delta |
|---|---:|---:|---:|
| query 40×128×256×d64 | 1.896–1.919 | 1.448–1.497 | **−21.3…−23.9 %** |
| value 40×128×64×d256 | 1.867–1.882 | 1.457–1.562 | **−17.5…−22.2 %** |
| guarded f32w (no hoist) | | | −15.7…−17.4 % |

The guarded f32w body is strictly worse than f32w8 — the 7 `if(count>N)` guards matter.

Memory: +5,242,880 B/block × 62 blocks = **+325,058,560 B = +310 MiB**
(hardware arm `packed_weight_bytes` 162,529,280 → 487,587,840 confirms exactly this).
The proj-f32w README's "+2.6 MB" is WRONG — it counted only one shape's fp16 size.
