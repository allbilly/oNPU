# Problems and TODOs — complete list with a proposed fix for each

**Date 2026-11-13.** Verified state, not recalled. Every "state" line was produced by a command in
this session; the command is named where it matters.

Priority key: **P0** = blocks a publishable claim · **P1** = blocks the next measurement ·
**P2** = blocks reproducibility by a third party · **P3** = hygiene.

---

## A. BLOCKERS — need you, not an agent

| # | problem | evidence | fix | who |
|---|---|---|---|---|
| **A1** | **Push fails.** `git push origin main` → `fatal: could not read Username for 'https://github.com'`. 366 commits are local-only (357 pre-existing + 9 mine) | `git status -sb` → `## main...origin/main [ahead 366]` | Run `git push origin main` yourself, or configure a token/SSH remote. Nothing needs reviewing — 276 of the 366 are analysis/doc commits | **you** (1 command) |
| **A2** | **Clocks not fully pinned.** CPU6 `scaling_min_freq = 408000` while `scaling_max_freq = 2256000` — a 5.5× swing. NPU (`min=max=1000000000`) and DDR (`2112000000`) *are* pinned | `cat .../policy6/scaling_min_freq` → `408000` | `sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh` (needs your password) — then verify `min_freq` **and** `scaling_min_freq` equal their max | **you** (root) |
| **A3** | **Disk 2.5 GB free of 233 GB.** Blocks any conversion and any large write | `df -h /` | Reclaim **19.46 GB safe** per `analysis/recon-20261113/RECON_R1_R2.md`: `~/.cache/tinygrad/cache.db` 12.99 GB, `.mypy_cache` 6.20 GB. **Never** touch `vlm-bench/baseline-20261021` (92 GB of models), `.../artifacts/`, or `hf-minicpm3-*/pytorch_model.bin` (8.15 GB, the only legal conversion input) | me (no root needed) |

---

## B. PUBLISH-GRADE PROBLEMS (P0/P1/P2)

| # | problem | state today | fix | effort |
|---|---|---|---|---|
| **B1** | **Quality is unqualified for 21/21 models.** Speed is proven; nobody has shown the output is good | SCOREBOARD §4: **0 of 21** rows independently qualified; 4 passed an 8-token smoke; MiniCPM3 failed a legacy logit gate | llama.cpp-CPU reference on the *same* GGUF (same bytes, deterministic) → then logit comparison vs `onpu_logits_dump.py`. Subagent already building `llama-perplexity`; llama.cpp CPU now works after rebuild (pp128 118.40 / tg64 35.51 t/s on LFM) | **1-2 days**, no NPU window |
| **B2** | **MiniCPM3 shipped build loses prefill** by **+63.2 ms** (soak6) and +64.7…+183.7 ms across 5 cohorts | measured, artifact on disk | Land the measured bit-exact margin: row-paired attention **−95 ms**, `E_*` layouts **~−55**, f16→f32 cast fold **~−39**, value-rowmajor+row-fold **~−35**, quant reuse **−11**. **Overlap must be measured, never summed** | **2-3 days**, needs NPU window |
| **B3** | **MiniCPM3 fp16 win has an unexplained divergence** — 4 distinct ids/64, period-2. Cause **UNIDENTIFIED** | `ROUND21_PROBE_FAILURES_AND_LESSON.md`: "I cannot yet explain the divergence" | One untested candidate: `generate()` passes a **bound-PARAM** `start`; every probe passed a literal `0`, and `_static_start()` may fall back to CPU in the probe path. Test the arm's own invocation shape | **1 day**, NPU window |
| **B4** | **17 of 21 scoreboard rows are STALE-Nov4** — dated before the current lever stack (merge-submits, block-major domains, fused attention/query, head-blocked MLA, batched pack) | SCOREBOARD: 4 MEASURED, 17 `STALE-Nov4` | Re-time them. The 3 rows refreshed this campaign each moved **+30 % to +170 %** prefill, so this is where headroom is | **1 window (2-3 h)**, single owner |
| **B5** | **LFM published-vs-local discrepancy unresolved** — our faithful opt0 conversion measures **54.58 tok/s** vs published **62.16** (−12.2 %), while prefill reproduces to 0.9 % | `benchmark.md` §LFM: "the +14.5 % decode explanation is **withdrawn**" | Two honest options: (a) publish both numbers with the discrepancy named (already done in docs); (b) investigate the published export's calibration/`optimization_level` — needs the vendor recipe, not on disk. **Recommend (a), closed as a documented unknown** | (a) done · (b) unbounded |
| **B6** | **Rival emits no `generated_ids`** in its JSON, so quality comparison had to be reconstructed from logits | 0 occurrences in `cohort-224828/rkllm/*.json` | Recon proved `RKLLMResult.token_id` exists (`runtime-1.3.1/rkllm.h:299`) and `~/oNPU/scripts/bench/rkllm_bench_official.token-capture.cpp` already captures it. Build the `_tok` binary and re-run all local rivals | **S — 30 min**, no NPU needed for the build |

---

## C. DOCUMENTATION PROBLEMS (P2/P3)

| # | problem | state | fix | effort |
|---|---|---|---|---|
| **C1** | **158 prefill `.md` docs**: 20 CURRENT / 138 SUPERSEDED-INPART / 2 HISTORICAL-ONLY per audit D4 | `find … \| wc -l` = 158 | Apply the ≤5-line status headers the audit already drafted for the 11 priority files; leave the rest as evidence | **2 h**, mechanical |
| **C2** | **2 docs still say `64.7–98.5`** where the true spread is `+64.7…+183.7` | `FINAL_VALID_PAIRED_COHORT.md`, `PROBE_CLEANUP_AND_STATUS.md` | Fix the number in place (one line each) | **5 min** |
| **C3** | **3 remaining "LOSE" strings** — all build-attributed, so correct but easy to misquote | `progress.md:31` (inside the exact-build block whose header warns against quoting it), `minicpm3.md:5` (the correction sentence itself), `minicpm3.md:223` (a soak-ID list) | Leave them; they are the rule working as intended. Optionally add "(exact build)" inline at `minicpm3.md:223` | **5 min** |
| **C4** | **`tinygrad/AGENTS.md` condense not applied** — audit D3 has a ready 291 → 90-line replacement | `analysis/doc-audit-20261113/D3.md` (29 KB, full replacement + per-line table) | Adopt after a rule-loss diff; it is injected into every session so it must be right | **1 h + review** |
| **C5** | **`tinygrad` working tree has 114 uncommitted files** (48 changed, +3,327/−350), including 19 test files — not mine, from earlier sessions | `git status --porcelain \| wc -l` = 114 | Commit **only** `AGENTS.md` (my 74/55 edit) and leave the rest; do not bundle someone else's WIP | **5 min** |
| **C6** | **`plan.md` (161 KB) still restates results** — a future drift source | audit D2: "merge-then-archive" | Merge its live content, archive it like the two handoffs | **30 min** |
| **C7** | **464 untracked analysis dirs**, top ones 43-60 MB each (`arms_rms_exact`, `arms_rmsall`, `arms_t8`, `arms_hs`, `arms2`) | `git status \| grep '^??'` = 464 | They are per-arm scratch. Commit the JSON receipts that back a published number; delete the rest after C1 lands | **1 h**, frees GBs |

---

## D. ENVIRONMENT / METHODOLOGY TRAPS (already documented, must not be re-learned)

| # | trap | cost if violated | guard |
|---|---|---|---|
| D1 | **NPU drops to 800 MHz even with min==max** (rknpu bypasses devfreq; no npu cooling device) | ~0.3-0.5 % — small, but rejecting a run for it throws away valid data | bucket trials by the frequency they **finished** at |
| D2 | **`/tmp` is tmpfs** | all work lost on reboot | use `~/oNPU/analysis/…` |
| D3 | **Box is memory-fragile during soaks** — checkpoint is file-backed, ~9.6 GB RSS; another job evicts it → D-state stall for minutes | a whole cohort wasted | single-owner `.hw-lock`; comparator passes **before** the oNPU arm |
| D4 | **>2 °C start-gap rejects the pair** | pair discarded | pre-warm before cold-start soaks |
| D5 | **Mixed-cohort cells manufacture wins or losses** — the rival median moved 1427.3 → 1403.0 → 1395.7 across windows | every comparison wrong | name cohort + build in every cell; never one cohort's oNPU with another's rival |

---

## E. THE TO-DO LIST, RANKED

**Do first (needs you or is free):**
1. **A1** push (1 command) · **A2** pin clocks (root) · **A3** reclaim 19.46 GB (me)
2. **B6** rival ids capture — 30 min, unblocks quality for the local comparisons
3. **C2** fix the two `64.7–98.5` · **C5** commit `AGENTS.md` only

**Then, in this order (each needs a decision-free run):**
4. **B4** re-time the 17 STALE rows → the scoreboard becomes fully MEASURED (1 window)
5. **B1** quality harness: llama.cpp-CPU reference on the same GGUF, then logit delta vs oNPU
6. **B2** land the −95/−55/−39/−35/−11 prefill margin, measuring overlap — could flip MiniCPM3's shipped build to a prefill win
7. **B3** test the bound-PARAM `start` hypothesis for the fp16 divergence
8. **C1/C4/C6/C7** doc hygiene (headers, AGENTS condense, plan.md archive, untracked cleanup)

**Explicitly NOT doing** (mission says so): w8a8 conversion, `.rkllm` ingestion, calibration sidecar,
llama.cpp benchmarking as a competing demand. The backend comparison in
`analysis/publish-20261113/BACKEND_COMPARISON.md` already answers the llama.cpp/Mali question
definitively (impossible without an upstream patch).

---

## F. WHAT IS ALREADY DONE (so the list above is not discouraging)

| item | state |
|---|---|
| 21-model scoreboard with published vs measured, MEASURED/STALE tags | ✅ `analysis/scoreboard-20261113/SCOREBOARD.md` |
| backend comparison, all four backends measured | ✅ `analysis/publish-20261113/BACKEND_COMPARISON.md` |
| why `ops_rockchip.py` alone is insufficient (148 files / 20,415 lines; 108 registers; 73 levers; why BEAM can't) | ✅ `analysis/publish-20261113/WHY_OPS_ROCKCHIP_IS_NOT_ENOUGH.md` |
| reproduce instructions with expected values | ✅ `analysis/publish-20261113/REPRODUCE.md` |
| pinned checkpoint manifests + hash-verifying fetcher | ✅ `checkpoints/` (24 manifests, 100 KB) |
| stale verdict flipped LOSE → WIN (build-gated) in 5 sites | ✅ commits `56c8b05`, `209ba35` |
| both handoffs merged + archived | ✅ commit `1dbf7f6` |
| one-page front door | ✅ `PUBLISH.md` |
