# MiniCPM3-4B decode: exact probe command for the Lead (task-14, jit-trim)

Probe: `/home/orangepi/tg-exp-jit/scripts/probe_external_breakdown.py --recipe minicpm3`

It runs the **recorded accepted MiniCPM3 recipe** (from
`vlm-bench/rkllm-target-reproduction-20261106/run_onpu_minicpm_only.sh`, see
`analysis/minicpm3/RECIPE.md`) from the **current** tree `/home/orangepi/tg-exp-stream`,
in-process, with the decode-loop instrumentation from task-6, and splits
`wall - labels` into named pieces. It also (a) gates the 64-token `generated_ids` against
`analysis/minicpm3/recorded_reference.json`, and (b) runs one extra **profiled** decode
call to measure the replay C function's own label coverage (untimed C + clock overhead).

## THE COMMAND (one line; run when no other job is running)

```
/home/orangepi/tinygrad/.venv/bin/python /home/orangepi/tg-exp-jit/scripts/probe_external_breakdown.py --recipe minicpm3 --tokens 32 --warmups 2 --runs 2 --report /home/orangepi/oNPU/analysis/minicpm3/jit/probe_backend.json --json-out /home/orangepi/oNPU/analysis/minicpm3/jit/probe.json --cprofile /home/orangepi/oNPU/analysis/minicpm3/jit/probe.prof.txt --label-census
```

Run it with `taskset -c 4-7` if you want to match the benchmark's affinity exactly:

```
taskset -c 4-7 /home/orangepi/tinygrad/.venv/bin/python /home/orangepi/tg-exp-jit/scripts/probe_external_breakdown.py --recipe minicpm3 --tokens 32 --warmups 2 --runs 2 --report /home/orangepi/oNPU/analysis/minicpm3/jit/probe_backend.json --json-out /home/orangepi/oNPU/analysis/minicpm3/jit/probe.json --cprofile /home/orangepi/oNPU/analysis/minicpm3/jit/probe.prof.txt --label-census
```

Expected runtime: ~2-3 min (prepare is ~76-95 s for MiniCPM3; 4 generate calls; one extra
cProfile call and one extra profiled census call). The recipe environment is baked into
`--recipe minicpm3` (all `ONPU_MLA_*`/`ONPU_REPLAY_*`/`ONPU_CPU_TOKEN_INPUTS` etc. and the
full MLA CLI flag set); `--selftest` prints the exact env+argv without using the NPU.

## What to read from `probe.json`

| key | meaning / what number kills the 11.6 ms question |
|---|---|
| `per_token_ms.wall`, `external_model_generate` | wall per token and wall minus the native-replay call; the 11.6 ms bucket |
| `external_pieces_ms` | non-overlapping split of the external bucket: `bench_caller`, `tf_overhead`, `phase_extra`, `tinyjit_checks`, `prep`, `generate_rest`, `item`, `mystery_ms` |
| `per_token_ms.valid` | `NativeReplay.valid` guard walk. 438 submits/token + 435 layers means many more plans/guards than ChatGLM (171 plans, 0.425 ms) -> if this is multiple ms, `ONPU_REPLAY_FAST_VALID=1` is the cheap fix |
| `per_token_ms.input_copies` | `_copy_scalar_input` per JIT input; MiniCPM3's JIT may pass more buffers than ChatGLM's 1 |
| `embedded_in_pieces_ms.kernel_exec_outside_replay` | how many host kernels/linears are launched OUTSIDE the replay (the smoking gun for a hidden lazy realize or fallback) |
| `calls_per_token.*` | prep/tinyjit/item/realize/contiguous counts, plus `phase_wrapper`/`tf_call` |
| `label_census` | separate profiled decode call: `labels_sum_ms_per_token` vs `replay_c_ms_per_token`; `untimed_inside_replay_ms_per_token` = replay C time not covered by per-call labels (includes the 2x clock_gettime/call of profiling: expected ~1.2 us x 3870 calls = ~4.6 ms if that is what the recorded 174.22 label sum suffers from) |
| `reference_id_gate` | 64-token gate against the recorded reference (`match: true` required) |
| `benchmark.decode_tps_median`, `decode_submits_per_token` | sanity: 438 submits/token for the recorded recipe |
| `outlier_and_fallback.executor_fallback_tokens` + `fallback_token_rows` | tokens that did not run the native replay, with their wall times; ChatGLM had 3/124 (~2%) |
| `replay_rebuilds_per_token`, `replay_build_ms_per_token`, `valid_false_per_token` | a mid-run `NativeReplay` rebuild means `valid()` failed on the critical path; each rebuild is a red flag |
| `per_token_p10_p90_ms` | spread check: a per-token rebuild/fallback shows as a fat tail |

## A/B variants (same command, add `--env`)

* current model-agnostic levers on MiniCPM3 (block-order, merge, fast-valid):
  `--env ONPU_BLOCK_DOMAIN_ORDER=1 --env ONPU_MERGE_SUBMITS=2 --env ONPU_REPLAY_FAST_VALID=1`
  (baseline recipe leaves all three off; only turn on what you are A/B-ing.)
* my host-fast patch (after it is applied to the tree):
  `--env ONPU_DECODE_HOST_FAST=1`
* recorded-Physics control for the 11.6 ms question: run with **no** `--env` extras first;
  the recorded Nov-6 cohorts had none of the session-2/3 levers.

## Turn probe.json into the decision table (CPU only, instant)

```
python3 /home/orangepi/oNPU/analysis/minicpm3/jit/analyze_probe.py \
  --probe /home/orangepi/oNPU/analysis/minicpm3/jit/probe.json \
  --json-out /home/orangepi/oNPU/analysis/minicpm3/jit/decision.json
```

It prints the wall decomposition, the label-census coverage, the exactness gates, and a ranked
list of fixes with the ms/token each one is worth *in this run* (fast-valid, replay rebuilds,
host-fast patch, fallback tokens, accounting mismatch, hidden host kernels), plus the
unaccounted residual.

## Exactness gates for any MiniCPM3 arm

1. `reference_id_gate.match == true` (64/64 ids).
2. placement `fused_swiglu_ffn_blocks=62`, `cpu_mla_attention_blocks=62`, `cpu_mla_projection_blocks=62`,
   `native_replay=true`, `tile_columns=24384`.
3. decode_submits/token is a hold-the-line number (438.0 for the recorded recipe); levers may
   change it, so compare arm-vs-arm, not to 438 blindly.
