# Reviewed branch reproduces the benchmark (2026-11-10, round 14)

After syncing the 7 missing source files (L1 MLA projection + MiniCPM3 host
fusions) the reviewed branch `codex/decode-parity-20261110` is source-complete
relative to the measured tree, and it reproduces the benchmark from its own tree:

- prefill probe from `/home/orangepi/tg-commit` with the full session-4 config:
  **TTFT 1682.1 / 1675.7 ms** (median 1678.9), decode 5.976 / 6.023 tok/s,
  generated ids `[59320, 0]` identical.
- the measured stack tree (`tg-exp-stream`) read TTFT 1683.9 / 1685.1 ms with the
  same config, i.e. the branch is within noise (slightly ahead) and reproduces
  the claimed performance.
- branch: 22 commits / 171 files, +20943/-406, tree
  `5a8aedd43cda003759af034f08ad075d87411597`; the 22-patch export applies cleanly
  to base `3a1b2e1c9` and reproduces that tree exactly (git am replay).
