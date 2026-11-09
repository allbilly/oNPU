# MiniCPM3-4B INT8 benchmark protocol (oNPU vs local RKLLM)

Status: **MiniCPM3-4B is the remaining target** — oNPU is behind in both phases
(decode 5.309–5.342 vs local RKLLM 5.785 tok/s; prefill 2300.4–2412.5 ms vs 1461.6 ms).
The ChatGLM3 decode objective is closed (soak-v18 +1.15%, bit-exact) and is not
re-litigated here. This file reconstructs and re-verifies the recipe behind the
recorded MiniCPM3 cohorts, states the honest fairness limits, and defines the
cold-start soak protocol + gate checker for MiniCPM3 work.

All numbers below were independently recomputed from the recorded artifacts on
2026-11-10 by the verifier (not copied from notes).

---

## 1. Artifacts (identity verified)

| role | path | identity check |
|---|---|---|
| oNPU checkpoint | `/home/orangepi/vlm-bench/baseline-20261021/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf` | sha256 = `a7741eca9cf158d51c7a55da432b0609382b16fe9134aa7e1308f09784f56215` — matches the file, the `ONPU_BENCHMARK_CHECKPOINT_SHA256` env the cohorts ran with, and the artifact's `checkpoint_sha256` |
| tokenised prompt | `/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens` | sha256 = `045dee778d566ed85cf95ddce32744d9eb847a3167e8e4f7c9ae1a259c865d47`; 128 space-separated ids; matches the artifact `input_ids` (prompt sha256 of the JSON list = `94b0666f55abe512eafed3f4cb0e3f60eb4dfeec1ee42a3cfa98a4c8b4ee78dc`) and the RKLLM runner's `tokens_sha256` |
| RKLLM model | `/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/artifacts/MiniCPM3-4B_RK3588_w8a8.rkllm` | sha256 = `3815a59593df7aebda90f86844caf2fd625d9d0e996e35aa31fd74790d10b130`, 4,510,237,828 bytes (as recorded by `run_rkllm_bench.py`) |
| oNPU tree of the recorded cohorts | `/home/orangepi/tinygrad` | recorded Nov 6 2026, i.e. **before** the session-2/3 ChatGLM levers. Today's recipes run from the current stack tree (`/home/orangepi/tg-exp-stream` or the official copy) |
| run artifacts | `/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs/{clean-minicpm-onpu-20261106,clean-minicpm-onpu-cool-20261106,abba-minicpm-qsplit-A1,A2,B1,B2,prof-minicpm-prefill,clean-minicpm-rkllm-20261106}` | each has `minicpm3-backend.{json,log}` (oNPU) or `rkllm-minicpm3-{official,greedy}.json` (RKLLM) |
| launchers (the recipe source) | `rkllm-target-reproduction-20261106/run_onpu_minicpm_only.sh`, `run_rkllm_minicpm_only.sh`, `run_abba_minicpm_qsplit.sh`, `prof_minicpm.sh` | read-only reference; the numbers below are derived from their outputs |

---

## 2. Recorded cohorts (recomputed)

### 2.1 "clean" oNPU cohort — `runs/clean-minicpm-onpu-20261106`
- `median_decode_tps` **5.3807 tok/s**, `median_first_token_ms` **2407.17 ms**
  (the notes' "2407.2 ms / 5.381").
- measured trials (3 warmups + **3 measured**): decode 4.4466 / 5.4302 / 5.3807,
  TTFT 2317.6 / 2494.1 / 2407.2 ms. The median hides a 22% trial spread — a
  reminder that n=3 is a weak cohort and the soak protocol below uses n=5.
- 64 generated ids, 128-token prompt, context 512, chunk 128, tile-columns 24384.
- decode submits 27594 for 63 decode steps = **438.0 submits/token**; prefill
  submits 934 for 128 prompt tokens = **7.30 submits/prompt-token**.
- placement signature (this is the model identity to gate on):
  `layers=435`, `fused_groups=62`, `tile_columns=24384`, `cpu_mla_weights=124`,
  `cpu_mla_attention_blocks=62`, `cpu_mla_projection_blocks=62`,
  `cpu_mla_pack_once=true`, `cpu_mla_decode_pool=true`,
  `fused_swiglu_ffn_blocks=62`, `fused_swiglu_decode_blocks=62`,
  `share_projection_weights=true`, `shared_projection_layers=124`,
  `grouped_split_layers=0`, `cpu_attention_blocks=0`, `cpu_norms=125`,
  `prepared_qkv_blocks=0`, `cpu_pool=true`, `cpu_prefill_pool=true`,
  `cache_cleaning=true`, `wake_helper=true`, `native_replay=true`,
  `precision=int8`, `packed_weight_bytes=3992289280`,
  `cpu_preparation_cache_trim_bytes=807066432`.
- 64-token generated ids (bit-exact reference, identical in every recorded cohort
  including all four q-split arms — 12/12 sequences matched there):

```
59320 0 1345 28191 1377 1358 2017 59320 0 1345 59342 1697 1523 5361 1510 1358
59320 59349 59344 59344 59384 26835 12163 2861 23288 12163 59320 72 59320 0 1345
17529 9184 1377 1358 59320 59349 59344 59344 59384 2017 59320 0 1345 59342 1697
1523 5361 1510 1358 59320 59349 59344 59344 59384 26835 12163 2861 23288 12163
59320 72 59320 0
```

### 2.2 "q-split" cohort — `runs/abba-minicpm-qsplit-A1/A2/B1/B2`
ABBA design (A = legacy 288-wide `q_nope.cat(q_rope)`, `ONPU_MLA_LEGACY_Q=1`;
B = default split-pointer path), 3 measured requests per invocation, 6 requests per
arm pooled, cool below 60 °C between blocks:

| arm | TTFT median | decode median | prefill proxy median |
|---|---:|---:|---:|
| A (legacy q cat, n=6) | 2444.110 ms | 5.2216 tok/s | 52.3768 tok/s |
| B (q split pointers = current default, n=6) | **2300.373 ms** | **5.3089 tok/s** | **55.6453 tok/s** |

The accepted q-split cohort therefore reads **2300.4 ms / 5.3089 tok/s**
(TTFT 1.0625x, decode 1.0167x vs legacy). The recorded "clean" 5.381 came from
the pre-split default at a different time; the two cohorts are separate recipes,
not one composite. The current tree default is the split path.

### 2.3 RKLLM reference — `runs/clean-minicpm-rkllm-20261106`
- `rkllm-minicpm3-official.json` (official runner = the recorded baseline;
  `top_k=1, top_p=0.95, temperature=0.8, repeat_penalty=1.1, ignore_eos=false`,
  3 warmups + 3 measured in one process, KV cleared per request, 128-token prompt,
  64 new tokens): median decode **5.785 tok/s**, median first token
  **1461.565 ms**, median prefill **87.593 tok/s**, memory 4531.6 MB.
  measured trials 5.785 / 5.786 / 5.783 tok/s, TTFT 1460.6 / 1493.4 / 1461.6 ms.
- `rkllm-minicpm3-greedy.json` (same protocol, greedy): **5.723 tok/s** decode,
  1479.6 ms TTFT. The quoted 5.785 is the official-runner row.

---

## 3. The recipe (exact commands)

### 3.1 Preconditions (every hardware measurement)
1. **Pin clocks** (needs root; manual step by the box owner):
   `sudo /home/orangepi/oNPU/scripts/prepare_clocks_rk3588.sh`
   and verify CPU4/CPU6 == 2256000 and
   `/sys/class/devfreq/fdab0000.npu/min_freq` == 1000000000. Without it CPU6
   oscillates 408 kHz–2.256 GHz and every A/B is invalid. The script also pins
   DDR to its max 2112 MHz (the recorded cohorts show `dmc=2112000000`); the
   RKLLM "clean max clock" doc uses the same vendor-derived state.
2. Single owner: `ls /home/orangepi/oNPU/.hw-lock` must be absent; no concurrent
   pytest/compile/tree copy (the GGUF is file-backed; an eviction stalls the
   generator in D-state for minutes).
3. The NPU still drops to 800 MHz under sustained load (driver bypasses devfreq;
   no npu cooling device). That is **not** a rejection reason — bucket trials by
   finishing clock and compare arms within a bucket (checker does this).

### 3.2 oNPU arm
Reference launcher: `run_onpu_minicpm_only.sh` (exact recorded recipe):

```
taskset -c 4-7 /home/orangepi/tinygrad/.venv/bin/python -m extra.rockchip.benchmark_inference \
  --checkpoint /home/orangepi/vlm-bench/baseline-20261021/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf \
  --input /home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens \
  --device CPU --precision int8 --prefill on --decode on \
  --context 512 --tokens 64 --warmups 3 --runs 3 \
  --chunk-size 128 --tile-columns 24384 \
  --defer-weight-realization --file-backed-cpu-weights --share-projection-weights \
  --fuse-projections --cpu-attention --native-replay --fused-ffn --fused-qkv \
  --cpu-norm --split-down --cpu-pool --cpu-prefill-pool --cpu-fast-softmax \
  --cache-cleaning --wake-helper \
  --cpu-mla-weights --cpu-mla-attention --cpu-mla-projections --cpu-mla-pack-once \
  --cpu-mla-decode-pool --trim-preparation-cache \
  --fused-swiglu-ffn --fused-swiglu-decode \
  --report <out>/minicpm3-backend.json
```

Environment (recorded; `ONPU_MLA_LEGACY_Q=1` only for the legacy-q control arm):

```
ONPU_MLA_CAUSAL_WORK=1 ONPU_MLA_FUSED_SOFTMAX=1 ONPU_CPU_MLA_PROJECTION_POOL=1
ONPU_SWIGLU_PREFILL_ROWS=4 ONPU_FFN_PACKED_UPLOAD=1
ONPU_INT8_NATURAL2304=1 ONPU_INT8_SDK_PREFILL=0
ONPU_NPU_DOMAINS=3 ONPU_NPU_DOMAIN_BYTES=3221225472
ONPU_CPU_TOKEN_INPUTS=1 ONPU_ZERO_PAD_VIEWS=1
ONPU_REPLAY_BORROW_OUTPUTS=1 ONPU_REPLAY_BORROW_BATCH=1
ONPU_REPLAY_NATIVE_FROM=1 ONPU_REPLAY_NATIVE_FROM_LARGE=1
ONPU_INT8_DECODE_NARROW_CBUF=0 ONPU_SWIGLU_K_SPLIT=0 ONPU_SHARED_HOST_POOL=0
ONPU_BENCHMARK_CHECKPOINT_SHA256=a7741eca9cf158d51c7a55da432b0609382b16fe9134aa7e1308f09784f56215
DEV=CPU HALF=1 JIT=1 CAPTURING=1 PARALLEL=8 CC=clang
PYTHONPATH=<tree> PYTHONDONTWRITEBYTECODE=1
```

The cold-start soak runner (`scripts/run_soak_coldstart.py --recipe minicpm3`,
§5) sets the same flags + env plus the model-agnostic session-2/3 levers
(`ONPU_MERGE_SUBMITS=2`, `ONPU_REPLAY_FAST_VALID=1`, `ONPU_BLOCK_DOMAIN_ORDER=1`)
and uses `--warmups 2` for both engines so the arms are protocol-identical.

### 3.3 RKLLM arm
`run_rkllm_minicpm_only.sh` runs both runners; the recorded baseline is the
**official** runner:

```
/home/orangepi/tinygrad/.venv/bin/python run_rkllm_bench.py \
  --model /home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/artifacts/MiniCPM3-4B_RK3588_w8a8.rkllm \
  --tokens /home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens \
  --new-tokens 64 --warmups 3 --runs 3 --runner official \
  --report <out>/rkllm-minicpm3-official.json
```

`run_rkllm_bench.py` defaults to 3 warmups + 3 measured requests in one process,
KV cleared per request, no template, raw ids.

### 3.4 Profiles (attribution only — never for timing)
`prof_minicpm.sh` = the oNPU recipe + `ONPU_REPLAY_PROFILE=1
ONPU_REPLAY_PROFILE_OUT=<out>/profile.jsonl ONPU_HOST_POOL_WFE=1
ONPU_DECODE_HOST_WFE=0 ONPU_EXP2_SCALE_BITS=1 --warmups 1 --runs 1`. Per-label
profiling adds ~1.5–2 ms/token: use it to find costs, unprofiled runs to time.
The MiniCPM3 budget (from the session notes, consistent with
`runs/prof-minicpm-prefill`): kernel label sum 174.22 ms/token ≈ RKLLM's whole
174.73 ms; harness 185.86 ms so ~11.6 ms sits outside labels; the CPU MLA path
is 27.17 ms/token (qk 9.48, pv 9.49, softmax 0.89, projection 7.32).

---

## 4. Fairness caveats (honest limitations — must be quoted with the numbers)

1. **Checkpoint identity is NOT established.** The oNPU input is the
   `MiniCPM3-4B.Q8_0.gguf` from `mradermacher/MiniCPM3-4B-GGUF` revision
   `cfa7256f…`; its model card names `openbmb/MiniCPM3-4B` but does not pin the
   source-weight revision, and no Q8_0→W8A8 weight-equivalence proof exists. The
   RKLLM artifact is a third-party RK3588 W8A8 toolkit export (below).
2. **RKLLM toolkit/opt level.** The local RKLLM row uses toolkit **1.3.0** with
   optimization level **unstated**, so it is not an exact reproduction of the
   published "opt-0" export (published 1408.49 ms / 5.94 tok/s). The pinned-HF
   toolkit-1.3.1 W8A8/normal/opt-0 conversion attempt exited **137** (host-global
   OOM kill of QEMU while loading the model); its receipt is `complete:false`
   with no artifact — no fair opt-0 timing exists yet. Comparisons are therefore
   oNPU-vs-local-RKLLM only; do not mix in published numbers.
3. **Max-clock requirement.** Both engines' recorded rows are at max clocks
   (NPU 1 GHz pinned, DDR 2112, CPU performance). On stock clocks the picture is
   dominated by DVFS (oNPU 3503.6 ms / 5.417 tok/s, RKLLM 9181.5 ms / 2.611);
   those rows exist to show the requirement, not as a comparison.
4. **Cohort size.** Recorded cohorts are n=3 measured (clean/RKLLM) or n=6 pooled
   (q-split A/B), not the n=5 cold-start soak. The clean cohort's own 3 measured
   trials span 4.4466–5.4302 tok/s — treat cohort differences below ~3% as
   unresolved unless measured in the same paired soak.
5. **Sampling differs.** oNPU uses greedy raw ids (`temperature=0`, no template,
   EOS ignored); the RKLLM official runner applies
   top_k=1/top_p=0.95/temperature=0.8/repeat_penalty=1.1. The comparison is a
   *timing* comparison (same prompt, same 64 new tokens); "bit-exact" for
   MiniCPM3 means the oNPU `generated_ids` equal the recorded reference (and
   matched across every recorded arm), not that the two engines emit the same
   tokens.
6. **W8A8 only.** No speculative draft model, no lower precision, no changed
   algorithm basis is a fair win.

---

## 5. Cold-start soak protocol (the scoreboard of record)

Purpose: remove the ordering bias that makes two engines measured hours apart
incomparable (later trials are hotter and slower; an n=3 cohort sampled only the
coolest trials and once overstated throughput by ~7.7%). Both engines cool to the
same starting temperature and contribute the same number of measured trials.

Command (run from `/home/orangepi/oNPU`; hardware single-owner):

```
# 1) clocks (root, manual)
sudo scripts/prepare_clocks_rk3588.sh
# verify: CPU4/6 == 2256000, /sys/class/devfreq/fdab0000.npu/min_freq == 1000000000, no .hw-lock

# 2) the soak: 3 temperature-matched pairs x 5 measured trials, 55 C cold start
/home/orangepi/tinygrad/.venv/bin/python scripts/run_soak_coldstart.py \
  --recipe minicpm3 --tree /home/orangepi/tg-exp-stream \
  --pairs 3 --runs 5 --tokens 64 --target-c 55 --max-temp-gap 2 \
  --prewarm --out /home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs/soak-minicpm3-v1

# 3) gates + scoreboard (independent checker)
/home/orangepi/tinygrad/.venv/bin/python scripts/verify_soak_gates.py \
  /home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs/soak-minicpm3-v1/soak.json \
  --profile minicpm3 --tokens 64
```

Notes:
- `--prewarm` heats the box to the target before pair 1. The cooler returns as
  soon as temp ≤ target, so without it a box at ambient starts pair 1 below the
  target and the pair is rejected on the >2 °C start-gap gate (exactly soak-v17
  pair 1 in the ChatGLM series). With pairs starting at the same temperature the
  gate is 0 °C in practice.
- `--dry-run` prints the exact oNPU/RKLLM commands + env for the recipe without
  touching hardware.
- Both arms use `--warmups 2 --runs 5`; KV is cleared per request; the oNPU arm
  gets the recipe env, the RKLLM arm the official runner.
- Interleaved order per pair: oNPU then RKLLM, each cooled to `--target-c`.
  Do not compare an arm measured at 55 °C with one measured at 70 °C.
- The soak artifact records `recipe`, `checkpoint(+sha256)`, `tokens_file`,
  `rkllm_model`, `rkllm_runner`, `extra_env`, per-pair `temp_before_c/after_c`
  and `rejected`, and `accepted_pairs`.

### Gate list enforced by `verify_soak_gates.py --profile minicpm3`
1. every oNPU trial's 64 `generated_ids` == the reference in §2.1 (warmups too);
2. checkpoint sha256 == `a7741eca…` and the tokenised prompt sha256 ==
   `94b0666f…` (identity of the *recipe*, so a stale/wrong checkpoint can never
   pass);
3. placement signature (§2.1): `fused_swiglu_ffn_blocks=62`,
   `cpu_mla_weights=124`, `cpu_mla_attention_blocks=62`,
   `cpu_mla_projection_blocks=62`, `cpu_norms=125`, `tile_columns=24384`,
   `share_projection_weights=true` hard; `fused_swiglu_decode_blocks`,
   `prepared_qkv_blocks`, `grouped_split_layers` reported as warnings because
   they depend on which levers an arm enables;
4. per-pair start-temperature gap ≤ `--max-gap` (default 2 °C), artifact's
   `max_temp_gap_c` respected;
5. clocks: NPU finishing clock ∈ {1 GHz, 800 MHz}; unexpected values warned,
   CPU6 pinning warned; trials bucketed by finishing clock (never a rejection);
6. native replay engaged (decode runs > 0, no fallback reason);
7. scoreboard: per-pair medians, median of pair medians, paired median ratio,
   decode ms/token gap, ratio spread/sd, **prefill (TTFT) paired median**, and
   **decode submits/token** (MiniCPM3 recorded recipe: 438.0; informational
   unless `--expect-submits N` is passed). verdict PASS/FAIL, exit code 0/1.

The checker was regression-tested on the ChatGLM soaks (soak-v18 PASS,
soak-v17 FAIL on the 5 °C pair-1 gap) and on a synthetic MiniCPM3 soak built from
the real clean+RKLLM artifacts (PASS), with negative tests for a wrong id, wrong
placement, wrong checkpoint, wrong prompt, 5 °C gap and wrong submits — all
correctly FAIL.

### What a soak result means
- ONLY the within-soak paired ratio (and its sd) supports a performance claim;
  absolute tok/s may be compared to the recorded cohorts only qualitatively
  (different tree, different levers, n=3 vs n=5).
- Exactness evidence for a candidate is (a) gate 1 (64 ids) in every trial and
  (b) for new kernels, per-kernel `max|diff|=0` CPU tests.
- Do not report the 800 MHz trials as a regression; the drop costs ~0.3–0.5% and
  is unfixable from userspace.

---

## 6. Current target and budget (for the next levers)

- Decode behind: 5.309–5.342 vs 5.785 tok/s (−8…−9%); prefill behind:
  2300.4–2412.5 vs 1461.6 ms (−36…−39%).
- MiniCPM3 kernel label sum 174.22 ms/token ≈ RKLLM's whole 174.73 ms → the
  *math* is at parity; the gap is harness + CPU-side MLA work.
- CPU MLA path 27.17 ms/token: qk 9.48, pv 9.49, softmax 0.89, projection 7.32.
- Model-agnostic first: the ChatGLM IOMMU-domain block-order lever and the submit
  merge should transfer (they are on by default in `--recipe minicpm3`; test
  their effect with `--env ONPU_BLOCK_DOMAIN_ORDER=0` / `--env
  ONPU_MERGE_SUBMITS=0` arms). Then MiniCPM3-specific: CPU MLA qk/pv throughput,
  the 11.6 ms outside labels, and prefill decomposition from
  `runs/prof-minicpm-prefill/profile.jsonl`.
- The recorded q-split lever is already the default (it was an oNPU-side host
  optimization); do not "re-discover" it.

---

## 7. Where the evidence lives

- oNPU cohort artifacts: `rkllm-target-reproduction-20261106/runs/` (§1 table).
- Launchers: same directory (`run_onpu_minicpm_only.sh`,
  `run_rkllm_minicpm_only.sh`, `run_abba_minicpm_qsplit.sh`, `prof_minicpm.sh`,
  `run_clean_max_pipeline.py`, `run_rkllm_bench.py`).
- Docs: `oNPU/docs/benchmark-rkllm-target-minicpm3-20261106.json`,
  `benchmark-rkllm-target-clean-maxclock-20261106.json`,
  `benchmark-minicpm3-*.json`; summary in `oNPU/benchmark.md` §cohorts and the
  RKLLM-status section (line 62/64/78).
- Tooling added with this protocol: `scripts/run_soak_coldstart.py --recipe
  minicpm3` (recipe + prewarm + dry-run), `scripts/verify_soak_gates.py
  --profile minicpm3` (gates above; `--help` for options).
