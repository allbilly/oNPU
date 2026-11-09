# task-1: host attention+RoPE — fused one-token QKV dequantize + partial rotary + KV-cache store

Status: **patch complete, bit-exact on CPU, default OFF, ready for hardware A/B.**
Re-opened twice: verifier-audit fixes (section 9) and the placement-gate fix that made
`prepared_qkv_blocks` stay 0 on the integrated stack (section 10).
Tree: `/home/orangepi/tg-exp-host` (pristine baseline `/home/orangepi/tg-exp`, all four
touched files byte-identical between the pristine copy and `/home/orangepi/tg-decode-all`,
so a straight file copy is safe).

Flag: **`ONPU_DECODE_FUSED_QKV_ROPE=1`** (default 0; flag-off behaviour unchanged).

## 1. What it does

One-token decode currently executes, per layer, three separate host launches between the
QKV projection and the attention kernel:

| kernel (profile label) | real cost (corrected) | what it does |
|---|---:|---|
| `CPU:rockchip_dequantize` | 3.8 us | INT8 raw QKV row -> FP32 (4608 values) |
| `CPU:E_32_32_2_2` | 17.9 us | `apply_rope(q[..., :64]).cat(q[..., 64:])` (4096 values, 32 lanes) |
| `CPU:E_2_32_2_2_2` | 1.2 us | `apply_rope(k[..., :64]).cat(...)` + V cast + KV-cache store (512 values) |
| **sum** | **23.0 us x 28 = 0.644 ms/token** | |

The patch replaces all three with **one** custom host kernel
`rockchip_prepare_qkv` (already in the tree for prefill): it reads the raw INT32 NPU
output + input scale + per-column weight scales, dequantizes, applies partial rotary to
the 64-dim rotary prefix of Q and K, writes the FP32 query, casts K/V to FP16 and stores
them into the KV cache. 2 launches/layer (56/token) and ~0.6 ms of label time removed.

## 2. Why the previous "decode QKV/RoPE prepared path" attempt was +0.289 ms host

The prepared QKV graph already existed but was gated to prefill. Its decode failure was
*not* the kernel: `model.py:324` hard-coded `self.prefill_attention` in that branch, and
`prefill_attention` drops the 4-worker pool for a 1-row query (`pool.prefill_address if
query.max_shape[2]>=16`), so attention fell back to a single core. This patch routes
`T==1` to `self.decode_attention` and fixes the reason the old measurement was negative.

## 3. Code changes (4 files, +274/-40 lines)

* `tinygrad/llm/kernels/rockchip_qkv.py`
  * `_prepare`/`prepare_qkv`/`prepare_qkv_int8` gain `rope_dim` (0 = full-head rotary,
    unchanged). `rope_dim < head_dim` emits the exact partial-rotary sequence the generic
    decoder lowers to: `out[c]=x1*cos-x2*sin`, `out[c+half]=x2*cos+x1*sin` for
    `c<half`, then `out[rope_dim:]=q[rope_dim:]` copied, with the same expressions
    (`a*cosine-b*sine`, `b*cosine+a*sine`) so clang contraction matches tinygrad's FMA.
  * `_normalizer_inputs`: unnormalized graphs now reuse `freqs` as the never-loaded q/k
    normalizer pointers instead of materialising `Tensor.ones(dim)` each capture (that
    placeholder added an extra 128-element kernel per replayed token).
* `tinygrad/llm/kernels/rockchip.py`
  * new `ONPU_DECODE_FUSED_QKV_ROPE` ContextVar (default 0).
  * `RockchipPreparedQKV` gains `rope_dim`/`decode`; `enabled()` now has a decode branch
    gated on the flag. Prefill behaviour for existing (full-rotary) models is unchanged.
  * install condition extended: a model with `qk_norm==0` and partial rotary
    (`0<rope_dim<=head_dim`, multiple of 8) can install the prepared graph for decode
    only; prefill keeps the generic graph.
* `tinygrad/llm/kernels/rockchip_int8.py`: pass `rope_dim` through
  `RockchipInt8PreparedQKV`.
* `tinygrad/llm/model.py`: prepared branch selects `decode_attention` for `T==1`.
* new `test/runtime/test_rockchip_qkv_decode_rope.py` (6 tests).

NPU submits/tasks are **unchanged** (same `quantize` + `raw_int8_matmul` calls), so this
is stackable with the NPU submit-merge lever.

## 4. Bit-exactness evidence

`cd /home/orangepi/tg-exp-host && DEV=CPU ROCKCHIP_TEST=0 ... pytest test/runtime/test_rockchip_qkv_decode_rope.py`

6/6 pass. The decisive test (`test_int8_fused_matches_generic_graph`) mocks the NPU raw
QKV output, runs the **real generic graph** (`dequantize_tiles` -> `apply_rope` -> `.cat`
-> `.cast(fp16)` -> `.store`) and compares the fused kernel against it with
`np.array_equal` (max|diff| = 0) on:
  * FP32 query bytes, and
  * raw FP16 bits of the whole KV cache (including untouched rows and untouched region).
Cases: token 0 (`start=0`), `start=511` (last context slot), `start=300`, plus a
symbolic-`start` case through `TinyJit` (the pointer ABI used by the replay). Dense
partial-rope vs generic graph is also exact; `rope_dim=0` (full rotary) bytes are
unchanged vs the old code path. Geometry errors are rejected.

CPU goldens (after the final edit):
```
test_rockchip_int8.py test_rockchip_padding.py test_attention.py          -> 45 passed, 7 skipped
+qkv.py qkv_without_norm.py biased_qkv.py shared_pool.py decode_rope.py
 +int8.py padding.py                                                      -> 61 passed, 6 skipped
```

## 5. Expected ms/token (honest arithmetic)

```
replaced label time, measured in the real profiled graph   23.0 us/layer
new kernel, measured on CPU4 in a mocked TinyJit replay    7.5 us  (incl. 2.4 us jit/launch floor)
                                                           ~5.1 us execution
=> saving                                               ~17 us/layer
=> x28 layers                                       0.42 – 0.50 ms/token   (centre ~0.47)
=> launches removed                                    2/layer = 56/token
```
Cross-check on method transfer: the *generic* `rockchip_dequantize` kernel, which my mock
also runs, measures 3.8 us in the real profile vs 4.7 us in the mock (-20%); the
hand-written fused kernel is the same class of code (flat, vectorised, single-threaded over
4608 contiguous values), so 5–6.5 us in the real replay is the expected range.
Caveat: my mock reproduces the same three generic kernels at 9.6 us total while the real
profile reports 23.0 us for them, i.e. the tinygrad-generated rotary kernel is much slower
in the real graph than in the isolated replay. The fused kernel does not contain that
generated code, so the "before" is taken from the real profile and the "after" from a
direct measurement; the range covers the uncertainty. Wall pass-through should be
64–90% for host work between two dependent NPU submissions (HANDOFF/ChatGLM analysis),
i.e. expect **0.3–0.45 ms/token** of wall.

## 6. Files to copy for the hardware A/B

All four are byte-identical between `/home/orangepi/tg-exp` (pristine) and
`/home/orangepi/tg-decode-all`, so these are straight replacements:

```
from /home/orangepi/oNPU/analysis/host-attn-task1/files/
  tinygrad/llm/kernels/rockchip_qkv.py   -> <tree>/tinygrad/llm/kernels/
  tinygrad/llm/kernels/rockchip.py       -> <tree>/tinygrad/llm/kernels/
  tinygrad/llm/kernels/rockchip_int8.py  -> <tree>/tinygrad/llm/kernels/
  tinygrad/llm/model.py                  -> <tree>/tinygrad/llm/
optional CPU test:
  test/runtime/test_rockchip_qkv_decode_rope.py -> <tree>/test/runtime/
```
Verify with `SHA256SUMS` in the same directory.

A/B switch (arms runner already supports ad-hoc env arms):
```
python3 /home/orangepi/oNPU/scripts/run_decode_arms.py \
  --arm base --arm fused_qkv_rope \
  --arm-env "fused_qkv_rope:ONPU_DECODE_FUSED_QKV_ROPE=1" --rounds 3 --runs 2
```
(For a soak, add `"ONPU_DECODE_FUSED_QKV_ROPE": "1"` to the env dict in
`run_soak_coldstart.py::run_onpu` for the candidate arm only.)

Expected profile signature when it engages (check in the arms `summary.json`):
`CPU:rockchip_dequantize` -28 calls/token, `CPU:E_32_32_2_2` 28 -> 0,
`CPU:E_2_32_2_2_2` 28 -> 0, and a new `CPU:rockchip_prepare_qkv` with 28 calls/token.
Acceptance is unchanged: 64 identical `generated_ids`, `fused_swiglu_ffn_blocks == 28`.

## 7. Risks

* Decode-graph wiring is the only unverified part (kernel is proven bit-exact; the
  prepared graph is the existing, already-qualified prefill mechanism). If the graph
  does not build, the exception is raised at capture time — unset the flag and behaviour
  is byte-identical to today (flag-off path was reasoned through file by file and all
  goldens pass).
* Host work passes 64–90% to the wall, so the wall win is likely 0.3–0.45 ms rather than
  the full 0.47 ms label win.
* The new kernel is single-threaded (like the adjacent `rockchip_dequantize`). If the A/B
  shows it engaging but slow, the follow-up is to dispatch it on the existing attention
  pool (4 workers) for another ~1–2 us/layer; not done now to keep the patch small.

## 8. Follow-ups identified but not taken

* `CPU:E_1024_4` in the attention phase is the FP32->FP16 cast of the attention output
  plus the residual add (2 x 2.6 us/layer, 0.146 ms/token). Making the attention kernel
  emit FP16 directly would remove the cast (0.073 ms) — small, needs a second flag.
* The two attention-phase `CPU:rockchip_quantize` calls are 7.1 us each (compute-bound,
  single-threaded, 4096/4608 elements); parallelising/vectorising them is worth ~0.2 ms
  and belongs to task-2's host-fusion scope.


## 9. Verifier-audit fixes (task reopened)

### 9.1 FMA contraction in the rotary block

The audit assumed the generic tinygrad elementwise rope path does **not** contract, so a
bare `#pragma clang fp contract(off)` would be the fix. The opposite is true on this tree,
and it is measurable:

* Emitted C of the generic rope kernel (mock of `TransformerBlock._attention`, T=1):
  `*(data0+...) = ((__fp16)(((val0*val8)-(val1*val9))));` etc.
* Compiling that emitted C with the CPU backend's own clang flags
  (`clang -S -x c -O2 -fPIC -ffreestanding -fno-math-errno -nostdlib -fno-ident
  --target=arm64-none-unknown-elf -ffixed-x18 -mcpu=native`) yields **32 FMLA**
  instructions. C defaults to `-ffp-contract=on` and the tree passes no override, so
  tinygrad's rope is `left=fma(x1,cos,-(x2*sin))`, `right=fma(x2,cos,x1*sin)`
  (matches `docs/benchmark-chatglm-partial-qkv-cpu-20261106.json`, which needed explicit
  ARM64 FMLA to reproduce tinygrad and recorded that "non-fused arithmetic matches NumPy
  but differs from actual tinygrad").
* Demonstrated failure of the proposed remedy: patching the fused kernel to keep
  `contract(off)` **but** the natural unfused expression
  (`float4 left=a*cosine-b*sine, ...`) makes
  `test_int8_fused_matches_generic_graph` fail with **541 / 4096 q values (13.2%)
  different** - a 1-ulp rounding difference that would silently break the hard
  `generated_ids` gate.

Fix applied in **both** rotary branches (`rotary==dim` and partial `rope_dim>0`):
the fused rounding is emitted **explicitly** and no multiply/add chain is left for the
contraction heuristic:

```c
#pragma clang fp contract(off)          /* scoped compound statement around the rope */
        float4 left=-(b*sine),right=a*sine;
#if defined(__aarch64__)
        __asm__("fmla %0.4s, %1.4s, %2.4s":"+w"(left):"w"(a),"w"(cosine));
        __asm__("fmla %0.4s, %1.4s, %2.4s":"+w"(right):"w"(b),"w"(cosine));
#else
        for(int lane=0;lane<4;lane++) { left[lane]=__builtin_fmaf(a[lane],cosine[lane],left[lane]);
                                       right[lane]=__builtin_fmaf(b[lane],cosine[lane],right[lane]); }
#endif
```

Notes:
* Clang 14 (this tree) has no `__builtin_elementwise_fma`, hence the FMLA inline asm;
  the non-AArch64 fallback uses `__builtin_fmaf` (still a true single-rounding FMA).
* The pragma is scoped in its own compound statement around the rotary block only, so the
  q/k normalization accumulation (`acc=acc+v*v`) of `normalize=True` models keeps its
  existing contraction and its prefill bits are untouched.
* The emitted fused kernel compiles to exactly **2 FMLA**; the two standalone products are
  `fmul`+`fneg`, so nothing can be re-fused by a different compiler context.
* New test `test_rope_fma_rounding_matches_generic_kernel` enforces this: it extracts the
  emitted C of both the fused kernel and the real generic rope kernel, compiles both with
  the CPU backend's clang flags, and asserts a fused multiply-add is present in both, plus
  that the fused source contains the explicit `fmla` and `contract(off)`.

### 9.2 Partial-rotary T=1 test added

New explicit test `test_partial_rotary_t1_q_and_cache_match_model_apply_rope`
(rope_dim=64, head_dim=128, heads=32, kv=2, T=1, random q/k/v, starts 0/1/200/511):
compares the fused FP32 query bytes against `model.apply_rope(q[..., :64]).cat(q[..., 64:])`
and the whole KV-cache FP16 bytes against the generic `stack(k,v).cast(fp16)` store
(including untouched rows), with `np.array_equal`.

Also added what the previous tests actually lacked: `test_full_rotary_matches_generic_graph`
compares the `rope_dim=0` full-head branch bit-for-bit against the generic path
(heads=16/kv=8/dim=128 T=1 and 5 rows, and 4/2/64 T=1). Both branches are now pinned to the
generic path, not just to each other.

Re-validation after the fix:
```
test_rockchip_qkv_decode_rope.py                                        9 passed
+qkv.py qkv_without_norm.py biased_qkv.py shared_pool.py int8.py
 +padding.py attention.py                                              79 passed, 7 skipped
```

### 9.3 Geometry confirmation (for the record)

ChatGLM3-6B GGUF metadata (`chatglm3-6b.Q8_0.gguf`, read directly):
`chatglm.attention.head_count=32`, `head_count_kv=2`, `embedding_length=4096`
=> `head_dim=128`; `chatglm.rope.dimension_count=64` = **half of head_dim**;
no `attn_q_norm`/`attn_k_norm` tensors and no attention bias tensors
(199 tensors = 28 blocks x 7 + token_embd + output_norm + output) => `qk_norm=0`,
`qkv_bias=False`. The fused decode path is gated on exactly
`qk_norm==0 and q_weight is None and k_weight is None and 0<rope_dim<=head_dim and
rope_dim%8==0` (plus `config.max_context<=4096`, benchmark uses 512), flag default OFF.


## 10. Placement-gate fix: why `prepared_qkv_blocks` was 0 on tg-exp-stream

First integrated hardware run (all three flags on) reported `prepared_qkv_blocks = 0`
while `fused_swiglu_ffn_blocks=28` and `cpu_attention_blocks=28`. The kernel and the env
were fine; one predicate of the install gate could never be true for ChatGLM3.

Failing predicate (last clause of the gate):
```python
and (full_rotary_prefill or isinstance(query_weight,Tensor) and isinstance(key_weight,Tensor)
     and all(w.device=='CPU' and w.dtype in (dtypes.half,dtypes.float) for w in (query_weight,key_weight)))
```
For ChatGLM3-6B: `head_dim=128`, `rope_dim=64` => `full_rotary_prefill` is False (it
requires `head_dim==rope_dim`); `qk_norm==0` and the GGUF has no `attn_q_norm`/
`attn_k_norm` tensors => `query_weight=key_weight=None` => `isinstance(None,Tensor)` is
False => clause False => the branch is skipped and `decode_rotary=True` is never consumed.
It is self-contradictory: `decode_rotary` itself requires `query_weight is None and
key_weight is None`, while this clause demands a Tensor unless the model is a full-rotary
prefill model. Partial rotary is exactly the case the route was written for, so the gate
was structurally unreachable for it.

Everything else passed for ChatGLM3 (checked): `--fuse-projections` makes
`block.attn_qkv` a `RockchipProjections` (rockchip.py:688), `prepared_attention_compatible`
is only set False by gemma4, softcap 0, max_context 512, no attention gates,
head_dim%8==0, kv_heads 2 <= heads 32.

Fix: allow the decode-rotary route to satisfy the normalizer clause itself:
```python
normalizers_ready = full_rotary_prefill or decode_rotary or (
    isinstance(query_weight,Tensor) and isinstance(key_weight,Tensor)
    and all(w.device=='CPU' and w.dtype in (dtypes.half,dtypes.float) for w in (query_weight,key_weight)))
```
This is equivalent to the verifier's one-line `or decode_rotary` fix and keeps the existing
full-rotary prefill behaviour (`unnormalized` / normalizer tensors) untouched.

For testability and to keep the counter honest, the whole install is extracted into
`install_prepared_qkv(block, config, *, fused_qkv, fused_qkv_without_norm, precision) -> bool`
(rockchip.py:334); `configure()` now does
`if install_prepared_qkv(...): prepared_blocks += 1`, so
`placement['prepared_qkv_blocks']` is the number of successful installs.

Surgical patch for the integrated tree (tg-exp-stream's rockchip.py also carries the stream
team's FFN change, so the whole file must not be replaced):
`stream-gate-oneliner.patch` (one line, applies to the current stream file).

Regression test `test/runtime/test_rockchip_prepared_qkv_install.py` (pure placement logic,
no NPU/clang): 28 mock ChatGLM3-shaped blocks + a RockchipProjections-shaped INT8 joint go
through the real `install_prepared_qkv`; asserts 28/28 installed (the number that increments
`prepared_qkv_blocks`), hook is `RockchipInt8PreparedQKV` with `rope_dim==64, decode==True`;
flag OFF installs nothing; full-rotary prefill still installs with `decode=False` for flag
0 and 1; the unnormalized prefill path still installs; and every unrelated guard
(fused_qkv off, attention gates, softcap, max_context>4096, incompatible block, rope_dim%8)
still blocks.

Expected A/B signature after the fix: `placement.prepared_qkv_blocks == 28`; per-token
profile gains `CPU:rockchip_prepare_qkv` (28 calls) and loses 28 calls each of
`CPU:E_32_32_2_2`, `CPU:E_2_32_2_2_2` and the QKV `CPU:rockchip_dequantize`; NPU submits
unchanged.


## 11. Fix for the net-negative first hardware run: CPU:E_36_2_32_2 was the QKV bias

First integrated stack run (merge + host-fuse + this lever): `prepared_qkv_blocks=28`,
ids exact, but the lever was NET NEGATIVE because a new 4608-element kernel appeared:
`CPU:E_36_2_32_2`, 28 calls/token, 37.2 us/call, **1.042 ms/token**, at the head of the
decode graph.

### Root cause

ChatGLM3-6B has a per-layer fused QKV bias: GGUF contains 28 x
`blk.N.attn_qkv.bias` of shape `(4608,)` (verified by parsing the checkpoint header; the
previous claim "no attention bias" was wrong - 199 tensors = 28 x 7 + token_embd +
output_norm + output, where 7 includes `attn_qkv.bias`). With
`--defer-weight-realization` that bias is a *lazy* gather over the fused GGUF tensors
(`RockchipProjections.__init__`: `source.bias = Tensor.cat(*biases)`;
`RockchipInt8PreparedQKV.__call__` passes `bias=joint.bias`), so
`prepare_qkv_int8`'s `bias.contiguous()` (rockchip_qkv.py, `bias_values=(bias.contiguous(),)`)
re-materialises it with a head-permutation + FP32->FP16 cast **inside every replayed
token**, once per layer. Because the bias is weight-only the scheduler emits the 28
copies at the head of the graph, where they are pure serial preamble (they delay the
token's first NPU submit by ~1.04 ms).

The emitted C (recovered by the verifier from the JIT cache key) writes `__fp16[4608]`
from a `unsigned char[18432]` (4608 FP32 GGUF bytes) plus an `__fp16[256]` V source with
a `l0<32 / 32<=l0<34 / l0>33` head mask, confirming the bias gather.

### Fix (surgical, bit-exact)

Realise the bias ONCE at install time instead of per replayed token:
`RockchipPreparedQKV.__init__` (rockchip.py) now does

```python
joint = getattr(projections,'joint',None)
bias = getattr(joint,'bias',None)
if isinstance(bias,Tensor) and bias.device=='CPU':
  joint.bias = bias.contiguous().realize()
```

258 KB of resident FP16 bias for ChatGLM3 (28 x 4608 x 2 B). The `bias.contiguous()` in
`prepare_qkv_int8` then becomes a no-op and the custom kernel reads a resident buffer.
Flag-off behaviour is untouched (the mutation only runs when the prepared hook is
installed); prefill (which also materialised the bias per prepared call) benefits too.
Bit-exactness holds because only *when* the same cast runs changes, not its arithmetic;
the bias operand values are identical, and the bias was already fp16 in the fused path.

### CPU evidence

`test/runtime/test_rockchip_prepared_qkv_install.py` (10 tests):
* `test_lazy_qkv_bias_materialises_a_kernel_per_call`: a deferred/strided fp16 bias costs
  one kernel per `.contiguous()`; a realised bias schedules none.
* `test_install_realizes_qkv_bias_once`: after `install_prepared_qkv`, `joint.bias` is
  resident, contiguous, fp16, shape (4608,), and `.contiguous()` schedules **0** kernels.
* `test_prepare_graph_bit_exact_with_realized_bias_and_no_extra_kernel`: the
  `prepare_qkv_int8` graph with a lazy bias has exactly **one more** host kernel than with
  the realised bias (the 4608-element materialisation) and both graphs produce
  `np.array_equal` identical q values.
Plus 28/28 installs for ChatGLM3 geometry still pass. Full CPU golden suite after both
fixes (int8, padding, attention, qkv, qkv_without_norm, biased_qkv, shared_pool,
decode_rope, prepared_qkv_install) = 89 passed, 7 skipped, 8 subtests.

### Expected ms

* label removed: 28 x 37.2 us = **1.042 ms/token** (the whole E_36 entry).
* the block is pure serial preamble before the token's first NPU submit, so the wall
  saving should be close to the label saving: **~0.9-1.04 ms/token**.
* lever arithmetic: the three kernels this lever replaces cost 0.644 ms/token and the
  fused kernel costs 0.136, so with the bias kernel gone the lever is
  **+0.51 ms/token label** vs the pre-lever stack (it was -0.53 before this fix).

Patches for the integrated tree (applies on top of the gate one-liner):
`stream-bias-realize.patch` (1 hunk, rockchip.py);
CPU test: `test_rockchip_prepared_qkv_install.py` (new file, optional).


## 12. Attention ILP: `per` is ALREADY 8; candidate paired-QK loop (awaiting GO)

### 12.1 The requested per=4 -> per=8 change does not exist to make

Evidence from the integrated tree (`tg-exp-stream`, and rockchip_cpu.py is byte-identical
across pristine `tg-exp`, this tree and the stream tree: sha256 `9236dee3...`):

* `rockchip_cpu.py:241` `slice_per = heads//4` = 32//4 = **8**
* `rockchip_cpu.py:248-250` `const int lo=worker*8,hi=lo+8;` then `_decode_head_slice(..., per=slice_per, ...)`
  => **per=8 head slice per worker**
* pool architecture: `rockchip_pool.c:13` three worker threads on CPU5-7
  (`start_pool(5)`) and `rockchip_pool.c:83` `fn(args,pos,0)` runs the 4th group on the
  calling thread (pinned to CPU4) => **4 groups, one per A76 core, 32/4 = 8 heads each**
* emitted C of the shipped worker (from the integrated tree):
  `const int lo=worker*8,hi=lo+8; for(int base=lo;base<hi;base+=8) { ... q0..q7 ...
  a0=a0+q0[c]*key; ... a7=... }` => 8 independent head accumulators x 4 float4 lanes =
  **32 independent FMA chains**, and tile = min(4,16/per) = 2.

This is the "attention head slice" win already recorded in `progress.md` (#6). The
hypothesis direction is right, the change was already made.

### 12.2 Measurements (server time, one worker, identical file; median of 200-300 calls, taskset -c 4)

Measured before the soak on the same `rockchip_cpu.py` (sha256 `9236dee3...`). Method:
single-threaded stand-in for the pool dispatcher (the generated kernel runs exactly one
worker's 8-head slice), capture the compiled program's runtime and time the runtime call
itself so Python/graph-build is excluded. Corrected fake-dispatcher semantics
(0 = handled) after an earlier harness bug; the shipped number now cross-checks the
production label: 57.46 us at ctx 192 x (160/192) = 47.9 us vs profiled 48.8 us.

| variant | ctx=192 | ctx=512 | delta @192 |
|---|---:|---:|---:|
| **per=8, tile=2 (shipped)** | **57.46 us** | **142.04 us** | - |
| per=8, tile=1 | 61.25 us | 161.87 us | +6.6% |
| per=8, tile=4 | 75.25 us | 189.29 us | +31% |
| per=4 (tile auto=4) | 66.50 us | 165.96 us | +15.7% |
| per=2 | 80.50 us | 203.00 us | +40% |
| reference: no pool, full 32 heads single-thread | 234.5 us | 627.5 us | 4.08x |

So per=8/tile=2 is the best of the family, and the shipped config is already at it.
Per=4 is 16% worse, not better. The wall equals one worker's slice (4-way balanced), so
there is no dispatch overhead to recover either.

### 12.3 The one genuine remaining bit-exact lever: paired-QK loop (candidate, default OFF)

The QK phase reloads every query vector once per prefix position:
`for t { for c { 8 q loads + 1 key + 8 FMA } }` = 8 heads x 32 c x ~160 positions
= ~41k query-vector loads per worker per layer, against only 256 unique q vectors.
Candidate `ONPU_CPU_ATTN_QK_PAIR=1` processes **two prefix positions per iteration** and
reuses `q_i[c]` for both keys (`for(;t+1<total;t+=2) { s0,s1; 16 accs; for c { k0,k1;
a_i+=q_i[c]*k0; b_i+=q_i[c]*k1 } }`, unpaired tail for odd lengths). Every per-head dot
keeps ascending `c` order and the same `((a0+a1)+a2)+a3` lane reduction, so it is
bit-exact by construction; a one-shot CPU build confirmed the emitted paired loop and
`np.array_equal(off, on) = True` at ctx 192 and ctx 7 (odd). Extra live registers: 16
float4 accumulators + 2 key vectors + 8 query vectors ~= 26 of 32 (a formal asm spill
count and the timing are queued for GO; if it spills the variant is discarded).

Expected (to be measured at GO, not claimed as measured): query loads in QK halved;
attention runs at ~0.76 float4-FMA/cycle of the 2/cycle A76 roofline and per=4 being
slower shows load/latency pressure is real, so 10-20% of the 1.366 ms label =
**0.13-0.27 ms/token** (48.8 -> ~40-44 us/call), wall ~0.1-0.2 ms.

Deliverables (ready, unvalidated until GO):
* patch vs tg-exp-stream (rockchip_cpu.py only, applies cleanly):
  `stream-attn-qk-pair.patch`
* test: `test/runtime/test_rockchip_attention_qk_pair.py` (bit-exact off-vs-on for
  ctx 1/2/7/8/63/64/192/511/512, plus a guard that the paired form keeps the exact lane
  reduction and single ascending c loop)
* the file also keeps the shipped behaviour when the flag is unset (default OFF).


## 13. task-5 validation of `ONPU_CPU_ATTN_QK_PAIR`: VALIDATED bit-exact, but DROP for hardware

Patch applied in `tg-exp-host` (sha256 of rockchip_cpu.py `b6edb4db...` = exactly what
`stream-attn-qk-pair.patch` produces from pristine).

### 13.1 Bit-exactness

* `test/runtime/test_rockchip_attention_qk_pair.py`: 2/2 passed. `np.array_equal(flag
  off, flag on)` at ctx **1 / 2 / 7 / 8 / 63 / 64 / 192 / 511 / 512** including the odd
  tail; plus a guard that the paired form keeps each head's
  `((a0+a1)+a2)+a3` lane reduction, the single ascending `c` loop, one paired loop and
  one odd-tail loop.
* Full 32-head output compared with a sequential 4-group dispatcher: equal,
  `max_abs_diff = 0.0`.
* Real `AttentionPool` (main thread CPU4 + 3 workers CPU5-7) outputs: equal,
  `max_abs_diff = 0.0`.
* Goldens: `test_attention.py test_rockchip_padding.py test_rockchip_int8.py
  test_rockchip_attention_qk_pair.py` = 47 passed, 7 skipped.

### 13.2 Timing (server time of the kernel call, median of 150-200 calls, CPUs 4-7)

Single worker slice (sensitive comparison):

| ctx | off | on | delta |
|---:|---:|---:|---:|
| 192 | 57.46 us | 55.42 us | **-3.6%** |
| 512 | 140.58 us | 134.46 us | **-4.4%** |

REAL production dispatch (AttentionPool: 4 groups, one per A76 core):

| ctx | off | on | delta |
|---:|---:|---:|---:|
| 160 | 49.00 us | 47.25 us | **-3.6%** |
| 192 | 57.46 us | 55.42 us | **-3.6%** |
| 512 | 141.75 us | 136.21 us | **-3.9%** |

The off measurement at ctx 160 (49.00 us) matches the profiled label (1.366 ms / 28 =
48.8 us), which validates the harness end-to-end.

### 13.3 Register spills

Emitted C compiled with the backend's real clang flags, `pool_head_part` body:

| | asm lines | fmla | [sp refs | q-reg [sp] accesses |
|---|---:|---:|---:|---:|
| off | 510 | 30 | 42 | 16 |
| paired | 718 | 46 | 46 | 16 |

The 16 q-register stack accesses are identical in both and are the AArch64 prologue
callee-saves, not hot-loop spills; pairing adds only 4 stack references and the measured
4% speedup confirms it does not spill the inner loop.

### 13.4 Verdict: VALIDATED, but too small for a hardware slot -> DROP for A/B

Attention 1.366 ms/token -> **-3.6 to -4.4% => label ~-0.045 ms/token**; at the measured
76-90% pass-through that is **-0.034 to -0.041 ms/token wall**. The soak paired-ratio
resolution floor is 0.6-1.1 ms, i.e. this effect is ~15-30x below what a soak can resolve
and ~1/12 of the 0.5 ms minimum contribution the team needs. Recommendation: keep the
patch + default-OFF flag in the tree as a free, bit-exact micro-win to bundle if an arm
is built anyway, but do not spend a hardware slot solely on it. Attention is also close to
its practical floor: even halving its 1.366 ms would only give ~0.68 ms label, so the
remaining 0.5-1.5 ms is more likely in the copy (0.88 ms), external-generate (0.68 ms) and
guard/overhead buckets.

### 13.5 Reproduce

```
# bit-exact tests + goldens
cd /home/orangepi/tg-exp-host
DEV=CPU ROCKCHIP_TEST=0 /home/orangepi/tinygrad/.venv/bin/python -m pytest   test/runtime/test_rockchip_attention_qk_pair.py test/runtime/test_attention.py   test/runtime/test_rockchip_padding.py test/runtime/test_rockchip_int8.py -x -q -n2

# timing (uses CPU4-7 briefly for the real-pool section; not during a hardware run)
PYTHONPATH=/home/orangepi/tg-exp-host /home/orangepi/tinygrad/.venv/bin/python   /home/orangepi/oNPU/scripts/bench_attn_qk_pair.py
```
Patch: `stream-attn-qk-pair.patch` (rockchip_cpu.py only, 2 hunks, applies cleanly to
tg-exp-stream). Test: `files/test/runtime/test_rockchip_attention_qk_pair.py`
(sha256 e25502a3...). Bench: `scripts/bench_attn_qk_pair.py`
(sha256 66d8446f...). Hardware A/B if ever wanted:
`--arm-env "qk_pair:ONPU_CPU_ATTN_QK_PAIR=1"`.


## 14. Fused attention -> INT8 activation quantise (`ONPU_CPU_ATTN_FUSE_Q8`)

Every decode layer does: attention kernel -> [FP32 attention-output materialisation for the
projection] -> `rockchip_quantize` (4096-wide row) -> COPY -> o_proj NPU. The attention
kernel now has an opt-in epilogue that emits, as two extra outputs, exactly the uint8
payload (64-byte header with the FP32 row scale + int8 codes) and the float scale that
`rockchip_int8.quantize(attention_out)` would produce. The graph then calls the o_proj
INT8 path with that pre-quantised payload, so the separate quantise launch (and any FP32
materialisation of the attention output on that edge) disappears.

### Implementation

* `rockchip_cpu.py`: `_attention(..., quantize_out=False, q8_payload=None, q8_scale=None)`
  appends a quantise epilogue to the generated attention kernel: after the worker dispatch
  completes, the main thread computes the row max / non-finite flag over the head-major
  FP32 output and quantises it with the exact `_quantize` algorithm (same `float4` max
  order, `largest/127.0f`, `1e-8` clamp, `frmintn` round-even + -127..127 clamp, NaN path),
  writing the 64-byte payload header + codes and the scale. Workers' dispatch success now
  jumps to the epilogue instead of returning. `_cpu_attention(..., quantize=True)` returns
  `(payload, scales)`; new public `decode_attention_quant`.
* `rockchip_int8.py`: `npu_from_quantized(layer, payload, activation_scales, *, batch,
  tokens)` - the decode single-part INT8 projection path with quantise skipped
  (`raw_int8_matmul` + `_dequantize`, same arithmetic); validates the geometry.
* `rockchip.py`: `ONPU_CPU_ATTN_FUSE_Q8` (ContextVar, default 0) + testable
  `install_attention_q8(block, config, *, pool, cpu_fast_softmax)` which installs
  `block.decode_attention_quant` and `layer.npu_from_quantized` only for the supported
  decode geometry (INT8 single packed tile, `columns==depth==padded_depth==n_heads*head_dim`,
  no QK-norm/head-gate/output-gate, no input scale). Placement reports
  `cpu_attention_q8_blocks` (expect 28).
* `model.py`: both decode branches (prepared-QKV and generic) prefer the fused hook when
  installed; flag off => zero behaviour change.

### Bit-exactness (CPU)

* `test/runtime/test_rockchip_attention_q8_fuse.py` (3 tests): the fused payload **bytes**
  and scale are `np.array_equal` to `quantize(attention_out)` for ctx
  **1/2/7/8/63/64/160/191/192/511/512** (odd tails included); the consumer
  `npu_from_quantized` produces the same projection output as the generic
  `packed_int8_matmul` path for the same weights/payload/scale with the INT8 matmul mocked;
  the install gate accepts exactly the supported geometry.
* Goldens: `test_rockchip_attention_q8_fuse.py test_attention.py test_rockchip_padding.py
  test_rockchip_int8.py test_rockchip_qkv_decode_rope.py
  test_rockchip_prepared_qkv_install.py` = 67 passed, 7 skipped.

### Measured CPU time (real 4-group AttentionPool, server time of the kernel call)

| ctx | shipped: attention + attention-out quantise | fused: attention+q8 | saving |
|---:|---:|---:|---:|
| 160 | 49.00 + 12.25 = 61.25 us | 55.42 us | **5.83 us** |
| 192 | 57.46 + 12.25 = 69.71 us | 63.58 us | **6.13 us** |
| 512 | 141.75 + 12.25 = 154.00 us | 148.17 us | **5.83 us** |

Per token (28 layers): **0.163-0.172 ms label**; at the measured 76-90% pass-through that
is **0.124-0.155 ms/token wall**. The fused kernel's epilogue costs ~6.5 us single-threaded
after the workers join (cheaper than the standalone 12.25 us quantise call because the
values are hot and no launch/setup is paid). If the profiled 0.073 ms `CPU:E_1024_4` on the
attention->quantise edge is an FP32 materialisation of the attention output, it is also
eliminated by the fused path (the fp32 output is now kernel-internal), taking the total to
~0.24 ms label; the mock amount chain does not reproduce that extra kernel, so 0.163-0.172
is the firm measured number and the E_1024_4 is a possible bonus.
A distributed epilogue (worker-local max during the store + one extra pool dispatch to
write the codes) could recover another ~2-3 us/layer (~0.06-0.08 ms) but adds
synchronisation complexity; not implemented.

### Deliverables / flags

Patch vs the current tg-exp-stream (applies cleanly): `stream-attn-q8-fuse.patch`
(6 files: rockchip_cpu.py, rockchip_int8.py, rockchip.py, model.py, new test, new bench).
Flag: **`ONPU_CPU_ATTN_FUSE_Q8=1`** (default OFF). Hardware A/B arm:
`--arm-env "attn_q8:ONPU_CPU_ATTN_FUSE_Q8=1"`, expected placement
`cpu_attention_q8_blocks == 28`.
Reproduce timing: `PYTHONPATH=<tree> taskset -c 4-7 python <tree>/scripts/bench_attn_q8_fuse.py`.
