# Label inventory: ChatGLM3-6B INT8 decode, every profile label -> source op

Owner: verifier (task-4). Written 2026-11-09. Read this before quoting any
`summary.json` label number; there is a **1.3387x normalisation error** in the
`arms_cbuf` cohort (section 1) and a **configuration-provenance caveat**
(section 4).

Sources of truth:
- profile artifact: `/home/orangepi/oNPU/analysis/arms_cbuf/20261109-202029/r1..r4-{base,narrow_cbuf}/*.profile.jsonl`
- label emitter: `/home/orangepi/tg-decode-all/tinygrad/llm/kernels/rockchip_replay.py:195-197`
  (`label = f'{call.device}:{call.body.src[0].arg.function_name}'` for kernels,
  `f'COPY:{call.src[2].device}->{call.src[1].device}'` for copies)
- decode graph: `/home/orangepi/tg-decode-all/tinygrad/llm/model.py` (`TransformerBlock._attention`,
  `FFNBlock._feed_forward`) + `tinygrad/llm/kernels/rockchip.py`, `rockchip_int8.py`,
  `rockchip_cpu.py`, `rockchip_sigmoid.py`, `rockchip_grouped_int8.py`.
- call order verified against the replay label list (1423 label occurrences per decode replay).

---

## 1. THE NORMALISATION BUG (1.3387x) — read this first

`scripts/run_decode_arms.py` used to divide the cumulative replay profile by
**186** tokens (`# 128-token prompt + 64 generated - 6`). That is wrong: the
profile JSONL accumulates over **249 decode replays** (2 warmups + 2 runs = 256
benchmark tokens, minus 7 replays that ran before the native replay engaged).
Verified three ways on `r1-base/base.profile.jsonl`:

- 250 lines, one of which is an interleaved **prefill** replay (`submits=479`,
  `tasks=1437`; decode replays have `submits=171`, `tasks=513`). The other 249
  lines are one decode replay each, so the profile spans **248 replay intervals**
  (line 0 is the cumulative sample after the first replay).
- `counts` deltas over those 248 intervals are exact integers: attention
  `(6972-28)/248 = 28.0`, quantize `(42579-171)/248 = 171.0`, dequantize 143.0,
  `E_1024_4` 143.0, rmsnorm 57.0. Only the delta form is exact; reading the last
  line's cumulative counters alone leaves the first replay's token in.
- the last cumulative ROCKCHIP-label sum / 248 = **193.28 ms/token**, which is
  what the NPU phase must be from the wall decomposition (section 5).

So **`summary.json["labels"]` for arms_cbuf/20261109-20202029 is inflated by
1.3387x** (measured ratio summary/recomputed = 1.339 for every label; it is the
`cumulative_last_line / 186` used by the old code against the exact
`delta / 248`). Every number in the task briefs ("attention 1.75",
"quantize 1.63", "gated 1.48") is that inflated value. Corrected numbers are in
the table below; the old summary value can be recovered with
`corrected = old / 1.3387`.

Fixed in `/home/orangepi/oNPU/scripts/run_decode_arms.py`: the per-token value is
now computed from the profile itself -- drop lines whose cumulative counters go
backwards (the prefill replay), divide the `ns` delta between the first and last
surviving line by `kept_lines - 1`, and record that count as
`profile_tokens` in each arm. On this cohort it derives **248 intervals / 249
decode replays** and reproduces the delta per-token values exactly. The fix was
validated on all 78 profile files in `/home/orangepi/oNPU/analysis/arms*`
(every one derives 249 decode lines and integer calls/token).

Historical cohorts before arms_cbuf that were normalised by 186 (e.g.
`arms/20261108-211718`) have the same inflation; treat their `labels` the same way.
`summary.json` `decode_tps`/`trials` are unaffected — they come from the report,
not the profile.

---

## 2. Launch-count census (per decode token, from the label list)

Total label occurrences per decode replay: **1423**.

| group | count/token | note |
|---|---:|---|
| CPU kernels | **910** | includes all `E_*`, `rockchip_*`, `cpu_*`, `gpt2_argmax` |
| COPY (CPU<->NPU) | **342** | 171 payload uploads + 171 int32 output downloads |
| ROCKCHIP submits | **171** | 513 NPU tasks (3 tasks per submit) |
| **total** | **1423** | |

Per-label call counts (all integers, delta-derived):

`rockchip_quantize` 171, `rockchip_dequantize` 143, `E_1024_4` 143,
`E_4096_3` 84, `COPY:ROCKCHIP->CPU` 73, `COPY:ROCKCHIP:1->CPU` 76,
`COPY:ROCKCHIP:2->CPU` 22 (same split for `COPY:CPU->ROCKCHIP*`),
`rockchip_cpu_rmsnorm` 57, `CPU:E` 57, `E_3424_4` 56, `E_352_4` 56,
`rockchip_cpu_attention` 28, `E_32_32_2_2` 28, `E_2_32_2_2_2` 28,
`rockchip_gated_activation_vector` 28, `rockchip_grouped_dequantize` 28,
`cpu_packed_q8_embedding` 1, `E_16256_4` 1, `gpt2_argmax` 1.

ROCKCHIP submits by matrix shape (sums to 171; `NNN_KKK` = m=1, n, k from
`KernelInfo(f'rockchip_int8_{m}_{n}_{k}')`):

| shape / kernel | calls | what it is |
|---|---:|---|
| `rockchip_int8_1_4608_4096` | 28 | fused QKV projection (q 4096 + k 256 + v 256) |
| `rockchip_int8_1_4096_4096` | 28 | attention output projection (`attn_output`) |
| `rockchip_int8_1_24576_4096` | 28 | FFN gate+up, 24576-wide main tile |
| `rockchip_int8_1_2816_4096` | 28 | FFN gate+up, 2816-wide tail tile (27392 = 2 x 13696) |
| `rockchip_grouped_int8_3_1_4096_4096_3` | 28 | FFN down, first 3 K-parts grouped (3 groups of 4096) |
| `rockchip_int8_1_4096_1536` | 28 | FFN down, 4th K-part (k=1408 padded to 1536) |
| `rockchip_int8_1_24576_4096` | 2 | lm head, 2 x 24576 of 65024 |
| `rockchip_int8_1_15872_4096` | 1 | lm head tail (65024 - 2*24576 = 15872) |

The `ROCKCHIP:`, `ROCKCHIP:1:`, `ROCKCHIP:2:` label prefixes are the three NPU
weight domains created by `int8_weight_device()` (`ONPU_NPU_DOMAINS=3`), not
different kernels: e.g. o_proj is 21 submits on `ROCKCHIP` + 7 on `ROCKCHIP:1`
= 28. The lm head lives entirely on `ROCKCHIP:2`.

---

## 3. Per-token label table (CORRECTED: ns/token = delta / 248)

The table below is the `r4-narrow_cbuf` profile (the last, coolest round of the
cohort); `r1..r3` differ by <0.5% from thermal drift within the run. All `ms/tok`
are `(last - first) ns / 1e6 / 248`; all `us/call` are `delta_ns / delta_calls`.

`us/call` and `ms/token` are direct measurements from the replay profiler
(CPU `clock_gettime` around each call in the native replay). "Host" labels run
on CPU; "ROCKCHIP" labels are the CPU-observed *submit ioctl* block time, which
is backpressure-bound while the NPU is saturated, so their sum is the NPU phase
(see section 5).

| label | calls/tok | us/call | ms/tok | source (file:line emits it) | what emits it | conf. |
|---|---:|---:|---:|---|---|---|
| `ROCKCHIP:rockchip_int8_1_24576_4096` | 24 | 3177.6 | 76.26 | `rockchip_int8.py:150` `_matmul`; `:282` `raw_int8_matmul` | gate+up main tile; `n=24576` = `tile_columns` (`rockchip.py:166`) | high |
| `ROCKCHIP:1:rockchip_grouped_int8_3_1_4096_4096_3` | 22 | 1619.0 | 35.62 | `rockchip_grouped_int8.py:194` `_program`; called `:239` `raw_matmul` from `:218` `matmul` | FFN down first 3 K-parts grouped (`ONPU_GROUPED_DECODE_DOWN`) | high |
| `ROCKCHIP:rockchip_int8_1_4608_4096` | 25 | 637.7 | 15.94 | `rockchip_int8.py:150` | fused QKV projection (`--fused-qkv`) | high |
| `ROCKCHIP:1:rockchip_int8_1_24576_4096` | 4 | 3190.2 | 12.76 | same | gate+up main tile (domain 1) | high |
| `ROCKCHIP:1:rockchip_int8_1_4096_4096` | 21 | 567.9 | 11.93 | same | attention output projection (domain 1) | high |
| `ROCKCHIP:2:rockchip_grouped_int8_3_1_4096_4096_3` | 6 | 1617.5 | 9.71 | same | FFN down grouped (domain 2) | high |
| `ROCKCHIP:rockchip_int8_1_2816_4096` | 24 | 386.0 | 9.26 | `rockchip_int8.py:150` | gate+up 2816 tail | high |
| `ROCKCHIP:2:rockchip_int8_1_24576_4096` | 2 | 3157.4 | 6.32 | same | lm head, 2 x 24576 (domain 2) | med-high |
| `ROCKCHIP:1:rockchip_int8_1_4096_1536` | 22 | 216.0 | 4.75 | same | FFN down 4th K-part | high |
| `ROCKCHIP:2:rockchip_int8_1_4096_4096` | 7 | 566.7 | 3.97 | same | attention output projection (domain 2) | high |
| `ROCKCHIP:2:rockchip_int8_1_15872_4096` | 1 | 2036.3 | 2.04 | same | lm head tail 15872 | med-high |
| `ROCKCHIP:1:rockchip_int8_1_4608_4096` | 3 | 634.9 | 1.91 | same | fused QKV (domain 1) | high |
| `ROCKCHIP:1:rockchip_int8_1_2816_4096` | 4 | 384.1 | 1.54 | same | gate+up tail (domain 1) | high |
| `CPU:rockchip_cpu_attention` | 28 | 46.6 | **1.305** | `rockchip_cpu.py:333`/`:286`; called `:415 decode_attention`; wired `rockchip.py:838` | decode attention (GQA, head-sliced over 4 parked pool workers) | high |
| `ROCKCHIP:2:rockchip_int8_1_4096_1536` | 6 | 215.1 | 1.29 | `rockchip_int8.py:150` | FFN down 4th K-part (domain 2) | high |
| `CPU:rockchip_quantize` | 171 | 7.13 | **1.219** | `rockchip_int8.py:120`/`:116` `_quantize`; wrapper `:127` `quantize` -> `:142` | per-row INT8 activation quantize + scale; called from `packed_int8_matmul` / `raw_projection` / grouped matmul | high |
| `CPU:rockchip_gated_activation_vector` | 28 | 39.5 | **1.106** | `rockchip_sigmoid.py:172`/`:156`; wrapper `:178 sigmoid_pair_vector`; model hook `model.py:83` | fused SwiGLU `gate*sigmoid(gate)*up`, one float4 pass over 13696 | high |
| `CPU:rockchip_dequantize` | 143 | 3.80 | **0.544** | `rockchip_int8.py:234`/`:232` `_dequantize_tiles`; wrapper `:245 dequantize_tiles` | int32 output -> FP32: `(raw*act_scale)*weight_scale`, 3 vector tiles of n/3 | high |
| `COPY:ROCKCHIP->CPU` (all domains) | 171 | 3.76-4.84 | **0.735** | `rockchip_replay.py:196`; underlying STORE from `rockchip_int8.py:284` `result.to('CPU')` | int32 matmul output download (n x 4 bytes) | high |
| `CPU:E_32_32_2_2` | 28 | 17.9 | **0.500** | generic elementwise lowering of `model.py:98-101 apply_rope` (`:339-340`) | RoPE on Q (4096 el: 32 heads x 128); x1*cos-x2*sin | high |
| `CPU:rockchip_cpu_rmsnorm` | 57 | 6.78 | **0.386** | `rockchip_cpu.py:547`/`:536`; wrapper `:554 rms_norm`; model hook `rockchip.py:283` | RMSNorm rows: 28 attn_norm + 28 ffn_norm + 1 output_norm | high |
| `COPY:CPU->ROCKCHIP` (all domains) | 171 | 0.52-0.66 | **0.102** | `rockchip_replay.py:196`; STORE from `rockchip_int8.py:282` `payload.to(weight.device)` | INT8 activation payload upload (~4.2 KB) | high |
| `CPU:E_1024_4` | 143 | 2.59 | **0.371** | generic elementwise lowering | see section 3.1 (mixed bag: 84 attention/residual, 57 pre-graph, 2 tail) | high for 84, med for 57 |
| `CPU:E_3424_4` | 56 | 3.77 | **0.211** | generic elementwise lowering; from `rockchip_sigmoid.py:189-190` `.contiguous()` | 2 x 13696-el copy of gate and up halves before the fused SwiGLU kernel | med-high |
| `CPU:E_4096_3` | 84 | 2.09 | **0.176** | generic elementwise lowering | FFN-down input staging: 12288-el contiguous views (3 groups of 4096) + raw-int32 reshapes | med |
| `CPU:rockchip_grouped_dequantize` | 28 | 4.97 | **0.139** | `rockchip_grouped_int8.py:153`/`:147`; wrapper `:160 dequantize` | grouped int32 -> FP32 for the 3 down K-parts | high |
| `CPU:E_16256_4` | 1 | 33.4 | **0.033** | generic elementwise lowering | final logits staging before argmax (65024 = 16256 x 4) | med-high |
| `CPU:E_2_32_2_2_2` | 28 | 1.17 | **0.033** | generic elementwise lowering of `model.py:341-342` | `Tensor.stack(k,v).cast(cache dtype)` (512 el = 2 kv x 2 x 128) KV-cache store | high |
| `CPU:gpt2_argmax` | 1 | 22.7 | **0.023** | `rockchip_greedy.py:32`/`:13` | greedy argmax over 65024 logits | high |
| `CPU:E_352_4` | 56 | 0.33 | **0.018** | generic elementwise lowering | FFN-down 1408-el slices/copies (352 x 4) | med |
| `CPU:cpu_packed_q8_embedding` | 1 | 5.18 | **0.005** | `rockchip_embedding.py:34`/`:17`; opt-in `--cpu-q8-embedding` | Q8_0 embedding row dequant (vectorised win #2) | high |
| `CPU:E` | 57 | 0.08 | **0.005** | generic 1-element lowering | scalar/single-element ops; 2 after each attn_norm + 1 first op | low (see 3.2) |

Sub-totals (ms/token, corrected): **CPU 6.074 + COPY 0.838 + ROCKCHIP 193.280 =
200.19**, against a profiled-arm wall of ~203.6-205.0 ms (arms_cbuf ran at
76-77 C start, i.e. hot) and the unprofiled soak-v13 wall of 201.57 ms.
The 200.19 is the sum of measured label times; it is the most complete
decomposition available for this run.

### 3.1 What the 143 `E_1024_4` are (4096-element generic kernels)

Verified positions in the replay label list (1423 calls):
- **84 per token = 3 per layer**, at fixed slots: (a) immediately after
  `rockchip_cpu_attention` -> `attn.transpose(1,2).reshape(B,T,4096)`
  (`model.py:353`); (b) after the o_proj dequant -> residual add
  `h = x + attention*residual_scale` (`model.py:348`); (c) after the down
  dequant -> residual add of the FFN output (`model.py:349`).
- **57 at the head of the graph**, all before `cpu_packed_q8_embedding`; and
  **2 at the tail** around the output norm. These are not on the hot per-layer
  path; total cost of the 59 is inside the 0.371 ms/token label. Hypothesis:
  deferred-weight/decode-graph prologue elementwise ops (they appear before the
  embedding, which is the first data op). Confidence medium; the graph dump from
  the CPU emulator is the way to close this.

### 3.2 The 57 `CPU:E` (1-element kernels)

Positions: one first op of the graph, then **two immediately after every
`rockchip_cpu_rmsnorm` of an `attn_norm`** (28 x 2). Cost is 0.08 us/call,
5 us/token total; they matter only as launch-count noise. They are pure scalar
(one element) ops, almost certainly the count/index scalars that the attention
kernel takes (it is the only CPU kernel whose call signature has non-tensor
arguments in this graph). Low confidence on exact op identity, zero effect on
any decision.

---

## 4. Configuration provenance of the profiled cohort (IMPORTANT)

The `arms_cbuf` profile was produced by the shipped config **minus
`ONPU_INT8_REUSE_ACTIVATION`**:

- the profile shows **171 `rockchip_quantize` calls/token**. Without activation
  reuse the per-token quantize count is qkv 1 + o_proj 1 + gate/up 2 + down 2 =
  6/layer x 28 = 168, plus lm head 3 = **171**. With reuse on (the soak-v13
  shipped config) gate/up and lm head share one quantization: 5/layer x 28 +
  1 = **141** (confirmed by the `reuse_act` arm at `analysis/arms/20261109-100056`,
  whose quantize label is 1.400 vs base 1.632 in old-186 units).
- therefore the profiled per-token CPU total is ~0.17 ms/token HIGHER than the
  shipped config that soak-v13 measured; `E_*` / attention / copies are
  unaffected. The `base` vs `narrow_cbuf` A/B inside the cohort is internally
  consistent (both arms lack reuse), so the +1.02% narrow-CBUF result stands.
- `ONPU_INT8_REUSE_ACTIVATION` was in `SHIPPED_EXTRA` only after the arms_cbuf
  cohort; any per-label budget for the shipped config should subtract
  ~0.175 ms/token from `rockchip_quantize`.

Quantize-calls/token is a reliable config fingerprint (delta-derived, all 78
profile files in `analysis/arms*` derive integer counts):

| config | `rockchip_quantize` calls/token | where |
|---|---:|---|
| pre-`rms_all` baseline | 227 | `arms/`, `arms2/`, `arms_hs/`, `arms_ra/` bases |
| `rms_all` / `grouped_down` era | 171 | `arms_cbuf/` (this cohort), `arms_spin/`, `arms_stack2/` |
| shipped (`+reuse_activation`) | **141** | `arms_ra/reuse_act`, `arms_stack/stack` |

Note the 56-call drop from 227 -> 171 comes from `ONPU_CPU_RMS_ALL_ROWS`
(the dedicated RMSNorm kernel replaced the generic decomposition); the 30-call
drop from 171 -> 141 is reuse_activation (gate/up 2->1 per layer, lm head 3->1).

Also: the cohort ran at `temp_start_c` 76-77 C (hot). Its `decode_tps`
(4.877 base / 4.911 narrow) is NOT comparable to the 55 C soak numbers; only
label *shares* and the per-token structure are used here.

---

## 5. What this decomposition means for the objective (measured vs estimated)

| component | ms/token | basis |
|---|---:|---|
| ROCKCHIP submits (NPU phase) | **193.28** | **measured**: sum of CPU-clock times around the 171 submit ioctls in native replay |
| CPU kernels | **6.074** | **measured** (sum of the 910 CPU-label ns) |
| CPU<->NPU copies | **0.838** | **measured** (342 copies) |
| sum of measured labels | **200.19** | |
| unaccounted vs profiled wall (~203.6) | ~3.4 | **estimate**; includes hot-run drift, profiler bookkeeping, prefill/decode harness |
| soak-v13 wall | **201.57** | **measured** (unprofiled, 55 C, n=3 pairs x 5) |
| RKLLM wall | **198.02** | **measured** (same soak, 5.0500 tok/s) |
| gap | **3.55** | measured difference of the two walls |

The host total on the *shipped* config is therefore ~6.7 ms/token
(6.074 - 0.17 + 0.838), which matches the HANDOFF's "~6.8 ms" figure; the
`summary.json` numbers would imply ~9.0 and are wrong for the reason in §1.
Do not quote `summary.json` label values directly.

Note the per-call `us` values in §3 ARE valid (they come from counter deltas,
not from the /186 divisor) and are what the fixed-runner fit should use.

---

## 6. How to reproduce

```
# corrected per-label table + census (no hardware):
python3 - <<'PY'
import json,glob
...
PY
# or, after the runner fix, just re-run any arm and read its "profile_tokens".
```

The CPU emulator (`/home/orangepi/oNPU/scripts/cpu_decode_emulate.py
--dump-graph`) dumps the exact decode-graph call list with per-call buffer
dtypes/shapes and the generated C of every kernel; use it to settle any
remaining `E_*` identity question without touching the NPU.
