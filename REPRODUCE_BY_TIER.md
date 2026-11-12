# Reproducing the oNPU win — by tier, from cheapest to most demanding

**Yes, this is doable as a `make test`-style check.** The key insight is that not every claim needs
the board: most of the published numbers are **re-derivable from committed artifacts**, and the engine
has **CPU-runnable tests**. Only the live timing needs NPU hardware.

Run all of it with:

```bash
python3 ~/oNPU/make_check.py            # tier 0 + tier 1  (~1 min, no hardware)
python3 ~/oNPU/make_check.py --tier0    # tier 0 only      (~2 s, no deps)
python3 ~/oNPU/make_check.py --tier2 --model chatglm3   # + live NPU benchmark
```

Verified output on this box (2026-11-13):

```
== Tier 0: re-derive the published ratios from committed artifacts
  PASS  ChatGLM3 prefill ratio (rival/oNPU): 1.2034 (want 1.2040 +-3%)
  PASS  ChatGLM3 decode ratio (oNPU/rival): 1.0115 (want 1.0115 +-1%)
  PASS  MiniCPM3 prefill ratio (rival/oNPU): 1.0695 (want 1.0701 +-1%)
  PASS  MiniCPM3 decode ratio (oNPU/rival): 1.0396 (want 1.0400 +-1%)
  PASS  fp16 build emits 4 distinct ids/64: 4
  PASS  every trial started AND ended at NPU 1 GHz
  PASS  soak5-prefill-paired-20261111-164702 oNPU prefill 1477.5 ms (want 1477.5 +-5)
  PASS  soak6-prefill-paired-20261112-000751 oNPU prefill 1466.1 ms (want 1466.1 +-5)
  PASS  int8 weight pack carries a per-row scale (8+32/k bits/w)

== Tier 1: engine self-test (~/tg-decode-all, CPU, no NPU)
  PASS  test/models/test_cpu_mla_projections.py: 11 passed in 17.73s
  PASS  test/models/test_rockchip_erf_gelu_ffn.py: 21 passed in 2.01s
  PASS  test/models/test_gemma_static_projections.py: 6 passed in 35.67s

RESULT: PASS
```

---

## The four tiers, and what each one can and cannot prove

| tier | what it runs | needs | proves | time |
|---|---|---|---|---|
| **0** | recomputes every ratio from the committed cohort JSONs in `make_check.py` | nothing — no board, no models | that the *published numbers follow from the committed artifacts*, and that nobody edited a doc without the data | 2 s |
| **1** | tinygrad's own CPU tests for the rockchip kernels | `~/tg-decode-all` + a venv | that the **engine is not broken** — the kernels still compute what they claim | 1 min |
| **2** | a live paired cohort (`scripts/run_soak_coldstart.py`) | NPU board + pinned clocks + checkpoints | that **oNPU is still fast today**, on your silicon, in your thermal state | 10–40 min |
| **3** | the full 21-model scoreboard sweep | board + all 20 GGUFs | the complete claim | ~6 h single-owner |

Tier 0 is the piece that makes "reproduce our winning result" cheap: **a third party can verify our
arithmetic in two seconds with no hardware at all**, then decide whether to spend a window on tier 2.

---

## Tier 2 — what the live run requires, exactly

```bash
# 1. clocks (root, manual). Verify min_freq, not just max.
sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh
cat /sys/class/devfreq/fdab0000.npu/min_freq                  # 1000000000
cat /sys/devices/system/cpu/cpufreq/policy6/scaling_min_freq  # must equal scaling_max_freq
cat /sys/class/devfreq/dmc/min_freq                            # 2112000000

# 2. models (hash-verified, ~40 GB)
cd ~/oNPU && python3 checkpoints/fetch.py

# 3. one paired cohort (oNPU vs local RKLLM, same window, gates enforced)
python3 scripts/run_soak_coldstart.py --recipe chatglm3 --pairs 3 --trials 5 --tokens 64
```

`make_check.py --tier2` refuses to start if the clocks are not pinned, and prints the exact
remediation. That is deliberate: an unpinned run measured 4.39 tok/s where the pinned control read
4.5257 — a 3 % artifact that would look like a regression.

---

## Two things a third party cannot reproduce, and why

| claim | why not | what we committed instead |
|---|---|---|
| the **local** RKLLM rival numbers for ChatGLM3 / MiniCPM3 | the `.rkllm` files are third-party downloads (6.5 GB and 4.5 GB), not redistributable here | `checkpoints/manifests/rkllm-*.json` records source repo, file, bytes and sha256 |
| LFM's rival **decode** figure vs the published one | our faithful opt0 conversion measures **54.58** where the published row says **62.16** (−12.2 %); the published export's calibration is not on disk | both numbers are recorded and labelled; the discrepancy is documented, not papered over |

Everything else — the oNPU side of every number, all 21 published comparisons, and all four backend
comparisons — is reproducible from public sources plus our manifests.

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
