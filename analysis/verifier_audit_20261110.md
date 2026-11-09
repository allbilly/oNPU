# Verifier audit: ChatGLM3-6B INT8 oNPU decode vs RKLLM (independent re-check)

Written 2026-11-09/10 by verifier (task-4). Read-only audit of the shipped
artifacts; no hardware was run for this file. Companion to
`analysis/label_inventory.md` (per-label costs) and `HANDOFF.md` (protocol).

---

## 1. HANDOFF section 5 validity gates, re-run on soak-v13-20261109

Command in HANDOFF section 5 re-executed against
`/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs/soak-v13-20261109/soak.json`.

| gate | result |
|---|---|
| `generated_ids` == the 64-token reference, every oNPU measured trial | **PASS** (15/15 measured + 6/6 warmups) |
| `fused_swiglu_ffn_blocks == 28` in every pair's oNPU placement | **PASS** (28 in all 3 pairs) |
| temperature-matched pairs (start gap <= 2 C) | **PASS**: gaps 1/0/0 C |
| clocks pinned before each measurement (`initial_clocks`) | **PASS**: npu 1 GHz, cpu6 2256000, ddr 2112000000 at every trial start |
| native replay engaged (no fallback reason) | **PASS**: decode `runs=438`, prefill `runs=4`, `reason=None` |
| median numbers reproduce progress.md | **PASS**: oNPU 4.9611 tok/s (201.57 ms/token), RKLLM 5.0500 (198.02), paired median ratio 0.9832 = -1.68%, gap 3.55 ms/token |

Soak-v13 is internally valid and the quoted scoreboard row is reproducible from
the artifact. Two provenance observations, neither of which changes the result:

1. **RKLLM token ids are not stored in the soak artifact.**
   `p*-rkllm/rkllm-greedy.json` records `decode_tps`, `decode_ms`, clocks and
   temperatures, but no `generated_ids` (top-level keys checked). The documented
   gate only checks the oNPU side, so this does not fail a gate -- but the claim
   "both engines produce the same 64 tokens" is not evidenced inside this
   artifact. It rests on the runner's own stock-reference check outside the
   saved JSON. If the RKLLM ids were ever needed as evidence (e.g. a dispute
   about the comparison basis), they are not available from this run.
2. **RKLLM pair 3 contains two low outliers** (4.730 and 4.905 tok/s at 1 GHz,
   against 5.004-5.064 for its other trials in that pair; first measured trial is
   the 4.730). The protocol's median-of-5 absorbs them, and the reported number
   is the median of per-pair ratios (0.9832), so the headline is robust; but
   pair 3's individual ratio 0.9914 should not be quoted alone.

### Clock buckets (HANDOFF says bucket, never discard)

Measured trials by NPU clock (from each artifact's recorded clocks):

| engine | 1 GHz trials | 800 MHz trials | comment |
|---|---:|---:|---|
| oNPU | 13/15 | 2/15 | 800 MHz trials 4.9408/4.9397 vs 4.955-4.972 at 1 GHz, ~0.4% cost |
| RKLLM | 11/15 | 4/15 | 800 MHz trials 5.023-5.042 vs 5.031-5.056 at 1 GHz, i.e. **no measurable cost** |

RKLLM is DRAM-bandwidth-bound, so its reported NPU clock drop is nearly free;
oNPU pays ~0.4%. In this cohort the drops are more frequent on the RKLLM side,
so the comparison is not systematically biased against oNPU. The 800 MHz drops
are a real but small (~0.1-0.2 ms/token) noise source, not the 3.55 ms gap.

---

## 2. Wall / NPU / host decomposition: which numbers are measured

All per-token numbers below are for the profiled `arms_cbuf` run (see
label_inventory section 4 for its config caveat: `reuse_activation` off, hot).
They are arithmetic sums of the replay profiler's per-call `clock_gettime`
windows, which for ROCKCHIP calls measure the **submit ioctl block time** (the
CPU-visible backpressure of a saturated NPU), not an ioctl-reported duration.
That is why they sum to the wall while the independent ioctl tracer's durations
do not (HANDOFF section 6).

| component | ms/token | status |
|---|---:|---|
| ROCKCHIP submits (NPU phase) | 193.28 | **direct measurement** (sum of 171 submit-window labels) |
| CPU kernels | 6.074 | **direct measurement** (sum of 910 CPU labels) |
| CPU<->NPU copies | 0.838 | **direct measurement** (342 copies) |
| **sum of all labels** | **200.19** | arithmetic |
| profiled-arm wall | ~203.6-205.0 | **direct measurement** (`decode_tps` in the same artifact; the labels do not include the harness/Python loop) |
| unaccounted vs profiled wall | ~3.4 | **estimate** (hot-run drift + harness; not separately measured) |
| soak-v13 wall (unprofiled, 55 C) | 201.57 | **direct measurement** |
| soak-v13 RKLLM wall | 198.02 | **direct measurement** |
| **gap** | **3.55** | measured difference of the two walls |
| human-facing "host ~6.8 ms" | 6.074 - 0.175 (reuse) + 0.838 = 6.74 | **estimate**: labels from a different (reuse-off) config |

Practical statement: **NPU 193.3 ms and host+copy ~6.7 ms are measured; the
"dispatch/unaccounted ~1-3 ms" is a residual, not a measurement.** The gap is
3.55 ms, so host+copy elimination alone (if it were possible) would cover
it, but the largest measured host labels are attention 1.31, quantize 1.22,
gated activation 1.11, dequantize 0.54 (all corrected numbers; see
label_inventory section 1 for the 1.3387x normalisation error in summary.json).

---

## 3. Cross-checks between independent instruments

| claim | instruments | verdict |
|---|---|---|
| 171 submits/token | replay profile (`submits=171` x 249 lines), soak-v13 trial `decode_submits=10773/63=171.0` | agree |
| 513 tasks/token | replay profile (`tasks=513`), HANDOFF interrupt counter `541.9` | differ by 5.6%; the two counters have always differed (~165.7 vs 171 submits per HANDOFF section 8.1) -- use one consistently |
| NPU phase ~193-194 ms | replay label sum 193.28; soak-v13 wall 201.57 - host 6.74 - copies 0.84 = 194.0 | agree within 0.7 ms |
| host+copy ~6.7-7.0 ms | label sum 6.91 (reuse off) / 6.74 (reuse on) | agree |
| 4.9611 tok/s | soak-v13 median of pair medians; also = median of the 3 pairs' medians | agree |
| RKLLM 5.0500 tok/s | soak-v13 pair 1/2 median 5.05-5.051, pair 3 5.004; median-of-medians 5.0500 | agree, but pair 3 is the weak link (see 1.2) |

Known instrument disagreement that is NOT a problem: the ioctl tracer's NPU
durations (HANDOFF section 6) -- its decode windows are physically impossible,
so it is not used anywhere in this audit; only its submit counts would be, and
those are not needed because the replay profile and the benchmark report agree.

---

## 4. Candidate-diff audit (as handed over 2026-11-09 23:0x)

Full review notes were sent to the Lead. Summary of what an independent reader
should check before any hardware soak:

### `/home/orangepi/tg-exp-host` (host-attn: fused decode QKV dequant+partial-rope+cache)
- Default-off verified: `ONPU_DECODE_FUSED_QKV_ROPE=0` (new ContextVar default 0)
  makes `decode_rotary=False`, so `prepared_qkv` is *not even constructed* for
  ChatGLM3 (head_dim 128 != rope_dim 64) and the shipped decode path is unchanged.
- **CORRECTION (verified 2026-11-09 23:45 against the integrated tree).** An
  earlier review of the 22:52 snapshot reported that the new `rope_block` lacked
  an FP-contraction guard. The FINAL snapshot (and `/home/orangepi/tg-exp-stream`,
  rockchip_qkv.py sha256 `b12d8a7c...`) emits, for both the full- and
  partial-rotary branches, `rope_open = '{\n#pragma clang fp contract(off)\n'`
  followed by an EXPLICIT fused multiply-add for the rotate
  (`__asm__("fmla %0.4s, ...")` on aarch64, `__builtin_fmaf` elsewhere). That is
  the correct shape: the tinygrad-rendered generic rope kernel DOES contract on
  this tree (32 FMLA with the backend's real flags), so the fused kernel must
  produce the same fused rounding. Forcing `contract(off)` *without* the explicit
  FMA changes 541/4096 (13.2%) of q values by 1 ulp — do not "fix" it back to
  unfused. My earlier note is retracted; the integrated file was correct all along.
- Test coverage read: partial-rotary vs `model.apply_rope` including token 0 and
  context-1, int8-raw route vs `dequantize_tiles`, cache FP16 bit comparison,
  symbolic start binding, full-rotary unchanged, bad-geometry rejects. Good.
- A second pure-placement regression was added later
  (`analysis/host-attn-task1/files/test/runtime/test_rockchip_prepared_qkv_install.py`,
  sha256 `fa10515c...`): 28 mock ChatGLM3 blocks -> 28/28 installs with
  decode=True/rope_dim=64, flag-off installs nothing, full-rotary prefill unchanged
  in both flag states, guards still block, non-int8 uses the dense hook. That is
  exactly the test the `prepared_qkv_blocks=0` regression needed. The manifest was
  refreshed at 23:41:34 and now lists 6/6 files (verified, including the new test
  `fa10515c...` and the gate-fixed `cf9009ea... rockchip.py`).
- Integration note: `cf9009ea...` rockchip.py is NOT a drop-in replacement for the
  integrated `tg-exp-stream` file -- host-attn's branch is off the pristine tree, so
  that file reverts host-fuse's 2 wide-raw-decode hunks. The correct integration is
  the surgical one-line insert `decode_rotary or ` in the `normalizers_ready` clause;
  applying it to the current integrated file yields sha256
  `176dcf907fb00cb96d16cd5fdb0ae80fd4fd621d0ba1aed38eeb4f105ffa7ce2`.
  Also: the placement regression imports `install_prepared_qkv`, which only exists in
  the refactored host-attn file, so it cannot be added to the stack tree's golden list
  after the surgical patch (ImportError) -- run it in `tg-exp-host`.

### `/home/orangepi/tg-exp-fuse` (host-fuse: fused raw SwiGLU pack -> grouped down payload)
- Default-off verified for the new route (`ONPU_WIDE_RAW_SWIGLU_DECODE=0`);
  `_pack_enabled` change is identity when the flag is off.
- One **default-on hazard**: `ONPU_SWIGLU_GROUP_POOL` defaults to **1** and adds a
  group-split host-pool dispatch inside `_pack_projection` for `rows<16` with
  `len(depths)==4`, i.e. it changes prefill raw-GELU dispatch even with the new
  route off. It writes disjoint group ranges, so bit-exactness should hold, but
  it is an unrequested default-on behaviour change and bypasses
  `pool.prefill_address`. Gate it on `grouped`/`decode_enabled`.
- Bit-exactness items their test does cover (read): both fast/fallback exp2,
  non-finite inputs, zero-range scale floor, clamp boundary, scale bits,
  padding zeros, grouped layout vs legacy reassembly. That is the right set; the
  remaining gap was end-to-end, which the CPU emulator is for.

---

## 6. Independent refit of the per-submit cost model (corrected numbers)

Refit on the corrected `arms_cbuf` profile (r4-narrow_cbuf, per-label us/call and
MB/call over all 14 ROCKCHIP label rows, weighted by calls/token):

```
us_per_submit = 33.98 us + 31.289 us/MB        # weighted by calls/token, R^2 = 0.99988
us_per_submit = 33.76 us + 31.210 us/MB        # unweighted over the 14 rows, R^2 = 0.99984
```

- Fixed cost **33.8-34.0 us/submit** (HANDOFF section 8.1 fitted 34.8), asymptote
  **31.29 us/MB = 31.95 GB/s** (HANDOFF 31.30/31.95, i.e. identical).
- 171 submits x 33.98 us + 5991.6 MB x 31.289 us/MB = **193.28 ms**, exactly the
  measured NPU phase, which is the non-trivial check that the discount of the
  /186 bug did not break the model.
- Implication for the merged-submit lever: removing the 28 `2816` tail submits
  saves 28 x 33.98 us = **0.95 ms**; the larger 171->113 merge (58 submits
  removed) saves 58 x 33.98 us = **1.97 ms**. The Lead's direct merge probe
  measured 23-36 us per merged submit (mean ~28 us), so 58 merges would save
  ~1.4-2.1 ms depending on which submit sizes are mergeable; the fitted 34 us is
  the upper bound and matches the probe's larger pairs. Treat "~2 ms" as the
  optimistic end and ~1.4 ms as the conservative end.


---

## 7. soak-v14 (3-lever stack) audit + the new `E_36_2_32_2` label

### 7.1 Gates
`scripts/verify_soak_gates.py` on
`/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs/soak-v14-20261110/soak.json`
(tree `/home/orangepi/tg-exp-stream`, 64 tokens, 3 pairs x 5, extra env
`ONPU_MERGE_SUBMITS=2 ONPU_WIDE_RAW_SWIGLU_DECODE=1 ONPU_DECODE_FUSED_QKV_ROPE=1`):

**PASS, all hard gates**: 64 ids bit-exact on every oNPU trial (measured and
warmup), `fused_swiglu_ffn_blocks=28`, temperature gaps 0 C, clocks pinned at
trial start, native replay engaged (`decode runs=438`). Recomputed:
oNPU **5.0194 tok/s (199.23 ms/token)**, RKLLM **5.0580 (197.71 ms/token)**,
paired median ratio **0.9906 (-0.94%)**, gap **+1.52 ms/token** (was 3.55 in
soak-v13), `decode_submits=7119/63=113.0 submits/token` (merge lever active).
Clock buckets (oNPU): 9 trials at 1 GHz median 5.0223, 6 trials at 800 MHz
median 5.0041 (0.36% clock cost).

Pair box (ratio / oNPU / RKLLM): p1 0.9906 / 5.0194 / 5.0670;
p2 0.9953 / 5.0223 / 5.0460; p3 0.9767 / 4.9400 / 5.0580.

**Pair 3 is not a single clean outlier and was not excluded.** All three pairs
share the same shape: trial idx2 is the cold first measured trial (compile,
first_token ~18 s), idx3/idx4 at 1 GHz, idx5 drops to 800 MHz mid-trial
(cpu6 2208000), idx6 runs at 800 MHz. Pair 3 additionally has (a) its 1 GHz idx4
at 4.9400 vs 5.0299/5.0223 in pairs 1/2 — a 1.6% deficit at nominal recorded
clocks, not explained by the artifact — and (b) idx5 with cpu6=2016000 (a
pinned-clock dip) and prefill 89.8 vs 101-103 tok/s, i.e. a transient. Dropping
pair 3 would give ~0.993, which is why it must be reported, not dropped; a single
repeat pair would resolve whether it is thermal or a protocol transient.

### 7.2 `CPU:E_36_2_32_2` (28 calls/token, 37.2 us/call, 1.042 ms/token)

This label exists only in the profiled 3-lever stack
(`analysis/arms_stack_prof/20261110-002406/`), where
`prepared_qkv_blocks=28`. It is the **per-layer QKV-bias densification** built by
the now-enabled prepared-QKV path:

- emitted C (recovered from `~/.cache/tinygrad/cache.db`):
  `void E_36_2_32_2(__fp16* restrict data0_4608, unsigned char* restrict data1_18432, __fp16* restrict data2_256)`
  with one outer loop of 36 and masks (l0<32)=q, (32<=l0<34)=k, (l0>33)=v.
  It assembles fp16[4608] from the F32 GGUF biases (u8[18432] read 4-bytes-at-a
  time and bit-cast to float) for q/k plus an fp16[256] source for v — a real
  F32->FP16 permuted gather, not a zero-fill.
- chain: `chatglm.py:37-57 unpack_chatglm` (split fused bias into q/k/v, Q/K
  rope-row permutation in `half_split`, `v.clone()`) ->
  `rockchip.py:260 source.bias = Tensor.cat(*biases)` (joint bias, lazy) ->
  `rockchip_int8.py:768` passes `bias=joint.bias` to `prepare_qkv_int8` ->
  **`rockchip_qkv.py:281 bias_values=(bias.contiguous(),)`** is the emitting
  line. With `HALF=1` this materialises one fp16[4608] buffer per layer; 28
  layers = 28 kernels/token, scheduled at graph head because they are
  weight-only roots.
- 37 us/call is the permuted scalar gather (row order changed by the rope
  permutation), ~8 ns/element.
- **Removable, bit-exactly, for ~1.04 ms/token**: realise the bias once at
  configure/prepare, e.g. in `RockchipInt8PreparedQKV.__init__`
  `joint.bias = joint.bias.contiguous().realize()`; then line 281 is a no-op and
  the decode graph loses the kernel (same values/dtype/arithmetic, 258 KB extra
  resident). This cost is *newly created* by the QKV lever: the pristine tree,
  where prepared_qkv never installs, has no 4608-element kernel at all.
- **Status 2026-11-10 00:43**: host-attn independently confirmed the 28 x (4608,)
  `blk.N.attn_qkv.bias` GGUF tensors and implemented exactly this fix in
  `RockchipPreparedQKV.__init__` (surgical rockchip.py-only patch,
  `analysis/host-attn-task1/stream-bias-realize.patch`), with CPU tests for
  (a) lazy bias schedules one kernel on `.contiguous()` and zero once realised,
  (b) install_prepared_qkv leaves it resident with 0 kernels, (c) prepare graph
  has one fewer host kernel and `np.array_equal` q bytes. I verified the patch
  applies cleanly to the integrated tree after the gate one-liner; the expected
  sha256 of `/home/orangepi/tg-exp-stream/tinygrad/llm/kernels/rockchip.py`
  after BOTH patches is
  `be47e3e7255763f9862eacc358ccbbf9233a0057c1c363c3eb137c72d998e33a`.
- Why pristine pays nothing: in the generic path the bias is added in Python
  (`npu()` returns `out + self.bias` on a (1,1,4608) row) and tinygrad FUSES that
  add into the adjacent rope kernels — hence pristine's `E_32_32_2_2` (4096 =
  q bias + q rope) and `E_2_32_2_2_2` (512 = k/v bias + KV-store cast), and no
  separate 4608-element op. The prepared C kernel takes the bias as an operand
  instead, so it must be materialised as a buffer; the profile confirms it:
  the stack profile has NO `E_32_32_2_2` / `E_2_32_2_2_2` at all (those rope
  kernels moved into `rockchip_prepare_qkv`) and DOES have `E_36_2_32_2`.



---

## 8. Prepared patches for the last two reducible host items (2026-11-10 01:05)

Location: `/home/orangepi/oNPU/analysis/verifier-host-fastpath/` (nothing in the
tree was edited; the box was locked by soak-v15 throughout).

1. `valid-fastpath.patch` (+ `test_rockchip_replay_fast_valid.py`): opt-in
   `ONPU_REPLAY_FAST_VALID` fast path for `NativeReplay.valid`, epoch =
   `GlobalCounters.kernel_count`. Cuts the 0.425 ms/token guard walk to the cheap
   complete checks (inputs, plan ownership, attention programs); every invalidation
   class is either epoch-covered (all tracked mutations execute kernels) or remains
   checked. Expected ~0.38-0.40 ms/token.
2. `phase-wrapper-fastpath.patch`: opt-in `ONPU_HOST_PHASE_WRAPPER_FAST` for
   `in_phase.run`: caches the immutable projection-hook list, hoists `layers`, and
   drops the per-token `ExitStack` except for the prefill-only wake helper.
   Output-identical; part of the 0.680 ms `external_model_generate`.

Base -> patched shas (verified to apply cleanly on the current integrated tree):
- `rockchip_replay.py`: `cb88564c...` -> `5c78216f...`
- `rockchip.py`: `be47e3e7...` -> `fc87d6bc...`
Measurement: `probe_where_time_goes_stack.py` with both flags 0 vs 1, plus the
end-to-end ids gate. The remainder of the 0.68 ms is inside
`_TinyJit._prepare_jit_inputs`/`out.item()`/generate bookkeeping; a further
flag-gated cache there is possible but touches the hot path and must be measured
first.

**Outcome (Lead's hardware probe, 2026-11-10 ~01:45):** the epoch-based
`valid` fast path is banked: `valid` 0.425 -> **0.0183 ms/token** (Lead used
stream-diag's hook-based equivalent; both variants apply and are equivalent in
effect). The phase-wrapper fast path measured `external_model_generate`
**0.737 vs 0.680 ms** in one run -> no win; by construction its ceiling is only
~5-10 us/token (it removes one 28-getattr scan and one ExitStack but the 2x197
`layer.phase` writes and pool affinity syscalls are unchanged), so the +57 us is
bucket noise. **Recommendation: revert it** via
`phase-wrapper-fastpath-revert.patch` (rockchip.py `fc87d6bc...` ->
`be47e3e7...`), and do not attempt a JIT-input-prep cache without an A/B probe.

**Test-fixture bug found in stream-diag's suite:** `test/stream/test_fast_valid.py`
`test_watched_guard_storage_replacement_forces_recheck` fails because
`make_replay()` records `buf._storage` for two never-allocated CPU buffers
(`_storage is None`) and the test then calls `deallocate()`, which asserts. The
proper fix is to allocate the guarded buffers in the shared fixture (patch:
`test_fast_valid_fixture_fix.patch`, +2 lines, test file sha `46e89d11...` ->
`279d1f72...`), not in the single test body: patching only the test leaves every
other guard test validating against `None` storage.


---

## 9. Final audit state (2026-11-10 02:50)

- soak-v16 (4 flags) grouping: paired median ratio **0.9981 (-0.19%)**, pairs
  0.9982/0.9943/0.9981, sd 0.0022; oNPU 198.02 ms vs RKLLM 197.43 ms. soak-v15 was
  1.0003 (+0.03%). Parity, ~0.2-0.6 ms behind - the remaining gap is of the same order
  as the soak resolution floor (0.6-1.1 ms).
- `ONPU_REPLAY_FAST_VALID` confirmed on hardware: `valid` 0.425 -> **0.0183 ms/token**
  (Lead used stream-diag's hook-based equivalent; both variants apply and are
  equivalent), decode_tps 5.0523 in the same probe. Banked.
- Phase-wrapper fast path: measured `external_model_generate` 0.737 vs 0.680 (no win);
  CPU microbenchmark ceiling **0.847 us/token** vs the observed 57 us difference, i.e.
  noise. Reverted (`rockchip.py` back to `be47e3e7...`); correct decision.
- `test/stream/test_fast_valid.py`: 13/13 PASS with the fixture fix; the earlier
  `test_flag_off_is_byte_identical_to_today` failure was a test-harness artifact
  (guard_storage mutation wrote `object()` into a live `Buffer._storage`, poisoning the
  CPU allocator on GC) - not a flag-off difference. Patch + rationale in
  `analysis/verifier-host-fastpath/test_fast_valid_fixture_fix.patch`.
- CPU emulator: reaches `ready` with the correct placement twice but SIGILLs inside its
  own emulated int8 kernel during the first prefill pass; isolated same-shape execution
  and a mapping-churn probe both pass, so it is a harness/long-graph issue, not a tree
  issue. Not a commit blocker; detailed in `verifier-host-fastpath/README.md` section 7.
- Handover: audit the three new workstreams (jit-trim, copy-trim, npu-fuse) on their
  drop dirs, default read-only.


---

## 10. Final evidence verification (2026-11-10 ~02:51, read-only)

- soak-v16 (4 flags incl. `ONPU_REPLAY_FAST_VALID`): **PASS all hard gates**.
  oNPU 5.0500 tok/s = 198.02 ms, RKLLM 5.0650 = 197.43 ms, paired median ratio
  **0.9981 (-0.19%)**, pairs 0.9982/0.9943/0.9981, sd 0.0022, gap **+0.59 ms**.
  Placement: prepared_qkv_blocks=28, fused_swiglu_ffn_blocks=28,
  fused_swiglu_decode_blocks=28, grouped_split_layers=28, cpu_norms=57, 113.0
  submits/token, native replay engaged, 64 ids bit-exact on every trial. Clocks:
  12 measured trials at 1 GHz (median 5.0520) vs 3 at 800 MHz (5.0437).
- soak-v15 (3 flags + bias fix): PASS, ratio 1.0003, sd 0.0063; one transient
  cpu6=2016000 reading (not a gate). soak-v14 (3 flags, pre-bias-fix):
  PASS, 0.9906, prepared_qkv_blocks=0 -- chronology consistent.
- Evidence bundle integrity: `analysis/session2/soak-v{14,15,16}.json` are
  byte-identical to the live run `soak.json` files (sha256 match).
- Probe evidence: fast-valid is an in-run win (valid 0.425 -> 0.0183 ms/token,
  p10-p90 0.0076-0.0082 with the flag); the cross-run `external_model_generate`
  0.680 vs 0.737 is not interpretable (the "faster" run shows +0.58 ms/token
  replay_c and inverse check_sums), consistent with the 0.85 us CPU ceiling and
  the revert. Merge probe: 19.4-29.2 us saved per merged submit, outputs identical,
  fitted per-submit 34.6 us.
- Benchmark tree `/home/orangepi/tg-decode-all`: 7/7 key files byte-identical to
  the final stack (rockchip.py `be47e3e7`, rockchip_replay.py `0b3fd59c`, ...),
  `PROVENANCE.txt` refreshed and 11/11 hashes verify, backup in
  `oNPU/patches/tg-decode-all-20261110-session2`.
- **Open item for the git tree**: `/home/orangepi/tinygrad` (HEAD 3a1b2e1c9) has
  none of the final stack yet (all six key file shas differ, `test/stream/` absent).
  The commit must port the stack + the five test files and must use the FIXED
  `test/stream/test_fast_valid.py` (sha `279d1f72...`).
- New tool: `scripts/audit_candidate_tree.py` -- read-only mechanical audit of a
  candidate tree (changed-file list vs pristine, py_compile, non-zero flag defaults,
  file shas, optional CPU goldens). Built for the three new workstreams.


---

## 11. Hardware confirmation of the bias fix (profile, 00:44 artifact)

`analysis/arms_stack_fix/20261110-004435/r1-stack/` (profiled 3-lever stack + bias
realize, hot 79 C start) independently confirms the E_36 removal and the Lead's
numbers:

- label calls/replay = **1167** = 1195 (pre-fix stack profile) - 28, and
  `CPU:E_36_2_32_2` is **absent** -> the 28 per-token bias densification kernels are
  gone, exactly as designed.
- delta-normalised per-token totals: NPU 192.369, CPU **4.106**, COPY **0.941**,
  **CPU+COPY = 5.047 ms/token** (was 5.916 before the fix -> -0.87 ms), grand 197.42.
- `prepared_qkv_blocks=28`, `fused_swiglu_decode_blocks=28`, 113.0 submits/token,
  measured tps 4.9926/4.9966 (median 4.9946).
- Largest host labels after the fix: attention 1.366, `rockchip_int8_swiglu_pack`
  0.720, quantize 0.499 (85 calls, reuse_activation on), `E_1024_4` 0.388 (143),
  rmsnorm 0.387, copies 0.941 total, dequantize 0.150, `prepare_qkv` 0.132.
- CAVEAT for per-label readings: `cpu_packed_q8_embedding` averages 154.6 us/call in
  this profile because its single first-token call pays the cold page-fault cost of
  the 283 MB Q8 embedding table (38 ms one-off / 248 tokens = 0.155 ms/token). Any
  single-call-per-token label must be read with this in mind; it inflates the CPU+COPY
  total by ~0.15 ms vs its steady-state value.

---

## 5. Files

- `/home/orangepi/oNPU/analysis/label_inventory.md` -- per-label source map +
  corrected per-token costs + census + the 1.3387x normalisation bug.
- `/home/orangepi/oNPU/scripts/run_decode_arms.py` -- normalisation fixed
  (derives the decode-replay count from the profile; records `profile_tokens`).
- `/home/orangepi/oNPU/scripts/cpu_decode_emulate.py` -- CPU-only bit-exact
  decode emulator (see its docstring); validates candidate diffs without NPU.
