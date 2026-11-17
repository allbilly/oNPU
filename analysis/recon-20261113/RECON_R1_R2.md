# Recon 2026-11-13 — R1 (can the rival record ids?) and R2 (disk reclaim inventory)

The filesystem recon below was captured read-only on 2026-11-13; no benchmarks, compiles, sudo, or
NPU runs were used. A later 2026-11-14 status refresh is recorded in R2.5: the 25 `.mypy_cache`
directories from the original inventory have been removed, and `/` has 12 GB free.

---

# R1 — Can the rival harness record true `generated_ids`? **YES, public API only. Feasibility = S.**

## R1.1 The public API already exposes the emitted id

`/home/orangepi/qwen3-bench/runtime-1.3.1/rkllm.h` (sha256 `4ad19442…`) — the **1.3.1** header the
audited cohort's runner was built against:

```c
typedef struct {
    const char* text;                             /**< Generated text result. */
    int32_t token_id;                             /**< ID of the generated token. */   /* line 299 */
    RKLLMResultLastHiddenLayer last_hidden_layer;
    RKLLMResultLogits logits;
    RKLLMPerfStat perf;
} RKLLMResult;
```

`token_id` is the **emitted** id (post-sampler, post-penalty), delivered on every
`RKLLM_RUN_NORMAL` callback. It is not an input field and not a logits field — it is the token the
runtime actually chose. Enum `RKLLMInferMode` has three members: `RKLLM_INFER_GENERATE = 0`,
`RKLLM_INFER_GET_LAST_HIDDEN_LAYER = 1`, `RKLLM_INFER_GET_LOGITS = 2`.

`/usr/include/rkllm.h` (sha differs; **older revision**, 10313 B vs 23464 B) also has
`int32_t token_id` (line 175) but its `RKLLMResult` has **no `perf` member** and its callback is
declared `void`, not `int`. ⇒ The older system header cannot compile the official runner.
`~/rkllm/rkllm-runtime/Linux/librkllm_api/include/rkllm.h` (23464 B) matches the 1.3.1 shape
(1 `token_id`). **Use the 1.3.1 header.**

Note the prompt's cited `~/qwen3-bench/rkllm.h` **does not exist**; the reference runner's header is
`~/qwen3-bench/runtime-1.3.1/rkllm.h`. `~/qwen3-bench/rkllm_bench.cpp` sha256 is
`562f1bf2733955cdfc879a44ed20d211fd3e636df1e40e6eabb51daf9b079300` — matches the hash in the task,
so that file is confirmed.

## R1.2 The three runners on disk, and which one records ids

| file | sha256 | records ids? |
|---|---|---|
| `~/qwen3-bench/rkllm_bench.cpp` | `562f1bf2…` | **no** — prints `text` + `perf` only |
| `~/vlm-bench/rkllm-target-reproduction-20261106/rkllm_bench_official.cpp` (the audited binary `858a709f…`) | `ef065d66…` | **no** — identical text-only callback |
| `~/oNPU/scripts/bench/rkllm_bench_official.token-capture.cpp` | `73f68bf1…` | **yes** — `gen_ids.push_back(result->token_id)` |

The patched runner is **already written, compiled and committed** (commit `54bcc1b`). Its binary
`~/oNPU/scripts/bench/rkllm_bench_official_tok` (sha `3d134a30…`, 2 `gen_ids` strings) links
`/lib/librkllmrt.so`, whose sha256 is `f25e9b099db08aaacd0a3ac62b4697d3951d6ae61ae41ea09f6702cfa89eb32c`
— **byte-identical to the audited cohort's `runtime_sha256`**. So ids are obtainable on the exact
audited runtime, with **no vendor change and no patched `librkllmrt`**.

## R1.3 The exact C snippet

```c
static int current_run, current_run_seen = -1;
static std::vector<int> gen_ids;

static int callback(RKLLMResult *result, void *, LLMCallState state) {
    if (state == RKLLM_RUN_NORMAL) {
        if (current_run_seen != current_run) { gen_ids.clear(); current_run_seen = current_run; }
        gen_ids.push_back(result->token_id);            /* <-- the only new line that matters */
        if (result->text) std::fputs(result->text, stdout);
    }
    if (state == RKLLM_RUN_FINISH) {
        std::printf("\n{\"run\":%d,\"gen_ids\":[", current_run);
        for (size_t i = 0; i < gen_ids.size(); i++) std::printf("%s%d", i ? "," : "", gen_ids[i]);
        std::printf("],\"prefill_tokens\":%d,\"prefill_ms\":%.3f,\"decode_tps\":%.3f}\n",
                    result->perf.prefill_tokens, result->perf.prefill_time_ms,
                    result->perf.generate_tokens * 1000.0 / result->perf.generate_time_ms);
    }
    return 0;   /* N.B. 1.3.1 callback returns int, unlike /usr/include/rkllm.h's void */
}
```
Build: `g++ -O2 -I~/qwen3-bench/runtime-1.3.1 rkllm_bench_official.cpp -lrkllmrt -o rkllm_bench_official`
(default loader picks up `/lib/librkllmrt.so`). ~3 lines of diff. **Estimate: S (<30 min**, including
a re-run of the existing cohort to attach ids to the audited timings).

## R1.4 Why post-hoc argmax reconstruction **cannot substitute** — quantified, this session

Prompt = the 128 ids in `…/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens`; logits from
`~/oNPU/analysis/minicpm3/prefill/rkllm_logits_first_token.json` (128 × 73448, one GET_LOGITS call):

| quantity | value |
|---|---|
| raw argmax at last prompt position (127) | **59320**, logit **11.3370** |
| occurrences of `59320` in the prompt | **15** |
| `1.1^15` | 4.1772 |
| `11.3370 / 1.1^15` | **2.7140** |
| argmax after applying `repeat_penalty=1.1` n-times | **1544**, logit **11.2627** |
| RKLLM's emitted id at step 0 (`RKLLM_TOKEN_REFERENCE.md`) | **1544** ✅ |

So the penalty **is** the reason the logits say 59320 and the run says 1544, and it is not a
"disabled penalty" anomaly — the GET_LOGITS buffer is simply **pre-sampler** output. A naive
post-hoc `argmax(logits)` returns **59320 ≠ 1544**: reconstruction is **not** equivalent.

And it is worse than a per-step penalty: greedy decoding under `repeat_penalty` is a **feedback loop** —
the penalty window at step *k* is the prompt **plus the ids already emitted at steps <k**. Those ids are
exactly the unknown being reconstructed. Step 0 is recoverable (prompt-only window, as above); step *k>0*
is **not** recoverable from prefill logits at all, and even with per-step logits you must first know the
earlier emitted ids to build the window. **⇒ Only `token_id` gives true ids.** Reconstruction gives a
lower bound at step 0 and nothing reliable after it.

## R1.5 Is `RKLLM_INFER_GET_LOGITS` the same mechanism? **No — a different inference mode.**

`~/oNPU/scripts/bench/rkllm_logits_probe.cpp` sets `param.max_new_tokens = 1` and
`infer.mode = RKLLM_INFER_GET_LOGITS` (enum 2), not `RKLLM_INFER_GENERATE` (enum 0). What came back
(`rkllm_logits_first_token.json`: `state=0`, `vocab=73448`, `ntok=128`) is **128 rows = the full prompt
length**, one row per prompt position, delivered before any generation. It does **not** generate a
token; it returns the model's unsampled output. That is why its argmax is 59320: the penalty is a
**sampler** stage, and GET_LOGITS returns the buffer *before* the sampler. It is therefore the correct
tool for **prefill logits comparison** and the wrong tool for **ids**.

Two artefact-level caveats worth recording:
- `rkllm_logits_run2.json` and `rkllm_logits_first_token.json` are **byte-identical**
  (both `48041da2…`) — so "two runs" is one run recorded twice; determinism of GET_LOGITS is
  **evidenced once**, not twice.
- The cohort JSON's `sampling` block says `top_p 1.0 / temperature 0.0 / ignore_eos true`, which
  **contradicts its own `protocol`** string ("the official runner uses top_k=1, top_p=0.95,
  temperature=0.8, repeat_penalty=1.1, ignore_eos=false"). The `sampling` block describes oNPU, not
  RKLLM. `top_k=1` makes temperature/top_p irrelevant to the argmax, but `repeat_penalty` is not —
  the metadata is **wrong as recorded**.

## R1.6 Verdict

**(a) Rebuild a runner against the public API only.** No vendor change (c). No patched `librkllmrt`
(b). (`RKLLMResult.token_id`; `LLMResultCallback`; `rkllm_run` with `RKLLMInferParam.mode`.)
A KV-cache read-back is not needed and the API offers no such route.

**Estimate S** — a 3-line diff on a runner that already exists, against a runtime whose sha is
identical to the audited one. The only real work is re-running the cohort so ids and timings come from
**one** binary.

**UNKNOWN (not established this session):**
1. Whether `token_id` is also populated in `RKLLM_RUN_FINISH` (only `RKLLM_RUN_NORMAL` is proven).
2. Whether `token_id` is the *sampled* id when `temperature > 0` — only greedy (`top_k=1`) is evidenced.
3. **Where the 64 ids in `RKLLM_TOKEN_REFERENCE.md` came from.** `gen_ids` appears in **no** raw log or
   JSON anywhere on disk (grep for `1544,9184` in `~/oNPU` and `~/qwen3-bench` returns nothing; the ids
   exist only in that `.md` plus 5 hits inside `opencode.db` = session text). The "3 runs byte-identical"
   claim is therefore **currently unverifiable from artefacts** and must be re-run to become evidence.
4. The header actually used to build `rkllm_bench_official_tok` (its `runner_sha256` is on record;
   the header sha is not).
5. `decode_steps` is 63 in the official runner but 64 ids were captured — off-by-one unresolved.

---

# R2 — Is there disk space for an audited w8a8 conversion? **YES, from the SAFE tier alone.**

`df -B1 /` at time of writing: **795,783,168 bytes free (0.74 GB)** of 249,342,058,496 (232 GB) — it
has got *worse* than the 2.3 GB in the task. 100 % used, 13.86 M free inodes.

## R2.1 Top-level snapshot from 2026-11-13 (`du -x -d1`, one pass)

| GB | path |
|---:|---|
| 122.47 | `~/vlm-bench` |
| 18.95 | `~/.cache` |
| 17.63 | `~/.codex` |
| 9.33 | `~/pilot` |
| 8.88 | `~/qwen3-bench` |
| 6.27 | `~/rkllama` |
| 4.76 | `~/oNPU` |
| 4.50 | `~/rk3588` |
| 3.49 | `~/.local` |
| 2.38 | `~/npu` |
| 11.56 | `~/tg-*` (29 worktrees; at capture, 25 carried a 405 MB `.mypy_cache`, total **6.20 GB**) |

`~/vlm-bench` = `baseline-20261021` 95.53 GB + `rkllm-target-reproduction-20261106` 21.40 GB + long tail.

## R2.2 Largest single files (the ones that actually move the needle)

| GB | path | note |
|---:|---|---|
| 12.99 | `~/.cache/tinygrad/cache.db` | JIT compile cache; `freelist_count = 0` ⇒ **no vacuum win**; no open fd now |
| 7.59 GiB (8.15 GB) | `…/rkllm-target-reproduction-20261106/hf-minicpm3-openbmb-d6b14dda/pytorch_model.bin` | retained HF source weights; conversion out of current scope |
| 6.18 | `…/checkpoints/ChatGLM3-6B/chatglm3-6b.Q8_0.gguf` | oNPU ckpt (KEEP) |
| 6.08 | `…/artifacts/chatglm3-6b-rk3588-w8a8-opt0.rkllm` | comparable rival (KEEP) |
| 5.99 | `…/baseline-20261021/telechat2-hf-source/` (4 bins) | HF source; its F16 GGUF already exists |
| 5.72 | `…/checkpoints/TeleChat2-3B/TeleChat2-3B-f16.gguf` | oNPU ckpt (KEEP) |
| 4.63 / 4.46 / 4.17 / 4.07 / 4.03 / 3.78 / 2.91 / 2.59 … | `…/checkpoints/*/*.Q8_0.gguf` | 17 oNPU ckpts (KEEP) |
| 4.20 | `…/artifacts/MiniCPM3-4B_RK3588_w8a8.rkllm` | comparable rival (KEEP) |
| 3.81 | `~/.codex/thread_history_1.sqlite` | session history |
| 11.75 | `~/.codex/sessions/` (single largest rollout 0.96 GB) | session history |
| 0.96 | `~/.local/share/opencode/opencode.db` (959,574,016 B; freelist 0.01 GB) | session history |
| 13.99 | `~/.cache/tinygrad/cache.db` | (same row as first) |

Ten `.rkllm` files, 12.6 GB total, **each with its benchmark-row status**:

| GB | file | benchmark row? |
|---:|---|---|
| 6.08 | `artifacts/chatglm3-6b-rk3588-w8a8-opt0.rkllm` | row 13 ✅ comparable |
| 4.20 | `artifacts/MiniCPM3-4B_RK3588_w8a8.rkllm` | row 12 ✅ comparable |
| 1.42 | `qwen3-bench/matched/Qwen3-0.6B-fp16-3core.rkllm` | **FP16, not w8a8** ⇒ not a row match |
| 1.41 | `qwen3-bench/matched/Qwen3-0.6B-fp16-1core.rkllm` | **FP16**, duplicate variant |
| 0.89 | `qwen3-bench/models/qwen3-0.6b_w8a8_rk3588.rkllm` | row 3 w8a8, but **no oNPU ckpt** ⇒ not comparable |
| 0.47 | `artifacts/LFM2.5-VL-450M-w8a8-opt0-normal1-ctx512.rkllm` | row 20 ✅ comparable (only auditable one) |
| 0.47 | `artifacts/LFM2.5-VL-450M-text-w8a8-opt1-ctx512.rkllm` | row 20 variant (opt1) |
| 0.21 | `vendor/text-w8a8-ctx8192.rkllm` | vendor reference, no row |
| 0.19 | `vendor/text-w8a8.rkllm` | vendor reference, no row |
| 0.02 | `parity/sdk-export-smoke128/synthetic-w8a8-opt0-ctx512.rkllm` | synthetic smoke |

Docker (`docker system df`, reported not pruned): Images 11 / 9.272 GB / **5.704 GB reclaimable (61 %)**;
Containers 110.6 kB; Volumes 5 / 459 B / 0 reclaimable; **Build cache 1.193 GB (23.36 MB reclaimable)**.
11 images include `qwen3-rkllm-converter:1.3.1-local` 2.74 GB (**the A1 converter — KEEP**),
`qwen3-rkllm-converter:1.2.3-local` 2 GB, `onnc/vp` 2.97 GB, kafka/strimzi/akhq/zookeeper ≈3.3 GB
(all unrelated to this project).

## R2.3 Exact-duplicate pairs found by SHA-256 at the 2026-11-13 scan (review before reclaim)

| GB | pair | sha256 |
|---:|---|---|
| 0.09 | `rkllm_logits_run2.json` == `rkllm_logits_first_token.json` | `48041da2…` both |
| 0.18 | `onpu_logits_exact.json` == `onpu_logits_fp16.json` | `86e5d565…` both |
| ~0.66 | `checkpoints/Qwen3.5-0.8B/Qwen3.5-0.8B-Q8_0.gguf` (0.76) vs `rkllama/models/Qwen3.5-0.8B-Q8_0.gguf` (0.78) | **not hashed this session** — sizes differ |

**Non-duplicates that look like duplicates (do NOT reclaim):**
- `~/.cache/huggingface/…/blobs/f47f7117…` (1.40 GB) vs `~/qwen3-bench/matched/fp16-hf/model.safetensors`
  (1.40 GB): sizes differ by 312 B and sha256 **differs** (`f47f7117…` vs `31127457…`) ⇒ genuinely two files.
- `rkllama/models/Qwen3.5-0.8B-Q8_0.orkpack.gguf` (`dfcac498…`) vs `Qwen3.5-0.8B-Q8_0.gguf`
  (`37ae482d…`) ⇒ different content; `gpt2` pair likewise differs.

## R2.4 KEEP (do not touch)

`~/tinygrad`; `~/oNPU` (git 343 MB + analysis 3.19 GB + `.data` 891 MB); `~/tg-decode-all`;
`~/tg-commit`; `~/vlm-bench/rkllm-target-reproduction-20261106/artifacts/{chatglm3-6b-rk3588-w8a8-opt0,
MiniCPM3-4B_RK3588_w8a8, LFM2.5-VL-450M-*}.rkllm`; all 17 oNPU checkpoints under
`~/vlm-bench/baseline-20261021/checkpoints/*` plus the root-level ones; `~/.dsh/sessions`;
`~/.local/share/opencode/*.db`; `qwen3-rkllm-converter:1.3.1-local`;
and **`…/hf-minicpm3-openbmb-d6b14dda/` (8.15 GB / 7.59 GiB)** — retained HF source weights; any
conversion is outside the current scope.

## R2.5 Historical reclaim candidates — not a current action list

The table reflects the 2026-11-13 scan, not a current cleanup plan. The `.mypy_cache` candidates are
already reclaimed; the remaining items have not been re-inventoried or authorized. Commands are
retained as historical audit detail only—do not run them without a fresh inventory and explicit
approval.

| path | GB at scan | why redundant | status / risk | historical command (not authorization) |
|---|---:|---|---|---|
| `~/.cache/tinygrad/cache.db` | 12.99 | pure JIT artifact cache; regenerable; freelist 0 so no vacuum | not re-inventoried; benchmark-warm and deletion needs review | `rm -f ~/.cache/tinygrad/cache.db` |
| `~/tg-*/.mypy_cache` (25 dirs) | 6.20 reclaimed | type-check cache, 405 MB × 25 at the original scan | **DONE 2026-11-14** — all 25 dirs removed; current recount is zero | already reclaimed; no action |
| `…/baseline-20261021/telechat2-hf-source/` | 5.99 | HF source whose output `TeleChat2-3B-f16.gguf` (5.72 GB) already exists on disk | needs confirmation | `rm -rf …/telechat2-hf-source` |
| docker images (kafka/strimzi/akhq/zookeeper/onnc-vp/conv-1.2.3) | 5.70 | `docker system df` reclaimable; unrelated stacks | needs confirmation | `docker image rm tchiotludo/akhq zookeeper:3.7.2 wurstmeister/kafka quay.io/strimzi/kafka:0.23.0 onnc/vp qwen3-rkllm-converter:1.2.3-local` |
| 8 non-comparable `.rkllm` (2×FP16 Qwen3, qwen3 w8a8, 2 vendor text, synthetic) | 4.13 | FP16 pairs are not the benchmark format; qwen3 has no oNPU ckpt; vendor text has no row | needs confirmation | see R2.2 table |
| `~/.codex/sessions/` | 11.75 | superseded agent rollouts; `thread_history_1.sqlite` 3.81 GB also here | needs confirmation (history) | `find ~/.codex/sessions -name '*.jsonl' -mtime +30 -delete` |
| `rkllama/models/Qwen3.5-0.8B-Q8_0.orkpack` | 1.21 | orkpack repack of weights also present as `.gguf` | risky | n/a |
| logits exact-duplicate pairs (R2.3) | 0.27 | identical sha256 at scan | not re-inventoried; verify and review before any deletion | `rm …/rkllm_logits_run2.json …/onpu_logits_fp16.json` |
| `~/.cache/huggingface` (Qwen3-0.6B blob) | 1.40 | HF cache copy, but **not** identical to `matched/fp16-hf` | needs confirmation | `rm -rf ~/.cache/huggingface/hub/models--Qwen--Qwen3-0.6B` |

**Current status (2026-11-14):** the 25 `.mypy_cache` directories have been reclaimed; the receipt
`analysis/audit-20261114/df-h-20261114.txt` records 12 GB free of 233 GB. Other candidates in this
2026-11-13 inventory have not been re-inventoried or authorized for deletion, so this document makes
no current safe-reclaim total or 15-GB conversion-space projection. Recheck the filesystem and review
an exact allowlist before any further cleanup. The `cache.db` remains a regenerable but benchmark-warm
JIT store; do not remove it during a run.

## R2.6 Large protected source artifact — do not touch

**`…/rkllm-target-reproduction-20261106/hf-minicpm3-openbmb-d6b14dda/pytorch_model.bin` — 8.15 GB (7.59 GiB).**
The retained HF weights are a separate source artifact from the 4.03 GB Q8_0 GGUF. The measured
converter path rejects Q8_0 and requires F16/F32 input, but that does not establish that this `.bin`
can be used directly. Conversion is not in the current scope. Keep the source artifact; do not delete
it without a fresh reviewed allowlist and explicit authorization.

---

## Bottom line

- **R1: YES** — `RKLLMResult.token_id` (1.3.1 header `runtime-1.3.1/rkllm.h`), populated in
  `RKLLM_RUN_NORMAL`. Public API only. **S.** No vendor change, no patched runtime. Post-hoc argmax
  **cannot** substitute (59320 → 1544 only after `1.1^15`, and later steps need the ids to build the
  penalty window). GET_LOGITS is a **different mode** returning pre-sampler logits, which is why it
  says 59320.
- **R2:** the 2026-11-13 inventory identified candidates; the only cleanup confirmed since then is
  removal of the 25 `.mypy_cache` directories. Current free space is 12 GB (2026-11-14); remaining
  candidates need a fresh inventory and explicit review before any deletion.
