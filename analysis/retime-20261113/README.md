# Retime campaign — round 1 (2026-11-13)

**Why.** 17 of 21 scoreboard rows are `STALE-Nov4`: dated before the current lever stack (submit
merging, block-major IOMMU domains, fused attention/query, head-blocked MLA, batched pack). The
3 rows already refreshed moved **+30 % to +170 %** prefill, so the stale rows are likely
*understating* oNPU rather than overstating it.

## The hard part was the harness, not the measurement

Two paths were tried:

| path | result |
|---|---|
| `extra.rockchip.benchmark_inference` standalone with the leaf env | **`RuntimeError: cycle detected in assign graph`** — broken for this model, and it is *not* the path the Nov-4 numbers came from |
| **the app API** (`python -m onpu` → import → load `ROCKCHIP` → `POST /api/benchmarks`) | **works**, and it *is* the path that produced the recorded Nov-4 table, because the app applies the real per-checkpoint recipe from `onpu/rockchip_options.py`. Verified: `qwen2-0.5b` resolves to profile `qwen2-0.5b-context512`, **30 env vars**, `tile_columns 24576` |

So the harness is **`scripts/bench/retime_api_exact.py`**: import the GGUF, load with the ROCKCHIP
profile, **calibrate the prompt until `prompt_tokens` reaches the published 128**, then run 3
repeats at 64 new tokens and report medians.

## Round 1 result — Qwen2 0.5B

| | TTFT | decode |
|---|---:|---:|
| published RKLLM | 145.90 ms | 41.58 tok/s |
| **recorded oNPU (Nov-4)** | 141.62 ms | 48.78 tok/s |
| **retimed now** (112 prompt tokens / 59 completion) | **94.6 ms** | **48.86 tok/s** |
| **ratio vs published** | **1.54×** | **1.18×** |

⇒ the Nov-4 row **understated prefill by ~1.5×** (141.6 → 94.6 ms) while **decode is flat**
(48.78 → 48.86). That is exactly the expected signature: the session-2/3/4 levers are
prefill/host-side.

Honest caveats, recorded rather than glossed:
- prompt is **112 tokens**, not the 128 target — calibration granularity is whole sentence
  repetitions and the app appends a `Trial <hex>:` prefix. Number *and* target are in `summary.txt`.
- the app path keeps a **prefix cache** (`cached_tokens: 15`). The recorded cohorts used the same
  path, so this is protocol-consistent — but it is not an uncached prefill and must not be
  described as one.
- `device=CPU+ROCKCHIP`, `prep ≈ 97 s`, no 800 MHz drop in the trials.

## Status of the other rows

| row | state |
|---|---|
| Qwen2 0.5B | ✅ retimed (above) |
| the other **16** STALE-Nov4 rows | ⬜ queued — ≈2 min load + 2–4 min bench each, single-owner |
| ChatGLM3, LFM, MiniCPM3 ×2 | already MEASURED, not retimed |

Both harness scripts are kept: `retime_api_exact.py` (the working path) and
`retime_with_profile.py` / `retime_model.sh` (the standalone path, retained as the documented
negative — it crashes, which is worth knowing before anyone tries it again).
