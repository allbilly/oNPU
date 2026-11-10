# Session-3 commit preparation (2026-11-10)

The ChatGLM3-6B INT8 decode win is committed/prepared in two places: the project
repo (oNPU) and the main tinygrad repo (as a review branch, NOT merged or pushed).

## 1. oNPU repo (`/home/orangepi/oNPU`, origin github.com/allbilly/oNPU)

Session-3 series (after the session-2 parity commits `c3ef916`/`333d8dd`):

| commit | what |
|---|---|
| `8bdc0a4` | perf(decode): block-order lever + soak-v17 artifacts + session-3 benchmark-tree backup |
| `6eff163` | docs(progress): clean soak-v18 confirmation (PASS all gates, +1.15%) |
| `c622720` | bench(tools): IOMMU-domain/submit-cost/external-overhead probes + verify/audit tooling |
| `51c4128` | analysis(attention): QK two-position pairing + fused post-attention quantize drops |
| `6a106f4` | analysis(host): task-10 norm/FFN host-fusion snapshot (3 default-OFF flags) |
| `7c967cf` | analysis(copies): task-7 device-copy census + touch-instead-of-memcpy flag |
| `1bf3376` | analysis(jit): task-6 decode-loop external-overhead decomposition |
| `58a0f88` | analysis(npu): task-8 NO-GO - NPU-side SwiGLU cannot be bit-exact |
| `6161c13` | audit(verifier): final independent audit updates |
| (next) | analysis(jit): rebased host-fast patch; chore(patches): main-tree commit series export; docs |

## 2. Main tinygrad repo (`/home/orangepi/tinygrad`)

Branch **`codex/decode-parity-20261110`**, based on `oNPU` HEAD `3a1b2e1c9`,
built in the separate worktree **`/home/orangepi/tg-commit`** so the dirty main
working tree (48 tracked + untracked files of other pending work) is untouched.

21 commits, 171 files, +20644/-395:

| commit | files | what |
|---|---|---|
| `1466458a8` | 21 | feat(rockchip): shared worker pools, replay and INT8 core from the verified worktree |
| `23957a56c` | 17 | feat(rockchip): MLA/MiniCPM, recurrent/RWKV and alternate model kernels |
| `da06651ef` | 105 | test(rockchip): accumulated runtime/model tests and fixtures |
| `35aa8ae25` | 20 | docs(rockchip): accumulated backend notes |
| `a3f9fb4da` | 2 | perf(rockchip): merge adjacent independent decode submits into one ioctl |
| `12616d56a` | 2 | perf(rockchip): epoch-gated fast path for the native-replay guard walk |
| `4c04ae856` | 5 | perf(rockchip): prepared INT8 QKV dequant+partial-rotary+KV-cache kernel |
| `922bbad8d` | 3 | perf(rockchip): fuse the decode FFN/down host chain into the raw SwiGLU pack |
| `d0fc42b22` | 1 | perf(rockchip): block-major weight placement removes the IOMMU domain switches (the winning lever; its message quotes soak-v17 +1.72%, which is the median over the **accepted** pairs [2,3] — pair 1 was rejected on a 5 °C start gap, so v18 is the valid standalone cohort) |
| `582b25649` | 1 | docs(agents): AGENTS.md — session-3 status, ChatGLM decode qualified, MiniCPM3 remaining |
| `61a2bf6a0` | 1 | docs(agents): MiniCPM3-4B decode parity status (0.9979, −0.21%) and prefill blocker |
| `9e6335f6f` | 3 | perf(rockchip): head-blocked MLA decode kernels (ONPU_MLA_HEAD_BLOCK) + MiniCPM3 decode win |
| (13) | 1 | docs(agents): correct the MiniCPM3 prefill figure to the latest soak (−22.0% TTFT) |
| (14) | 2 | perf(rockchip): extend head-blocked MLA kernels to the prefill rows (−3.4% TTFT) + AGENTS prefill status correction |
| (15) | 3 | perf(rockchip): fuse MLA qk + exact softmax for prefill (ONPU_MLA_QK_SOFTMAX, −2.8% TTFT) |
| (16) | 1 | docs(agents): MiniCPM3 prefill status — qk+softmax fusion, TTFT 1799 ms |
| (17) | 3 | perf(rockchip): fuse the MLA weighted value into the prefill attention kernel (−86 ms) |
| (18) | 1 | docs(agents): MiniCPM3 prefill — full attention fusion, TTFT 1706 ms |
| (19) | 3 | perf(rockchip): fused MLA query split kernel (q_nope + rotated q_rope in one pass) |
| (20) | 1 | docs(agents): MiniCPM3 prefill — fused query split, TTFT 1684 ms |
| (21) | 1 | diagnostics(replay): opt-in ONPU_REPLAY_DUMP_DTYPES call dump (label→tensor mapping) |
| (22) | 7 | perf(rockchip): MiniCPM3 host stack sync — L1 blocked MLA projection + FFN/group-pool/norm-quant host fusions (branch now source-complete vs the measured tree) |

Reproduce/export: `git format-patch 3a1b2e1c9..codex/decode-parity-20261110`
is saved in `patches/tg-main-tree-20261110-commits/` (21 patches).

### Verification of the branch (done before export)

- Final tree of the 6 levers is **byte-identical to the measured stack tree**
  `/home/orangepi/tg-exp-stream`:
  `rockchip.py 3797ed8e`, `rockchip_replay.py 0b3fd59c`,
  `rockchip_qkv.py b12d8a7c`, `rockchip_int8.py 5c1d98f4`,
  `model.py 5edd1f30`, `rockchip_gelu_ffn.py 84ad3268`.
- Full-tree comparison vs the measured tree: no differences for **tracked
  files**; the measured copy also holds untracked extras that are untracked in
  the repo itself and therefore cannot be in the branch. The only deliberately
  omitted test is `test/stream/test_rockchip_replay_fast_valid.py`: it targets
  the unshipped epoch-variant fast-valid and, while it *collects* (15 tests),
  fails at runtime with `KeyError: 'ONPU_REPLAY_FAST_VALID'`, so it is not
  shipped.
- CPU goldens (same selection on both trees, `DEV=CPU ROCKCHIP_TEST=0 -n12`):
  branch 120 passed / 7 skipped / 8 subtests / 1 failed; the measured tree has
  exactly the same single failure (`test_fast_valid.py::test_flag_off_is_byte_identical_to_today`,
  a pre-existing mock-fixture quirk: the same 12 passed/1 failed there). Hardware
  exactness evidence is the soak-v18 64-token bit-identical ids on every trial.
- ruff on the 6 changed files: 2 errors, both pre-existing in the measured tree
  (`rockchip_gelu_ffn.py` f-string/line-length reported by a ruff that assumes
  py3.11 syntax); no new lint.

### How to review / merge (the main working tree is dirty - do not force)

```
cd /home/orangepi/tinygrad
git log --oneline --stat 3a1b2e1c9..codex/decode-parity-20261110     # review
git diff 3a1b2e1c9..codex/decode-parity-20261110 -- tinygrad/ extra/  # code only
```
To integrate later: park/stash the dirty main working tree first (it has
uncommitted work on the same files), then either `git merge --ff-only
codex/decode-parity-20261110` (branch is a direct descendant of `3a1b2e1c9`) or
apply the saved format-patch series anywhere. Nothing was pushed.

## 3. What is NOT in the commits (deliberately, opt-in and unsoaked)

The remaining default-OFF levers built this session are delivered as patches +
CPU tests in `analysis/`: `ONPU_NORM_QUANT_DECODE`, `ONPU_HOST_REALIZE_NORM_WEIGHTS`,
`ONPU_FFN_DOWN_MERGE` (host-fuse), `ONPU_CPU_ATTN_QK_PAIR` + `ONPU_CPU_ATTN_FUSE_Q8`
(host-attn), `ONPU_REPLAY_TOUCH_OUTPUTS` (copy-trim), `ONPU_DECODE_HOST_FAST`
(jit-trim), plus the task-8 NO-GO report. They are the next round's margin for
ChatGLM3 (or the MiniCPM3 work now starting) and stay out of the reviewed series
until hardware-soaked.

### Patch-series replay validation (done)

Applied with `git am` to a fresh worktree at base `3a1b2e1c9`: all 21 patches
apply cleanly (one pre-existing whitespace-at-EOF warning), and the resulting tree
hash `5a8aedd43cda003759af034f08ad075d87411597` is **identical** to the branch tree
(22 commits / 171 files, +20943/-406). So the exported series reproduces the
reviewed branch byte-for-byte from the committed base.
