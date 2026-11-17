# Problems and TODOs — reconciled snapshot (updated 2026-11-14)

**Reconciled 2026-11-14.** This snapshot was corrected against the current scoreboard, quality
receipts, clock status, and read-only reviews. For the authoritative prioritized checklist, see
[`PROBLEMS_AND_TODOS_FINAL.md`](PROBLEMS_AND_TODOS_FINAL.md).

Priority key: **P0** = blocks a publishable claim · **P1** = blocks the next measurement ·
**P2** = blocks reproducibility by a third party · **P3** = hygiene.

---

## A. BLOCKERS — need you, not an agent

| # | problem | evidence | fix | who |
|---|---|---|---|---|
| **A1** | **Do not push the whole `main` delta yet.** `main` is 377 commits ahead of `origin/main`; it includes 1.46 GB of changed blobs and three blobs larger than GitHub's 100 MB limit | read-only `origin/main..main` audit | Review a curated release set, reconcile publish claims, and remove/relocate oversized blobs before proposing a push | review required |
| **A2** | **Read-only clock state verified 2026-11-14:** NPU/GPU are 1 GHz and DDR 2112 MHz (min=max=cur); CPU policies are performance at hardware max; cpuidle state1 is disabled on all cores. This is not a preflight for a future hardware run | `prepare_clocks_rk3588.sh --status` and direct sysfs reads | Run the corrected canonical clock script manually before each hardware window; the NPU may still thermally drop to 800 MHz | before hardware |
| **A3** | **Disk currently has about 12 GB free of 233 GB** (95 % used, rechecked 2026-11-14); all 25 regenerable `.mypy_cache` directories were removed | `analysis/audit-20261114/df-h-20261114.txt`; cache recount | Recheck before heavy builds. Never remove protected model/checkpoint artifacts | before heavy work |

---

## B. PUBLISH-GRADE PROBLEMS (P0/P1/P2)

| # | problem | state today | fix | effort |
|---|---|---|---|---|
| **B1** | **Quality is unqualified for 21/21 models.** No independent sign-off establishes oNPU output quality | SCOREBOARD §4: **0 of 21**; 13/21 have same-file PPL reference bars, which are not oNPU quality verdicts | Run same-GGUF logit/quality comparisons with raw receipts; keep PPL reference results distinct from output qualification. The LFM llama.cpp CPU draft figure conflicts with a separate saved run and is not usable as a reference timing | **1–2 days**, no NPU window for offline comparisons |
| **B2** | **MiniCPM3 shipped build loses prefill** by **+64.7…+183.7 ms** across five strict-bucket cohorts | measured. The last recorded H5 candidate suite reports **121 passed, 6 skipped, 23 subtests**, but no retained transcript/source fingerprint ties that result to the current dirty candidate snapshot | The candidate worktree is available, not yet qualified for a matched cohort: validate its runner and MLA-label census first, then measure the integrated exact-FP32 effects without summing isolated deltas. Keep the divergent FP16 path separate/default-OFF | candidate validation + hardware window |
| **B3** | **MiniCPM3 fp16 win has an unexplained divergence** — 4 distinct ids/64, period-2. Cause **UNIDENTIFIED** | `ROUND21_PROBE_FAILURES_AND_LESSON.md`; a default-off trace exists on `~/tg-minicpm3-fp16-trace` | Trace the arm's actual bound-PARAM start, hook selection, and return/fallback with `ONPU_ATTN_FP16_TRACE=1`; its CPU suite passes, but no hardware trace exists yet | hardware window |
| **B4** | **16 of 21 official model rows remain STALE-Nov4** — dated before the current lever stack | Qwen2 and Qwen2.5 have exact-128 standalone runs; TinyLLAMA's 125-token cached app-API retime remains exploratory | The fail-closed harness passed on Qwen2 and Qwen2.5; retime the remaining rows one at a time and retain source/flag/clock/temperature provenance | single-owner hardware windows |
| **B5** | **LFM published-vs-local discrepancy unresolved** — our faithful opt0 conversion measures **54.58 tok/s** vs published **62.16** (−12.2 %), while prefill reproduces to 0.9 % | `benchmark.md` §LFM: "the +14.5 % decode explanation is **withdrawn**" | Two honest options: (a) publish both numbers with the discrepancy named (already done in docs); (b) investigate the published export's calibration/`optimization_level` — needs the vendor recipe, not on disk. **Recommend (a), closed as a documented unknown** | (a) done · (b) unbounded |
| **B6** | **Rival cohort JSONs still lack `generated_ids`** | The aarch64 executable `scripts/bench/rkllm_bench_official_tok` exists (SHA-256 `3d134a30…`), and its linked `/lib/librkllmrt.so` hash matches the audited cohort runtime | Rerun local rival artifacts with the existing token-capture executable after clock preflight; emitted IDs do not themselves constitute quality sign-off | hardware window |

---

## C. DOCUMENTATION PROBLEMS (P2/P3)

| # | problem | state | fix | effort |
|---|---|---|---|---|
| **C1** | **Offline MiniCPM3 audit closed locally.** The 158/158 inventory remains uniquely classified; all nine current MiniCPM3 audit findings are reconciled, with derivations and checks in `analysis/audit-20261114/current-todo-final-audit.md`. Four protected debug/frozen-bundle banners remain for human review; changes are uncommitted | `analysis/audit-20261114/prefill-status-audit.md`; `current-mini-audit-findings.md`; `current-todo-final-audit.md` | review the four held-back files; retain file-specific headers and do not bulk-apply D4's overlapping drafts | partial; human review |
| **C2** | **Closed:** four live prefill summaries had the obsolete range and now state `+64.7…+183.7 ms` | `PROBLEMS_AND_TODOS_FINAL.md` D2 and the four cited files | Keep the qualified range; do not revive old summary text | done |
| **C3** | **3 remaining "LOSE" strings** — all build-attributed, so correct but easy to misquote | `progress.md:31` (inside the exact-build block whose header warns against quoting it), `minicpm3.md:5` (the correction sentence itself), `minicpm3.md:223` (a soak-ID list) | `minicpm3.md:223` now says this is the decisive loss for the exact-FP32 build in that cohort; retain the build qualification | done locally |
| **C4** | **Applied locally, uncommitted:** `tinygrad/AGENTS.md` is 179 lines / 2,121 words and exactly matches D3 §2; 15 explicit rule-presence checks passed. The pre-condensation working copy was not independently recoverable | `analysis/doc-audit-20261113/D3.md` | Preserve for human review; no commit requested | done locally; review |
| **C5** | `tinygrad` has **114 status entries** (48 tracked changes, 66 untracked); `AGENTS.md` was changed locally in this task. Other work is preserved | `git status --short` recount on 2026-11-14 | no staging/commit; human review required | awaiting authorization |
| **C6** | **Partially reconciled:** current-plan pointer moved to `progress.md` §16; `plan.md` marked historical and points to current status | `progress.md` §16; `plan.md` opening note; audit D2 | keep the dated file; archive/move not performed | review/authorization |
| **C7** | `oNPU` has **575 status entries**: 477 untracked and 98 tracked changes; receipts and scratch have not been triaged | `git status --short` recount on 2026-11-14 after the latest documentation edits | preserve all; classify only with a reviewed allowlist, then seek authorization before deletion/commit | awaiting review/authorization |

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

## E. CURRENT OPERATIONAL TODO

Use [`PROBLEMS_AND_TODOS_FINAL.md`](PROBLEMS_AND_TODOS_FINAL.md) §F–G as the current ranked list;
the earlier decision-free ordering is retired. Do not push or commit without review, delete or archive
artifacts without an approved scope, or start hardware work without the manual clock preflight and
single-owner window.

Locally actionable documentation/tooling work from this snapshot is complete: C2's live range was
corrected, C3's remaining cohort reference now names the exact-FP32 build, the C1 comparator and
synthetic tests are in place, and D1's initial four plus later six documentation-review findings were
reconciled. C8's timing-boundary gaps and the content-level publication scope are recorded in
`analysis/audit-20261114/user-todos-review.md`. Hardware, independent quality review, protected-file
review, and authorization gates remain open as listed in the final checklist.

**Explicitly NOT doing** (mission says so): w8a8 conversion, `.rkllm` ingestion, calibration sidecar.
An exploratory exact-ID LFM CPU/Mali timing bundle now exists at
`analysis/backend-matched-20261113/`; it is not qualified because configured contexts differ
(512/768/4096), timing boundaries differ (tinygrad includes first-call JIT while oNPU is warmed),
output streams diverge, and some per-run provenance is absent. The checked llama.cpp OpenCL runtime
rejects the tested Mali device; this does not prove a universal Mali limitation.

---

## F. WHAT IS ALREADY DONE (so the list above is not discouraging)

| item | state |
|---|---|
| 21-model scoreboard with published vs measured, MEASURED/STALE tags | ✅ `analysis/scoreboard-20261113/SCOREBOARD.md` |
| backend comparison | exploratory exact-ID LFM timing receipts exist; quality, provenance, and timing-boundary qualification remain open |
| why `ops_rockchip.py` alone is insufficient (149 Python/C files / 23,267 lines; 108 registers; 95 `ONPU_*` names; 72 `custom_kernel` sites; why BEAM can't) | ✅ `analysis/publish-20261113/WHY_OPS_ROCKCHIP_IS_NOT_ENOUGH.md` |
| reproduce instructions with expected values | ✅ `analysis/publish-20261113/REPRODUCE.md` |
| pinned checkpoint manifests + hash-verifying fetcher | ✅ `checkpoints/` (24 manifests, 100 KB) |
| stale verdict flipped LOSE → WIN (build-gated) in 5 sites | ✅ commits `56c8b05`, `209ba35` |
| both handoffs merged + archived | ✅ commit `1dbf7f6` |
| one-page front door | ✅ `PUBLISH.md` |
