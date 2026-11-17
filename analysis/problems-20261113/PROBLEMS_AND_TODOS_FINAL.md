# Problems and TODO — reconciled 2026-11-14

Evidence note: state entries cite retained measurements or read-only checks; time-sensitive environment
facts are dated in their rows. **Priority: P0 = you lose work or a published claim; P1 = blocks the next
measurement; P2 = publish-grade gap; P3 = hygiene.**

---

## A. P0 — REMOTE BACKUP AND PUSH SCOPE

| # | problem | verified state | fix | who |
|---|---|---|---|---|
| **A1** | The three source snapshots are backed up remotely: `codex/freeze-tg-exp-attnnpu-20261113` (`47783ca7`), `codex/freeze-tg-exp-h5-20261113` (`bad06095`), and `codex/freeze-tg-decode-all-20261113` (`1107c67b`). The FP16 manifest verifies 12/12; this is preservation, not a quality endorsement | `git ls-remote --heads origin 'codex/freeze-*'` returns all three refs at the local SHAs | **Done.** Keep the FP16 flag default-OFF until its divergence is explained | — |
| **A2** | Broader oNPU work is not backed up by a narrow, reviewed push: `~/oNPU` `main` is 377 commits ahead of `origin/main`; tinygrad's local `oNPU` branch tracks `origin/tinygrad-oNPU`, not a remote `oNPU` ref | `git rev-list --left-right --count origin/main...main` → `0 377`; `git ls-remote` shows only `tinygrad-oNPU` | Decide and review the exact branch/artifacts to publish. Do not run the old blanket `git push origin main` or `git push origin oNPU` commands | user review |

---

## B. P1 — BLOCKS THE NEXT MEASUREMENT

| # | problem | state | fix | effort |
|---|---|---|---|---|
| **B1** | **The five exact-FP32 prefill levers and the FP16 experiment remain separate.** H5 candidate worktree at `codex/minicpm3-h5-candidate-20261114` (`bad060956`) contains the levers and pack signatures, with four tracked local modifications; the FP16 path remains in its frozen branch and default-OFF | The last recorded candidate CPU suite reports **121 passed, 6 skipped, 23 subtests**, but no retained transcript/source fingerprint ties that result to the current dirty snapshot. A broad merge attempt conflicted in shared MLA/INT8 code and was aborted; no runtime changes were merged into the benchmark tree | keep the divergent FP16 path separate. Validate the candidate runner and MLA-label census before a matched exact-FP32 cohort; measure combined effects before making a shipped-build claim | candidate validation + hardware qualification + review |
| **B2** | **`grouped=`/`decode_pool=` signature mismatch blocked activation-pack loads.** The candidate worktree contains the three missing wrapper signatures on all four packers | The last recorded candidate suite reports passing grouped/decode-pool argument-forwarding coverage, but no retained transcript/source fingerprint ties that pass to the current dirty snapshot. The original `/home/orangepi/tg-decode-all` copy remains unchanged | validate the current candidate runner and MLA-label census before retimes; do not overwrite the frozen benchmark copy. Hardware MiniCPM4/Gemma2 retimes remain unrun | current-tree verification + retimes pending |
| **B3** | **Read-only clock state verified 2026-11-14.** `--status` and direct sysfs show NPU/GPU 1 GHz and DDR 2112 MHz (min=max=cur); CPU policies are `performance` at hardware max, and cpuidle state1 is disabled on all 8 cores. This does not satisfy the manual preflight for a future run. CPU `scaling_min_freq=408000` is expected under the performance governor, not a failure | `/home/orangepi/oNPU/scripts/prepare_clocks_rk3588.sh --status` plus direct sysfs reads | Run the corrected canonical script manually before each hardware window; under sustained load the NPU may still drop to 800 MHz, so bucket trials by finishing clock | before each hardware run |
| **B4** | **NPU is single-owner by flock** (`/tmp/rk3588_npu_submit.lock`, `ops_rockchip.py:520`) — a second app instance fails at *model load*, not at HTTP bind, with `Rockchip NPU is owned by another worker` | reproduced | already documented; retime scripts must kill the previous app and verify the lock is free | — |
| **B5** | **`onpu/mla.py:75` label-census guard** rejects MiniCPM3 on `tg-exp-h5` (`warmed MLA native execution was not initialized`) because h5 cannot produce the exact label census h5's own guard expects | reproduced | correct behaviour, not a bug — it means the *merged* tree must satisfy the census; verify as part of B1 | part of B1 |

---

## C. P2 — PUBLISH-GRADE GAPS

| # | problem | state | fix | effort |
|---|---|---|---|---|
| **C1** | **Quality unqualified**: 0/21 rows has independent sign-off for oNPU output; 13/21 have a llama.cpp CPU PPL bar only. The offline logit decoder/comparator is implemented; 5/5 synthetic tests and Ruff pass. No same-window model capture or independent review has run. Capture is deferred: current free disk is 12 GB, below the known ~13 GB tinygrad compile-cache footprint | `scripts/bench/compare_quality_logits.py`; `tests/test_quality_logits.py`; C1 protocol in `analysis/quality-ref-20261113/QUALITY_REF.md`; `make check` PASS; `analysis/audit-20261114/df-h-20261114.txt` | after disk headroom is available, run one exact 256-token same-GGUF capture, review its aligned 127-row report, then obtain independent quality sign-off; do not infer quality from synthetic tests or existing mismatched dumps | model capture + human review |
| **C2** | **16 official model rows still carry Nov-4 values.** Qwen2 and Qwen2.5 now have exact-128 standalone retimes; TinyLLAMA has only a 125-token cached app-API result; 15 stale rows have no newer run | Reports and manifests: `analysis/retime-20261114/{qwen2-0.5b,qwen2.5-1.5b}/`; Qwen2 is **151.301 / 43.6088** (prefill loss, decode win); Qwen2.5 is **366.766 / 17.8547** (timing win both phases). Sixteen official model rows remain to retime | Both exact runs pass prompt/cache/source qualification. Clocks were stable at trial boundaries; temperatures rose 51→63 °C and 53→71 °C. Continue one at a time; do not infer output quality from IDs | hardware window; one at a time |
| **C3** | **MiniCPM3 shipped-build prefill still loses** by **+63.2 ms** (soak6) and +64.7…+183.7 across 5 cohorts | historical measured cohorts; the last recorded H5 candidate CPU pass is not tied to the current dirty snapshot, and no new matched hardware cohort has run | validate the candidate runner/MLA census, then measure the integrated exact-FP32 result in a pre-registered same-window cohort; the five levers are not additive | after candidate validation and thermal window |
| **C4** | **MiniCPM3 FP16 divergence still UNIDENTIFIED** (4 distinct IDs/64, period-2) | `CACHE_IDENTICAL_CONTRADICTION.md`; `ROUND21_PROBE_FAILURES_AND_LESSON.md`; default-off trace on `~/tg-minicpm3-fp16-trace`, branch `codex/minicpm3-fp16-trace-20261114` | Trace records generated start UOp, hook selection, and return/fallback when `ONPU_ATTN_FP16_TRACE=1`; isolated CPU suite **11 passed**, Ruff PASS. Capture actual FP16 generate trace on hardware; do not infer cause from instrumentation coverage | hardware trace + review |
| **C5** | **LFM local-vs-published decode gap (−12.2 %)** — our faithful opt0 conversion reads 54.58 vs published 62.16, while prefill reproduces to 0.9 % | documented | publish both numbers + name the unknown (done); investigating needs the vendor recipe, not on disk | closed as documented unknown |
| **C6** | **Rival cohort JSONs still lack `generated_ids`** | The aarch64 capture executable is already present at `scripts/bench/rkllm_bench_official_tok` (SHA-256 `3d134a30…`); its source is `rkllm_bench_official.token-capture.cpp`, and `/lib/librkllmrt.so` matches the audited cohort runtime hash | Rerun the local rival artifacts with the capture executable after clock preflight; this supplies emitted IDs, not independent quality sign-off | hardware window |
| **C7** | **Exact retime harness passed on Qwen2 and Qwen2.5.** Both enforce 128 IDs, empty KV history and zero cached prefix tokens; recorded clocks match at trial boundaries, not continuously. Temperatures rose 51→63 °C and 53→71 °C | `analysis/retime-20261114/{qwen2-0.5b,qwen2.5-1.5b}/{report.json,run_manifest.json}`; medians **151.301 / 43.6088** and **366.766 / 17.8547** | Continue the remaining 16 exact retimes one at a time; retain each model's temperature and clock evidence. Keep quality separate | before bulk completion |
| **C8** | **Updated:** an exploratory exact-ID LFM set exists at `analysis/backend-matched-20261113/` (three trials for oNPU, tinygrad CPU/Mali, and llama.cpp CPU; Mali runtime device-list receipt). The runners share prompt IDs and a 64-token budget but configure context capacities of **512/768/4096** (oNPU/llama.cpp/tinygrad); `matched.json` now records `workload_match: false`. oNPU/tinygrad prompt IDs, checkpoint hashes and boundary clock samples agree; llama trial clocks/hash and tinygrad source revisions are absent and unrecoverable. Source audit now reconstructs the llama timing intervals: its prompt timer is `llama_decode` + sync (excluding first-token argmax), versus oNPU's `model.generate` to first yield; llama has no request warmup versus three for oNPU. Tinygrad `--no-warmup` also includes first-call JIT. Therefore the published arithmetic ratios remain exploratory, not matched-boundary speed claims. Non-oNPU token streams agree; oNPU diverges at index 9. Qwen3.5 still lacks a matching receipt | raw receipts, runner sources, `matched.json`, `summarize.py`, and `analysis/backend-matched-20261113/README.md` | retain ratios as exploratory only; if a controlled comparison is needed, rerun with matched context, warmup and timing boundaries, then obtain independent quality review. No hardware run now | review + hardware if needed |

---

## D. P2/P3 — REPRODUCIBILITY & DOC HYGIENE

| # | problem | state | fix | effort |
|---|---|---|---|---|
| **D1** | **Targeted source corrections applied locally:** audit inventory remains 158/158; all 12 BODY corrections are complete and 26/30 ADD-H banners are applied. Four protected debug/frozen-bundle banners remain intentionally unapplied (one `debug-dump/artifacts` record and three `wiring/gate/debug` records); no bulk header was used. The independent re-audit’s four findings and all nine current MiniCPM3 audit findings are resolved locally. The six-item documentation review and final five-item adversarial closeout audit were also checked; their findings were applied to source documents. See `analysis/audit-20261114/current-todo-final-audit-review.md`, `current-todo-final-audit.md`, `user-todos-review-audit.md`, and `user-todos-review.md`. Closeout checks: `make check` Tier 0 PASS (Tier 2 skipped); the quality-logit synthetic suite passes 5/5 and targeted Ruff passes; both repositories' `git diff --check` are PASS. `FINAL_VERDICT_task26.md` has an existing local body/status diff; it was preserved. Separately, stale A1 and disk-reclaim guidance in `A1_FEASIBILITY_VERIFIED.md`, `RKLLM_ARTIFACT_HUNT.md`, `RECON_R1_R2.md`, and `checkpoints/README.md` now reflects the Q8_0 rejection, current disk arithmetic, and review/authorization gates; these edits are outside the 12/30 counts. The held-back ADD-H remains pending review. Changes are uncommitted | `analysis/audit-20261114/prefill-status-audit.md`; `analysis/audit-20261114/d1-reaudit-findings.md`; `analysis/audit-20261114/current-mini-audit-findings.md`; `analysis/audit-20261114/current-todo-final-audit.md`; `analysis/audit-20261114/current-todo-final-audit-review.md`; `analysis/audit-20261114/user-todos-review-audit.md`; `analysis/audit-20261114/user-todos-review.md`; source documents | preserve current protected-file states for human review | partial; four protected headers held for review |
| **D2** | **Closed:** four live statements had the obsolete shipped-build range `+64.7…+98.5 ms` / `~65–99 ms`; each now states `+64.7…+183.7 ms` across five strict-bucket cohorts | `FINAL_SPEED_VERDICT.md`, `FINAL_VALID_PAIRED_COHORT.md`, `ROUND21_PROBE_FAILURES_AND_LESSON.md`, `PROBE_CLEANUP_AND_STATUS.md`; qualified range in `benchmark.md` | retain the correct range; explanatory historical quote is allowed only where explicitly marked wrong | done |
| **D3** | **Applied locally, uncommitted:** `tinygrad/AGENTS.md` is now 179 lines / 2,121 words; exact match to D3 §2. Fifteen explicit rule-presence checks passed; independent recovery of the overwritten pre-condensation working copy was not possible | `analysis/doc-audit-20261113/D3.md`; exact target SHA recorded there | preserve the edit for review; no commit requested | done locally; human review |
| **D4** | `~/tinygrad` has **114 status entries** (48 tracked changes, 66 untracked); this task also changed `AGENTS.md`. Existing work is preserved | `git status --short` recount on 2026-11-14 | no staging/commit; keep all unrelated changes untouched | awaiting human review/authorization |
| **D5** | `~/oNPU` has **575 status entries**: 477 untracked and 98 tracked changes; receipts and scratch remain untriaged. The count is repository status entries, with untracked directories collapsed by porcelain | `git status --short` recount on 2026-11-14 after the latest documentation edits | no commit or deletion; triage only from a reviewed allowlist after D1 | awaiting human review/authorization |
| **D6** | **Partially reconciled:** the long-term-plan pointer is now in `progress.md` §16; `plan.md` points readers to current status and labels its dated entries historical. The 745-line file remains in place pending review | `progress.md` §16; `plan.md` opening note; D2 §5 | preserve the dated record; archival/move not performed | review/authorization |
| **D7** | All 25 regenerable worktree `.mypy_cache` directories were removed; `df -h /` rechecked 2026-11-14: **12 GB free of 233 GB** (95 % used) | `analysis/audit-20261114/df-h-20261114.txt`; `find /home/orangepi -maxdepth 4 -type d -name .mypy_cache` → 0 | Recheck available space before large builds. Never touch `vlm-bench/baseline-20261021`, `…/artifacts/`, or `hf-minicpm3-*/pytorch_model.bin` | before heavy work |
| **D8** | **Closed:** `make_check.py` used machine-specific paths and silently treated missing Tier 0/Tier 1 evidence as PASS; Tier 2 also checked `CPU scaling_min_freq == scaling_max_freq`, contrary to the documented performance/current-at-max rule | `tests/test_make_check.py`; bundled soak-v18 receipt; Tier 0 run | Keep all Tier 0 artifacts repository-relative and required; keep absent Tier 1 inputs as FAIL; gate Tier 2 on devfreq min=max and CPU performance/current-at-max | done |

---

## E. WHAT IS ALREADY DONE (so the list is not discouraging)

| item | evidence |
|---|---|
| MiniCPM3 FP16-attention prefill timing is **1.0701× faster, experimental/default-OFF only**; output divergence (4 IDs/64, period-2) remains unexplained. The shipped exact-FP32 prefill still loses | `cohort-224828`; `SCOREBOARD.md` §2 |
| Both handoffs merged into `progress.md` and archived via `git mv` | `1dbf7f6` |
| Two audit passes (7 HIGH + 7 MEDIUM) applied, incl. a mixed-cohort composite removed | `209ba35`, `d490818` |
| Publish-pack drafts exist: `ops_rockchip.py`/BEAM explanation, backend comparison, and reproduction guide; **not release-ready** until scoreboard claims and contradictory backend status are reconciled and receipts are linked | `analysis/publish-20261113/` |
| 24 pinned checkpoint manifests + hash-verifying fetcher (19/19 size match, 3/3 sha match) | `62d7f85` |
| `make check` / `make test` / `make bench` — tier 0 = 9/9 PASS, tier 1 = 38 tests PASS | `7bf6490` |
| llama.cpp CPU quality bar for **13 models** (PPL fingerprint, deterministic) | `82348a1`, `7107209` |
| Three nearest-length, cached app-API retimes completed (Qwen2 112, Qwen2.5 123, TinyLLAMA 125 prompt tokens); useful exploratory measurements, not exact 128-token scoreboard replacements | `analysis/retime-20261113/` |
| Three source snapshots frozen and pushed to the tinygrad remote | remote refs `47783ca7`, `bad06095`, `1107c67b` |

---

## F. RANKED TODO

**First — make the next measurement defensible**
1. Recheck disk space before heavy work; last check shows 12 GB free, below the known ~13 GB cache footprint, so defer compile-heavy CPU captures for now
2. Before each hardware window, run the corrected canonical clock script and retain its verification; the latest read-only status snapshot is pinned, and CPU performance governor/current-at-max is the criterion, not `scaling_min_freq=max`

**Then — unblock, in order**
3. **B2 → B1** The last recorded H5 CPU suite passed, but current dirty-tree qualification is unverified; validate the runner/MLA census, keep FP16 separate/default-OFF, then measure the integrated exact-FP32 path before calling it shipped
4. **C2** re-time the remaining 16 official model rows; 15 have no newer run and TinyLLAMA has only a nearest-length exploratory run
5. **C6** rerun local rivals with the already-built token-ID capture executable

**Then — the two open claims**
6. **C3** measure the margin per lever in sandwich windows (after B1)
7. **C4** instrument the FP16 arm's actual bound-PARAM hook/fallback decision
8. **C1** run an exact same-GGUF logit capture, review its aligned 127-row report, and obtain independent quality review; no model is independently quality-qualified yet

**Hygiene (last, but cheap)**
9. **D1–D6** human-review the four protected D1 documents and condensed AGENTS rules, then authorize any untracked-evidence cleanup, plan archival, or push scope

---

## G. MANUAL GATES AND PUSH CAUTION

```bash
sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh  # manual root step before each hardware window
# --check and --status are read-only; verify NPU min_freq and CPU frequency per the protocol
cd ~/oNPU        && make check                 # 2 s, proves the doc numbers still match the artifacts
```

The three freeze refs are already remote. Do not use blanket pushes for `oNPU/main`: the current
local branch is 377 commits ahead, and the tinygrad remote branch is named `tinygrad-oNPU`.
