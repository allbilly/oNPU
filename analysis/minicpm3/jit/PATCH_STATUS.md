# ONPU_DECODE_HOST_FAST for MiniCPM3-4B (task-14, jit-trim)

## 1. Patch status: applies to the current stack, no code change needed for MiniCPM3

Patch: `/home/orangepi/oNPU/analysis/jit-trim/jit-trim-host-fast-20261110.patch`
(sha256 `3f9b3bb7fc4aeb4199507ead3a61de101700d061d129ace8fd8b2389ae946e24`)

Base tree `/home/orangepi/tg-exp-stream` (verified 2026-11-10 05:20, unchanged since the patch
was generated; these are the exact bases the hunks apply to):

```
7e91838fb3f3593661d771459775ef3e2811ba1038c58f06c9d5c359cac0bec8  tinygrad/engine/jit.py
5edd1f30ce74538bdd716478c0146bb893dbc2ae0f6dab54dbd78ae3801bc23b  tinygrad/llm/model.py
3797ed8eb3cffd60b56c0c4a740e913d1ff68f32138c26631e01a0af271d5be1  tinygrad/llm/kernels/rockchip.py
```

`patch -p1 --dry-run` from the tg-exp-stream root: **all 9 files apply cleanly** (3 sources +
2 test files + 4 scripts). No MiniCPM3-specific source edit is required: all three sub-flags
are model-agnostic, and the one model-shaped piece (the phase-write loop) is strictly larger
on MiniCPM3 than on ChatGLM.

Tests/evidence already in the patch (ChatGLM): 20 new tests pass, 115 existing JIT/model
goldens pass, ruff + py_compile clean, closed-loop CPU A/B on the real generate loop
`0.8733 -> 0.7608 ms/token (-112.6 us/token, ids identical)`.

## 2. Per-sub-flag applicability to MiniCPM3 decode

| sub-flag | applies? | why / what the probe should confirm |
|---|---|---|
| `ONPU_JIT_INPUT_CACHE` (jit.py) | yes, model-agnostic | decode calls the same `_TinyJit` with `(token_tensor, bound start_pos)`; the template is keyed on the input UOps, so it hits whenever the token UOp is the stable captured return tensor. MiniCPM3's token tensor comes from the same CPU `gpt2_argmax` path (`CPU:gpt2_argmax` is in the MiniCPM3 decode label census), so `_fast_token_int`'s CPU-buffer fast path applies. The probe's `prep_argument_signatures` reports the real MiniCPM3 signature and `calls_per_token.prep`. |
| `ONPU_GENERATE_FAST` (model.py) | yes, model-agnostic | `_fast_bind_var` (same hash-consed UOp as `bind()`), memoized `v_toks.bind(1)`, cached live-host memoryview token readback, skip no-op `realize()`/`contiguous()`. MiniCPM3's recipe has `ONPU_CPU_TOKEN_INPUTS=1`, but the decode iteration still passes the JIT's returned token tensor (`inp = out`), exactly as ChatGLM; prefill chunk views are untouched. |
| `ONPU_HOST_PHASE_FAST` (rockchip.py) | yes, and it saves ~2.6x more | `layers=435` for MiniCPM3 vs 197 for ChatGLM, so the skipped per-token writes are 2x435 instead of 2x197. Measured 2x197 writes + 28-block scan = 9.06 us; per-layer write ~46 ns -> MiniCPM3 ~20 us writes + ~3-4 us scan = **~23 us** vs 9 us for ChatGLM. |
| phase-skip safety on MiniCPM3 | LOW risk | The skip only engages when the selected decode JIT has `captured is not None and captured.warmed`, i.e. the fixed native replay is executing: no UOp graph is being built. Every `.phase` read in the tree is inside a graph-construction `__call__` / `_tiles_for` (`rockchip_int8.py:478`, `rockchip.py:219/246/288/332/352`, `rockchip_mla_projections.py:42`, `rockchip_gelu_ffn.py:581`, `rockchip_swiglu_ksplit.py:241`); the exec path executes pre-built programs. MiniCPM3's CPU MLA projection/attention work is captured in the replay (labels `CPU:rockchip_cpu_mla_projection` 124 calls/token, `CPU:rockchip_cpu_mla_qk/pv` 62 each appear inside the replay profile), so it is not a Python-per-token path that could read `.phase`. Any capture, re-capture, or unwarmed call takes the original path. Bit-exactness cannot change: no arithmetic is touched, only attribute writes are skipped. Hardware A/B still required to confirm (a CPU test cannot construct an NPU-captured replay). |

## 3. Expected ms/token for MiniCPM3 (from measured CPU piece costs)

| piece | ChatGLM-197L measured | MiniCPM3 estimate (435L) |
|---|---:|---:|
| phase writes + projection scan | 9.06 us | ~23 us |
| `_prepare_jit_inputs` (template vs full) | 54.4 us saved | 54.4 us saved |
| token readback `int(out.item())` | 31.7 us saved | 31.7 us saved (same CPU token path) |
| `v_start_pos.bind` fast | 12.9 us saved | 12.9 us |
| `v_toks.bind` memoized | 12.8 us saved | 12.8 us |
| no-op realize + contiguous | 13.2 us saved | 13.2 us |
| **total (closed-loop measured ChatGLM: 112.6)** | | **~127 us/token ~= 0.13 ms/token** |

Effect: 5.309 -> ~5.312 tok/s (**+0.07%**). This is margin, **not** the 11.6 ms lever; it is
listed as default-OFF exactly because its size is below a single-token noise floor.

## 4. Where the 11.6 ms can be, ranked, and the cheapest fix for each

The probe (`PROBE_COMMAND.md`) decides between these in one run; numbers below are the
*expected* magnitude from ChatGLM scaling, not measurements for MiniCPM3.

1. **`NativeReplay.valid()` guard walk (no fast-valid in the recorded recipe).** MiniCPM3
   decode has 438 submits/token vs ChatGLM 171, and 435 layers vs 197 -> more plans,
   weight_guards and output guards. ChatGLM's walk was 0.425 ms; scaled ~2.5-4x this is
   **~1-2.5 ms**. Cheapest fix: `ONPU_REPLAY_FAST_VALID=1` (already in the tree, model-agnostic,
   bit-exact epoch-gated verdict; measured 0.425 -> 0.018 ms on ChatGLM). This is one env flag,
   zero risk; A/B it before any code work. (Overlaps task-11 item 3 - same recommendation.)
2. **Label-sum vs profiled-wall accounting.** The recorded 174.22 ms is a sum of per-call
   labels from a *profiled* replay; the 185.86 ms harness is *unprofiled*. MiniCPM3's replay
   has ~3870 calls/token (vs ChatGLM 1423), each profiled call paying 2 clock_gettime + C
   bookkeeping (~1.2 us/call on ChatGLM's measured 1.5-2 ms / 1423 calls) -> **up to ~4.6 ms**
   of the 11.6 could be the profiled/unprofiled mismatch, not real per-token work. The probe's
   `label_census.untimed_inside_replay_ms_per_token` measures this directly. Cheapest "fix":
   accounting correction (re-baseline the harness against a profiled wall), no code change.
3. **Per-token JIT/replay Python overhead that scales with replay size.** `NativeReplay.__call__`
   pointer building, `_copy_scalar_input` for each JIT input, `_TinyJit` checks. ChatGLM
   `input_copies` 0.115-0.14 ms for 1 input; MiniCPM3 has `direct_inputs=252` recorded in the
   native instance, so if the decode JIT really passes several inputs the per-token copy cost
   can be **several ms**. Probe keys: `per_token_ms.input_copies`, `native_pre`,
   `calls_per_token`. Cheapest fix if large: cache/reuse the scalar snapshot buffer (same bytes,
   no arithmetic change) or reduce JIT input count.
4. **Executor-fallback tokens.** ChatGLM had 3/124 fallbacks. Each fallback token runs the
   ordinary executor instead of the replay. If MiniCPM3 has many (probe
   `executor_fallback_tokens`), find the invariant that invalidates `valid()`; a real fix is
   model-agnostic and can be worth several ms. Needs the probe count first.
5. **Hidden host work outside the replay** (lazy realize left outside the captured graph).
   Probe `embedded_in_pieces_ms.kernel_exec_outside_replay` + `schedule`/`realize` counters.
   If nonzero, the cheapest structural fix is to hoist that work into the captured graph
   (weight materialisation) or cache it; my host-fast patch already skips the no-op
   realize/contiguous/token-readback cases if that is what it is.
6. **The model-agnostic session-3 NPU levers** (not mine, but they are the biggest known win
   class): block-order `ONPU_BLOCK_DOMAIN_ORDER=1` (ChatGLM 2.4 ms) and submit merge
   `ONPU_MERGE_SUBMITS=2` (~1.5-2 ms). MiniCPM3 has 438 submits/token, so merge potential is
   larger; both need the task-11 capture analysis / A/B first.
