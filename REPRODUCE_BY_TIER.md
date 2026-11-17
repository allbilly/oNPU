# Reproducing the oNPU win — by tier, from cheapest to most demanding

**The named result checks run without hardware.** Tier 0 re-derives selected current ratios from
bundled receipts; it does not refresh the 16 stale scoreboard rows or qualify output quality. Tier 1
runs selected CPU tests. Only a live timing run needs NPU hardware.

Run all of it with:

```bash
python3 ~/oNPU/make_check.py            # tier 0 + tier 1  (~1 min, no hardware)
python3 ~/oNPU/make_check.py --tier0    # tier 0 only      (~2 s, no deps)
python3 ~/oNPU/make_check.py --tier2 --model chatglm3   # + live NPU benchmark
```

Observed output on this box (2026-11-13; `make check`, no hardware benchmark):

```
== Tier 0: re-derive selected ratios from bundled artifacts and check the scorecard
  PASS  ChatGLM3 prefill ratio (local rival/oNPU): 1.2034
  PASS  ChatGLM3 decode ratio (oNPU/local rival): 1.0115
  PASS  ChatGLM3-6B SCOREBOARD local prefill ratio matches receipt: 1.2034
  PASS  ChatGLM3-6B SCOREBOARD local decode ratio matches receipt: 1.0115
  PASS  MiniCPM3 prefill ratio (pooled rival trials/oNPU): 1.0701
  PASS  MiniCPM3 decode ratio (oNPU/pooled rival trials): 1.0400
  PASS  MiniCPM3-4B SCOREBOARD local prefill ratio matches receipt: 1.0701
  PASS  MiniCPM3-4B SCOREBOARD local decode ratio matches receipt: 1.0400
  PASS  fp16 build emits 4 distinct ids/64 in all 8 trials: [4, 4, 4, 4, 4, 4, 4, 4]
  PASS  every trial started AND ended at NPU 1 GHz
  PASS  soak5-prefill-paired-20261111-164702 oNPU prefill 1477.5 ms (want 1477.5 +-5)
  PASS  soak6-prefill-paired-20261112-000751 oNPU prefill 1466.1 ms (want 1466.1 +-5)
  PASS  int8 quantization computes per-row scale (8+32/k bits/w)

(tier 2 skipped — pass --tier2 to run a live NPU benchmark)
RESULT: PASS
```

---

## The four tiers, and what each one can and cannot prove

| tier | what it runs | needs | proves | time |
|---|---|---|---|---|
| **0** | recomputes selected current ratios and checks required bundled artifacts in `make_check.py`; missing inputs fail | Python 3; no board or models | that the checked arithmetic follows from the bundled artifacts; not a 21-model retime or quality check | 2 s |
| **1** | tinygrad's own CPU tests for the rockchip kernels; missing tree, interpreter, or tests fail | `~/tg-decode-all` + a venv | that the tested engine snapshot passes the selected CPU kernel tests | 1 min |
| **2** | a live paired cohort (`scripts/run_soak_coldstart.py`) | NPU board + pinned clocks + checkpoints | that **oNPU is still fast today**, on your silicon, in your thermal state | 10–40 min |
| **3** | exact-protocol 21-model timing sweep | board + all GGUFs | current timing coverage only; it does not establish output quality | ~6 h single-owner |

Tier 0 lets a reviewer verify the named bundled arithmetic in about two seconds, then decide whether
to spend a hardware window. It does not validate stale rows or independent model quality.

---

## Tier 2 — what the live run requires, exactly

```bash
# 1. clocks (root, manual). The checker also verifies all three CPU policies and cpuidle state1.
sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh
cat /sys/class/devfreq/fdab0000.npu/min_freq /sys/class/devfreq/fdab0000.npu/max_freq  # both 1000000000
cat /sys/class/devfreq/dmc/min_freq /sys/class/devfreq/dmc/max_freq                    # both 2112000000
cat /sys/class/devfreq/fb000000.gpu/min_freq /sys/class/devfreq/fb000000.gpu/max_freq # both 1000000000
for p in policy0 policy4 policy6; do
  cat /sys/devices/system/cpu/cpufreq/$p/scaling_governor                              # performance
  test "$(cat /sys/devices/system/cpu/cpufreq/$p/scaling_cur_freq)" = \
       "$(cat /sys/devices/system/cpu/cpufreq/$p/scaling_max_freq)"
done
for c in /sys/devices/system/cpu/cpu[0-7]/cpuidle/state1/disable; do cat "$c"; done  # all 1

# 2. models (hash-verified, ~40 GB)
cd ~/oNPU && python3 checkpoints/fetch.py

# 3. one paired cohort (oNPU vs local RKLLM, same window, gates enforced)
python3 scripts/run_soak_coldstart.py --recipe chatglm3 --pairs 3 --trials 5 --tokens 64
```

`make_check.py --tier2` refuses to start if the clocks are not pinned, and prints the exact
remediation. That is deliberate: an unpinned run measured 4.39 tok/s where the pinned control read
4.5257 — a 3 % artifact that would look like a regression.

---

## Inputs a third party cannot reproduce locally, and what Tier 0 does cover

| claim | why not | what we committed instead |
|---|---|---|
| live local RKLLM reruns for ChatGLM3 / MiniCPM3 | the `.rkllm` files are third-party downloads (6.5 GB and 4.5 GB), not redistributable here | `checkpoints/manifests/rkllm-*.json` records source repo, file, bytes and sha256; bundled receipts let Tier 0 verify selected arithmetic, not rerun RKLLM |
| LFM's rival **decode** figure vs the published one | our faithful opt0 conversion measures **54.58** where the published row says **62.16** (−12.2 %); the published export's calibration is not on disk | both numbers are recorded and labelled; the discrepancy is documented, not papered over |

The Tier 0 script checks only the named ChatGLM3 and MiniCPM3 ratios, the two exact-FP32 prefill
receipts, and the INT8 row-scale source condition. It does not rederive every scoreboard row, LFM's
ratio, CPU/Mali comparisons, or model quality. Seventeen official scoreboard rows remain stale.

---

## Why tier 1 defaults to `~/tg-decode-all` and not `~/tinygrad`

`~/tinygrad` (branch `oNPU`) is **not** the tree that runs the benchmarks, and it is internally
inconsistent at HEAD:

```
HEAD extra/rockchip/benchmark_inference.py  passes decode_tile_columns= : 1 occurrence
HEAD tinygrad/llm/kernels/rockchip.py configure() accepts it           : 0 occurrences
```

⇒ `test_cpu_projection_option_activates_without_opening_npu` fails there with
`TypeError: configure() got an unexpected keyword argument 'decode_tile_columns'`. It is a
**pre-existing mismatch**, not caused by this session. `~/tg-decode-all` has both sides
(10 occurrences) and the same test **passes 11/11**. Use `--tree` to point at whichever tree you
want to verify.

---

## Suggested CI shape

```makefile
check:          # no hardware, safe on any machine
	python3 make_check.py --tier0

test:           # CPU-only engine self-test
	python3 make_check.py

bench:          # needs a pinned board
	sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh && python3 make_check.py --tier2
```

`make check` is the one to put in front of a reviewer: it fails loudly if any published ratio stops
following from its artifact.
