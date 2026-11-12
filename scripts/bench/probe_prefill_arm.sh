#!/usr/bin/env bash
# Generic MiniCPM3 prefill candidate arm (Lead-owned hardware window).
# usage: probe_prefill_arm.sh ARM TREE TOKENS "ENV1=1 ENV2=1"
# Runs the winning stack env from scripts/run_soak_coldstart.py, 3 warmups + 1 measured
# run, records TTFT/decode tps/generated_ids, and diffs the ids against
# analysis/minicpm3/recorded_reference.json.
set -uo pipefail
ARM=$1; TREE=$2; TOKENS=${3:-64}; EXTRA_ENV=${4:-}
ROOT=/home/orangepi/oNPU
OUT="$ROOT/analysis/minicpm3/prefill/arms/$ARM"
M=/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023
PY=/home/orangepi/tinygrad/.venv/bin/python
WIN_ENV=(ONPU_MLA_CAUSAL_WORK=1 ONPU_MLA_FUSED_SOFTMAX=1 ONPU_CPU_MLA_PROJECTION_POOL=1
  ONPU_SWIGLU_PREFILL_ROWS=4 ONPU_FFN_PACKED_UPLOAD=1
  ONPU_INT8_NATURAL2304=1 ONPU_INT8_SDK_PREFILL=0
  ONPU_NPU_DOMAINS=3 ONPU_NPU_DOMAIN_BYTES=3221225472
  ONPU_CPU_TOKEN_INPUTS=1 ONPU_ZERO_PAD_VIEWS=1
  ONPU_REPLAY_BORROW_OUTPUTS=1 ONPU_REPLAY_BORROW_BATCH=1
  ONPU_REPLAY_NATIVE_FROM=1 ONPU_REPLAY_NATIVE_FROM_LARGE=1
  ONPU_INT8_DECODE_NARROW_CBUF=0 ONPU_SWIGLU_K_SPLIT=0 ONPU_SHARED_HOST_POOL=0
  ONPU_MERGE_SUBMITS=2 ONPU_REPLAY_FAST_VALID=1 ONPU_BLOCK_DOMAIN_ORDER=1
  ONPU_MLA_HEAD_BLOCK=4 ONPU_MLA_PROJ_BLOCKED=1 ONPU_MLA_QK_SOFTMAX=1
  ONPU_MLA_FUSED_ATTN=1 ONPU_MLA_FUSED_QUERY=1
  ONPU_CPU_RMS_ALL_WIDTHS=1 ONPU_HOST_REALIZE_NORM_WEIGHTS=1
  ONPU_NORM_QUANT_DECODE=1 ONPU_FFN_GROUP_POOL_ALL=1 ONPU_FFN_DOWN_MERGE=1
  ONPU_CPU_RMS_ALL_ROWS=1 ONPU_CPU_DECODE_POOL=1 ONPU_HOST_POOL_WFE=1
  ONPU_DECODE_HOST_WFE=0 ONPU_EXP2_SCALE_BITS=1
  ONPU_BENCHMARK_CHECKPOINT_SHA256=a7741eca9cf158d51c7a55da432b0609382b16fe9134aa7e1308f09784f56215)
mkdir -p "$OUT"; rm -f "$OUT/profile.jsonl"
echo "=== ARM $ARM tree=$TREE tokens=$TOKENS extra=[$EXTRA_ENV] $(date -Is)"
cd "$TREE"
env "${WIN_ENV[@]}" $EXTRA_ENV \
  ONPU_REPLAY_PROFILE=1 ONPU_REPLAY_PROFILE_OUT="$OUT/profile.jsonl" \
  DEV=CPU HALF=1 JIT=1 CAPTURING=1 PARALLEL=8 CC=clang PYTHONPATH="$TREE" \
  taskset -c 4-7 "$PY" -m extra.rockchip.benchmark_inference \
    --checkpoint "$M/../checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf" \
    --input "$M/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens" \
    --device CPU --precision int8 --prefill on --decode on \
    --context 512 --tokens "$TOKENS" --warmups 3 --runs 1 \
    --chunk-size 128 --tile-columns 24384 \
    --fuse-projections --cpu-attention --native-replay --fused-qkv --cpu-norm \
    --split-down --cpu-fast-softmax --cache-cleaning --wake-helper \
    --share-projection-weights --cpu-pool --cpu-prefill-pool \
    --fused-ffn --defer-weight-realization --file-backed-cpu-weights \
    --fused-swiglu-ffn --fused-swiglu-decode --trim-preparation-cache \
    --cpu-mla-weights --cpu-mla-attention --cpu-mla-projections --cpu-mla-pack-once \
    --cpu-mla-decode-pool \
    --report "$OUT/minicpm3-backend.json" > "$OUT/minicpm3-backend.log" 2>&1
echo "benchmark rc=$? $(date -Is)"
"$PY" - "$OUT/minicpm3-backend.json" <<'PYEOF'
import json,sys
ref=json.load(open('/home/orangepi/oNPU/analysis/minicpm3/recorded_reference.json'))['reference_ids']
d=json.load(open(sys.argv[1]))
runs=[]
def walk(o):
    if isinstance(o,dict):
        if 'first_token_ms' in o: runs.append(o)
        for v in o.values(): walk(v)
    elif isinstance(o,list):
        for v in o: walk(v)
walk(d)
print('trials:',len(runs))
for r in runs:
    ids=r.get('generated_ids') or []
    match=(ids==ref)
    print(' run',r.get('index'),'warmup',r.get('warmup'),'ttft_ms',round(r.get('first_token_ms',-1),2),
          'decode_tps',round(r.get('decode_tps',-1),3),'ids_len',len(ids),'ids_match_reference',match,
          'ids_head',ids[:8])
print('median_first_token_ms',d.get('median_first_token_ms'),'median_decode_tps',d.get('median_decode_tps'))
PYEOF
