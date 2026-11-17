# FP16 NPU MLA prefill attention — wiring bundle (apply order + A/B recipe)

Two half-patches, disjoint files, both vs `/home/orangepi/tg-exp-stream`:

| half | files | apply |
|---|---|---|
| `mine/` (npu-fuse) | NEW `tinygrad/llm/kernels/rockchip_mla_npu_attn.py`; `tinygrad/llm/model.py`; `tinygrad/llm/kernels/rockchip_mla_attention.py`; NEW `test/runtime/test_rockchip_mla_npu_attn.py`; NEW `scripts/mla_npu_attn_numeric_report.py` (+json) | `files/` copies, or `patches.diff` |
| `stream/` (stream-diag) | NEW `tinygrad/runtime/support/rockchip_mla_npu_pack.{py,c}`; `tinygrad/llm/kernels/rockchip.py`; `tinygrad/runtime/ops_rockchip.py`; `tinygrad/llm/kernels/rockchip_replay.py`; NEW `test/runtime/test_rockchip_mla_npu_pack.py`, `bench_rockchip_mla_npu_pack.py` | `files/` copies (diffs are vs their branch), see `stream/README.md` |

Apply order: **stream first, then mine**. HARD merge set (the arm cannot run without both):
1. `stream/files/tinygrad/runtime/support/rockchip_mla_npu_pack.{py,c}` (new) — my hook imports this,
   so without it the first prefill attention call raises `ImportError`.
2. `mine/` files (`rockchip_mla_npu_attn.py` new, `model.py`, `rockchip_mla_attention.py`).
The three ABI/plumbing files (`tinygrad/llm/kernels/rockchip.py`,
`tinygrad/runtime/ops_rockchip.py`, `tinygrad/llm/kernels/rockchip_replay.py`) are **HARD for the
win** and must be applied together: without the replay row-major exemption native prefill capture
fails (`unverified matrix weights`) and the arm falls back to the non-native path — measured 2q TTFT
**2548 ms vs 1695 baseline** (a regression), and a partial ABI merge raises at plan construction
because `rockchip.py` emits descriptors 9/10 an unpatched `ops_rockchip.py` cannot parse. With the
full set, QK/PV are ABI 10 (no scans) and the expansions ABI 9 (no rhs scan). The earlier
"without the ABI set the arm runs ABI-8 with scans at −373" wording is **superseded**: −373 is only
a conservative cost-margin headline that includes the scan term, not an achievable shipping
configuration; expected wired arm is **−389 ms**. Canonical hashes: `merged/MANIFEST.md`.
**ABI-10 trust assumption:** `validate_finite=False` skips the replay all-finite checks, so the K/V/P
payloads are trusted (they come from our own pack kernels on finite model data); covered by the
quality gate Q1–Q4 + numeric bound, plus the one-time `test_pack_outputs_all_finite` smoke test
(post-window).
Combined tree used for the hardware window: `/home/orangepi/tg-exp-attnnpu` (17 CPU tests pass in the
pre-window state; ruff clean on my files).

## What the flag changes
`ONPU_ATTN_FP16_NPU=1` (default OFF, env only): on MiniCPM3-4B MLA blocks with prefill rows>1 and
geometry (40 heads, kv_lora 256 + rope 32, v 64, ctx<=512, capacity 128, captured start_pos==0) the
prefill attention + the two absorbed CPU projections are replaced by:

```
expansions (per layer, static ABI-9 FP16 grouped plans):  c_kv @ W_kb -> k_nope,  c_kv @ W_vb -> v
QK (dynamic ABI-10 FP16 grouped plan):  q(40,128,96) @ [k_nope|k_rope]^T -> scores
exact-order causal softmax -> FP16 P            (CPU, shipped fused-kernel arithmetic)
PV (dynamic ABI-10 FP16 grouped plan):  P(40,128,128) @ v -> context
unpack -> token-major (128,2560) f32 -> existing attn_output INT8 linear
```
4 NPU submits/layer (2 expansion + QK + PV) = **248 submits/prefill** (932 baseline profile submit
events), 9,920
tasks, 4 plans × 40 tasks (14/13/13 per core, core_mask 0x7), 108-word bodies, 35,840 cmd bytes/plan.
Decode is untouched (exact FP32 CPU MLA); flag off produces a byte-identical graph. MVP limitation:
single full prefill chunk (rows==capacity==128). Under TinyJit capture the token dim and `start_pos`
are symbolic, so the hook (a) validates only concrete/max_shape extents, (b) normalizes a symbolic
`rows` to `capacity`, and (c) treats a *symbolic* start as the first chunk (resolvable nonzero start
falls back). Do not run the FP16 arm with prompt>128 or chunk_size<128: the captured prefill graph
would then be replayed with start>0 and mis-attend (single-chunk plans). Post-window follow-up: add a
hard runtime trap on start!=0 (fail loud) or chunked-expansion support.

## Hardware A/B recipe
Same as `scripts/probe_prefill_deepk_ab.sh` arm A2 (winning stack env), with:
```
tree: /home/orangepi/tg-exp-attnnpu
extra env: ONPU_ATTN_FP16_NPU=1
(keep --cpu-mla-attention; do not set ONPU_MLA_LEGACY_Q; no new CLI flag)
```
Expected signatures of a working arm: profile submit events 932 → ~1180 (the 932 baseline's
captured/native NPU-label counts are 934; the two-call difference is unresolved); routed labels per layer
`rockchip_grouped_40_128_64_256_3` ×2 (expansion), `rockchip_grouped_40_128_128_96_3` (QK),
`rockchip_grouped_40_128_64_128_3` (PV); TTFT ~1684 → **~1311 ms central** (verifier-corrected model:
−373 ms conservative, range −303…−465 per `../REPORT.md` §4). The 4-worker raw-C pack numbers are a
future optimization, NOT wired in this arm. The FP16 arm's `generated_ids` will differ from the old
recorded reference — expected. Canonical numbers/provenance: verifier
`analysis/minicpm3/prefill/attn-npu/verify/QUALIFICATION.md` (commit 93d00bf).

## Quality gate (authorized basis: new reference + quality parity)
Use the verifier's harness (read-only): `analysis/minicpm3/prefill/attn-npu/verify/QUALIFICATION.md`
Q1-Q4; `verify/capture_logits.py` captures per-step logits/ids for the FP32-reference arm and the
FP16 arm; `verify/quality_harness.py --logits` implements the gate (no top-1 flips; max|dlogit| <
0.5×min top1−top2 margin; held-out prompts; simulation bound). The FP16 path's attention-output
INT8 transition is **not** exact (1.2–1.8 % of codes shift by 1 LSB; attention max err 1.9e-3), so the
logits gate is the acceptance criterion. After acceptance, record the FP16 arm's ids as the new
reference.

## Cost model (corrected after independent audit)
Removed: CPU fused MLA attention 553.0 + absorbed projections 255.7 + value-projection transpose 27.0
= **835.7 ms/prefill**.
Added (measured, production pack module single-threaded): packs 4.005 ms/layer + transfers 1.01 +
syncs 0.12 = 318.4 ms/prefill; NPU device +128 ms (expansions 54 measured; QK/PV ~74 extrapolated from
the Qwen3 NPU-attention probe — largest uncertainty, +30 % keeps GO). Net **−389 ms central**
(−351 pessimistic, −480 with future 4-worker packs). Detail + provenance: `../REPORT.md` §4.

## Hardware results (clean, uncontended) + pool fix — STATUS FINAL
**FINAL: clean replicate set TTFT 1289.2095 / 1305.3700 / 1319.6836 ms, median 1305.4** on the debug-stripped tree (`arms/CLEAN-C1` / `CLEANED-CONFIRM` / `PAIRED-C2`, trial 3; the confirmation arm
1305.37 ms with identical ids [1544,59324] hardware-proves the debug strip is behaviour-neutral), decode
6.020–6.021 tok/s
unchanged, 1180 prefill submits (932 profile submit events + 248 attention), label sum 1282.8 vs A2 1738.1; same-session
baseline 1695–1749 ms; RKLLM in-session warm 1467.5/1524.4 ms (recorded reference 1461.6) →
**delta ≈ −172…−178 ms, prefill ~+12 % faster than RKLLM**. Softmax pack 338.30 → 87.34 ms (pool),
expansions 92.42, QK 31.66, PV 24.84, copies 79.89+63.83. Contented preliminary 1310.8
(`arms/ATTN2-2s`) discarded; first arm 1543.46 (`arms/ATTN2-2r`). Non-native fallback evidence
(`arms/ATTN2-2q` trial 3: **2548.1535 ms**) proves the replay/ops/rockchip 3-file set is HARD for the
win. Final set is debug-stripped (`debug-strip-{attn,ops}.diff`, behaviour-neutral), pending one
Lead confirmation arm; hashes in `merged/MANIFEST.md`.
## Hardware arm 1 (measured) + pool fix (integrated 2026-11-10 evening)
First arm ran end-to-end on this tree with `ONPU_ATTN_FP16_NPU=1`: candidate TTFT 1543.5 ms vs A2
baseline 1695–1749 ms same-session; removed CPU fused attention 564.6 + projections 273.9 ms; profile
label sum 1531.1 ms at 1180 submits; decode unchanged. Remaining gap to warm RKLLM 1467–1524: ~20–76
ms, entirely the single-threaded softmax pack (`CPU:mla_npu_softmax_pack` 338.30 ms / 5.46 per layer).
**Pool fix now integrated** (files: `tinygrad/runtime/support/rockchip_mla_npu_pack.py` +
`tinygrad/llm/kernels/rockchip_mla_npu_attn.py` + tests): `mla_npu_pack_prob(scores,start,rows,
pool_address=0)` dispatches 40 independent heads 10/10/10/10 through `pool.prefill_address`
(`parallel_dispatch`, EBUSY serial fallback); `MLANPUAttention` passes
`pool.prefill_address if pool and pool.active else 0` from `configure_prefill`. Default 0 = shipped
serial path (byte-identical); flag still default-OFF. CPU evidence: 20 tests pass including
pool-vs-serial byte-exact (`test_prob_pool_dispatch_byte_exact`) and finite smoke; pool dispatch
counter increments per call. Expected next arm: softmax 338 → ~85–100 ms/prefill ⇒ TTFT
**~1290–1310 ms** ⇒ beats warm RKLLM by ~160–230 ms. Other four packs do not yet accept a pool
address (next candidates: pack_v 23.8, unpack 18.7 ms). Also folded into the merged module: Lead's
exp2 |x|≥125 guard/slow path (was missing stream-diag's `mla_exp2v`), and
`ONPU_MLA_NPU_PACK_CHECK` (debug/validation only). Exact diffs:
`mine/post-pool/{attn-module-pool.diff,pack-module-pool.diff}`; pre-change snapshots:
`mine/pre-pool/`.

## Independent verification (minicpm-prefill, `pack/README.md`)
All 6 pack APIs byte-exact vs an independent numpy reference at production geometry (0 mismatches over
3,604,608 elements, incl. causal masks/zero tails/leading-singleton views; `#pragma STDC FP_CONTRACT
OFF` effective; their reference reproduces the shipped `rockchip_exp2_vector` fast path plus the
checked slow path for |x|≥125/±inf/NaN and byte-matched across score spreads sigma=1/6/20, so the
finite-scores guard is explicit/cheap). Same-session kernel cost 3.93–4.06 ms/layer → host 314–322 ms/prefill → delta
**−370…−378 ms**, TTFT ~1306–1314 ms (headline −373 sits inside). #1 post-arm optimization (NOT
wired): parallelise just the softmax pack over head groups (62 % of pack cost; 2521 µs vs 1266 µs
4-worker C) → ~118 ms/prefill, delta ≈ **−496 ms / TTFT ~1188 ms**. Preferred route is **graph form +
in-kernel pool dispatch** (`pool_address` parameter on the pack API + the `softmax_pool_callback` /
`parallel_dispatch` pattern already used by `rockchip_mla_softmax`; 10/10/10/10 head groups, byte-exact
by per-head independence) — no CPUProgram/replay special-case. Fallback: SIMD single-thread `prob`/`v`.

## Tests / verification artifacts
- CPU: `DEV=CPU ROCKCHIP_TEST=0 pytest test/runtime/test_rockchip_mla_npu_pack.py test/runtime/test_rockchip_mla_npu_attn.py -q` (17 pass in the frozen tree).
- Pack layouts: verifier reproduced byte-exact (3,604,608 elements); my original self-check
  `../attn_pack_bench_check.c` + `../verify_attn_pack_layout.py` also PASS with `-ffp-contract=off`.
- Register plans: descriptors match `../plan_dump.json` (m/n/k/groups/tile/cores/version; 108+4
  words → 35,840 cmd bytes/plan; 40 tasks = 14/13/13; 248 submits / 9,920 tasks arithmetic).
- Numeric (staged, see `../scripts_staged/`): `mla_npu_attn_softmax_parity.py` compares the shipped
  `mla_npu_pack_prob` against the tree's real `rockchip_cpu_mla_softmax` kernel (CPU-only) — pending
  after the hardware window; `mla_npu_attn_numeric_report.py` output is the simulation bound used by
  the verifier's Q4.

## Failure modes to report to npu-fuse (tree frozen during the window; one-line patches only)
0. `ValueError: eval failed to be a single number ... (toks!=128)` → a symbolic-extent comparison in
   the hook guard; the shipped hardware-window fix validates via max_shape and normalizes symbolic
   rows/start (Lead patch + npu-fuse follow-up, both in the tree).
1. `RuntimeError: ONPU_ATTN_FP16_NPU=1 but no eligible MLA transformer block` → configure did not see
   CPU half MLA weights or `--cpu-mla-attention` was off.
2. `UnsupportedReplay` / assertion at the first eager prefill call → capture/replay of the per-forward
   dynamic RHS plans; stream-diag owns `rockchip_replay.py` (send the exact traceback text).
3. No submit-count change with the flag on → flag did not reach configure (env not exported into the
   arm) or hook geometry guard returned None (inspect `start_pos` resolution / rows).
4. Wrong-shape/`ValueError` in a `mla_npu_pack_*` call → paste the exception; my hook accepts both
   `(..., capacity)` and `(...,)` pack signatures via a TypeError fallback.
