# Retime campaign — task A (17 stale scoreboard rows)

**Why.** 17 of 21 scoreboard rows are `STALE-Nov4`, i.e. measured before the session-2/3/4 lever
stack (submit merging, block-major IOMMU domains, fused attention/query, head-blocked MLA,
batched pack). Every row refreshed so far moved **+25 % to +54 %** prefill, so the stale rows are
*understating* oNPU.

## The harness

Two paths were tried; only one works, and it is the same one that produced the recorded numbers:

| path | result |
|---|---|
| `extra.rockchip.benchmark_inference` standalone | **`RuntimeError: cycle detected in assign graph`** — retained as a documented negative |
| **the app API** (`python -m onpu` → import → load `ROCKCHIP` → `POST /api/benchmarks`) | **works**, and it *is* the recorded path: the app applies the real per-checkpoint recipe from `onpu/rockchip_options.py` (verified `qwen2-0.5b` → profile `qwen2-0.5b-context512`, **30 env vars**, tile 24576) |

`scripts/bench/retime_api_exact.py` imports the GGUF, loads with the ROCKCHIP profile, **calibrates
the prompt until `prompt_tokens` is at the published 128**, then runs 3 repeats × 64 new tokens.

```bash
.venv/bin/python -m onpu --backend /home/orangepi/tg-decode-all --port 8097 &
python3 scripts/bench/retime_api_exact.py <gguf> analysis/retime-20261113/<key> --url http://127.0.0.1:8097
```

⚠️ **Single owner.** The NPU is guarded by a `flock` on `/tmp/rk3588_npu_submit.lock`
(`ops_rockchip.py:520`), so two app instances cannot both load — the second fails with
`Rockchip NPU is owned by another worker`. Kill the previous app before starting the next.

## Results so far

| model | prompt | TTFT | decode | vs published RKLLM | vs recorded Nov-4 |
|---|---:|---:|---:|---|---|
| **Qwen2 0.5B** | 112 | **94.6 ms** | **48.86 t/s** | **1.542× / 1.175×** | prefill **1.49× faster** |
| **Qwen2.5 1.5B** | 123 | **283.5 ms** | **17.83 t/s** | **1.334× / 1.068×** | prefill **1.26× faster** |
| **TinyLLAMA 1.1B** | 125 | **191.1 ms** | **27.11 t/s** | **1.276× / 1.109×** | prefill **1.23× faster** |

Published baselines used: 145.90 ms/41.58 (Qwen2), 378.31/16.69 (Qwen2.5), 243.93/24.43 (TinyLLAMA).
Recorded Nov-4 oNPU: 141.62/48.78, 355.97/17.42, 235.18/27.04.

**Signature is consistent:** prefill improves 23–49 % while decode is flat, which is what the
session-2/3/4 levers should do (they are host/prefill-side).

## Honest caveats

- prompt is **112 / 123 / 125 tokens**, not exactly 128 — calibration granularity is whole-sentence
  repetitions plus the app's `Trial <hex>:` prefix. Both the achieved number and the target are
  written to each `summary.txt`.
- the app path keeps a **prefix cache** (`cached_tokens ≈ 15`). The recorded cohorts used the same
  path, so this is protocol-consistent, but these are **not uncached-prefill** numbers and must not
  be described as such.
- `device=CPU+ROCKCHIP`; prep 91–121 s per model; no 800 MHz drop observed in the measured trials.

## Blockers found (worth recording)

| model | blocker |
|---|---|
| MiniCPM4 0.5B | `pack_legacy_swiglu_projection() got an unexpected keyword argument 'grouped'` — `rockchip_gelu_ffn.py:761` passes `grouped=`/`decode_pool=` to all four pack functions, but in `tg-decode-all` only `pack_swiglu_projection` accepts them. **`tg-exp-h5` has them on all four** — the fix exists but is not in the benchmark tree |
| Gemma2 2B | loads fail the same way on `tg-decode-all` (gelu path); on `tg-exp-h5` the load is blocked by the NPU flock, not by the model |

⇒ the remaining rows need either a tree that carries the `grouped=`/`decode_pool=` signature fix
(`tg-exp-h5`) or that fix merged into `tg-decode-all`. That is a one-line-per-function merge, and it
should be done deliberately rather than by retrying the benchmark.

## Remaining: 14 rows, blocked on that merge
