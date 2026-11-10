# Official benchmark tree synced with the full validated stack (2026-11-10, round 6)

`/home/orangepi/tg-decode-all` now carries the complete validated source state —
it was previously only the session-2 ChatGLM stack. Seven files were synced from
the measured stack tree `/home/orangepi/tg-exp-stream`:

- `rockchip.py` (3797ed8e -> 9a99f3f6: host-fuse MiniCPM3 install gating + hook
  wiring, keeps block-order),
- `rockchip_cpu.py` (9236dee3 -> d0952f64: CPU_RMS_ALL_WIDTHS routing),
- `rockchip_int8.py` (5c1d98f4 -> 1eb8aa76: FFN down 2-part merge, group pool),
- `rockchip_norm_quant.py` (7f5f34b4 -> dc1b4636: exact norm+quantize at any width),
- `rockchip_gelu_ffn.py` (84ad3268 -> 1711b2c6: narrow-route group pool),
- `rockchip_mla_cpu.c/.py` (L1 8r x 8c blocked projection tiling).

The MLA attention/softmax files were already synced earlier. PROVENANCE.txt was
regenerated (13 files). The previous file state is backed up in
`patches/tg-decode-all-20261110-session4/`.

## No ChatGLM regression on the synced tree (paired soak, all hard gates)

| pair | oNPU tok/s | RKLLM tok/s | ratio | dT |
|---|---:|---:|---:|---:|
| 1 | 5.1336 | 5.0405 | 1.0185 | 2 C |
| 2 | 5.1292 | 5.0250 | 1.0207 | 0 C |
| **median** | **5.1314** | **5.0328** | **1.0196 (+1.96%)** | — |

sd 0.0016, all 4 measured trials at 1 GHz, 114 submits/token, 64 ids bit-exact on
every trial, gate checker PASS. Recorded soak-v18 read 5.1212 (+1.15%); the synced
tree reads 5.1314, i.e. no regression (RKLLM read low this run, so the ratio is
flattered; the oNPU absolute number is the regression signal and it improved).
