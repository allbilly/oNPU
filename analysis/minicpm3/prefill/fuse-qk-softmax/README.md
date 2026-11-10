# qk + exact softmax fusion for prefill (ONPU_MLA_QK_SOFTMAX=1) — WIN

The prefill qk kernel wrote a padded FP32 score buffer (40x128x639 = 13 MB, only
2.6 MB used) and the fused-softmax kernel read/rewrote it. The fusion keeps each
row's scores in a small local buffer inside the qk kernel and runs the exact
softmax there, so the padded score buffer is never materialised.

Bit-exactness: verified against the two-kernel path at rows 128/64/3 (uint32
equality) and by the hardware probe ids (59320,0 identical); decode untouched.

Measured (prefill probe, full lever stack, clocks 1 GHz):
| metric | two-kernel | fused | delta |
|---|---:|---:|---:|
| qk + softmax labels | 286.9 + 118.8 = 405.7 ms | 346.5 ms | -59.2 |
| TTFT | 1850.5 / 1853.1 ms | **1799.5 / 1799.3 ms** | -2.8% |
| decode tok/s | 5.98 / 6.03 | 5.98 / 6.03 | unchanged |

Artifacts: `profile-qksm-1/` (report/log/profile).
