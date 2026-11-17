# RKLLM now emits tokens — and they do not match oNPU. Here is why, and what it takes.

**Status (2026-11-14): historical custom token/logit exploration, not a rival benchmark receipt.**
The current RKLLM benchmark JSONs do not contain generated IDs; do not cite this experiment as
competitor-token parity or as the source of the timing rows.

**User direction:** reference tokens to RKLLM, config as close to RKLLM as possible, and use its dumped
CPU/NPU programs where they are better. This file executes the first half: obtaining the reference.

## 1. The runner never emitted tokens — now it does

The stock runner prints `result->text` and perf stats only. `RKLLMResult` **does** carry `int32_t token_id`,
so capture is a one-line addition. Implemented in
`~/oNPU/scripts/bench/rkllm_bench_official.token-capture.cpp` (built against the **1.3.1** header in
`~/qwen3-bench/runtime-1.3.1` — note `/usr/include/rkllm.h` is an older revision with no `perf` member):

```cpp
if (state == RKLLM_RUN_NORMAL) {
    if (current_run_seen != current_run) { gen_ids.clear(); current_run_seen = current_run; }
    gen_ids.push_back(result->token_id);
    ...
std::printf("\n{\"mode\":\"stock_rkllm_1.3.1\",\"run\":%d,", current_run);
std::printf("\"gen_ids\":[");
```

**Three independent runs produced byte-identical ids** — so RKLLM is a stable reference:

```
1544,9184,1377,1358,2017,59320,0,1345,1353,1358,4012,17564,1377,6098,59320,72,2063,1649,1751,1843,
5233,1377,1348,2189,1379,21499,39806,2754,1358,13229,59320,0,1345,1483,1358,2017,59320,0,1345,72,
59320,0,1345,7197,1843,5233,1377,3505,21499,39806,59342,2754,1358,13229,59320,0,1345,1483,1358,2017,
59320,0,1345,72
```

## 2. oNPU's ids differ from index 0 — 62 of 64 positions

```
RKLLM : [1544, 9184, 1377, 1358, 2017, ...]
oNPU  : [59320, 0, 1345, 28191, 1377, ...]
first divergence: index 0     differing positions: 62 / 64
```

## 3. Root cause: **the two engines are not running the same model**

| | oNPU | RKLLM |
|---|---|---|
| artifact | `MiniCPM3-4B.Q8_0.gguf` | `MiniCPM3-4B_RK3588_w8a8.rkllm` |
| source | `mradermacher/MiniCPM3-4B-GGUF` | **`HanzoHuang/MiniCPM3-4B-RKLLM` (third-party download)** |
| sha256 | `a7741eca…` | `3815a595…` |
| bytes | 4.33 GB | 4.51 GB |
| quantisation | GGUF **Q8_0** (8-bit block, ~8.5 bits/w) | **w8a8**, toolkit 1.3.0, **`optimization_level` not stated** |

The `minicpm3-download.json` note says it plainly:
> *"third-party toolkit 1.3.0 RK3588 w8a8 export; optimization_level not stated"*

**⇒ Different source weights ⇒ different calibration ⇒ different logits ⇒ different greedy tokens.**
No amount of engineering on the *sampler* can reconcile two different sets of weights. Divergence at
**index 0** proves it is a **prefill-logits** difference, not a sampling difference.

## 4. Sampler differences (secondary, but real)

| parameter | RKLLM | oNPU |
|---|---|---|
| `top_k` | **1** | — (greedy) |
| `top_p` | 0.95 | — |
| `temperature` | **0.8** | **0.0** |
| **`repeat_penalty`** | **1.1** | **none** |
| `ignore_eos_token` | false | **true (EOS ignored)** |
| `skip_special_token` | true | no template |
| `embed_flash` / `n_batch` | 1 / 1 | — |

`top_k=1` makes the token choice greedy, so `temperature`/`top_p` do not affect the argmax — **but
`repeat_penalty=1.1` does**, from the second step onward, and `ignore_eos_token` differs. These must be
matched before a token reference can be meaningful. **They cannot explain index 0.**

## 5. To make RKLLM's tokens the reference, these must be aligned (in order)

| # | action | why it is required |
|---|---|---|
| **A1** | **Convert MiniCPM3 ourselves to RKLLM w8a8** from the *same* HF checkpoint oNPU uses, recording `optimization_level`, dataset, and toolkit version in a `provenance.json` | the downloaded artifact's provenance is unknown; only then are both engines on the same weights |
| **A2** | Match the sampler: `repeat_penalty=1.1`, `ignore_eos_token=false`, `skip_special_token=true`, `top_k=1` | otherwise ids differ for sampler reasons, confounding A1 |
| **A3** | Re-run both, capture both **ids + ttft/decode**, and diff | the first honest apples-to-apples token comparison |
| **A4** | Only then judge FP16/attention-basis changes against a *real* reference | today the "reference" is an oNPU-vs-oNPU reproducibility anchor |

**A1 is the blocker and it is large** (conversion of a 4B model on this box), but without it the direction
"tokens reference to RKLLM" cannot be honoured honestly — the reference is simply a different model.

## 6. What this means for "on par with RKLLM"

Parity now has a **clean, checkable definition** for the first time:

| metric | how measured | today |
|---|---|---|
| **TTFT** | same cohort, clocks pinned, gate-passing | oNPU **1467.6** vs RKLLM **1399.5** ⇒ **+68.1 behind** |
| **decode** | same cohort | oNPU **5.78** vs RKLLM **5.90** tok/s |
| **tokens** | identical ids on the same prompt | **different models on disk ⇒ not comparable yet** |

The measured performance deficit is unchanged and small (+68.1 ms). The token question is **not** a
performance question — it is a **artifact-provenance question**, and A1 is the answer.

## 7. Immediate next actions

1. **Decision needed:** convert MiniCPM3 to RKLLM w8a8 in-house (A1), or accept that RKLLM's tokens come
   from a different model and drop the token reference?
2. Pin clocks before any measurement (`sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh`).
3. Restore the FP16 lever (`~/tg-exp-attnnpu`) and reproduce **1305.4 ms** — the measured win that
   `PLAN_REVIEW_PARITY.md` re-opened — then re-run against the **valid** comparator.
