# MiniCPM3-4B decode: COPY census (MEASURED) + touch/borrow applicability

**STATUS: CLOSED 2026-11-10 — verdict "no material copy win on MiniCPM3".** The
Lead accepted the numbers below and kept `ONPU_REPLAY_TOUCH_OUTPUTS` as documented
default-OFF backlog for future models whose copies are not already borrowed. No
hardware capture/patch was applied to a benchmark tree; this doc is the final
drop for task-16.

Owner: copy-trim (task-16), 2026-11-10. Census measured from the recorded decode
profile `vlm-bench/rkllm-target-reproduction-20261106/runs/prof-minicpm-prefill/profile.jsonl`
(122 decode replays, submits=438, label total 174.241 ms). Recipe:
`run_onpu_minicpm_only.sh` (Nov-6 baseline: native replay, **borrow on, native-from
on, FFN packed upload on**, CPU MLA). The replay source used for that capture is
byte-identical to the current verified tree's (`rockchip_replay.py` md5
`b0722613…`), so the coherency/alias behaviour measured here is the shipped
behaviour.

## 0. Headline (measured, not predicted)

| | ChatGLM3-6B (shipped) | **MiniCPM3-4B (measured)** |
|---|---:|---:|
| NPU submit calls / token | 171 (113 ioctls) | **438** |
| COPY calls / token | 312 | **876** (438 uploads + 438 downloads) |
| COPY bytes / token | 6.29 MiB | **7.35 MiB** (7,704,704 B) |
| **COPY ms / token** | 0.94 (borrow off) | **0.712** |
| copy share of label sum | 0.47 % | **0.41 %** (of 174.24 ms) |
| effective copy bandwidth | 7.0 GB/s | **10.8 GB/s** |
| per-copy average | 21 KB / 3.0 µs | 9 KB / 0.81 µs |

Why so cheap per byte: the MiniCPM3 recipe already runs with
`ONPU_REPLAY_BORROW_OUTPUTS=1 ONPU_REPLAY_BORROW_BATCH=1
ONPU_REPLAY_NATIVE_FROM=1 ONPU_FFN_PACKED_UPLOAD=1`, and the recorded graph reports
`native_execution.decode = {direct_inputs: 252, borrowed_outputs: 187}` — 187 of
the 438 downloads skip their memcpy (reader reads the NPU mapping) and 252 of the
438 uploads are written straight into the NPU mapping.

## 1. Measured per-label table

Delta over the 122 decode-replay intervals (`ns` deltas / 122), same derivation
as the arms runner. Bytes are exact from the graph geometry (per-block pattern
verified against the label stream).

### Downloads: 438 calls, 6,587,136 B (6.28 MiB), **0.5120 ms/token**

| producer (NPU matmul) | tensor | bytes/call | n | bytes/token | measured |
|---|---|---:|---:|---:|---|
| `rockchip_int8_1_12800_2560` | FFN gate+up joint int32 | 51,200 | 62 | 3,174,400 | domain 0 |
| `rockchip_int8_1_2560_4096` | FFN down part 1 int32 | 10,240 | 62 | 634,880 | domain 0/1 |
| `rockchip_int8_1_2560_2304` | FFN down part 2 int32 | 10,240 | 62 | 634,880 | domain 0/1 |
| `rockchip_int8_1_3840_768` | q_b int32 | 15,360 | 62 | 952,320 | adj. pair |
| `rockchip_int8_1_2560_2560` | attn_output int32 | 10,240 | 62 | 634,880 | |
| `rockchip_int8_1_768_2560` (pair with kv_a) | q_a int32 | 3,072 | 62 | 190,464 | adj. pair |
| `rockchip_int8_1_288_2560` | kv_a int32 | 1,152 | 62 | 71,424 | adj. pair |
| `rockchip_int8_1_{24384,24384,24384,320}_2560` | lm_head int32 (4 shards) | 97,536 x3 + 1,280 | 4 | 293,888 | domain 1 |

Measured label split: `COPY:ROCKCHIP->CPU` 0.3053 ms (310 calls, 0.985 µs/call),
`COPY:ROCKCHIP:1->CPU` 0.2067 ms (128 calls, 1.615 µs/call).

### Uploads: 438 calls, 1,117,568 B (1.07 MiB), **0.2003 ms/token**

| payload | bytes | n | bytes/token |
|---|---:|---:|---:|
| q_a activation (k=2560) | 2,624 | 62 | 162,688 |
| kv_a activation (k=2560) | 2,624 | 62 | 162,688 |
| q_b activation (k=768) | 832 | 62 | 51,584 |
| attn_output activation (k=2560) | 2,624 | 62 | 162,688 |
| FFN gate+up activation (k=2560) | 2,624 | 62 | 162,688 |
| FFN down p1 (k=4096) | 4,160 | 62 | 257,920 |
| FFN down p2 (k=2304) | 2,368 | 62 | 146,816 |
| lm_head activation (4 separate uploads, no `INT8_REUSE_ACTIVATION` in recipe) | 2,624 | 4 | 10,496 |

Measured: `COPY:CPU->ROCKCHIP` 0.1439 ms (310 calls, 0.464 µs/call),
`COPY:CPU->ROCKCHIP:1` 0.0564 ms (128 calls, 0.441 µs/call).

### Structure (per block, x62)

```
[2 payload uploads] -> 768_2560 + 288_2560 (adjacent submits: q_a, kv_a)
  -> [CPU dequant/quant] -> 3840_768 (q_b) -> [CPU MLA: proj/qk/softmax/pv]
  -> 2560_2560 (attn_output) -> [CPU dequant/quant] -> 12800_2560 (gate+up joint)
  -> [CPU swiglu pack + quant, 2 payloads] -> 2560_4096 + 2560_2304 (adjacent: down p1, p2)
head: 4 adjacent submits [320, 24384, 24384, 24384]
```
Two adjacent submit pairs per block (`[q_a, kv_a]`, `[down p1, down p2]`) and one
4-submit head group are what `ONPU_MERGE_SUBMITS=2` can merge (438 -> 312
submits, owned by another task; merging does **not** change the copy count).

## 2. MLA path: contributes no copies of its own

* `attn_k_b` / `attn_v_b` are CPU FP16 tables (162.5 MB, prepared once; recorded
  `cpu_mla_projection_packed_weight_bytes = 162,529,280`). They never reach the
  NPU, so no per-token transfer.
* The MLA KV cache is a realized CPU tensor (`cache_k.realize()` when
  `cpu_mla_attention`), so no cache upload/download.
* The CPU MLA attention/projections (27.19 ms: qk 9.49, pv 9.50, projection 7.32,
  softmax 0.89 — task-13's scope) consume the downloaded q_a/q_b/kv_a INT32 and
  produce the attn_output activation that is uploaded. So MLA adds no copy bytes
  beyond the attention-projection matmuls already counted above.

The pattern difference vs ChatGLM is structural: MiniCPM3 runs **7 NPU matmuls
per block x 62 blocks** (4 attention + 3 FFN) against ChatGLM's 6 x 28, i.e.
2.8x the copy call sites at a similar byte volume.

## 3. Opportunity assessment (honest)

The measured copy budget is **0.712 ms of a 185.86 ms token (0.38 %)**. Even
deleting every memcpy while keeping the required invalidates/cleans (which cost
~0.3 ms by themselves: 876 syncs, 6.6 MB of EL0 civac/cvac at the measured
~28 GB/s maintenance rate) bounds the win at **~0.3-0.4 ms/token**. With the
touch mode replacing a memcpy by a read-only warm-up (~25 % cheaper than memcpy
at every size, CPU-measured) the realistic claim on the copies it can reach is
**0.05-0.15 ms/token**; plain borrow variants could reach the upper end only if
they shift cost into readers that tolerate cold DRAM reads.

The single largest remaining item, if it is indeed still memcpy'd, is the FFN
gate+up download (62 x 51,200 B = 3.17 MB, 45 % of download bytes): the pack
reader is a *redirected writer* under `ONPU_FFN_PACKED_UPLOAD=1`, which the trim
predicate allows only for cache-line-disjoint NPU ranges. The probe below
reports, for every download, whether it is already borrowed and, if not, the
first failing predicate reason — so this is answered from one capture, not
guessed.

**Bottom line for the objective:** the MiniCPM3 decode copy lever is worth at
most ~0.2 % of the token and probably ~0.05 %. It cannot contribute materially
to the ~15 ms needed; it is a stackable trim, not a lever. The 438-submit merge
(~3-4.5 ms) and block-domain order (~1 ms) remain the model-agnostic wins.

## 4. Patch status and A/B env

* `analysis/copy_census/copy-trim.patch` (default-OFF `ONPU_REPLAY_TOUCH_OUTPUTS`,
  `ONPU_REPLAY_COPY_CENSUS`, `ONPU_REPLAY_DUMP_SOURCE`, pure borrow-predicate
  refactor, probe + CPU tests) applies unchanged to the current verified tree:
  target `rockchip_replay.py` is byte-identical to the patch baseline and
  `patch -p1 --dry-run` passes against `/home/orangepi/tg-exp-stream`.
* A/B env on top of the recorded MiniCPM3 recipe (one knob):
  `ONPU_REPLAY_TOUCH_OUTPUTS=1`
  (the recipe keeps `ONPU_REPLAY_BORROW_OUTPUTS=1 ONPU_REPLAY_BORROW_BATCH=1
  ONPU_REPLAY_NATIVE_FROM=1 ONPU_FFN_PACKED_UPLOAD=1`). Second arm if the census
  shows the gate+up downloads refused by the redirected-writer rule:
  `+ ONPU_FFN_PACKED_UPLOAD=0` (costs one 2,624 B upload memcpy per block).
* Capture command (Lead, single-owner, ~2 min for 2 passes at 16 tokens):

```
cd /home/orangepi/tg-exp-stream && \
/home/orangepi/tinygrad/.venv/bin/python scripts/probe_copy_census.py \
  --recipe minicpm3 --tree /home/orangepi/tg-exp-stream \
  --out /home/orangepi/oNPU/analysis/minicpm3/copy-census-$(date +%Y%m%d-%H%M%S)
```

  Writes the same `profile.jsonl` the Lead planned to capture, plus the per-copy
  census (sizes, emitted sync kind, borrow refusal reasons), per-call ns and the
  replay C source. Passes: `off` (recipe as-is) and `touch`
  (`+ONPU_REPLAY_TOUCH_OUTPUTS=1`); add `--session3` if the measured stack
  carries the merge/block-domain/fast-valid flags.

## 5. Note for the shared decomposition doc

`analysis/minicpm3/DECODE_DECOMPOSITION.md` reports "COPY total 0.71 ms, 46
copies/token". The 0.71 ms is correct, but the call count is **876**/token (four
COPY labels: 310 + 310 + 128 + 128), as computed above and consistent with
`captured_calls.decode` (STORE:CPU 438 + STORE:ROCKCHIP 310 + STORE:ROCKCHIP:1
128). Worth correcting before it feeds anybody's arithmetic.
