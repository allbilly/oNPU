# task-28: independent audit of the FP16 MLA-attention pack/ABI semantics + isolated device probe

Updated 2026-11-10 19:25 (timebox close).

Owner: stream-diag. Started 2026-11-10 18:25.


## VERDICTS (final for this timebox)

| item | verdict | evidence |
|---|---|---|
| 1 pack/ABI semantics | **OK** | `pack_grouped_weight` = N16K32-blocked `(G,N/16,K/32,16,32)`; plan fields rows/columns/depth; device `out[g]=lhs[g]@W[g]^T` (row-major LHS/out, blocked RHS); ABI 9 vs 10 layout-identical (only version/dynamic/skip flags differ); no static-binding staleness path found. |
| 2 four packs + unpack | **OK (strong)** | Empirically certified against real device stages from `/tmp/minicpm3-attn-dump-v4` (blocks 0/1/61): dumped `scores == qa @ deblock(ka)^T` rel 2e-7..6e-7; `prob == guarded exact softmax(scores)` max\|d\| 2.44e-4; `ctx == prob @ deblock(va)^T` rel 1.4e-7..2.0e-7; `ka` nope part `== round_fp16(k_nope)` bit-exact; `deblock(va) == round_fp16(v_exp)^T` bit-exact; `exp_lhs` head-replication bit-exact; all stages finite. Verifier reproduced independently (commit c995658); minicpm-prefill reproduced with fixed comparator (`CERT_V4_DUMP.md`); npu-fuse certified the expansions against the checkpoint (rel 1e-7..2.6e-4) and block-0 CPU-exact FP32 reference vs dumped NPU ctx = rel RMS 5.8e-3 (fp16 class). Independent CPU-oracle script (`audit_packs_oracle.py`) remains unrun only because the Lead's window stayed exclusive. |
| 3 softmax side | **OK** | mask `end=start+r+1`, scale 1/sqrt(96) before max, checked two-path exp2, `+0` tail; certified on real data above. |
| 4 decode unaffected | **OK (static)** | flag OFF installs nothing; flag ON hook requires `max_shape[2]>1`; decode keeps exact absorbed path + unchanged cache store. |
| 5 probe | **DELIVERED** | `probe_h2_mixed_plans.py` (A eager-repeat / B native-replay-repeat / C block-like multi-chain / D +INT8 interleave, numpy check per iteration). Relevance now conditional: CPU_EMU arm decides precision-vs-side-effect first; if side effect/H2 confirmed, run the probe. CPU dry-run/`--dry-run` pending window release. |

## Stage-level outcome (joint with npu-fuse / minicpm-prefill)

No O(1) stage error was found at blocks 0/1/61: every device stage is internally exact and the
operands are correct; block-0's ctx error vs the CPU-exact FP32 reference is 5.8e-3 rel RMS
(fp16 class, worst because block-0 scaled logits RMS ~212 with half the rows near one-hot). The
O(1) step-0 logit shift (A2 `d0_max=2.4994`) is therefore either 62-layer compounding of
fp16-class per-layer error, or an NPU-plan/pool side effect on the decode path. The decisive arms
are the staged debug-tree flags (`ONPU_ATTN_CPU_EMU`: normal ids => side effect; degenerate =>
precision compounding; then `ONPU_ATTN_NO_SOFTMAX_POOL`). A1 (`a1_check.py`) + v5 dump
(runner `aced8539…`, compare `b12068d1…`) gives the per-block rms_ratio arbiter (block 61 tells
constant-vs-amplified), and `DUMP_V4_STAGE_CERTIFICATION.md` documents the harness fixes needed to
get there.

Debug findings relayed during the task: ASSERT/ASSERT2 stale copies; ASSERT3 freestanding-clang
`math.h` bug; ASSERT4 atexit `Pool not running` (pool shut down at exit — print in-process at the
second eager prefill or read the realised buffer via memoryview) plus tag-6 reference failing
`whole latent cache` validation. These are npu-fuse's to fix; none implicate the pack module.

 CPU-only; no edits to `/home/orangepi/tg-exp-attnnpu`,
`tg-exp-stream`, `tg-exp-decode-all`. Frozen set audited (manifest hashes):
pack `516d6f2f`, pack.c `e1a79c62`, `rockchip_mla_npu_attn.py` `dce81c87`,
`rockchip_mla_attention.py` `dd00c63e`, replay `bca7547f`, plus `rockchip.py` `ab47f92b` and
clean `ops_rockchip.py` `104c0161`.

Symptom being explained: FP16 build is fast (prefill 1305.4 ms provisional) but its 64-token greedy
output is a period-3 attractor `[1544, 59324, 73440, 73440, 1217, 73440, 73440, 1217, …]` vs the
FP32 reference `[59320, 0, 1345, 28191, …]` (`verify/QUALITY_STATUS_20261110.md`).

## Item 1 — what the pack/ABI semantics actually are (OK)

**`pack_grouped_weight(W)`** (rockchip.py:144): input `W[groups, N, K]` fp16; pads N,K to multiples
of 32; returns a **5-D N16K32-blocked payload** `(groups, N/16, K/32, 16, 32)` on ROCKCHIP. Its
meaning: `payload[g, nb, kb, i, j] = W[g, nb*16+i, kb*32+j]`. It is *not* row-major.

**Grouped plan fields** (`_grouped` descriptor `struct.pack('<8I', rows, columns, depth, cores,
groups, tile, 0x47524d4d, version)`): `rows=m` (rows of the LHS/out), `columns=n` (output columns =
RHS rows N), `depth=k` (reduction depth), `groups=G`, `tile` (max rows per streaming body).

**What the backend executes** (`RockchipGroupedMatmul.prepare`, ops_rockchip.py:320-390): one task
chain per group and row-tile; per group g:
- LHS address = `lhs.dma + g*m*k*2` → **row-major (m, k) fp16** (row_major ABIs; the `row_major`
  register block in `_matmul_body` selects the raw-row-major feature layout, not a blocked one),
- RHS address = `rhs.dma + (g % weight_groups)*n*k*2` → n*k fp16 consumed as the **N16K32 blocked**
  weight payload (same layout as `pack_grouped_weight`/our pack_k/pack_v),
- OUT address = `out.dma + g*m*n*4` → **row-major (m, n) f32**, so `out[g,m,n] = lhs[g] @ W[g]^T`.
- The four MLA plans: expansions `rows=128, cols=64, depth=256` (ABI 9 static); QK
  `rows=128, cols=128, depth=96` (ABI 10 dynamic); PV `rows=128, cols=64, depth=128` (ABI 10).
  QK k-order is nope(64) then rope(32) for both LHS and RHS; PV RHS is (v_dim rows, keys cols).

**ABI 9 vs ABI 10 are byte-identical in layout/semantics** — both set `row_major=True` → same
`_matmul_body(row_major=True)` body, same `prepare()` (same `b = rhs + (g%weight_groups)*n*k*2`),
same LHS/OUT addressing. They differ only in descriptor version, `dynamic_weights` (9: False,
10: True) and `skip_finite_checks` (10: True). Assessment: static-vs-dynamic cannot change
*interpretation*; a mixed-plan bug would have to be a lifetime/state effect, not an indexing one.

**Can a static ABI-9 weight binding go stale?** Static'd: `prepare()` rebuilds the command chain
only when `(out,lhs,rhs)` changes; the weight is uploaded once by `pack_grouped_weight` and never
written again in the model (it stays referenced by the hook). The native replay additionally
invalidates itself if a plan re-prepares (`valid()` checks `plan.bufs is not buffers`), and
`check_domain` raises loudly on any cross-domain buffer. After the Lead's row-major exemption the
replay no longer validates rhs *contents/version* for row-major plans (by design), so the only
silent failure mode would be **the packed weight buffer being written or freed-and-reused after
upload** — no such write exists in the wiring; allocator reuse would require the hook to release
the tensors (it does not).

## Item 2 — numpy oracle verification of the four packs (OK; independent oracle script shipped)

`abiaudit/audit_packs_oracle.py` builds realistic MiniCPM3 operands, runs the real pack kernels and
**simulates the device semantics above in numpy** (row-major LHS × unblocked N16K32 RHS × groups),
then compares to the intended math. Checks: expansion k (`c_kv·W_kb`), expansion v
(`c_kv·W_vbᵀ`), QK LHS k-order nope+rope, QK RHS blocked k-order, QK product, softmax pack, PV RHS,
PV product, unpack inverse (`[r, h*64+d]`), and the absorbed-vs-unabsorbed identity.
Status: script written and must be run after the window (CPU kernels compile once, <10 s).
Independent evidence already available: npu-fuse's single-chain hardware probe
(`wiring/gate/debug/plan_semantics_check.py`) passes every stage at rel 2.5e-4…7e-7, including both
ABI 9 and ABI 8 for the expansions and ABI 10/8 for QK/PV.
Verdict: **OK (not the bug source)**, pending the independent CPU run.

## Item 3 — softmax side (OK)

`mla_npu_pack_prob(scores, start, rows, pool_address=0)` (pack.py): input is the *unscaled* QK output
`(G, cap, keys)` f32; per row `r`: `end = start + r + 1`; `scaled[t] = sc[t]*(1/sqrt96)`; sequential
max; `exp2v((scaled-max)*log2e)` with the checked two-path exp2 (see below); sequential sum in the
same 4-at-a-time order; `e/sum`; fp16 cast; columns `>= end` are written `+0`; rows `>= rows` are
fully `+0`. This runs *before* any reshape — the kernel consumes the `(G,cap,keys)` f32 device output
directly (grouped_matmul row-major returns `out.reshape(groups,rows,n)[:,:,:columns]`, i.e. exactly
this tensor), and the result is packed row-major for the PV LHS. Scale `0.10206207261596575f` =
1/sqrt(96) matches `config.head_dim`=96 MLA scale. The exp2 port is Lead's `mla_exp2v` guard +
`mla_exp2_slow` mirror of `rockchip_exp2_slow` (same polynomial, `|x|>=125` guard, ±inf/NaN rules);
verified constant-for-constant by source comparison in the stream half. Verdict: **OK**.

## Item 4 — decode path with the flag off / with the flag on (OK, static)

Flag OFF (`ONPU_ATTN_FP16_NPU` unset): `configure_prefill` returns 0 without installing anything,
`npu_prefill_attn` is absent, `npu_prefill=False`; graph identical to the frozen base (default-OFF
requirement of the 12-file set). Flag ON: the hook is used only when `npu_prefill` is true, which
requires `int(q_nope.max_shape[2])>1` — decode (`T=1`) never enters it, keeps the exact absorbed CPU
path and the same cache store (cache = `c_kv||k_rope`, written before the hook). Decode numerics are
therefore flag-independent; the FP16 flag changes only prefill attention and the two prefill-only
absorbed projections. Warm arms show decode 6.0199 tok/s unchanged. (When flag ON the generated ids
change because the prefill hidden state changes — that is the authorized behaviour, not decode.)

## Item 5 — isolated device probe (delivered; H2 mixed-plan extension included)

`abiaudit/probe_h2_mixed_plans.py` — self-contained, synthetic data, no checkpoint/model:
- `--dry-run` (CPU only, no NPU): validates pack layouts, the N16K32 inverse and the numpy chain
  oracle; must be green before a hardware run.
- hardware mode (`ROCKCHIP_TEST=1`): executes the exact hook plan order
  `expansion K (ABI-9) → expansion V (ABI-9) → QK (ABI-10) → pack_prob → PV (ABI-10) → unpack`:
  A) eager chain ×N with fresh operands each iteration (allocator/prepare churn);
  B) native replay (TinyJit + `RockchipCapturedJit`) ×N — same buffers, new data each iteration;
  C) multi-chain captured graph: `--chains 6-8` independent static weight sets, the 4-plan sequence
     per chain in hook order (block-like interleave), ×N iterations;
  D) `--int8`: same as C with INT8 grouped plans interleaved between blocks (mixed static-A, dynamic,
     and INT8 plan types on one device — the model's situation).
  Every iteration and every chain is compared to numpy; the first drift prints `tag/it/chain/rel`.
  PASS at the default 5e-3 threshold means H2 (mixed-plan/state corruption) is not reproduced by
  this isolated sequence; any drift from iteration ≥2 localises it.
Hardware cost estimate: <60 s, <1 GB RSS (no model load).

## Independent observation from the tier-2b localiser arms (2026-11-10 18:34-18:39)

`arms/DBG2B-CTRL` (all 62 blocks FP16) vs `arms/DBG2B-ONLY0` (`SKIP_LAYERS=1..61`, block 0 FP16
only, prefill_submits 938 = 934+4): reference ids `[59320, 0, 1345, 28191, 1377, 1358, 2017,
59320, 0, 1345, ...]`; block0-only gives `[59320, 0, 1345, 13361, 2406, 1377, 1358, 4101, ...]`
(agreement 7/64, first divergence at token 3, no short attractor) while all-FP16 gives the
period-2 attractor `[1544, 59324, 73440, 73440, 1217, ...]` (agreement 0/64, cycle from token 2).
Interpretation: block 0's FP16 chain is not grossly broken (first 3 ids match the reference and
the block0 prefill contributes sane signals), but ONE block is already enough to change most of the
greedy trajectory on this very repetition-prone prompt. So the localiser needs per-block
single-FP16 arms (or SKIP_LAYERS bisection) before concluding H2; two candidate readings remain:
(R1) every block is fp16-class correct and 62 blocks of accumulated error tip the model into the
attractor (numerical sensitivity, not a layout bug), or (R2) some block(s)/state corrupt once more
than one FP16 block is live (H2). The `tier2a` N(0,1.9e-3) injected-noise control (Lead/npu-fuse's
staged tier-2 tool) is the clean way to separate R1 from R2.

## R1 evidence: reference-trajectory sensitivity + the O(1) prefill-logit calibration

Computed from the valid FP32 capture `/tmp/minicpm/gate2/ref_fp32.norm.npz` (64 rows; argmax==ids
64/64):
- top1-top2 logit margins steps 0-11 = `[1.014, 5.031, 4.067, 0.071, 2.662, 1.341, 0.423, 1.934,
  2.502, 3.748, 0.999, 0.692]`; thin steps (<0.5) are 3,6,13,23,25,26,31,32,39,40,50; thinnest
  step 50 = 0.0005, step 25 = 0.0034, step 39 = 0.057, step 3 = 0.071. Median 2.03.
- **Step 0 margin = 1.014 and the FP16 arm's first token (1544) is exactly the reference
  runner-up** (`[59320 logit 11.772, 1544 10.758]`). Same input prefix => the FP16-vs-FP32
  prefill step-0 logits differ by **>1.014**, i.e. the attention-path change shifts final logits
  by O(1), far above a naive 62-layer random-walk fp16 estimate (~0.08). This is the sharp
  calibration number: either fp16 attention genuinely amplifies to O(1) logits through 62 layers
  (R1) or our chain adds extra error (real bug).
- Free-running id agreement conflates divergence: after the first flip almost all later ids
  differ, so "0/64 agreement" is not a per-step error. The acceptance "top-1 agreement >= 60/64"
  is achievable only if total logit error is <~0.05-0.1 (flips occur at steps whose margin <
  error: error 0.1 => ~4-5 flips, borderline; 0.01-0.05 => 1-3 flips). Ids are informative only
  when compared on an identical prefix (step-0/prefill logits or teacher forcing).
- Decisive experiments, in cheapest-first order: (1) FP16 step-0 prefill-logits delta vs the FP32
  reference (identical prompt prefix; one number, no ambiguity); (2) the staged tier2a
  N(0,1.9e-3) injected-noise control (does fp16-class noise injection alone yield O(1) logit
  shifts / looping ids?); (3) per-stage attention errors on real operands via the block-dump
  harness (blocks 0/1/61) once its `.numpy()`-inside-`@function` bug is fixed with
  `with Context(ALLOW_DEVICE_USAGE=1)`.

## Additional CPU audits (run after window close)

- `audit_fused_query_split.py` — the FP16 arm runs with `ONPU_MLA_FUSED_QUERY=1`, so the hook's q
  operands come from `MLAAttention.split_query` (fused kernel). Every hardware probe so far fed q
  directly, so this path is unaudited: the script compares split_query's (q_nope, q_rope) against
  the shipped `reshape→transpose→apply_rope` path on CPU. A disagreement here would be an H1-class
  operand bug that single-chain probes cannot see.
- `audit_packs_oracle.py` — independent CPU oracle of the four packs/ABI/unpack/softmax (item 2).

## Hypothesis status / recommended discriminator order (for Lead)

- H1 (real operands or chain math wrong): per-plan math is verified on hardware by npu-fuse's probe
  and by this audit's static/oracle work; the wiring passes the same tensors the absorbed path uses
  (`q_nope_raw/q_rope_raw` from the fused split, normalized `c_kv`, shared `k_rope`), so H1 is
  unlikely except for a fused-query/symbolic-start interaction — cheap check: run the same model
  with `ONPU_MLA_FUSED_QUERY=0` (falls back to split+rope kernels) and see if the attractor persists.
- H2 (device plan/state): first discriminator is npu-fuse's CPU-emulated chain
  (`gate/debug/cpu_emu_discriminator.py`): non-degenerate ids + block-0 diff ~1e-3 ⇒ H2. Then this
  probe (A–D) is the isolated reproducer; if C/D drift appears, it is mixed-plan state, and the
  probe prints exactly the iteration/chain where numpy disagreement starts.
- Other cheap discriminators: (i) eager (JIT=0) FP16 64-token run vs native-replay FP16 64-token
  run on the same tree — non-degenerate eager ⇒ replay-integration bug; (ii) tier-2b per-block
  SKIP_LAYERS localiser (Lead already running) to see whether the attractor is one block or global.
