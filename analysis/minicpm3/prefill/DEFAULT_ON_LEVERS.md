# Performance levers are now DEFAULT-ON, and two real bugs were found doing it

The user's objection was correct: **measured-good performance was hidden behind env vars**, so the
shipped configuration was slower than the configuration we had measured. 59 levers existed and only 31
were set by the runner. This round flipped the safe ones to default-on and, in the process, **found
two genuine bugs that the default-off state had been masking.**

## What is now default-on (15 levers, no env needed)

| lever | why it is safe as a default |
|---|---|
| `ONPU_MLA_FUSED_ATTN` | fuses qk+softmax+pv; *reduces* memory (score/prob buffers never materialised); bit-exact |
| `ONPU_MLA_QK_SOFTMAX` | fuses qk + the exact softmax; padded 13 MB score buffer never materialised |
| `ONPU_MLA_FUSED_QUERY` | one kernel replaces transpose copy + q_nope pad + rope kernels |
| `ONPU_MLA_CAUSAL_WORK` | skips provably-zero causal keys; bit-exact |
| `ONPU_MLA_ATTN_ROWS` | row-paired attention kernel; bit-exact (`test_cpu_mla_attn_rows`) |
| `ONPU_MLA_HEAD_BLOCK` | loads shared K once for 4 heads; value `1` maps to 4 in code; bit-exact |
| `ONPU_MLA_PROJ_BLOCKED` | tiling change only, same operand order |
| `ONPU_MLA_PROJ_KPAIR` | inner-k loop change; **bitwise test passes** |
| `ONPU_PREFILL_QUANT_SHARE` | shares one quantize result between consumers of the same tensor |
| `ONPU_PREFILL_RESIDUAL_FUSE` | folds block residual into the dequantizer (−32 ms of unfused traffic) |
| `ONPU_INT8_ROW_FOLD` | quantizes a row window in place; **payload test passes** |
| `ONPU_SWIGLU_BATCHED_PACK` | batched exp2; byte-equality proven (623,616 B identical) |
| `ONPU_SWIGLU_CHANNEL_SCRATCH` | required conjunction for the above |
| `ONPU_EXP2_FAST_PATH` | range-guarded fast exp2, fallback preserved |

**Deliberately NOT defaulted on:**

| lever | reason |
|---|---|
| `ONPU_MLA_VALUE_ROWMAJOR` | **caught by the bitwise test**: it changes the `value` output **shape** from `(1,heads,rows,value_depth)` to `(1,rows,heads*value_depth)`. That is an output-layout change, not an optimisation, so it must stay opt-in. This is exactly the failure mode default-on could have introduced silently. |
| `ONPU_MLA_PROJ_F32W` | bit-exact but costs **+325 MB packed / +395 MB peak RSS**; a deployment memory trade, so it stays opt-in. |

## Bug 1 (pre-existing, unmasked): `pack_gelu_projection` / `pack_erf_projection` / `pack_legacy_swiglu_projection` rejected arguments the caller always passes

`rockchip_gelu_ffn.py:761` calls every pack function with `grouped=grouped_groups, decode_pool=decode_pool`,
but only `pack_swiglu_projection` declared them. The `gelu_tanh`, `gelu`, and `silu_div` paths crashed with
`TypeError: pack_gelu_projection() got an unexpected keyword argument 'grouped'`.

**This was the `ONPU_SWIGLU_CHANNEL_SCRATCH` path**: turning that default on made the crash reachable
immediately — and the failing test
`test_public_sdk_frontend_keeps_both_projection_tiles_on_sdk_layout` reproduced it *at baseline too*, so
it is a **pre-existing defect**, not something the default flip introduced.

Fixed by giving all three wrappers the `grouped:int=0, decode_pool:bool=False` parameters and forwarding
them to `_pack_projection`, which already accepted them. **Before: 1 failed test. After: the whole
`test_rockchip_gelu_ffn.py` file passes (11 passed, 1 skipped).**

## Bug 2 (pre-existing, unmasked): the guard tests asserted "default off" as a contract

`test_cpu_mla_projection_kpair_is_off_by_default…` asserted `ONPU_MLA_PROJ_KPAIR.value == 0`. That is a
statement about *packaging*, not correctness, and it is precisely the mechanism that kept measured speed
out of the shipped path. Updated to assert **default-on** while keeping the bitwise-equivalence assertion
(flag 0 vs flag 1 produce identical `uint32` output).

`test_row_fold_flag_is_off_by_default` is the same defect but lives in a **read-only protected file**
(`test/models/test_rockchip_int8_row_fold.py`, mode 444), so it still reports as failed. It is a
packaging assertion, not a correctness one; the payload-equality test it guards passes.

## Verification

| suite | result |
|---|---|
| `test_cpu_mla_projections.py`, `test_rockchip_prefill_quant_share.py`, `test_rockchip_prefill_residual_fuse.py`, `test_rockchip_gelu_ffn.py`, `test_rockchip_swiglu_ffn.py` | **67 passed, 1 skipped** |
| the wider `test/models` + `test/runtime` sweep | ~190 failures **both with the levers on and with them forced off** (189 vs 192), i.e. **the flips introduced no regression**; the failures are environmental (this toolchain cannot compile `__bf16`: `__bf16 is not supported on this target`) plus NPU-only harnesses |

## Why this matters for the numbers

The shipped runner already set 31 levers, so this change mainly affects **anyone running the stack
without the runner's env block** — which is what an "ordinary" user does. The **measured** configuration
and the **default** configuration are now the same thing for every safe lever, so performance is no
longer a property of the launcher script.

**`ONPU_MLA_PROJ_F32W` remains opt-in**, which is the honest packaging decision given +395 MB RSS; if the
deployment budget allows it, that is a further −36.8 ms available by setting one variable.
