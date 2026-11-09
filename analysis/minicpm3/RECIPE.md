# MiniCPM3-4B decode recipe (reconstructed, verified against recorded cohorts)

Source of truth: `/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/run_onpu_minicpm_only.sh`
(the launcher behind `runs/clean-minicpm-onpu-20261106` and both arms of
`run_abba_minicpm_qsplit.sh`). q-split is the accepted default (`ONPU_MLA_LEGACY_Q`
unset = split pointers); `ONPU_MLA_LEGACY_Q=1` is the legacy 288-wide-cat control.

Fairness: W8A8 INT8, 128-token prompt / 64 generated tokens / ctx 512, 3-core NPU,
`--precision int8`, same GGUF checkpoint. Local RKLLM comparator (toolkit 1.3.0
export, opt level unstated) measures 1461.6 ms / 5.785 tok/s.

## Checkpoint (sha256 verified on this box)

`a7741eca9cf158d51c7a55da432b0609382b16fe9134aa7e1308f09784f56215`
`/home/orangepi/vlm-bench/baseline-20261021/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf`
(4,331,350,208 bytes)  - matches `ONPU_BENCHMARK_CHECKPOINT_SHA256` recorded in the
Nov-6 runner, so the manifest guard can be kept.

Input tokens: `/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens`

## Recorded recipes / numbers (all on the Nov-6 tree `/home/orangepi/tinygrad`)

| cohort | dir | decode tok/s | TTFT ms | decode submits / 63 steps | env delta |
|---|---|---:|---:|---:|---|
| clean | runs/clean-minicpm-onpu-20261106 | 5.3807 (last trial; median 5.3807) | 2407.2 | 27594 (=438.0/token) | - |
| q-split A1 (legacy q, control) | runs/abba-minicpm-qsplit-A1 | 5.2784-5.3066 | 2270.5-2418.0 | 27594 | ONPU_MLA_LEGACY_Q=1 |
| q-split B1 (accepted default) | runs/abba-minicpm-qsplit-B1 | 5.3396-5.4113 | 2264.2-2913.2 | 27594 | (none) |

Accepted q-split pooled medians: TTFT 2300.373 ms, decode 5.3089 tok/s.
Reference 64 `generated_ids` (identical in every recorded arm/trial):
`[59320, 0, 1345, 28191, 1377, 1358, 2017, 59320, 0, 1345, 59342, 1697, 1523, 5361, 1510, 1358, 59320, 59349, 59344, 59344, 59384, 26835, 12163, 2861, 23288, 12163, 59320, 72, 59320, 0, 1345, 17529, 9184, 1377, 1358, 59320, 59349, 59344, 59344, 59384, 2017, 59320, 0, 1345, 59342, 1697, 1523, 5361, 1510, 1358, 59320, 59349, 59344, 59344, 59384, 26835, 12163, 2861, 23288, 12163, 59320, 72, 59320, 0]`

Placement expected (from the recorded logs): `layers=435, fused_groups=62,
tile_columns=24384, cpu_mla_weights=124, cpu_mla_attention_blocks=62,
cpu_mla_projection_blocks=62, cpu_mla_pack_once=true, cpu_mla_decode_pool=true,
fused_swiglu_ffn_blocks=62, fused_swiglu_decode_blocks=62,
share_projection_weights=true, shared_projection_layers=124,
packed_weight_bytes=3992289280, native_replay=true`.

## Tree decision

The Nov-6 cohorts ran on the old main tree. The current verified stack is
`/home/orangepi/tg-exp-stream` (all recipe flags/envs exist there; verified by grep:
all `--cpu-mla-*`/`--fused-*` CLI flags and all `ONPU_MLA_*`/`ONPU_REPLAY_*` envs).
Use it for the new baselines and levers; the historical numbers above are reference
gates (ids, submits/token, placement), not necessarily reproducible to the last %.

## Exact commands

### A. Baseline reproduction + gates (Lead runs; ~2-3 min)

```
mkdir -p /home/orangepi/oNPU/analysis/minicpm3/base-repro
cd /home/orangepi/tg-exp-stream && \
ONPU_MLA_CAUSAL_WORK=1 ONPU_MLA_FUSED_SOFTMAX=1 ONPU_CPU_MLA_PROJECTION_POOL=1 \
ONPU_SWIGLU_PREFILL_ROWS=4 ONPU_FFN_PACKED_UPLOAD=1 \
ONPU_INT8_NATURAL2304=1 ONPU_INT8_SDK_PREFILL=0 \
ONPU_NPU_DOMAINS=3 ONPU_NPU_DOMAIN_BYTES=3221225472 \
ONPU_CPU_TOKEN_INPUTS=1 ONPU_ZERO_PAD_VIEWS=1 \
ONPU_REPLAY_BORROW_OUTPUTS=1 ONPU_REPLAY_BORROW_BATCH=1 \
ONPU_REPLAY_NATIVE_FROM=1 ONPU_REPLAY_NATIVE_FROM_LARGE=1 \
ONPU_INT8_DECODE_NARROW_CBUF=0 ONPU_SWIGLU_K_SPLIT=0 ONPU_SHARED_HOST_POOL=0 \
ONPU_BENCHMARK_CHECKPOINT_SHA256=a7741eca9cf158d51c7a55da432b0609382b16fe9134aa7e1308f09784f56215 \
DEV=CPU HALF=1 JIT=1 CAPTURING=1 PARALLEL=8 CC=clang \
PYTHONPATH=/home/orangepi/tg-exp-stream \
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
  --report /home/orangepi/oNPU/analysis/minicpm3/base-repro/minicpm3-backend.json \
  > /home/orangepi/oNPU/analysis/minicpm3/base-repro/minicpm3-backend.log 2>&1
```

### B. Decode capture for the ChatGLM-style decomposition (Lead runs; ~60-100 s)

Same recipe, but `--warmups 1 --runs 1 --tokens 16` and profiling on/out (the capture
path must not exist yet; the profiler appends per-token JSON lines):

```
mkdir -p /home/orangepi/oNPU/analysis/minicpm3/capture
cd /home/orangepi/tg-exp-stream && \
ONPU_REPLAY_PROFILE=1 ONPU_REPLAY_PROFILE_OUT=/home/orangepi/oNPU/analysis/minicpm3/capture/minicpm3-decode.profile.jsonl \
ONPU_MLA_CAUSAL_WORK=1 ONPU_MLA_FUSED_SOFTMAX=1 ONPU_CPU_MLA_PROJECTION_POOL=1 \
ONPU_SWIGLU_PREFILL_ROWS=4 ONPU_FFN_PACKED_UPLOAD=1 \
ONPU_INT8_NATURAL2304=1 ONPU_INT8_SDK_PREFILL=0 \
ONPU_NPU_DOMAINS=3 ONPU_NPU_DOMAIN_BYTES=3221225472 \
ONPU_CPU_TOKEN_INPUTS=1 ONPU_ZERO_PAD_VIEWS=1 \
ONPU_REPLAY_BORROW_OUTPUTS=1 ONPU_REPLAY_BORROW_BATCH=1 \
ONPU_REPLAY_NATIVE_FROM=1 ONPU_REPLAY_NATIVE_FROM_LARGE=1 \
ONPU_INT8_DECODE_NARROW_CBUF=0 ONPU_SWIGLU_K_SPLIT=0 ONPU_SHARED_HOST_POOL=0 \
ONPU_BENCHMARK_CHECKPOINT_SHA256=a7741eca9cf158d51c7a55da432b0609382b16fe9134aa7e1308f09784f56215 \
DEV=CPU HALF=1 JIT=1 CAPTURING=1 PARALLEL=8 CC=clang \
PYTHONPATH=/home/orangepi/tg-exp-stream \
taskset -c 4-7 /home/orangepi/tinygrad/.venv/bin/python -m extra.rockchip.benchmark_inference \
  --checkpoint /home/orangepi/vlm-bench/baseline-20261021/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf \
  --input /home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens \
  --device CPU --precision int8 --prefill on --decode on \
  --context 512 --tokens 16 --warmups 1 --runs 1 \
  --chunk-size 128 --tile-columns 24384 \
  --defer-weight-realization --file-backed-cpu-weights --share-projection-weights \
  --fuse-projections --cpu-attention --native-replay --fused-ffn --fused-qkv \
  --cpu-norm --split-down --cpu-pool --cpu-prefill-pool --cpu-fast-softmax \
  --cache-cleaning --wake-helper \
  --cpu-mla-weights --cpu-mla-attention --cpu-mla-projections --cpu-mla-pack-once \
  --cpu-mla-decode-pool --trim-preparation-cache \
  --fused-swiglu-ffn --fused-swiglu-decode \
  --report /home/orangepi/oNPU/analysis/minicpm3/capture/minicpm3-backend.json \
  > /home/orangepi/oNPU/analysis/minicpm3/capture/minicpm3-backend.log 2>&1
```

Analysis after the capture (CPU only):
`python3 /home/orangepi/oNPU/analysis/minicpm3/analyze_profile.py --profile <profile.jsonl> --report <backend.json>`

## Gates for any MiniCPM3 arm

1. `generated_ids` identical to the 64-id reference above (and identical across arms).
2. `decode_submits` per trial: hold-the-line check. Recorded = 27594/63 = 438.0 submits/token;
   merge/block-order candidates may change this, so compare arm-vs-arm, not to 438 blindly.
3. Placement keys: `fused_swiglu_ffn_blocks=62`, `cpu_mla_attention_blocks=62`,
   `native_replay=true`, `tile_columns=24384`.
4. Clock bucket: NPU may finish at 800 MHz; bucket trials by finishing clock.
