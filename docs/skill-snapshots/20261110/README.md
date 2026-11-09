# Skill snapshot — 2026-11-10

Snapshot of the installed oNPU skill (`~/.codex/skills/onpu-rkllm-performance/`)
after the session-3 updates, kept here because the skill directory is not a git
repository.

Updated in this snapshot:
- `SKILL.md`: current local status line (ChatGLM3-6B decode qualified, MiniCPM3-4B
  the only remaining target), the IOMMU-domain-switch and per-ioctl-submit-cost
  findings under "Decode parity", the pre-warm/I-O-isolation steps in the paired
  measurement protocol, and the closing instruction that one model improving does
  not complete an all-model objective.
- `references/local-evidence.md`: "November 10: ChatGLM3-6B decode qualifies —
  one model remains (MiniCPM3-4B)" with the soak-v18/+1.72% numbers, the decisive
  block-order lever, the shipped env list pointer, commit/branch state, the
  remaining-target budget and the operational lessons (I/O fragility, pre-warm,
  profiled-vs-unprofiled timing).

Also updated the same day: `~/tinygrad/AGENTS.md` (repo instructions) and the
oNPU docs `benchmark.md`, `plan.md`, `chatglm.md`, `CHATGLM_DECODE_ANALYSIS.md`,
`progress.md`, `docs/benchmark-model-status.json`.
