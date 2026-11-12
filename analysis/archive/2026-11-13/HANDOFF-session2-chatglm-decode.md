> **ARCHIVED 2026-11-13 — superseded by `~/oNPU/progress.md`.** This was a session-transfer file;
> its unique content has been merged there (fairness §11, protocol §12, validity gates §13,
> the rival-trace retraction §14/§15, and the ranked next actions §16). Retained as the
> measurement/protocol record only. Current status for MiniCPM3 prefill / ChatGLM3 decode /
> LFM: see `~/oNPU/benchmark.md` (`## READ THIS FIRST` at the top).

# HANDOFF: make oNPU beat RKLLM on ChatGLM3-6B INT8 decode

Written 2026-11-09. Read this top to bottom before running anything; it contains
operational facts that are not in the code and not in `progress.md`.

## 0. Status in one paragraph

**MiniCPM3-4B (2026-11-11, session-5).** Decode **WINS, verified twice**; s11
re-verify of the full stack reads oNPU **6.1244/6.1298** vs RKLLM 5.8915/5.8545
tok/s (paired median +4.33%, sd 0.0053, 312 submits/token, gates PASS).
**Prefill: the "-13 %" framing is SUPERSEDED — current measured state is +50.2 ms
BEHIND.** soak-v5 (pre-registered before data, `788719f`; 7 ABBA pairs, 55 °C gate,
single-owner gate clean, ids 64/64 every arm) reads oNPU **1477.5 ms** vs local
RKLLM **1427.3 ms** ⇒ **+50.2 ms, ratio 0.9661, sign 0/7 (p=0.0156), CI
[+36.1,+61.0] = decisive LOSE**; soak-v4 was 0/9, so **16/16 pairs favour RKLLM**.
The trajectory is 2407 -> 2300 -> 1911 -> 1850 -> 1799 -> 1706 -> 1684 -> **1477.5 ms**
(−206 ms real progress), but the old ratio compared against a recorded RKLLM 1461.6
from another cohort (rival median drifts +16.5 ms between cohorts here) — never mix
cohorts. Prefill is host-bound: native NPU phase ~462 ms, CPU attention ~456 ms,
projection ~197 ms, pack ~72 ms, quantize ~47 ms, elementwise/layout 103 ms.
New this round: `ONPU_SWIGLU_CHANNEL_SCRATCH=1` + `ONPU_SWIGLU_BATCHED_PACK=1` turns
on a never-executed batched-exp2 pack path (**−5.91 ms** ABBA, byte-identical payload
proven) — see `analysis/minicpm3/prefill/batched-pack-ab/`.
**Soak v6 (2026-11-12) confirmed the batched-pack lever and simultaneously exposed a comparator limit.**
oNPU median fell **1477.5 → 1466.1 ms (−11.4)**, larger than the −5.91 ABBA predicted, byte-equality
proven — the lever is real and stays in the tree. But the *phase* verdict came back formally
**INCONCLUSIVE** (median +55.8, sign 2/7, p=0.453, CI [−61.6, +67.6]) **only because RKLLM flipped
between two modes in that window** (five arms ~1398–1406, two arms ~1548/1571; rival sd 77.5 ms vs
oNPU 18.1). On the five normal-mode pairs oNPU loses **+59.7 ms, sign 0/5**.
**Read `analysis/minicpm3/prefill/COMPETITOR_STABILITY_AUDIT.md` before trusting any prefill number:** a
5.5 % comparator spread cannot resolve a 3.5 % effect, so MiniCPM3 prefill cohorts can only ever return
"inconclusive" unless the rival is stable in the same window. The audit also **clears the delivered
ChatGLM3-6B decode win** (soak-v18 rival sd 0.0057 tok/s = 0.11 %, 4.1× more stable than oNPU, ratios
1.01289/1.01154/1.01086 sign 3/3) — no revision needed there.
Also recorded: soak-v6's pre-registered lever rule was **confounded** (its delta leg moves when the rival
drifts). A lever test and a phase test must be two separate rules on two separate statistics.

Closing the remaining ~60 ms has **no known bit-exact mechanism**: the `E_*`/`r_toks`
set (103 ms) already runs at 24–28 GB/s = the measured copy ceiling, the projection is
at 73 % of the FMA roof with loads using only 38 % of the issue budget, and attention
has 10 measured structural negatives. The only route to a decisive win is the FP16 NPU
attention lever (−157 ms measured) which fails competitor parity and is CLOSED.

Historical detail of the decode win: soak-minicpm3-hb-v1
(55 °C cold start, n=3 pairs x3 trials, 64 tokens, every arm at 55 °C, all 64 ids
bit-exact, gate checker PASS) oNPU **6.0195 tok/s / 166.1 ms** vs local RKLLM
**5.8260 / 171.6 ms**, paired median **1.0389 (+3.89%)**, pairs 1.0686 / 1.0191 /
1.0389, decode gap **-5.5 ms/token**, 312 submits/token (from 438). The flip came
from the CPU MLA host path: qk/pv re-read their shared operand once per head (40x
traffic); the opt-in `ONPU_MLA_HEAD_BLOCK=4` path loads it once for four heads
with 16/8 explicit accumulators, keeping each output's ascending-c/key order
(bit-exact by construction): qk 8.09->7.46, pv 8.07->4.11, CPU total
29.67->25.12 ms/token. Path overall: recorded 5.3807 -> 5.87 (parity) -> 6.02.
**Prefill remains -22.0% TTFT** and is structurally blocked host-side (measured
NPU prefill phase 1486.3 ms >= RKLLM whole 1461.6 ms; needs SDK M128/A16-C4
tiling for k=2560/4096/2304 — multi-week). Evidence:
`analysis/session3/minicpm3-hb-soak/`, `analysis/minicpm3/mla-head-block/`,
`benchmark.md` latest section, snapshot
`patches/tg-exp-stream-minicpm3-20261110/`.

**Session-3 commits prepared (2026-11-10).** The oNPU series and the main-tree
review branch `codex/decode-parity-20261110` (worktree `/home/orangepi/tg-commit`,
base `3a1b2e1c9`) are ready; the 10-patch series is exported to
`patches/tg-main-tree-20261110-commits/` and replay-validated. Nothing pushed;
the dirty main working tree is untouched. Full map:
`analysis/session3/GIT-COMMITS.md`.



**2026-11-10 UPDATE — OBJECTIVE MET: oNPU IS FASTER THAN RKLLM.** soak-v17
(55 °C cold start, n=3 pairs, 5 trials, 64 tokens, every id bit-exact): oNPU
**5.1240–5.1275 tok/s (195.0–195.2 ms/token)** vs RKLLM **5.0350–5.0520
(198.3–198.6)**, paired median ratio **1.0172 (+1.72%)**, accepted pairs +1.84% /
+1.61%, sd 0.0016; the third pair was rejected on a 5 °C start-temp gap yet read
+1.43% anyway. The winning lever is block-major weight placement
(`ONPU_BLOCK_DOMAIN_ORDER=1`): 111 → 4 IOMMU-domain switches/token, NPU phase
192.4 → 189.9 ms (`progress.md` §0.4f). The five levers are all bit-exact,
default-off env flags that the runner scripts now set, and the benchmark tree
`/home/orangepi/tg-decode-all` carries them with a refreshed PROVENANCE
(session-3 backup: `patches/tg-decode-all-20261110-session3/`). The old reference
below (soak-v13, −1.76%, gap 3.55 ms) is kept for history. Extra levers already
built and CPU-validated (+~0.6–0.9 ms/token more margin) are listed at the end of
`progress.md` §0.4f; integrating them is optional next-round work.
`progress.md` is the scoreboard (all 10 soaks, the 9 wins, every closed route).
`CHATGLM_DECODE_ANALYSIS.md` is the full reasoning. This file is how to operate
the box and where the remaining time is.

Read order: **this file → `progress.md` → `CHATGLM_DECODE_ANALYSIS.md`**.

---

## 1. Non-negotiable constraints

These came from the user and are not up for reinterpretation:

1. **W8A8 only.** No speculative/draft model, no reduced precision, no change of
   algorithm basis, unless the user explicitly signs off.
2. **Temperature-matched comparisons.** Every arm is cooled to the same start
   temperature. An n=3 cohort of sequential trials overstates throughput by ~7.7%
   because later trials are hotter, so unpaired or uncooled numbers are not
   comparable.
3. **A win must be bit-exact and soak-confirmed.** `generated_ids` identical to
   the reference (§3) and `fused_swiglu_ffn_blocks == 28`, then
   `run_soak_coldstart.py --tokens 64` at **55 °C, n=3 pairs**.
4. **Single owner.** One benchmark at a time. Do not run tests, other benchmarks,
   or heavy compiles during a measurement.

---

## 2. Machine prerequisites (do these first)

### 2.1 Pin the clocks — needs root, is a manual user step

```
sudo /home/orangepi/oNPU/scripts/prepare_clocks_rk3588.sh
```

`sudo -n` asks for a password on this host, so **ask the user to run it**; you
cannot do it yourself. Use `--check` to report without changing, `--status` to
read current state. The script exits non-zero if any domain failed to pin, so a
partial pin cannot pass silently.

Why: without it the CPU clusters sit on `ondemand` and **CPU6 oscillates between
408 kHz and 2256 MHz** — a 5.5× swing uncorrelated with the code under test.
Observed within one arm's ten trials:
`1200000, 600000, 2256000, 408000, 408000, 600000, 600000, 408000, 600000, 600000`.
That alone invalidates any A/B.

Verify before a run:

```
cat /sys/class/devfreq/fdab0000.npu/min_freq                    # 1000000000
cat /sys/devices/system/cpu/cpufreq/policy6/scaling_cur_freq    # 2256000
```

**The NPU clock still cannot be fully pinned.** The rknpu driver drops
`cur_freq` to 800 MHz under sustained thermal load, bypassing devfreq, and there
is no `npu` cooling device. Cost is ~0.5%. **Do not reject a run for it** — bucket
trials by the clock they finished at and compare arms *within a bucket*. Checking
`max_freq` alone is not a validity test.

### 2.2 `/tmp` is tmpfs — do not keep work there

`/tmp` is 7.8 GB of RAM. It is lost instantly on reboot/crash. Durable artifacts
go in `/home/orangepi/oNPU/` (analysis, patches, scripts) or the runs directory.
`/tmp/opencode` is fine for throwaway probe files only.

### 2.3 Stale locks

Old soak runs left `.lock` files in their `--out` directories (the script now
removes its lock on exit, but the historical ones remain). If a run aborts with
"soak run already active" and no benchmark is running, delete that run's `.lock`.
Never delete a lock while a benchmark is live.

---

## 3. The two trees — the most important operational fact

| tree | role | git? |
|---|---|---|
| `/home/orangepi/tinygrad` | the git repo, 295 py files | **yes**, HEAD `3a1b2e1c9` |
| `/home/orangepi/tg-decode-all` | **every measurement runs from here** | **NO `.git`** |

`TREE` in `run_soak_coldstart.py`, `run_decode_arms.py` and
`count_npu_submits.py` all point at `/home/orangepi/tg-decode-all`, and the
benchmark is launched with `PYTHONPATH=<that tree>`.

**The benchmark tree has no git. A destructive edit there is unrecoverable.**
Never `git checkout`/`stash`/`clean` in it, never bulk-overwrite it, and copy any
file out before experimenting on it.

Seven files diverge from the main tree by ~450 diff lines. The authoritative copy
of all seven is committed in this repo:

```
/home/orangepi/oNPU/patches/tg-decode-all-20261109/
    rockchip_cpu.py            # contains the RMSNorm "exact" fix — ONLY copy
    rockchip_int8.py
    rockchip_norm_quant.py
    rockchip.py
    rockchip_replay.py
    ops_rockchip.py
    support_rockchip_int8.py
    main-tree.diff             # unified diff for review / porting
    PROVENANCE.txt lives in the benchmark tree itself
```

These are **full-file snapshots**, byte-identical to the benchmark tree. Restore
with:

```
cd /home/orangepi/tg-decode-all
for f in rockchip_cpu.py rockchip_int8.py rockchip_norm_quant.py \
         rockchip.py rockchip_replay.py; do
  cp /home/orangepi/oNPU/patches/tg-decode-all-20261109/$f tinygrad/llm/kernels/$f
done
cp /home/orangepi/oNPU/patches/tg-decode-all-20261109/ops_rockchip.py      tinygrad/runtime/ops_rockchip.py
cp /home/orangepi/oNPU/patches/tg-decode-all-20261109/support_rockchip_int8.py tinygrad/runtime/support/rockchip_int8.py
```

Then verify integrity against the hashes in
`/home/orangepi/tg-decode-all/PROVENANCE.txt` (`sha256sum` every listed file).
`PROVENANCE.txt` was refreshed on 2026-11-09 because its old `rockchip_int8.py`
hash had gone stale after an edit — re-check it before trusting any result.

**SESSION-2 (2026-11-10) tree state.** The benchmark tree now carries the four new
levers and a refreshed `PROVENANCE.txt` (11 files listed, including the three newly
diverged ones: `rockchip_qkv.py`, `rockchip_gelu_ffn.py`, `model.py`). The benchmark
tree files are byte-identical to the verified stack tree `/home/orangepi/tg-exp-stream`
and to the snapshots in the session-2 backup. To restore the *pre*-session-2 state:

```
BK=/home/orangepi/oNPU/patches/tg-decode-all-20261110-session2
cd /home/orangepi/tg-decode-all
for f in tinygrad/llm/kernels/rockchip_int8.py tinygrad/llm/kernels/rockchip.py \
         tinygrad/llm/kernels/rockchip_replay.py tinygrad/llm/kernels/rockchip_qkv.py \
         tinygrad/llm/kernels/rockchip_gelu_ffn.py tinygrad/llm/model.py; do cp "$BK/$f" "$f"; done
cp $BK/PROVENANCE-before.txt PROVENANCE.txt
```

That backup also contains the session-1 versions of `rockchip_cpu.py`,
`rockchip_norm_quant.py`, `ops_rockchip.py`, `support_rockchip_int8.py` and
`extra/rockchip/benchmark_inference.py` (unchanged by session 2), plus the new unit
tests. The **main git tree `/home/orangepi/tinygrad` has NOT been updated** with the
session-2 changes — the durable copies are this benchmark tree, the session-2 backup
and the oNPU commit `c3ef916`. Porting to the main tree is the first follow-up for
the next session (the four levers are all flag-gated, so the port is mechanical but
must be re-validated with the CPU goldens).

**Caveat on `main-tree.diff`:** it is generated against the main tree's *working
copy*, which is dirty (~48 tracked files modified). It applies cleanly to that
working copy, but against clean `HEAD` two files fail
(`runtime/ops_rockchip.py`, `runtime/support/rockchip_int8.py`). Use the
snapshots to restore the benchmark tree; use the diff only as a review aid or to
re-derive the changes when porting to the main tree.

`test/` is identical between the two trees, so tests can run in either.

---

## 4. Measurement protocol

Two scripts. Screening is cheap, confirmation is expensive and authoritative.

### 4.1 Screen with `run_decode_arms.py` (interleaved A/B)

```bash
python3 /home/orangepi/oNPU/scripts/run_decode_arms.py \
  --arm base --arm <candidate> --rounds 3 --runs 2
```

* Arms are interleaved round-robin (A,B,A,B), so thermal drift hits both equally;
  each arm is cooled to `--target-c` (default 55 °C) before starting.
* Writes `analysis/arms/<timestamp>/summary.json` plus a per-arm
  `*.profile.jsonl` kernel breakdown (`ONPU_REPLAY_PROFILE`).
* Sign convention: read the delta from the **arm's** tok/s, not from the ratio
  direction. (An earlier session reported an arm as "improved" when it fell
  4.9111 → 4.9004 by reading the ratio backwards.)

**`base` now equals the shipped config** (`BASE_ENV` + `grouped_down` +
`rms_all` + `reuse_activation` + `narrow_cbuf`), and every feature arm is
"shipped MINUS one feature" (`no_narrow_cbuf`, `no_rms_all`, `no_reuse_act`,
`no_grouped_down`). This was fixed deliberately: a previous `base` omitted
`grouped_down`, which manufactured a phantom **"+0.52% rms_all win"** that had to
be retracted. If you add an arm, put it on top of `SHIPPED_EXTRA`, never on bare
`BASE_ENV`.

Note: `--max-temp-gap` is accepted by the arms runner but **not enforced**; check
`temp_start_c` in `summary.json` yourself.

### 4.2 Confirm with `run_soak_coldstart.py` (the only authoritative number)

```bash
python3 /home/orangepi/oNPU/scripts/run_soak_coldstart.py \
  --tokens 64 --target-c 55 --pairs 3 --runs 5 \
  --out /home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs/soak-v14-20261110
```

* **Always pass a fresh `--out`.** The default points at an existing cohort; the
  script now refuses to overwrite a `soak.json` without `--force`, but do not
  rely on that.
* It cools to `--target-c` before *every* measurement of both engines, runs oNPU
  and RKLLM back to back at the same start temperature, and writes `soak.json`
  with per-trial tok/s, temperatures, and `generated_ids`.
* It aborts if another benchmark is live (it scans `/proc/*/cmdline` for the
  executed module, not for substrings).
* Pairs whose arms started more than `--max-temp-gap` (default 2) °C apart are
  now marked `rejected: temp_gap` and excluded from the median.
* No profiling flag is set here — this is the unprofiled, wall-clock number.

**Resolution floor:** the paired-ratio sd is 0.0027–0.0056, i.e. **0.6–1.1 ms**
of wall. An effect below that is **UNRESOLVED, not null**. Stack small wins
before soaking; do not call a sub-floor result a failure.

### 4.3 Do not mix protocols

`soak-v7-256tok` used **256** generated tokens (the other rows used 64). It is
not comparable to the 64-token rows and is excluded from the scoreboard. If you
change `--tokens`, start a new comparison table.

---

## 5. Validity gates — run these before believing any number

```bash
# 1. Clocks are pinned (see 2.1). min_freq, not cur_freq.
cat /sys/class/devfreq/fdab0000.npu/min_freq
cat /sys/devices/system/cpu/cpufreq/policy6/scaling_cur_freq

# 2. Bit-exactness against the 64-token reference
python3 - <<'PY'
import json,glob,os
ref=[6181,290,267,1603,5611,2116,1580,906,3013,30994,918,2,353,30910,30943,30940,
     30940,30969,1930,906,3013,30994,1580,6974,422,906,3013,30994,906,3013,30994,293,
     16429,906,3013,30994,1580,401,3351,291,267,1725,7419,293,1725,2000,30930,353,1930,
     2684,3621,5982,428,12838,293,401,260,3191,2587,1663,30930,445,30910,30943]
p=max(glob.glob('/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs/soak-*/soak.json'),
      key=os.path.getmtime)
d=json.load(open(p))
for pair in d['pairs']:
    for t in pair['onpu']['raw']['trials']:
        if t.get('generated_ids'):
            assert t['generated_ids']==ref, (p,pair['pair'],'IDS DIFFER')
    f=(pair['onpu']['raw'].get('placement') or {}).get('fused_swiglu_ffn_blocks')
    assert f==28, (p,pair['pair'],'fused_swiglu_ffn_blocks',f)
print('OK', p)
PY

# 3. Submission count (no root needed; NPU interrupt counters)
python3 /home/orangepi/oNPU/scripts/count_npu_submits.py --engine onpu
python3 /home/orangepi/oNPU/scripts/count_npu_submits.py --engine rkllm
```

Reference submission counts: oNPU **541.9 tasks/token**, RKLLM **405.3** (both
measured with the interrupt counter). **RKLLM issues fewer tasks, not more.**
A change that lowers submits should show it here.

The soak script checks clocks itself, but it deliberately tolerates the 800 MHz
NPU drop. Do not treat a warmup's lower rate as a failure.

---

## 6. Measurement traps (each one cost real time)

| trap | what to do |
|---|---|
| **NPU drops to 800 MHz** under sustained load even when pinned | ~0.5% cost. Bucket trials by finishing clock and compare within a bucket. Never discard a run for it. |
| **The ioctl tracer's NPU durations are wrong** | Its decode windows sum to 15.3% of a wall that streams 5.98 GB in ~198 ms — physically impossible. `hw_elapse_time_ns` cannot time a GEMM (median 0.593 ms vs a 1.071 ms floor). Trust its *submit counts*, not its durations. |
| **A/B anchor drift** | `base` must equal the shipped config. This exact mistake produced a retracted "+0.52% win". |
| **Reading the sign off the ratio** | Read the arm's tok/s. |
| **Unpaired / uncooled numbers** | Sequential trials overstate throughput ~7.7%. Always cool to the same start temperature. |
| **Quoting the tail instead of the phase** | In win 9 the 2816 tail fell 1.69 ms but the whole NPU phase fell 1.22 ms; the 0.47 ms difference is noise in other kernels. Quote the phase when reasoning about wall time. |
| **`23.12 ms` baseline gap** | That is a *pre-soak* number. The earliest **soaked** reference (v3) is **11.74 ms**. Do not compare across protocols. |
| **`ONPU_REPLAY_PROFILE` timings are per-process** | It accumulates across trials; divide by the trial count before quoting ms/token. |

---

## 7. What is already closed — do not re-run these

Each was measured, not assumed. Details and artifacts in `progress.md` §5.

| route | verdict |
|---|---|
| `cores=1` | −44.8% (2.68 vs 4.85 tok/s). RKLLM's 3 single-core jobs are concurrent. |
| quantize batching (`batch_quant`) | bit-exact but −0.38%: 55.9 ms of new elementwise kernels vs ~35 ms saved. |
| 2-part wide-K `ffn_down` | faster but **corrupts at token 0** — a k-split changes *activation* scales. |
| `norm_quant` fusion | **not bit-exact**: diverges at token 39, 24/64 ids differ. |
| SDK A16/C4 decode recipe (`ONPU_INT8_SDK_DECODE`) | **register-identical to RKLLM's captured task (104/104) yet −0.11% and −0.14%**, reproduced twice. Exact. The command words are not the cause of the rate gap. |
| 5 gate+up `tile_columns` variants | 24576 is the measured optimum; 16384 and 13696 have no tail and are still slower. |
| heterogeneous-group kernel | targets the 28 `2816` tail submits. Earlier **0.36 ms** estimate assumed 12.8 µs/submit; the fitted cost is **34.8 µs**, so the true payoff is **~0.97 ms** — the only >1 ms lever left, but a real build (§8.2). |
| single-task wide-K `down` | impossible: needs k=13824 > the 11264 CBUF wall. |
| decode QKV/RoPE prepared path | bit-exact but +0.289 ms host; the prefill-only gate is deliberate (`model.py:324` hardcodes `prefill_attention`). |
| `2816` core rebalance | impossible: `n%32==0`, 2816/32 = 88 units ⇒ best max part is 960 regardless. |
| attention micro-opts | label 1.300 ms vs a 1.627 ms 4-core FLOP model — already **1.25× faster** than the model, so the modelled headroom never existed. |
| retiling `4608`/`4096` to wider parts | **impossible**: `_matmul_parts` caps `n <= 8192*cores`; a 4608-wide output across 3 cores is forced to 1536-wide parts. See §8. |

Also retracted and not to be re-asserted: the "+0.52% rms_all win" (bad anchor)
and "soak-v11 arm improved" (sign error).

---

## 8. Where the remaining time is (and what to do next)

### 8.1 The per-kernel rate is fully explained

Fitting all 14 measured kernel rows from the soak-v13 profile:

```
ms_per_submit = 0.034793 + 0.0312995 * MB_per_submit
```

A **34.8 µs fixed cost per submission** plus a **31.95 GB/s asymptotic stream**
(94.6% of the 33.79 GB/s LPDDR ceiling). **R² = 0.9998**, worst residual 7.3%,
across a 16× range of submit size. Summing it: 171 submits × 34.8 µs = 5.95 ms
fixed, plus 5991.6 MB / 31.95 GB/s = 187.53 ms, = **193.48 ms** against a measured
NPU phase of **194.02 ms**.

**Unit warning, learned the hard way:** a profile *submit* is one label
occurrence and carries **3 tasks** (513 tasks / 171 submits = 3.0, matching the
interrupt counter's 3.2 tasks/submit). Bytes per submit are the full `n×k` of one
layer's matrix — the 3 core-parts are *tasks inside* that submit. Do not
multiply by a part count again. (The runner's own submit counter reports
**165.7**; the profile counts **171** matmul submits. The two counters have always
differed by ~5–7; use one consistently, and use 171 for this fit.)

This **falsifies** the previously recorded "potential 1.15 / 1.21 ms" for
`4608_4096` and `4096_4096`: those assumed the narrow-part kernels could reach
the 8192-part rate (31.67 GB/s), but 31.67 is just the asymptote with a *smaller*
fixed-cost share. A 6.29 MB submit cannot get there. Retiling is also impossible
per §7. **Do not spend time retiling.**

### 8.2 The biggest lever: merge adjacent submits into ONE ioctl (PROVEN)

**Status 2026-11-10: mechanism proven on hardware, integration in progress.**
`scripts/probe_merged_submit.py` takes two independent *prepared* INT8 matmuls,
submits them as 2 ioctls vs 1 ioctl (6 tasks either way), interleaved paired
rounds, and compares outputs byte-for-byte:

| pair (MB) | 2 submits | 1 submit | saving | outputs |
|---|---:|---:|---:|---|
| 22.5 | 0.8798 ms | 0.8579 ms | **−22.9 µs** | identical |
| 67.1 | 2.1476 | 2.1214 | **−25.2 µs** | identical |
| 201.3 | 6.3297 | 6.2936 | **−36.2 µs** | identical |

So the 34.8 µs is paid **per ioctl**, not per task. Mechanism that works (do not
invent another): patch the earlier plan's per-core terminating tail into a PC jump
to the later plan's body for the same core; submit ONE ioctl with the descriptors
ordered core-major `[A0,B0,A1,B1,A2,B2]` and
`subcore_task=((0,0),(0,0),(0,2),(2,2),(4,2))`. Kernel bodies and arithmetic are
unchanged, so output is bit-identical (verified).

The decode graph's NPU ops are exactly **113 adjacent submit groups vs 171
submits**: 28× `[24576_4096, 2816_4096]`, 28× `[grouped down, 4096_1536]`, 1×
`[15872, 24576, 24576]` head triple (verified from the profile label stream; they
are adjacent with no CPU call between). Merging them is expected to save
**≈1.9–2.0 ms/token** and needs NO new grouping kernel and NO padding — it is a
dispatch change in `rockchip_replay.py` behind `ONPU_MERGE_SUBMITS` (default off).

This supersedes the "heterogeneous-group kernel" plan below (which was costed at
0.97 ms and would have required a new kernel); the pair merge is strictly better
and already measured. The old closed routes still hold:

| route | outcome |
|---|---|
| group `2816` with `24576` via a **grouped kernel** | needs padding/heterogeneous geometry ⇒ +80.5 ms or a new kernel |
| `tile_columns=27392` (one tile) | slower (4.7388 vs 4.8554) |
| `tile_columns=13696` (2 tiles) | exceeds the grouped kernel's `n≤4096` cap |
| `tile_columns=4096` (7 tiles) | slower (4.8300 vs 4.9111) |
| group 4 `down` parts incl. the 1536 tail | pad 1536→4096 ⇒ +9.5 ms dead traffic |

After the merge the submit count is 4/layer (qkv, attn_out, FFN, down) + 1
lm_head. That is the floor for this graph: the CPU dequantize/attention/SwiGLU
steps sit between those submits and cannot be moved.

### 8.3 What NOT to try again

* **Merging the n-parts of qkv / o_proj.** They are already tasks inside one
  submit; there is nothing to merge. (This was briefly proposed in this handoff
  and is wrong — corrected here.)
* **Overlapping host work behind the NPU.** Attempted; failed. oNPU already runs
  1.25 cores/wall-second against RKLLM's 0.20, i.e. it overlaps *more* than RKLLM.
* **Raising the stream asymptote via command words.** The SDK A16/C4 recipe is
  register-identical to RKLLM's capture (104/104) and measured −0.11% / −0.14%,
  reproduced twice. CBUF is already `0xb1` for every width ≥1024.

### 8.4 Host trimming is the second lever, and it is a LAUNCH problem

Host+copy is **6.91 ms/token** after correcting the 1.3387× profile
normalisation (see progress.md §0.1). The launch census is the point: **1351 host
ops/token at ~5.1 µs each**, so the lever is fewer/fused launches and worker-pool
parallelism, not arithmetic. The fusible chains, with corrected costs:

* FFN segment: dequantize×2 + E_3424_4×2 + `gated_activation_vector` +
  E_4096_3×2 + E_352_4×2 + quantize×2 ≈ 11 launches/layer. The gated activation
  is 1.106 ms of single-threaded compute (~26 cycles/float4) and should run on the
  parked 4-worker decode pool, as attention already does.
* Down segment: E_4096_3 + dequantize + `grouped_dequantize` + E_1024_4 +
  rmsnorm + E×2 + quantize ≈ 8 launches/layer.
* Rotary/layout cluster: E_32_32_2_2 (0.500 ms = q-rotary+cat) +
  E_2_32_2_2_2 (k-rotary) + part of E_1024_4 (0.371) + layout copies (0.838).

Individually these were below the soak floor; stacked with the submit merge they
are the ~1.5–2 ms that must accompany it. `rms_all` and `reuse_activation` remain
kept because they are bit-exact and cut thermal load, **not** because they were
shown to win. Only `grouped_down` (+0.41%) and `narrow_cbuf` (+1.02%) are
soak-confirmed.

---

## 9. Configuration reference

Shipped config (`SHIPPED_EXTRA` in `run_decode_arms.py`, exactly what soak-v13 ran):

```
ONPU_WIDE_RAW_SWIGLU=1 ONPU_VECTOR_SIGMOID=1
ONPU_EXP2_FAST_PATH=1 ONPU_CPU_DECODE_POOL=1 ONPU_HOST_POOL_WFE=1
ONPU_GROUPED_DECODE_DOWN=1 ONPU_CPU_RMS_ALL_ROWS=1
ONPU_INT8_REUSE_ACTIVATION=1 ONPU_INT8_DECODE_NARROW_CBUF=1
ONPU_NPU_DOMAINS=3 ONPU_NPU_DOMAIN_BYTES=3221225472
DEV=CPU HALF=1 JIT=1
```

`ONPU_CPU_GROUP_MAX` is **not set by either script** — it defaults to `16` in
`rockchip_cpu.py:296`, which is the "group=16 fused GQA" win. Setting it
explicitly to 16 changes nothing; setting it to 1 disables that win.

`ONPU_HOST_POOL_WFE` is **mandatory** whenever `ONPU_CPU_DECODE_POOL=1`: without
it idle pool workers spin and steal the memory bandwidth the bandwidth-bound
kernels need (decode 4.7317 → 4.2759 without WFE).

Reference ids (64 tokens, identical across every soak pair and all nine wins):

```
6181 290 267 1603 5611 2116 1580 906 3013 30994 918 2 353 30910 30943 30940
30940 30969 1930 906 3013 30994 1580 6974 422 906 3013 30994 906 3013 30994 293
16429 906 3013 30994 1580 401 3351 291 267 1725 7419 293 1725 2000 30930 353 1930
2684 3621 5982 428 12838 293 401 260 3191 2587 1663 30930 445 30910 30943
```

Key paths:

```
/home/orangepi/oNPU/progress.md                      scoreboard
/home/orangepi/oNPU/CHATGLM_DECODE_ANALYSIS.md       full reasoning
/home/orangepi/oNPU/patches/tg-decode-all-20261109/  authoritative source copy
/home/orangepi/tg-decode-all/                        benchmark tree (NO git)
/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs/  soak artifacts
/home/orangepi/tg-decode-all/tinygrad/llm/kernels/rockchip_int8.py
/home/orangepi/tg-decode-all/tinygrad/runtime/ops_rockchip.py   _matmul_parts at :97
/home/orangepi/tg-decode-all/tinygrad/llm/kernels/rockchip_grouped_int8.py  :133 shape gate
```

---

## 10. Tests

CPU goldens, no hardware needed. Run from the main tree; `test/` is identical in
both trees:

```bash
cd /home/orangepi/tinygrad
DEV=CPU ROCKCHIP_TEST=0 /home/orangepi/tinygrad/.venv/bin/python -m pytest \
  test/runtime/test_rockchip_int8.py \
  test/runtime/test_rockchip_replay_guards.py \
  test/runtime/test_rockchip_padding.py \
  test/runtime/test_attention.py \
  -x -q -n12
```

**Use the venv interpreter.** The system `python`/`python3` is 3.10 and fails at
import (`cannot import name 'Self' from 'typing'`); tinygrad needs 3.12. The
benchmark scripts invoke the venv themselves, which is why they work from any
shell.

Last known state (verified 2026-11-09): **70 passed, 7 skipped, 8 subtests
passed in 17.54s**. Before committing, also run
`/home/orangepi/tinygrad/.venv/bin/python -m mypy tinygrad/` and
`/home/orangepi/tinygrad/.venv/bin/python -m ruff check .`.

The benchmark tree is the one under test; do not run these while a benchmark is
active (single-owner rule).

---

## 11. First 15 minutes for the next agent

1. Ask the user to run `sudo /home/orangepi/oNPU/scripts/prepare_clocks_rk3588.sh`.
2. Verify the two clock files (§2.1).
3. `sha256sum` the seven benchmark-tree files against `PROVENANCE.txt`; if they
   differ, decide whether that is legitimate work or drift before proceeding.
4. Re-run the validity gates on `soak-v13-20261109/soak.json` (§5) to confirm the
   reference is intact.
5. Confirm the hypothesis in §8.1 still holds by re-fitting the current profile
   before building anything.
6. Decide on the only >1 ms lever (§8.2): a heterogeneous-group kernel that
   removes the 28 `2816` tail submits. It is a real build, not a flag — scope it
   against the fitted 34.8 µs/submit (≈0.97 ms for those 28) before starting.
   Do **not** start with retiling or n-part merging; both are closed.

If you make a change that wins, add it to `SHIPPED_EXTRA`, update `progress.md`
in the same turn, and fix any superseded number in place rather than appending a
correction.
