# Retime campaign — task A (16 stale scoreboard rows remain)

**Why.** 16 of 21 official model rows still carry Nov-4 values, measured before the
session-2/3/4 lever stack (submit merging, block-major IOMMU domains, fused attention/query,
head-blocked MLA, batched pack). Qwen2 and Qwen2.5 now have exact-128 standalone retimes. The cached
app-API retime still awaiting replacement is TinyLLAMA (125 tokens); do not project it to other models.

## The harness

Two paths were tried; only one works, and it is the same one that produced the recorded numbers:

| path | result |
|---|---|
| `extra.rockchip.benchmark_inference` standalone | **`RuntimeError: cycle detected in assign graph`** — retained as a documented negative |
| **the app API** (`python -m onpu` → import → load `ROCKCHIP` → `POST /api/benchmarks`) | **works**, and it *is* the recorded path: the app applies the real per-checkpoint recipe from `onpu/rockchip_options.py` (verified `qwen2-0.5b` → profile `qwen2-0.5b-context512`, **30 env vars**, tile 24576) |

`scripts/bench/retime_api_exact.py` is fail-closed: it disables prompt caching and the random trial
prefix, searches for a stable prompt whose rendered count is exactly 128, and requires every result
to report 128 prompt tokens and zero cached tokens.
For MiniCPM3 H5, pass `--require-h5-minicpm3`; before timing, this additionally requires the selected
backend path, ROCKCHIP placement at context 512, and the warmed native MLA census in all four JIT
captures, including 124 projection calls dispatched through the selected pool. It records the
runtime evidence, runner hash, and a candidate source snapshot hash covering its Git commit, tracked
diff, and non-ignored untracked files in the report. Unit fixtures cover this gate; they do not
replace an actual API status receipt or hardware qualification.

The standalone `scripts/bench/retime_model.sh` now checks that each token fixture has exactly 128
IDs before running, refuses to overwrite an existing report, and validates the final report against
the input IDs, every trial's prompt length, and the runner source hash. It also verifies the
per-trial `model._cached_tokens = []` reset and records empty KV history / zero reused prefix tokens
in the report. These harness changes do not qualify any old measurement or refresh a scoreboard row.

```bash
.venv/bin/python -m onpu --backend /home/orangepi/tg-decode-all --port 8097 &
python3 scripts/bench/retime_api_exact.py <gguf> analysis/retime-20261113/<key> --url http://127.0.0.1:8097
```

For the H5 MiniCPM3 candidate specifically, point the app at that worktree and require its runtime
gate:

```bash
.venv/bin/python -m onpu --backend /home/orangepi/tg-minicpm3-candidate --port 8098 &
python3 scripts/bench/retime_api_exact.py <gguf> analysis/retime-20261113/minicpm3-h5 \
  --url http://127.0.0.1:8098 --require-h5-minicpm3
```

This is a future run recipe, not evidence that the candidate has passed. Before any hardware use,
complete the manual clock preflight, confirm exclusive NPU ownership, and restore adequate disk/RAM
headroom; the current 12 GB free is insufficient for the planned cache and results.

⚠️ **Single owner.** The NPU is guarded by a `flock` on `/tmp/rk3588_npu_submit.lock`
(`ops_rockchip.py:520`), so two app instances cannot both load — the second fails with
`Rockchip NPU is owned by another worker`. Kill the previous app before starting the next.

## Results so far

| model | prompt | TTFT | decode | vs published RKLLM | vs recorded Nov-4 |
|---|---:|---:|---:|---|---|
| **TinyLLAMA 1.1B** | 125 | **191.1 ms** | **27.11 t/s** | **1.276× / 1.109×** | prefill **1.23× faster** |

Published baselines used: 243.93/24.43 (TinyLLAMA).
Recorded Nov-4 oNPU: 235.18/27.04 (TinyLLAMA).

Qwen2's exact-128 run measures **151.301 ms / 43.6088 tok/s** versus published **145.90 ms /
41.58 tok/s**: **0.964× prefill (LOSE) / 1.049× decode (WIN)**. Qwen2.5 measures **366.766 ms /
17.8547 tok/s** versus **378.31 ms / 16.69 tok/s**: **1.031× / 1.070× (WIN timing only)**. Their
earlier cached 112/123-token runs are not used. Neither exact run independently qualifies quality or
provides a same-window local RKLLM comparison; details and provenance are in
[`../retime-20261114/README.md`](../retime-20261114/README.md).

## Qualification status

The Qwen2 and Qwen2.5 standalone runs pass the exact-128, zero-cache and source-hash gates; each
records 8/8 trials at 128 prompt tokens with empty KV history and 0 reused prefix tokens. CPU4/6,
DDR and NPU clocks were stable at trial boundaries. Temperatures rose 51→63 °C and 53→71 °C,
respectively; neither has a paired local RKLLM arm. Their full reports and source manifests are in
`analysis/retime-20261114/`.

The saved TinyLLAMA app-API run remains **exploratory only**: it used 125 prompt tokens and reused
11–15 cached prefix tokens. The cached Qwen2 and Qwen2.5 API runs are superseded by the exact runs.

`scripts/bench/retime_api_exact.py` now has a fail-closed path: it disables prompt caching and the
random `Trial` prefix, searches for a stable prompt whose rendered count is exactly the target, and
requires every measured result to report that count and `cached_tokens=0`. It records the prompt and
GGUF hashes plus actual completion counts. If no candidate qualifies, it writes an explicitly
invalid diagnostic and does not write `summary.txt` or `api_report.json`. This logic has CPU-only
tests. The standalone report qualifier also has CPU-only tests. The Qwen2 run is the first
exact-protocol hardware results after these changes refresh two scoreboard rows; 16 official model
rows remain stale.

## Blockers found (worth recording)

| model | blocker |
|---|---|
| MiniCPM4 0.5B | frozen `tg-decode-all` still lacks three wrapper signatures; `/home/orangepi/tg-retime-pack-fix` contains the fix and regression test |
| Gemma2 2B | same frozen-copy gap; the isolated retime candidate contains the GELU/erf wrapper signatures |

The pack-signature regression test passed in the H5 CPU candidate. No MiniCPM4 or Gemma2 hardware
retime has run yet. Fifteen of the 16 stale rows have no newer retime; TinyLLAMA's cached
nearest-length app-API result is not a replacement.

## Remaining: 16 models without a qualifying exact retime
