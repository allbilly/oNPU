# Skill snapshot — 2026-11-11

Snapshot of the installed oNPU skill (`~/.codex/skills/onpu-rkllm-performance/`)
updated after the MiniCPM3 prefill methodology round, kept here because the skill
directory is not a git repository.

Updated in this snapshot:
- `SKILL.md`: corrected local status (soak-v5 measured MiniCPM3 prefill **+50.2 ms**
  behind, sign 0/7, 16/16 pairs across two cohorts; the older "-22 % / NPU-floor"
  framing and the cross-cohort comparison it implied are explicitly retracted); two
  new diagnosis steps requiring tagged forecasts (MEASURED/COUNTED count,
  HYPOTHESIS/WITHDRAWN count 0) and two-table competitor-in-both phase reporting; three
  new technique lessons (dead fast paths found by diffing the emitted source, achieved
  copy rate vs the measured ceiling, and the L1-sized-scratch trap); and a new
  reference row pointing at the forecast procedure.
- `references/local-evidence.md`: new "November 11 (session 5)" section — the measured soak-v5 cohort
  (+50.2 ms, 0/7, 16/16 pairs), why the old −13 % cross-cohort ratio is invalid, the measured host
  budget behind TABLE 1, the batched-pack lever, and the four closures with the numbers that close them.
- `references/phase-tables-and-forecasts.md` (new): the full method behind the tables
  the user asked for — TABLE 1 host/CPU with both engines, TABLE 2 device/NPU with both
  engines, measured-or-`UNKNOWN` fills, label-sum reconciliation against the clean wall,
  `E_*` label semantics, the integer-vs-float rule that decides whether NPU migration
  can stay exact, what the rival's captured registers are actually good for, the
  evidence-tag taxonomy, legitimate-candidate tests (instruction/pass/call/load/buffer
  deleted, with the issue-budget check), the measured-memory-floor closure, the
  gap arithmetic, the stale-document rule, and six anti-patterns that each produced a
  real retraction.

Also updated the same day: `~/tinygrad/AGENTS.md` (measured prefill cohort + the
methodology notes), `~/oNPU/benchmark.md` (stale MiniCPM3 figures replaced and the new
batched-pack lever + memory floor recorded), and the evidence directories
`analysis/minicpm3/prefill/batched-pack-ab/` (ABBA + BITEXACT_PROOF) and
`analysis/minicpm3/prefill/pack-real/`.

**The measured apparatus conclusions this snapshot exists to preserve:**
1. Report host and device in separate tables, each containing the competitor; a device
   win hid a host loss for several rounds because the phases were merged.
2. A forecast row derived from `floor / target_efficiency` is `WITHDRAWN` and counts
   zero. Only a deleted instruction, pass, call, load or buffer counts.
3. `bit-exact` here means identical `generated_ids` against the recorded oNPU
   reference — **not** agreement with tinygrad FP32 and **not** with RKLLM (which
   emits no token ids). It is a regression gate, not an external-oracle match.
4. Never compare a fresh number against a rival figure from another cohort.
