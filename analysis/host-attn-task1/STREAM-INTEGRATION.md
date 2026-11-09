# Integration state of this lever in /home/orangepi/tg-exp-stream

Verified 2026-11-10 00:50:

| fix | present in tg-exp-stream? | evidence |
|---|---|---|
| placement gate: `or decode_rotary` in the prepared-QKV predicate | YES | rockchip.py:905 |
| QKV bias realised once (kills `CPU:E_36_2_32_2`, 1.042 ms/token) | YES | rockchip.py:316-329, single occurrence |

All four files of this lever are byte-identical to the audited snapshots in `files/`
(sha256 in SHA256SUMS): rockchip_qkv.py b12d8a7c..., rockchip_int8.py 5c1d98f4...,
model.py 5edd1f30..., rockchip.py 9d1dfb7c... (stream's rockchip.py additionally
carries the host-fuse FFN diff, so only the prepared-QKV/bias parts match by content).

DO NOT re-apply `stream-bias-realize.patch` or `stream-gate-oneliner.patch`: both are
already applied. They are kept as the record of the two changes only.
