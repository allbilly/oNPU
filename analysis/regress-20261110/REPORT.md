# Regression remeasurement — 2026-11-10

Purpose: after the ChatGLM3-6B decode win and the MiniCPM3-4B parity work, re-run
the current claims in `benchmark.md` and prove that no tracked model regressed.
Protocol: paired cold-start (`run_soak_coldstart.py`, 55 °C start, 0 °C pair gaps,
ids bit-exact, gate checker) for the two target models; the recorded production
recipe (cooled) for LFM; functional smoke for four non-target architectures.

## Current claims re-measured

| model | metric | recorded | remeasured (this run) | verdict |
|---|---|---|---|---|
| ChatGLM3-6B | oNPU decode tok/s | 5.1212 (soak-v18, n=3x5) | **5.1207 / 5.1206** (n=2x2) | no regression (0.0%) |
| ChatGLM3-6B | RKLLM decode tok/s | 5.0630 | 5.0250 / 5.0565 | −0.1…−0.8% (within RKLLM drift) |
| ChatGLM3-6B | paired ratio | 1.0115 (+1.15%) | **1.0159 (+1.59%)** (pairs 1.0190/1.0127) | win holds |
| MiniCPM3-4B | oNPU decode tok/s | 5.7024 (soak-minicpm3-v1, n=3x5) | **5.8484 / 5.8383** (n=2x2) | no regression (2-trial protocol has less clock-drop) |
| MiniCPM3-4B | RKLLM decode tok/s | 5.7880 | 5.8675 / 5.7135 | within drift |
| MiniCPM3-4B | paired ratio | 0.9979 (−0.21%) | **1.0093 (+0.93%)** (pairs 0.9967/1.0218, sd 0.0177) | parity holds / within noise |
| LFM2.5-VL 450M | decode tok/s | 67.59 | **68.26** (67.99/68.26/68.27) | +1.0%, no regression |
| LFM2.5-VL 450M | prefill TTFT ms | 70.13 | **70.5** (70.5/70.6/70.4) | +0.5%, no regression |

Notes: the 2-pair x 2-trial refresh is a regression check, not a replacement for
the n=3x5 soaks (both soaks were re-verified PASS earlier). LFM's first run
without a cooldown read 66.93 tok/s / 74.8 ms at CPU 2.208 GHz; the cooled rerun
at pinned 2.256 GHz read 68.26 / 70.5, which is why the protocol cools first.

## Fix applied: the recorded LFM production recipe was broken on the main tree

`run_onpu_lfm_prod.sh` runs the benchmark with `PYTHONPATH=/home/orangepi/tinygrad`
(the main tree). That tree is internally inconsistent: its
`extra/rockchip/benchmark_inference.py` passes `decode_tile_columns=` to
`configure()`, but its committed `tinygrad/llm/kernels/rockchip.py` has no such
parameter, so every run dies with
`TypeError: configure() got an unexpected keyword argument 'decode_tile_columns'`.
This is tree drift, not a session code change: the newer `rockchip.py` lives in
the measured stack tree (`tg-exp-stream`) and in the benchmark tree
(`tg-decode-all`), and the main tree has not been ported yet.

Immediate fix (applied): the same production recipe run against the consistent
benchmark tree `tg-decode-all` reproduces the recorded numbers (68.26 tok/s,
70.5 ms). Copy: `scripts/run_lfm_prod_benchmark_tree.sh`.
Root fix: merge the prepared main-tree branch `codex/decode-parity-20261110`
(worktree `/home/orangepi/tg-commit`, 11 commits) so the main tree carries the
newer `rockchip.py`; until then any recipe that points `PYTHONPATH` at
`/home/orangepi/tinygrad` and uses `--decode-tile-columns` (or the default
None path that still passes the kwarg) will fail.

## Static audit — the other tracked models (docs/benchmark-model-status.json, 24 entries)

All 24 entries have evidence files. Session-3 changed only: runner scripts,
docs/analysis, and the benchmark tree's `rockchip.py` (block-order patch). Every
session lever is default-OFF (`ContextVar(...,0)` / `getenv(...,0)`), the oNPU
app (`onpu/`) was not touched this session, and only the target-model runner
scripts set the new flags. No code path that any other model's recorded run uses
has changed, so no regression path exists. Full table: `STATIC_AUDIT.md`.

Functional smoke on the current benchmark tree (`tg-decode-all`,
`benchmark_inference`, 8 tokens, minimal flags) — all exit 0 with tokens:

| model | decode tok/s (smoke, not comparable to recorded API numbers) |
|---|---:|
| Gemma2-2B | 2.475 |
| InternLM2-1.8B | 3.711 |
| MiniCPM4-0.5B | 6.136 |
| RWKV7-1.5B | 2.454 |

The remaining 17 entries (Qwen2/2.5/3/3.5/3-VL, Gemma3n/4, Phi3, TeleChat2,
Spark X2.5/X2.6, DeepSeekOCR, TinyLlama, DFlash2) are non-target models whose
recorded numbers come from the oNPU API harness; their execution path is
untouched and they are covered by the static audit. They were not re-timed here
(21 API cohorts = several hours of single-owner hardware), and no change could
regress them.

## Artifacts

- `chatglm.log`, `chatglm-soak/soak.json` — paired restoration check.
- `minicpm3.log`, `minicpm3-soak/soak.json` — paired restoration check.
- `lfm/lfm-backend.json` (uncooled), `lfm2/lfm-backend.json` (cooled, used).
- `smoke/*.json|log` — non-target functional smoke.
- `STATIC_AUDIT.md` — per-model audit table.
