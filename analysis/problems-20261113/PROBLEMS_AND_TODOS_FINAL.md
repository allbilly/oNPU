# Problems and TODO — verified 2026-11-13 (updated after source freeze)

Every "state" line below came from a command run just now. **Priority: P0 = you lose work or a published
claim; P1 = blocks the next measurement; P2 = publish-grade gap; P3 = hygiene.**

---

## A. P0 — LOSE-WORK RISK (locally mitigated; remote push still required)

| # | problem | verified state | fix | who |
|---|---|---|---|---|
| **A1** | The FP16-attention source snapshot is locally committed as `codex/freeze-tg-exp-attnnpu-20261113` (`47783ca7`, parent `3a1b2e1c`). Its 12-file hardware manifest verifies **12/12**. This preserves the build, not a quality endorsement; divergence remains unresolved and the flag stays default-OFF | Original `tg-exp-attnnpu` still has no `.git`; commit tree matches **2,251** source files (excluding its replaced provenance note) | Push the freeze branch to the tinygrad remote | user: authenticate push |
| **A2** | The prefill-margin snapshot is locally committed as `codex/freeze-tg-exp-h5-20261113` (`bad06095`, parent `3a1b2e1c`); it contains all five margin levers and the four pack-function signatures | Original `tg-exp-h5` still has no `.git`; commit tree matches **2,248** source files | Push the freeze branch to the tinygrad remote | user: authenticate push |
| **A3** | The benchmark snapshot is locally committed as `codex/freeze-tg-decode-all-20261113` (`1107c67b`, parent `3a1b2e1c`); the source's 14 provenance fingerprints verified **14/14** | Original `tg-decode-all` still has no `.git`; oversized conversation dumps are excluded from the branch tree and remain untouched in the source directory | Push the freeze branch to the tinygrad remote | user: authenticate push |
| **A4** | The first push was rejected because the decode snapshot contained two conversation dumps over GitHub's 100 MB limit. The branch tip is now filtered; all three refs have **no reachable blob ≥100 MB**. Push from this agent shell then failed because it lacks GitHub credentials | `git rev-list --objects` + `git cat-file`: no oversized blobs reachable; `git ls-remote`: none of the three refs exist remotely | Retry the explicit three-ref push from your authenticated terminal; do not use `git push --all` | **you** |
| **A5** | The code is now protected from accidental edits by local Git commits, but remains on the same SD card until pushed | Verified refs exist locally; no push attempted | Push A1–A3 before cleanup or another hardware campaign | **you** |

---

## B. P1 — BLOCKS THE NEXT MEASUREMENT

| # | problem | state | fix | effort |
|---|---|---|---|---|
| **B1** | **No tree has both MiniCPM3 halves.** `tg-exp-attnnpu` has the fp16 path but **0/5** margin levers; `tg-exp-h5` has **5/5** levers but no fp16 path; `tg-decode-all` has neither | measured by scanning 5 trees | **merge the 5 levers into the attn tree** (or fp16 into h5), then verify with CPU goldens before hardware | ~half day + review |
| **B2** | **`grouped=`/`decode_pool=` signature mismatch crashes loads** in the benchmark tree: `rockchip_gelu_ffn.py:761` passes them to all four pack functions, but only `pack_swiglu_projection` accepts them ⇒ `pack_legacy_swiglu_projection()/pack_gelu_projection() got an unexpected keyword argument 'grouped'` (kills MiniCPM4 and Gemma2 loads) | reproduced twice | carry the signature onto all four (h5 already has it) as part of B1's merge | 4 signatures |
| **B3** | **Clocks not fully pinned**: CPU6 `min_freq=408000` vs `max=2256000` (5.5× swing). NPU and DDR *are* pinned | `cat …min_freq` → 408000 | `sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh` | **you** (root) |
| **B4** | **NPU is single-owner by flock** (`/tmp/rk3588_npu_submit.lock`, `ops_rockchip.py:520`) — a second app instance fails at *model load*, not at HTTP bind, with `Rockchip NPU is owned by another worker` | reproduced | already documented; retime scripts must kill the previous app and verify the lock is free | — |
| **B5** | **`onpu/mla.py:75` label-census guard** rejects MiniCPM3 on `tg-exp-h5` (`warmed MLA native execution was not initialized`) because h5 cannot produce the exact label census h5's own guard expects | reproduced | correct behaviour, not a bug — it means the *merged* tree must satisfy the census; verify as part of B1 | part of B1 |

---

## C. P2 — PUBLISH-GRADE GAPS

| # | problem | state | fix | effort |
|---|---|---|---|---|
| **C1** | **Quality unqualified**: 0 of 21 rows has an independent sign-off that **oNPU's own output** is good. 13/21 now have a *bar* (llama.cpp CPU same-file PPL) but a bar ≠ verdict | scoreboard §4 | logit-window harness: `llama.cpp --save-all-logits` (uint16-coded log-probs + per-row scale) vs `onpu_logits_dump.py`, then top-1 + mean │Δlogit│ | 1–2 days, no NPU window |
| **C2** | **14 of 17 stale scoreboard rows unretimed** — 3 done (Qwen2 0.5B, Qwen2.5 1.5B, TinyLLAMA), each **faster** than both the published and Nov-4 figures | `analysis/retime-20261113/` | run `retime_api_exact.py` per model, one at a time. **Blocked** for MiniCPM4/Gemma2 by B2 | ~2 min load + 2–4 min bench each |
| **C3** | **MiniCPM3 shipped-build prefill still loses** by **+63.2 ms** (soak6) and +64.7…+183.7 across 5 cohorts | measured | blocked on B1; the levers sum to ~−235 ms in isolation but **overlap must be measured, never summed** | after B1 |
| **C4** | **MiniCPM3 fp16 divergence still UNIDENTIFIED** (4 distinct ids/64, period-2) | `ROUND21_PROBE…` | one untested candidate: `generate()` passes a bound-PARAM `start`; every probe passed a literal `0` | 1 day |
| **C5** | **LFM local-vs-published decode gap (−12.2 %)** — our faithful opt0 conversion reads 54.58 vs published 62.16, while prefill reproduces to 0.9 % | documented | publish both numbers + name the unknown (done); investigating needs the vendor recipe, not on disk | closed as documented unknown |
| **C6** | **Rival emits no `generated_ids`**, so quality was reconstructed from logits | 0 occurrences in cohort JSONs | `RKLLMResult.token_id` exists; the capture binary is already written — build & rerun rivals | **30 min** |
| **C7** | **Prompt is 112/123/125 tokens, not the published 128**, and the app path keeps a prefix cache (`cached_tokens≈15`) | in each `summary.txt` | either accept + label (current) or calibrate to 128 by word-level editing | small |

---

## D. P2/P3 — REPRODUCIBILITY & DOC HYGIENE

| # | problem | state | fix | effort |
|---|---|---|---|---|
| **D1** | **158 prefill `.md`** = 20 CURRENT / 138 SUPERSEDED-INPART / 2 HISTORICAL | audit D4 | apply the ≤5-line headers already drafted for the 11 priority files | 2 h mechanical |
| **D2** | **2 docs still say `64.7–98.5`** where truth is `+64.7…+183.7` | grep | one line each | 5 min |
| **D3** | **`tinygrad/AGENTS.md` condense not applied** (291 → 90 draft exists) | `analysis/doc-audit-20261113/D3.md` | adopt after a rule-loss diff — it is injected every turn so it must be right | 1 h + review |
| **D4** | **`~/tinygrad` has 114 uncommitted files** (48 changed, incl. 19 test files) — not mine | `git status` | commit **only** `AGENTS.md`; leave the rest | 5 min |
| **D5** | **468 untracked dirs in `~/oNPU`**, top ones 43–60 MB | `git status` | commit the JSON receipts that back published numbers; delete the rest after D1 | 1 h, frees GBs |
| **D6** | **`plan.md` (161 KB) still restates results** | audit D2 | merge live content, archive | 30 min |
| **D7** | **Disk 2.4 GB free of 233 GB** | `df -h /` | reclaim **19.46 GB safe** (`cache.db` 12.99 + `.mypy_cache` 6.20); never touch `vlm-bench/baseline-20261021`, `…/artifacts/`, `hf-minicpm3-*/pytorch_model.bin` | me, no root |

---

## E. WHAT IS ALREADY DONE (so the list is not discouraging)

| item | evidence |
|---|---|
| MiniCPM3 prefill verdict flipped LOSE → **WIN 1.0701×** (build-gated) in 5 sites | `56c8b05`, `209ba35` |
| Both handoffs merged into `progress.md` and archived via `git mv` | `1dbf7f6` |
| Two audit passes (7 HIGH + 7 MEDIUM) applied, incl. a mixed-cohort composite removed | `209ba35`, `d490818` |
| Publish pack: why `ops_rockchip.py` isn't enough (148 files / 20 415 lines / 108 registers / 73 levers / why BEAM can't find them), 4-backend comparison, reproduce guide, one-page front door | `095c614`, `b4e0e1d`, `ca38355`, `2c4650f`, `59bec4e` |
| 24 pinned checkpoint manifests + hash-verifying fetcher (19/19 size match, 3/3 sha match) | `62d7f85` |
| `make check` / `make test` / `make bench` — tier 0 = 9/9 PASS, tier 1 = 38 tests PASS | `7bf6490` |
| llama.cpp CPU quality bar for **13 models** (PPL fingerprint, deterministic) | `82348a1`, `7107209` |
| **3 stale rows retimed, all faster**: Qwen2 0.5B 1.54×/1.18×, Qwen2.5 1.5B 1.33×/1.07×, TinyLLAMA 1.28×/1.11× | `cc3de39` |
| Three source snapshots frozen as local Git branches; active `oNPU` worktree was not changed | `tinygrad` refs `47783ca7`, `bad06095`, `1107c67b`; active branch remains `oNPU` with the same 114 dirty paths |

---

## F. RANKED TODO

**First — remote insurance**
1. Push the three local freeze branches to `tinygrad` (command in §G); they are committed locally but not on the remote
2. Separately push the existing `oNPU` branches if desired; those pushes also need GitHub authentication
3. **B3** `sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh` before the next hardware benchmark

**Then — unblock, in order**
4. **B2 → B1** carry the 4 pack-function signatures, then merge the 5 levers into the attn tree; CPU goldens first
5. **C2** resume retiming the remaining rows (works today for models that don't need the merge)
6. **C6** rival id capture (30 min, no NPU)
7. **D7** reclaim 19.46 GB

**Then — the two open claims**
8. **C3** measure the margin per lever in sandwich windows (after B1)
9. **C4** bound-PARAM `start` test for the fp16 divergence
10. **C1** logit-window quality harness

**Hygiene (last, but cheap)**
11. **D1–D6** headers, two numbers, AGENTS condense, `AGENTS.md`-only commit, untracked triage, `plan.md`

---

## G. WHAT ONLY YOU CAN DO — remote authentication and root access

```bash
cd ~/tinygrad    && git push origin codex/freeze-tg-exp-attnnpu-20261113 codex/freeze-tg-exp-h5-20261113 codex/freeze-tg-decode-all-20261113
cd ~/oNPU        && git push origin main      # push local oNPU main commits
cd ~/tinygrad    && git push origin oNPU      # 7 commits
sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh  # CPU6 min_freq 408000 -> 2256000
cd ~/oNPU        && make check                 # 2 s, proves the doc numbers still match the artifacts
```
