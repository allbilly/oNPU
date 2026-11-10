# Final verified benchmark state (2026-11-10, session 4 / round 8)

All three tracked models measured on the synced official tree
`/home/orangepi/tg-decode-all` (full validated stack, PROVENANCE refreshed).

| model | prefill | decode | vs local RKLLM |
|---|---|---|---|
| LFM2.5-VL 450M | **70.08-70.19 ms** | **68.30-68.32 tok/s** | wins both (RKLLM 103.70 ms / 54.58 tok/s) |
| ChatGLM3-6B | 1261.5 ms | **5.1314 tok/s** | prefill 1.09x; decode +1.96% (soak-session4-verify; recorded soak-v18 +1.15%) |
| MiniCPM3-4B | ~1850 ms | **6.0195-6.0606 tok/s** | decode +3.89% (soak-hb-v1) / +5.17% (re-verify); prefill ~-19..-21% (open) |

LFM just re-measured on the synced tree (3 measured trials, 70.08/70.10/70.19 ms
prefill, 68.30/68.31/68.32 tok/s decode) - no regression from the tree sync.
ChatGLM re-verified on the synced tree (+1.96%, ids bit-exact, gate PASS).
MiniCPM3 decode re-verified (+5.17%, ids bit-exact, gate PASS).

The only remaining deficit is **MiniCPM3-4B prefill**: host-bound (~1850 ms TTFT;
NPU 462 + CPU MLA qk 287 + pv 288 + projection 255 + softmax 120 + other host
~430 + copies 51). The projection kernel is already at ~90% of the 4-core FP32
peak; the NPU raw tiling was empirically shown to be at a local optimum (128-row
K-split is slower). The remaining ~-350 ms would need the padded-score-layout
structural change (~-100 ms) plus a set of 20-60 ms host fusions, or SDK
M128/A16/C4 NPU tiling (multi-week).
