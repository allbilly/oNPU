# Reproducing selected oNPU/RKLLM results — commands and evidence

**Purpose:** re-derive the named timing claims from their retained receipts and reproduce the
authoritative cohorts. This guide does not regenerate every historical scoreboard row; stale and
unqualified results are labelled. Where a step needs root, it says so.

---

## 0. Machine state to check first

```bash
# /tmp is tmpfs on this host — never put work there
findmnt -no FSTYPE,SIZE /tmp

# disk: MiniCPM3 conversion estimate is ~13.5 GB (4.5 GB output + 9 GB F16 intermediate);
#       current 12 GB free leaves ~1.5 GB short before any safety margin (receipt linked below)
df -h /

# box must be free: single-owner rule for hardware runs
ls ~/oNPU/.hw-lock        # must be absent
free -g                   # ~15 GB total; a 4B soak holds ~9.6 GB RSS
```

Disk snapshot receipt: `analysis/audit-20261114/df-h-20261114.txt` (2026-11-14).

**Clocks — REQUIRED before any timing claim.** Needs root, run manually:

```bash
sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh          # also: --check (report only), --status
```

Verify (this is the check that actually matters — `min_freq`, not just `max_freq`):

```bash
cat /sys/class/devfreq/fdab0000.npu/min_freq          # must be 1000000000
cat /sys/devices/system/cpu/cpufreq/policy6/scaling_cur_freq   # must be 2256000
cat /sys/class/devfreq/dmc/min_freq                   # must be 2112000000
```

Two traps, both measured:
- The NPU drops to **800 MHz under sustained load even with min==max** (the rknpu driver bypasses
  devfreq; there is no npu cooling device). Cost **≈0.3–0.5%**. **Do not reject a run for it** —
  group trials by the clock they *finished* at and compare within the bucket.
- **Pre-warm before a cold-start soak**, or the >2 °C start-gap gate rejects the pair.

---

## 1. Reproduce a oNPU-vs-local-RKLLM paired cohort (the authoritative Level-2 number)

```bash
cd ~/oNPU
OUT="runs/repro-chatglm3-$(date +%Y%m%d-%H%M%S)"
python3 scripts/run_soak_coldstart.py --recipe chatglm3 --pairs 3 --runs 5 --tokens 64 \
  --target-c 55 --prewarm --out "$OUT" --dry-run
# After reviewing the printed commands and confirming all manual hardware gates:
python3 scripts/run_soak_coldstart.py --recipe chatglm3 --pairs 3 --runs 5 --tokens 64 \
  --target-c 55 --prewarm --out "$OUT"
```

The runner sets the recipe environment from `RECIPES` and performs each pair in fixed order:
**oNPU, then RKLLM**. It cools before each arm, checks NPU `min_freq` and CPU6 before launch,
and excludes pairs whose arm-start temperatures differ by more than `--max-temp-gap` (default 2 °C).
`--prewarm` heats the SoC to the target before pair 1; it does **not** prewarm the checkpoint page
cache. Use the printed `--dry-run` commands as a preflight, not as a benchmark.

The runner does not run both comparator passes before oNPU, does not perform an ABBA order, and
does not itself reject every below-1-GHz measured trial or require cross-engine identical IDs.
It stores the raw trial reports; independently inspect clock buckets, output counts/IDs where
available, checkpoint/source hashes and quality before accepting a result. Its summary is primarily
paired decode throughput; derive TTFT from retained raw reports only with matching boundaries.
Fixed engine order leaves time/order confounding. Do not describe this as a bracketed sandwich.
The memory-safe `sandwich_cohort.sh` is a different runner and must not be conflated with this soak.

Use a fresh `--out` for every run. The existing default output contains evidence and is refused
unless `--force` is passed; never use `--force` to reuse an evidence directory. `--dry-run` may
be run before authorization/preflight; the actual benchmark may not.

Each pair writes `p<n>-onpu/backend.json` and `backend.log`, plus
`p<n>-rkllm/rkllm-<runner>.json` and `run.log`; the top-level summary is `soak.json`.
This runner does not create `gate.json`.

---

## 2. Reproduce the headline cohorts without re-running anything

```bash
# ChatGLM3-6B, both phases, same window (soak-v18)
python3 - <<'PY'
import json,glob,statistics
p=glob.glob('/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs/soak-v18-20261110/*.json')[0]
d=json.load(open(p))
for i,pr in enumerate(d['pairs'],1):
  o=pr['onpu']['raw']; r=pr['rkllm']['raw']
  print(i, round(o['median_first_token_ms'],1), round(r['median_first_token_ms'],1),
        round(o['median_decode_tps'],4), round(r['median_decode_tps'],4))
PY

# MiniCPM3-4B shipped exact-build decode-only win (soak-minicpm3-hb-v1)
python3 - <<'PY'
import json, statistics
d=json.load(open('/home/orangepi/oNPU/analysis/session3/minicpm3-hb-soak/soak.json'))
ref=json.load(open('/home/orangepi/oNPU/analysis/minicpm3/recorded_reference.json'))['reference_ids']
ratios=[]; onpu=[]; rkllm=[]; ids_ok=True
assert d['accepted_pairs']==[1,2,3]
for p in d['pairs']:
  o=p['onpu']['raw']; r=p['rkllm']['raw']
  onpu.append(o['median_decode_tps']); rkllm.append(r['median_decode_tps'])
  ratios.append(o['median_decode_tps']/r['median_decode_tps'])
  ids_ok &= all(t['generated_ids']==ref for t in o['trials'] if not t['warmup'])
  print(p['pair'], round(o['median_decode_tps'],4), round(r['median_decode_tps'],4), round(ratios[-1],4))
assert len(ratios)==3 and all(r>1 for r in ratios)
print('paired median ratio:', statistics.median(ratios))
print('ratio of medians:', statistics.median(onpu)/statistics.median(rkllm))
assert ids_ok
print('all measured oNPU IDs match recorded reference:', ids_ok)
measured=[t for p in d['pairs'] for t in p['onpu']['raw']['trials'] if not t['warmup']]
assert len(measured)==9 and all(t['decode_submits']==19656 for t in measured)
print('decode submits:', sorted({t['decode_submits'] for t in measured}), 'per 63-step loop (312/step)')
PY

# MiniCPM3-4B fp16-attention win (cohort-224828)
python3 -c "
import json
o=json.load(open('/home/orangepi/oNPU/analysis/minicpm3/prefill/cohort-224828/onpu/onpu.json'))
r1=json.load(open('/home/orangepi/oNPU/analysis/minicpm3/prefill/cohort-224828/rkllm/rk_before.json'))
r2=json.load(open('/home/orangepi/oNPU/analysis/minicpm3/prefill/cohort-224828/rkllm/rk_before2.json'))
print('oNPU ttft', o['median_first_token_ms'], 'decode', o['median_decode_tps'])
print('rival', r1['median_prefill_ms'], r2['median_prefill_ms'])
print('ids distinct:', len(set(o['trials'][0]['generated_ids'])))
print('measured prefill submits:', [t['prefill_submits'] for t in o['trials'] if not t['warmup']])
"
```

Expected: ChatGLM3 prefill **1123.5 vs 1352.1** (0.831 ⇒ ≈1.20×), decode **5.1212 vs 5.0630**
(1.0115×); MiniCPM3 **1304.3 vs 1397.748 / 1392.293** (1.0701×), decode **6.160 vs 5.921/5.930**
(1.0400×), ids **4 distinct/64**, and **1180 prefill submits in each of the five measured trials**.
The separate MiniCPM3 shipped-build decode cohort gives **6.0195 vs 5.8260 tok/s**, paired median
ratio **1.0389 (+3.89%)**, ratio of medians **1.0332**, and exact 64-token agreement with the
recorded oNPU reference on all measured trials. Each measured trial has 19,656 submits across 63
decode steps (**312 submits/step**); the first generated token is produced by prefill.

The MiniCPM3 cohort JSON does not serialize the `ONPU_ATTN_FP16_NPU` environment variable. The
runtime-path attribution is supported by the submit signature: the frozen hook issues four NPU
matmuls for each of 62 MLA blocks, adding 248 submits to the **932-submit profile counter** (932 +
248 = 1180). In that baseline profile the captured/native NPU-label counters are 934; the two-call
difference is unresolved, so this arithmetic reconciles submit counts only. The receipt's source
hashes match the cleaned experimental tree. Its generic `npu_mla_prefill: false` field does not
describe this separate `npu_mla_prefill_attn` hook. The variable itself was not logged, so reproduce
future runs with both the exact environment and an explicit hook/label witness recorded.

The MiniCPM3 RKLLM receipts disagree internally: their `protocol` text says top_p=0.95,
temperature=0.8, repeat_penalty=1.1, ignore_eos=false, while their `sampling` objects say
top_p=1.0, temperature=0.0, ignore_eos=true and omit repeat_penalty. The timing rows are retained,
but this pack makes no sampling-parity or competitor-output-parity claim.

---

## 3. Reproduce the exact-build LOSE (must stay in the record)

```bash
python3 -c "
import json,glob,statistics
for n in ('soak5-prefill-paired-20261111-164702','soak6-prefill-paired-20261112-000751'):
  o=[json.load(open(p))['median_first_token_ms'] for p in sorted(glob.glob(f'/home/orangepi/oNPU/analysis/minicpm3/prefill/{n}/p*-onpu/*backend*.json'))]
  r=[json.load(open(p)).get('median_prefill_ms') or json.load(open(p))['median_first_token_ms'] for p in sorted(glob.glob(f'/home/orangepi/oNPU/analysis/minicpm3/prefill/{n}/p*-rkllm/*.json'))]
  print(n, 'onpu', statistics.median(o), 'rkllm', statistics.median(r))
"
```

Expected: soak-v5 **1477.5 vs 1427.3**, soak6 **1466.1 vs 1403.0**.

Soak-v5's own receipt also records the phase verdict: `median_delta_ms` **54.704**, `sign_test`
**0/7**, exact binomial p=0.015625; soak6's records `median_delta_ms` **55.789**, `sign_test`
**2/7**, p=0.453 (five normal-mode pairs, **0/5**, +59.7 ms). Do not convert the raw median
difference into a paired-median claim; they are different statistics.

---

## 4. Backend comparison — exploratory LFM timing, not quality-qualified

An exact-ID LFM workload bundle exists at `analysis/backend-matched-20261113/`. It records three
oNPU, tinygrad CPU, tinygrad Mali, and llama.cpp CPU trials using the 128-token prompt and 64-token
output. The oNPU and tinygrad receipts record the same checkpoint SHA and clock samples; the llama
exact-run text records token counts and output IDs but **does not** record per-trial clocks or the
checkpoint hash. Tinygrad exact-run JSONs also omit the source revision. Timing boundaries differ:
the tinygrad runner was invoked with `--no-warmup`, so its measured first call includes JIT work,
while the oNPU receipt has three warmups before its measured trials.

The saved bundle derives exploratory median ratios: oNPU vs llama.cpp CPU **4.263× prefill / 1.076×
decode**; vs tinygrad CPU **1029× / 56.0×**; vs tinygrad Mali **357.6× / 17.1×**. These are
**exploratory timing measurements, not qualified speed or quality claims**: output IDs match among
llama.cpp CPU and tinygrad CPU/Mali, but oNPU diverges at index 9; tinygrad includes first-call JIT
while oNPU is warmed; precision paths differ; and per-engine provenance is incomplete. The
`workload_match` field in `matched.json` is hard-coded by `summarize.py`; it is not an independent
qualification gate. Do not use these ratios as portfolio evidence.

For any new comparison, retain the exact GGUF SHA-256, source/build revision, prompt and prompt hash,
tokenized input length, cache state, output-token count, runtime flags, clock state, raw per-trial
records, and quality result. Use the same protocol on both engines; matching only the model name or
nominal token counts is not enough.

### llama.cpp CPU

A separate LFM llama-bench receipt exists at
`~/vlm-bench/baseline-20261021/main-task-20261023/lfm450-llama-cpu-20261101-v1/results/`:
build 626, commit `0893ec9`, pp128 **376.85 ±29.83 tok/s** and tg64 **63.49 ±0.79 tok/s**.
The exact-ID trial logs and runner are in `analysis/backend-matched-20261113/`; they provide timing
and 64 output IDs, but omit per-trial clock and checkpoint-hash evidence. The output diverges from
oNPU at token 9. Qwen3.5 has no matching llama-bench receipt; no llama.cpp CPU result is currently
quality/provenance-qualified against oNPU.

### tinygrad CPU and Mali OpenCL

The prior tinygrad CPU/Mali *draft ratios* remain withdrawn. A newer exploratory exact-ID LFM bundle
is on disk at `analysis/backend-matched-20261113/`; it includes per-trial CPU/Mali JSON receipts,
matching checkpoint hashes and clocks, but not tinygrad source revisions. Its output differs from
oNPU at token 9; retain it as timing-only evidence, not a quality claim. Older descriptive baselines
remain separate:

| run | value | file |
|---|---|---|
| tinygrad Mali OpenCL, LFM2.5-VL 450M | **7.18 tok/s** decode / **14.43 s** TTFT | `~/oNPU/docs/benchmark-results.json` (`lfm25vl-450m-cl-baseline.json`, sha `cc636ff7…`) |
| tinygrad Mali OpenCL, ChatGLM3-6B | **1.51 tok/s** / **300.8 s** TTFT | same file |
| tinygrad Mali OpenCL, MiniCPM3-4B | **0.19 tok/s** / **388.8 s** TTFT | same file |
| tinygrad CPU, LFM2.5-VL 450M (older epoch) | **59.88–61.55 tok/s** decode, **DDR 528 MHz** | `~/oNPU/docs/benchmark-lfm450-options-models-v1-*.json`, `...-narrow-cbuf-models-v1-*-candidate.json` |

The older runs in this table report `model_speed_qualified: false`; they are not the exact-ID bundle.
Do not mix them with it or infer quality from timing. Operator-only Mali numbers are likewise
excluded; even a valid operator result would not establish model throughput.

To qualify a ratio, rerun both engines on the same GGUF, prompt, clock state, cache state and output
length, with per-trial receipts, and capture the Mali device/build metadata.

### llama.cpp Mali OpenCL

No Mali model timing exists. A runtime `--list-devices` receipt at
`analysis/backend-matched-20261113/mali-list-devices.txt` records that the checked llama.cpp build
rejects `Mali-LODX r0p0` and lists no devices. This is evidence about that binary, not every build or
a model-performance limit.

---

## 5. What each number is *not*

| number | do not claim |
|---|---|
| published-table oNPU ratios | that these are local paired experiments; they are cross-machine comparisons |
| 1.0701× MiniCPM3 prefill | that it is shippable — it requires default-OFF `ONPU_ATTN_FP16_NPU=1` and output divergence is unexplained |
| any exploratory CPU/Mali timing ratio | a quality/provenance-qualified speed claim; outputs diverge and some per-run source/clock/hash provenance is missing |
| llama.cpp + Mali source/runtime evidence | a model-performance result; the `--list-devices` runtime receipt shows no Mali model timing |
