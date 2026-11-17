# Historical hunt for missing w8a8 artifacts — Round 30 snapshot, not current inventory

**Status (2026-11-14): historical artifact and disk snapshot.** Current local-rival coverage is
reported in `analysis/scoreboard-20261113/SCOREBOARD.md`; current free space is reported in
`PUBLISH.md`. Do not reuse this file's old inventory or disk headline.

Round 30. The user suspected our "3 of 21" coverage was wrong, that artifacts had been deleted for disk
space, or that they were hidden elsewhere. **I searched the whole filesystem and session histories. The
answer is: my inventory was incomplete, and disk pressure is real and severe.**

## Historical disk snapshot — not current

The following `df` excerpt belongs to the original Round 30 scan; its exact capture timestamp was not
retained. The current 2026-11-14 snapshot is `analysis/audit-20261114/df-h-20261114.txt`.
```
/dev/mmcblk1p1  233G  228G  2.3G  100%  /
```

The original scan showed 2.3 GB free. It also identified large artifacts, a 13 GB tinygrad cache.db,
and Docker images; its statement that deletion was almost certainly necessary was an inference, not
evidence that any artifact was deleted.

## Why my "3 of 21" was wrong — I only looked in `artifacts/`

**10 `.rkllm` files exist on the box** (I previously reported 3 because I scanned a single directory):

| # | artifact | location | size | model is in benchmark.md? |
|---|---|---|---:|---|
| 1 | `MiniCPM3-4B_RK3588_w8a8.rkllm` | `rkllm-target-reproduction…/artifacts/` | 4.51 GB | ✅ **yes (#12)** |
| 2 | `chatglm3-6b-rk3588-w8a8-opt0.rkllm` | same | 6.53 GB | ✅ **yes (#13)** |
| 3 | `LFM2.5-VL-450M-w8a8-opt0-normal1-ctx512.rkllm` | same | 500 MB | ✅ **yes (#20)** |
| 4 | `LFM2.5-VL-450M-text-w8a8-opt1-ctx512.rkllm` | same | 500 MB | ✅ (LFM variant) |
| 5 | **`qwen3-0.6b_w8a8_rk3588.rkllm`** | **`qwen3-bench/models/`** | **959 MB** | ✅ **yes (#3) — MISSED BY MY INVENTORY** |
| 6 | `Qwen3-0.6B-fp16-3core.rkllm` | `qwen3-bench/matched/` | — | FP16, not w8a8 |
| 7 | `Qwen3-0.6B-fp16-1core.rkllm` | `qwen3-bench/matched/` | — | FP16, not w8a8 |
| 8 | `text-w8a8.rkllm` | `vlm-bench/vendor/` | 199 MB | vendor reference, not a benchmark row |
| 9 | `text-w8a8-ctx8192.rkllm` | `vlm-bench/vendor/` | — | vendor reference |
| 10 | `synthetic-w8a8-opt0-ctx512.rkllm` | `vlm-bench/parity/sdk-export-smoke128/` | 22 MB | synthetic smoke test, not a model |

**⇒ Real coverage is 4 benchmark models with a w8a8 artifact: MiniCPM3, ChatGLM3, LFM, and Qwen3-0.6B.**
Not 3 — I missed Qwen3 because it lives in a different bench tree.

**However: for Qwen3-0.6B we have the `w8a8` rival but NO oNPU checkpoint** (checkpoints dir has only
Qwen3.5 variants). So it cannot be compared either way. **The number that matters — models where BOTH
sides exist — remains 3: MiniCPM3, ChatGLM3, LFM.**

## Are artifacts "hiding" or were they deleted?

**Deleted, and I have evidence for the mechanism but not a per-file receipt:**

- `~/.codex/sessions` has **240 files mentioning rkllm** and **574 matches for rkllm-adjacent `rm`
  patterns** in history — i.e. heavy churn of these files over months.
- The Nov 2026 conversion sessions reference artifact paths that **no longer exist**, e.g.
  `/…/MiniCPM3-4B_w8a8-opt0-ctx512.rkllm` (the self-converted name — **appears in history only as MY
  planned output from this round, not as an existing file**) and
  `LFM2.5-VL-450M-w8a8-opt0-ctx512.rkllm` (**a name that never came to exist**; our actual opt0 file is
  `…opt0-normal1-ctx512`).
- **No `.rkllm` was found in any Docker volume mountpoint listing** (volumes are for the kafka stack, not
  this work), and `sudo` is unavailable so `/var/lib/docker` could not be searched directly.
- **No deleted-but-open files** hold the space (`lsof +L1` empty).

**Conclusion: the missing artifacts were most likely never successfully created, not deleted.** The
recorded history shows repeated **failed** conversions (exit 137 OOM for MiniCPM3), and the names that
appear in logs are *planned outputs*. The one self-converted model (LFM) exists **because that conversion
succeeded**.

## Session-history search — what it actually contains

| source | result |
|---|---|
| **DSH sessions** (`~/.dsh/sessions/`) | 8 sessions, 33k+7k+5.6k+… lines. The rkllm filenames found are **all from this session's own work** (this campaign), plus the 4 artifacts above |
| **Codex sessions** (`~/.codex/sessions/`, 1616 files) | 240 files mention rkllm; the artifact names recorded are the **same 4** plus the Qwen3/vendor/synthetic extras above |
| **opencode** | `~/.config/opencode` exists with `agents/` + `AGENTS.md`; **no session artifact histories found** there |

**No hidden cache of additional w8a8 artifacts.** The full set is the 10 files above.

## Corrected coverage table

| model | oNPU checkpoint | w8a8 rival on disk | comparable? |
|---|---|---|---|
| **MiniCPM3-4B** | ✅ | ✅ 4.51 GB (download, opt-level unstated) | ✅ **yes** (weak provenance) |
| **ChatGLM3-6B** | ✅ | ✅ 6.53 GB (download, no provenance) | ✅ **yes** (weak provenance) |
| **LFM2.5-VL** | ✅ | ✅ 500 MB, **self-converted, receipt** | ✅ **YES — auditable** |
| **Qwen3-0.6B** | ❌ **no checkpoint** | ✅ 959 MB | ❌ **no — one side missing** |
| other 17 benchmark rows | mostly ✅ | ❌ none | ❌ |

**So: 4 models have a w8a8 artifact, 3 have both sides, and exactly 1 (LFM) is auditable.**

## What I got wrong and how

I scanned **one directory** (`rkllm-target-reproduction…/artifacts/`) and reported "3 of 21" as if it were
the whole inventory. A `find /home/orangepi -name '*.rkllm'` would have shown 10 immediately. This is the
same class of error as rounds 22–24: **answering from a partial view without sweeping the obvious
superset.**

## Practical consequences

1. The **2.3 GB** figure is from this historical scan, not the current disk state. The 2026-11-14
   receipt records **12 GB free**; the current estimate is ~4.5 GB output plus ~9 GB F16 intermediate
   (~13.5 GB total), or at least **1.5 GB additional** before any safety margin
   (`INVENTORY_FINAL.md`, blocker 1).
2. The old candidate deletions below are **historical, not re-inventoried or authorized**; do not
   execute them. Current status is in `analysis/recon-20261113/RECON_R1_R2.md`.
   - `chatglm3-6b-rk3588-w8a8-opt0.rkllm` 6.53 GB — but it is one of only 4 w8a8 rivals, needed for ChatGLM.
   - The two `Qwen3-0.6B-fp16-*.rkllm` matched pairs — FP16, not used by the w8a8 comparison.
   - `LFM2.5-VL-450M-w8a8-opt0-normal1-ctx512.rkllm` + text-opt1 variant — 1 GB, but LFM is our only
     auditable comparison.
   - 13 GB tinygrad `cache.db` — regenerable, **largest single reclaim**.
   - Docker images `onnc/vp` (2.97 GB) and `qwen3-rkllm-converter:1.2.3-local` (2 GB, superseded by 1.3.1).
   - `/tmp` and old campaign trees (keep-list trees must NOT be touched).
3. **No conversion is currently planned.** The available Q8_0 GGUF route is rejected by
   `convert_gguf.py`, which requires F16/F32 input (`INVENTORY_FINAL.md`, blocker 2); conversion is also
   outside the current TODO scope. If that scope changes, recheck disk and the supported input path
   first—do not use this historical deletion list as authorization.
