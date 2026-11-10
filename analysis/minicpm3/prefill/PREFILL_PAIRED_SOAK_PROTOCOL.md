# MiniCPM3-4B paired prefill soak protocol (pre-registered, v1 — 2026-11-10 22:20)

Owner: Lead (hardware window). Verifier: verifier (this document is CPU-only; no runs by the verifier).
Purpose: produce the **paired, temperature-matched, single-window** evidence needed to close the
MiniCPM3 prefill claim (C6) for the bit-exact bundles, replacing cross-window arm medians.

**Claim tested:** oNPU prefill TTFT vs local RKLLM W8A8 prefill TTFT on the same prompt, same
64-token request, alternating in one prewarmed window, with every oNPU trial ids-gated.
**Candidate:** b1 qualified flags (`ONPU_INT8_ROW_FOLD=1 ONPU_MLA_VALUE_ROWMAJOR=1
ONPU_MLA_ATTN_ROWS=2`) on `/home/orangepi/tg-exp-be-clean`; optionally the b2 q-share candidate
(`+ONPU_PREFILL_QUANT_SHARE=1`, tree `/home/orangepi/tg-exp-be-q`) as a second cohort.

## 0. Pins / inputs (restore and verify before the window)

```
B1=/home/orangepi/oNPU/analysis/minicpm3/prefill/bit-exact-b1/files
B2=/home/orangepi/oNPU/analysis/minicpm3/prefill/bit-exact-b2/files
TREE=/home/orangepi/tg-exp-be-clean          # candidate tree (b1)
CKPT=/home/orangepi/vlm-bench/baseline-20261021/checkpoints/MiniCPM3-4B/MiniCPM3-4B.Q8_0.gguf
TOKENS=/home/orangepi/vlm-bench/baseline-20261021/main-task-20261023/staged/w8a8-missing-domains-v1/minicpm3-4b.tokens
RKMODEL=/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/artifacts/MiniCPM3-4B_RK3588_w8a8.rkllm
PY=/home/orangepi/tinygrad/.venv/bin/python
REF=/home/orangepi/oNPU/analysis/minicpm3/recorded_reference.json   # sha256 69d2b997...
OUT=/home/orangepi/oNPU/analysis/minicpm3/prefill/soak-prefill-paired-$(date +%Y%m%d-%H%M%S)
```

b1 six-file tree pin (hashes from `bit-exact-b1/SHA256SUMS`):
`model.py 4f723010…`, `rockchip_int8.py d1c004b1…`, `rockchip_mla_attention.c d474a00a…`,
`rockchip_mla_attention.py b0848232…`, `rockchip_mla_cpu.c d583ffbd…`, `rockchip_mla_cpu.py 0d523aa4…`.
b2 three-file pin (`bit-exact-b2/SHA256SUMS`): `model.py 5dec9ec1…`, `rockchip_int8.py fefe8813…`,
`rockchip.py 8a215686…`. Prompt sha256 `045dee77…`; checkpoint sha256 `a7741eca…`.

Restore the b1 tree from `$B1` (the tree is shared with debug work):
```
cp $B1/model.py $TREE/tinygrad/llm/model.py
cp $B1/rockchip_int8.py $TREE/tinygrad/llm/kernels/rockchip_int8.py
cp $B1/rockchip_mla_attention.c $TREE/tinygrad/llm/kernels/rockchip_mla_attention.c
cp $B1/rockchip_mla_attention.py $TREE/tinygrad/llm/kernels/rockchip_mla_attention.py
cp $B1/rockchip_mla_cpu.c $TREE/tinygrad/llm/kernels/rockchip_mla_cpu.c
cp $B1/rockchip_mla_cpu.py $TREE/tinygrad/llm/kernels/rockchip_mla_cpu.py
sha256sum $TREE/tinygrad/llm/model.py $TREE/tinygrad/llm/kernels/rockchip_int8.py \
  $TREE/tinygrad/llm/kernels/rockchip_mla_attention.c $TREE/tinygrad/llm/kernels/rockchip_mla_attention.py \
  $TREE/tinygrad/llm/kernels/rockchip_mla_cpu.c $TREE/tinygrad/llm/kernels/rockchip_mla_cpu.py
```
For the b2 cohort additionally copy `$B2/model.py`, `$B2/rockchip_int8.py`, `$B2/rockchip.py` into the
b2 tree (`/home/orangepi/tg-exp-be-q`) and verify the three b2 hashes + the four unchanged b1 hashes.

## 1. Preflight (refuse to run if any check fails)

1. Single owner: `ls ~/oNPU/.hw-lock` must fail; no `extra.rockchip.benchmark_inference` or
   `run_rkllm_bench.py` process may exist (scan `/proc/*/cmdline`, like
   `run_soak_coldstart.py:benchmark_active`).
2. Clocks: `sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh`; verify CPU4/6 == 2256000 and
   `/sys/class/devfreq/fdab0000.npu/min_freq` == 1000000000. NPU `cur_freq` may still drop to
   800 MHz under load; that is bucketed, never a rejection by itself.
3. Temperature sensor: `ZONE=/sys/class/thermal/thermal_zone0/temp` (the soak-v13..v18 sensor),
   target `TARGET=55`; every arm's **start** temp must be in `[54,56]`, pair start-gap <= 2 °C.
4. RAM: oNPU peak ~9.5 GB, RKLLM ~4.5 GB; no other jobs, tests, compiles, tree copies or profile
   dumps during the window. `pytest` must not run concurrently.
5. Restore/pin tree and record SHA256SUMS (section 0); record `sha256sum` of `$REF` and `$TOKENS`.
6. Page-cache equalization: both models are file-backed (GGUF 4.33 GB, RKLLM artifact 4.51 GB) and
   cannot both be resident at once with the benchmark RSS. Equalize by **preloading each arm's own
   artifact immediately before that arm** (below), plus one discarded warm arm per engine before
   pair 1 so runtimes/allocators/tinygrad cache are warm. Order alternation (ABBA) balances the
   residual asymmetry.

## 2. Protocol constants

```
TARGET=55        # degC, zone0
PAIRS=5          # pre-registered; accept >=3 after temp/clock gate; report rejects
TOKENS=64        # generation length, same as the recorded reference
WARMUPS=3        # per arm invocation (same for both engines; warmups are not measured)
RUNS=1           # one measured trial per arm per pair
```

## 3. Engine commands

### oNPU candidate (no profiling; exact same flags/args as the qualified arms)

```
OENV=(ONPU_MLA_CAUSAL_WORK=1 ONPU_MLA_FUSED_SOFTMAX=1 ONPU_CPU_MLA_PROJECTION_POOL=1
  ONPU_SWIGLU_PREFILL_ROWS=4 ONPU_FFN_PACKED_UPLOAD=1 ONPU_INT8_NATURAL2304=1
  ONPU_INT8_SDK_PREFILL=0 ONPU_NPU_DOMAINS=3 ONPU_NPU_DOMAIN_BYTES=3221225472
  ONPU_CPU_TOKEN_INPUTS=1 ONPU_ZERO_PAD_VIEWS=1 ONPU_REPLAY_BORROW_OUTPUTS=1
  ONPU_REPLAY_BORROW_BATCH=1 ONPU_REPLAY_NATIVE_FROM=1 ONPU_REPLAY_NATIVE_FROM_LARGE=1
  ONPU_INT8_DECODE_NARROW_CBUF=0 ONPU_SWIGLU_K_SPLIT=0 ONPU_SHARED_HOST_POOL=0
  ONPU_MERGE_SUBMITS=2 ONPU_REPLAY_FAST_VALID=1 ONPU_BLOCK_DOMAIN_ORDER=1
  ONPU_MLA_HEAD_BLOCK=4 ONPU_MLA_PROJ_BLOCKED=1 ONPU_MLA_QK_SOFTMAX=1
  ONPU_MLA_FUSED_ATTN=1 ONPU_MLA_FUSED_QUERY=1 ONPU_CPU_RMS_ALL_WIDTHS=1
  ONPU_HOST_REALIZE_NORM_WEIGHTS=1 ONPU_NORM_QUANT_DECODE=1 ONPU_FFN_GROUP_POOL_ALL=1
  ONPU_FFN_DOWN_MERGE=1 ONPU_CPU_RMS_ALL_ROWS=1 ONPU_CPU_DECODE_POOL=1 ONPU_HOST_POOL_WFE=1
  ONPU_DECODE_HOST_WFE=0 ONPU_EXP2_SCALE_BITS=1
  ONPU_BENCHMARK_CHECKPOINT_SHA256=a7741eca9cf158d51c7a55da432b0609382b16fe9134aa7e1308f09784f56215
  ONPU_INT8_ROW_FOLD=1 ONPU_MLA_VALUE_ROWMAJOR=1 ONPU_MLA_ATTN_ROWS=2)
# b2 cohort: append ONPU_PREFILL_QUANT_SHARE=1 and TREE=/home/orangepi/tg-exp-be-q
run_onpu() { # $1 = report dir, $2 = arm tag
  mkdir -p "$1"
  ( cd "$TREE" && env "${OENV[@]}" DEV=CPU HALF=1 JIT=1 CAPTURING=1 PARALLEL=8 CC=clang \
      PYTHONPATH="$TREE" taskset -c 4-7 "$PY" -m extra.rockchip.benchmark_inference \
      --checkpoint "$CKPT" --input "$TOKENS" --device CPU --precision int8 \
      --prefill on --decode on --context 512 --tokens "$TOKENS" \
      --warmups "$WARMUPS" --runs "$RUNS" --chunk-size 128 --tile-columns 24384 \
      --fuse-projections --cpu-attention --native-replay --fused-qkv --cpu-norm \
      --split-down --cpu-fast-softmax --cache-cleaning --wake-helper \
      --share-projection-weights --cpu-pool --cpu-prefill-pool --fused-ffn \
      --defer-weight-realization --file-backed-cpu-weights --fused-swiglu-ffn \
      --fused-swiglu-decode --trim-preparation-cache --cpu-mla-weights \
      --cpu-mla-attention --cpu-mla-projections --cpu-mla-pack-once --cpu-mla-decode-pool \
      --report "$1/minicpm3-backend.json" >"$1/onpu.log" 2>&1 )
}
```

### RKLLM W8A8 baseline (stock official runner, same 64-token request)

```
run_rkllm() { # $1 = report dir
  mkdir -p "$1"
  ( cd /home/orangepi/vlm-bench/rkllm-target-reproduction-20261106 && \
    "$PY" run_rkllm_bench.py --model "$RKMODEL" --tokens "$TOKENS" \
      --new-tokens "$TOKENS" --warmups "$WARMUPS" --runs "$RUNS" --runner official \
      --report "$1/rkllm-official.json" >"$1/rkllm.log" 2>&1 )
}
```
Note: the stock RKLLM runner emits **timing only** (no token ids/text). The ids gate therefore applies
to the oNPU arm only; the baseline arm is a speed reference. Do not substitute a different runner.

## 4. Temperature, page-cache and pair sequence (exact)

```
temp() { echo $(( $(cat /sys/class/thermal/thermal_zone0/temp) / 1000 )); }
cool_to_target() { while [ "$(temp)" -gt "$TARGET" ]; do sleep 5; done; }
warm_to_target() {
  while [ "$(temp)" -lt $((TARGET-1)) ]; do
    taskset -c 4-7 bash -c 'end=$((SECONDS+10)); while [ $SECONDS -lt $end ]; do :; done'
  done
}
clocks_ok() { [ "$(cat /sys/devices/system/cpu/cpufreq/policy6/scaling_cur_freq)" = 2256000 ] \
  && [ "$(cat /sys/class/devfreq/fdab0000.npu/min_freq)" = 1000000000 ]; }
preload() { dd if="$1" of=/dev/null bs=8M status=none; }
arm() { # $1 engine onpu|rkllm, $2 pair index
  [ "$1" = onpu ] && preload "$CKPT" || preload "$RKMODEL"
  cool_to_target; warm_to_target
  ( clocks_ok ) || { echo "ABORT clocks lost"; exit 3; }
  local t0=$(temp)
  [ "$1" = onpu ] && run_onpu "$OUT/p$2-$1" || run_rkllm "$OUT/p$2-$1"
  echo "p$2 $1 start=${t0}C end=$(temp)C" >>"$OUT/pairs.log"
}
mkdir -p "$OUT"; exec 9>"$OUT/.lock"; flock -n 9 || { echo "ABORT lock"; exit 2; }
# page-cache/runtime warmup (discarded, one per engine), then prewarm to target
preload "$CKPT"; preload "$RKMODEL"
run_onpu "$OUT/warm-onpu"; run_rkllm "$OUT/warm-rkllm"
cool_to_target; warm_to_target
for i in $(seq 1 "$PAIRS"); do
  if [ $((i%2)) -eq 1 ]; then arm onpu "$i"; arm rkllm "$i";
  else arm rkllm "$i"; arm onpu "$i"; fi
done
```

During the loop record the per-arm JSON (it carries `initial_clocks` and per-trial
`clocks_before/clocks_after` for oNPU; RKLLM carries `clocks` with `npu_hz` and
`temperature_millidegrees`).

## 5. Parse + ids gate (run after each arm, abort on mismatch)

```
$PY - "$OUT/p$i-onpu/minicpm3-backend.json" "$REF" <<'PY'
import json,sys
d=json.load(open(sys.argv[1])); ref=json.load(open(sys.argv[2]))["reference_ids"]
m=[t for t in d["trials"] if not t["warmup"]][-1]
assert m["generated_ids"]==ref, f"IDS GATE FAIL pair {sys.argv[1]}"
print(json.dumps({"ttft_ms":m["first_token_ms"],"decode_tps":m["decode_tps"],
  "npu_hz":m["clocks_after"]["/sys/class/devfreq/fdab0000.npu/cur_freq"],
  "cpu6":m["clocks_after"]["/sys/devices/system/cpu/cpufreq/policy6/scaling_cur_freq"],
  "ids_ok":True}))
PY
$PY - "$OUT/p$i-rkllm/rkllm-official.json" <<'PY'
import json,sys
d=json.load(open(sys.argv[1])); m=d["measured"][-1]
print(json.dumps({"ttft_ms":m["first_token_ms"],"prefill_ms":m["prefill_ms"],
  "npu_hz":m["clocks"]["npu_hz"],"temp_mc":m["clocks"]["temperature_millidegrees"]}))
PY
```

## 6. Pair acceptance and statistic (pre-registered)

- **Acceptance**: both arms' start temp in `[54,56]`; `|temp_onpu_start - temp_rkllm_start| <= 2 °C`;
  both arms completed; oNPU ids gate true. Reject the pair otherwise (record the reason; do not
  silently drop).
- **Statistic (the only one reported):** per accepted pair `Δ_i = TTFT_onpu,i - TTFT_rkllm,i` (ms) and
  `r_i = TTFT_onpu,i / TTFT_rkllm,i`. Report **median Δ**, **median r**, all per-pair Δ/r with temps,
  sign test `k/n` (pairs where oNPU is faster) and exact two-sided binomial p, and a bootstrap 95 %
  CI of the **median** Δ/r (B=10000, seed 20261110, resample pairs with replacement). Do **not**
  compare cross-window medians; do not average arm medians across pairs.
- **Clock bucketing:** mark a pair `npu_800mhz` if either arm's measured/finishing NPU `cur_freq`
  is 800000000; report the full set and the same-bucket subset; do not reject solely on this
  (AGENTS: cost ~0.3–0.5 %).
- **Pre-registered decision rule for the prefill claim:**
  - **PREFILL WIN**: `>=4` accepted pairs, **all** accepted pairs have Δ < 0, median Δ < 0, and the
    bootstrap 95 % CI of median Δ has upper bound < 0.
  - **PARITY/INCONCLUSIVE**: CI includes 0.
  - **LOSE**: median Δ > 0 with CI lower bound > 0.
  If fewer than 3 accepted pairs the run is INVALID (retry, do not report); with exactly 3 accepted
  pairs a win additionally requires all 3 negative and the CI upper bound < 0.
- Also record decode `tps` and `decode_submits/token` per oNPU arm as diagnostics only; the phase claim
  is prefill TTFT.

## 7. Outputs / evidence to keep

`$OUT/soak.json` (machine-readable: protocol constants, pins, per-pair arms, temps, clocks, Δ/r,
rejects, ids gate), `$OUT/pairs.log`, per-arm `minicpm3-backend.json` / `rkllm-official.json` + logs,
tree SHA256SUMS and `$REF`/`$TOKENS` hashes, and the analysis printout from §5–§6. Append to
`benchmark.md` only after the run: report accepted pair count, median Δ/r, CI, sign test, temp/clock
buckets, ids gate, and the exact pins. No cross-window numbers may be substituted.

## 8. Known limitations (state them in the report)

- RKLLM stock runner has no ids/text output; the ids gate is oNPU-only. If baseline quality must be
  gated, use the separate parity generator (`verify/parity/rkllm_generate.cpp`) in a different run,
  not this speed soak.
- Page-cache state cannot hold both 4.3–4.5 GB artifacts plus 9–14 GB RSS; the per-arm preload +
  discarded warm arms + ABBA order equalize it within pairs, not perfectly across arms.
- Clock drops to 800 MHz and thermal drift remain possible; the pair design and bucketing address
  them, but a pair with a large temperature gap must be rejected, not averaged.
