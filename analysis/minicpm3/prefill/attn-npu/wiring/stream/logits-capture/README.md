# Native per-step greedy-logits capture for the FP16-NPU-attention quality gate

Owner: stream-diag. Work tree: `/home/orangepi/tg-exp-mlaproj`; baseline `tg-exp-stream`.
Env-gated; flag OFF = byte-identical behavior (only two unused TinyJit attributes are added).

## What it does

`--logits-out <prefix>` on `extra/rockchip/benchmark_inference.py` keeps the **JIT path**:
`Transformer.__init__` adds `logits_prefill_jit`/`logits_rollout_jit` (TinyJit of
`self.logits`), `rockchip.configure`'s existing `in_phase` loop wraps them exactly like the
greedy jits (same phase, same native-replay prefill variants), and `Transformer.generate`
takes an env-gated branch (`ONPU_CAPTURE_LOGITS=1`, set automatically by `--logits-out`)
that, per generated token, runs the production logits JIT, copies the last-token logits to
NumPy and argmaxes them in Python with the same `model.rockchip_greedy`/`argmax` the greedy
path uses. No eager/JIT=0 fallback; no graph or numeric changes.

## Output

One `npz` per measured (non-warmup) trial: `<prefix>.trial<index>.npz` containing
- `logits`: float32 `(64, vocab)` = prefill last-token logits (row 0) + 63 decode-step logits,
- `ids`: int64 `(64,)` generated ids (should equal the same build's plain run),
- `first_token_ms`: float.
Extra cost: one full-vocab CPU copy per token (~0.1-0.3 ms; capture runs only).

## Bundle split (per verifier request)

- `capture-only/` — the independent, reviewable capture patch: 3 diffs against the current
  `tg-exp-stream` (`tinygrad/llm/model.py`: 2 hunks; `tinygrad/llm/kernels/rockchip.py`: 1 hunk
  adding the two logits taps to the existing `in_phase` list; `extra/rockchip/benchmark_inference.py`:
  `--logits-out` flag + per-trial npz write). It contains **none** of the MLA projection-phase /
  ABI 9/10 work; that remains a separate patch (`wiring/stream/`).
- The top-level `files/`/`*.diff` in this directory are the earlier combined snapshot; use
  `capture-only/` for independent merge/validation.

## Behaviour notes for the protocol

- The capture branch **replaces the `ONPU_STATIC_PREFILL` / `greedy_uncached_jit` prefill
  variant with the dynamic prefill jit** (whenever `ONPU_CAPTURE_LOGITS` is set). Numerics are
  identical; the replay variant differs, so only use capture runs to compare logits, never
  for timing.
- **Timing warning:** capture-run `first_token_ms` includes the extra full-vocab CPU copy +
  argmax per token (0.1-0.3 ms/token) and one extra logits graph per step; it must NOT be used
  for the TTFT A/B. Only plain runs (no `--logits-out`) are timing evidence.
- Flag OFF (no `--logits-out`/`ONPU_CAPTURE_LOGITS`): the only difference is two constructed
  but never-called TinyJit attributes and two extra no-op iterations of the configure
  `in_phase` loop. Graph, launches, numerics and timing are unchanged.

## Usage (after this patch is merged into the target tree)

```
--logits-out /tmp/minicpm/<arm>        # keep the exact prefill probe flags/env otherwise
# e.g. the existing prefill probe recipe + --logits-out /tmp/minicpm/fp16npu
```
Then point `quality_harness.py --logits` at the npz (it has `logits` + `ids`).
Capture both builds (FP32 absorbed reference and `ONPU_ATTN_FP16_NPU=1`) with identical
flags.

## Validation plan (accepted list from verifier; queued for "window closed")

(a) capture `ids` == plain-run `ids` for the same build;
(b) per-row argmax(`logits`) == the corresponding generated token;
(c) row count == tokens (64 for the MiniCPM3 recipe);
(d) cross-check one build: native JIT-path capture vs verifier's JIT=0 capture, logits
    bit-identical (max|d| = 0).

(a)-(c) will be run on the tiny CPU model immediately after the Lead's window closes.
Important: the tiny model does NOT exercise the MiniCPM3 MLA attention geometry gate
(40 heads / ctx 512 / npu MLA), so (d) must be done on **MiniCPM3 itself**, in one hardware
window and on the SAME build: one plain `--logits-out` capture run and one JIT=0 eager-hook
capture run with identical prompt/flags. I own no hardware; the Lead/verifier must run that
pair. Until (d) passes, the JIT=0 hook stays the protocol of record.

## Status

Text-complete capture-only patch built from the clean baseline; syntax-checked only (Lead
hardware window active: no pytest/compiles).
