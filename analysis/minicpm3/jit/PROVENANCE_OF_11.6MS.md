# Provenance of "174.22 ms labels vs 185.86 ms harness = 11.6 ms outside the labels"

**Verdict: the 11.6 ms is very likely a cross-run accounting artifact, not a per-token host
bucket. Do not spend a dedicated hardware slot chasing an 11.6 ms external overhead.**
Same-run evidence puts the true external (wall - labels, unprofiled) at **~1-2.5 ms/token**;
the rest of the apparent gap is (a) per-call profiling clock overhead and (b) comparing a
cooler profiled run's labels against a hotter cohort's wall. The probe run (PROBE_COMMAND.md)
measures the current stack in one run and settles the remaining uncertainty; the levers worth
hardware time on MiniCPM3 are the NPU/thermal ones the Lead is already testing.

## Where each number comes from (both artifacts exist, both from Nov 6)

1. **174.22 ms/token** = `21429.039 ms / 123 decode replays` from
   `/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs/prof-minicpm-prefill/minicpm3-backend.json`,
   `native_execution.decode.profile` (41 labels, `runs=123`, 476010 calls = **3870 calls/token**).
   That run had `ONPU_REPLAY_PROFILE=1` (per-call `clock_gettime` inside the replay C), so its
   **wall already includes the profiling overhead**.
   Its `profile.jsonl` gives per-replay label sums: 183.3, 177.1, 171.0, 170.2, 169.8 ... settled
   to ~169.5 early, then rose to 175.7-179.8 by the last rows (thermal drift). Mean 174.24.
   Its measured trial: `decode_tps 5.5398` = **180.51 ms/token**.

2. **185.86 ms/token** = `1000/5.38074` from
   `runs/clean-minicpm-onpu-20261106/minicpm3-backend.json` (median decode tps of 3 measured
   trials 4.4466 / 5.4302 / 5.3807). That cohort finished trials at **74-75 degC** with NPU
   dropping to 800 MHz on the last trial; the profiled run above is a *separate process* run
   25 min later. The two numbers are not from the same run, temperature or clock bucket.

## Apples-to-apples, same run

* profiled run: wall 180.51 ms/token; labels 174.24 ms/token -> **6.27 ms/token** is
  `profiling overhead + true external`.
* profiling overhead scales with the number of profiled calls: ChatGLM's 1423 calls/token cost
  an extra ~1.5-2.0 ms/token (AGENTS.md measurement) = **1.05-1.4 us/call**. MiniCPM3 has
  **3870 calls/token** -> **4.1-5.4 ms/token** of pure profiling clock/C overhead.
* => true external on that run is **~0.9-2.2 ms/token**.

* older (Nov 1) full-profile run of a RAW recipe: `native_execution.decode.profile` labels
  217.48 ms/token (63 replays), measured trial wall 223.32 ms/token (4.477 tok/s, clocks partly
  unpinned) -> 5.84 ms; 4056 calls/token -> ~4.3-5.7 ms profiling -> true external ~0.1-1.5 ms.

So two independent same-run decompositions both say the actionable host overhead is **~1-2 ms**,
not 11.6. The current stack (r1-base, 2026-11-10 05:18) measured 5.636 / 5.264 tok/s in its two
measured trials = 177.4 / 190.0 ms/token — an 8% trial-to-trial spread that is larger than the
whole claimed external bucket; thermal/clock state dominates these comparisons.

## What this means for MiniCPM3 decode (5.45 vs RKLLM 5.785 tok/s)

* The "math at parity" statement is about labels (~170-174 ms/token) and it holds at cool
  conditions; RKLLM's whole token is 172.8-174.7 ms. The oNPU gap appears **when the trials are
  hot or the NPU is at 800 MHz**, and it varies 4.92 -> 5.64 tok/s across trials in the same arm.
* There is no hidden multi-ms host pocket to win by itself; the host levers are worth
  ~1-2 ms total (fast-valid ~? measured by the probe; ONPU_DECODE_HOST_FAST ~0.13 ms), and the
  rest of the gap is kernel-side or clock/thermal.
* Cheapest real levers, in order: (1) block-order/merge/valid env flags on MiniCPM3 (Lead is
  A/B-ing: r1-merge measured 27594->19656 submits and a noisy +1.25% median), (2) keep trials in
  one clock bucket (55 degC cold start, bucket by finishing NPU clock), (3) the 1-2 ms host
  levers for margin.
* The probe (PROBE_COMMAND.md) is still worth its ~2 min: its `label_census` reports
  `labels_sum` vs `replay_c` in ONE profiled call, and the unprofiled trials give the true
  external directly; together they replace this estimate with a measurement and its
  `analyze_probe.py` prints the implied fix values.

## Addendum 2026-11-10 05:41 (Lead accepted this analysis; HW window closed)

The Lead closed task-14 on this basis (no dedicated probe slot spent). Screening numbers from
the same window, recorded here for context:

| arm | submits/token | measured decode trials (tok/s) | median |
|---|---:|---|---:|
| r1-base (current stack, no new levers) | 27594 (=438.0) | 5.636 / 5.2642 | 5.4501 |
| r1-block (`ONPU_BLOCK_DOMAIN_ORDER=1`) | 438.0 | 5.4348 / 5.3664 | 5.4006 |
| r1-fast (`ONPU_REPLAY_FAST_VALID=1`) | 438.0 | 5.6814 / 5.3752 | 5.5283 |
| r1-merge (`ONPU_MERGE_SUBMITS=2`) | 19656 (=312.0) | 5.7466 / 5.2901 | 5.5183 |
| r1-stack (merge+fast+block) | 312.0 | 5.7121 / 5.4249 | 5.5685 |

Comparable-trial deltas reported by the Lead: merge 177.43 -> 174.02 ms (+2.0%, ids exact),
fast-valid +0.8%; the current base tree alone is 177.4 ms vs the recorded 185.9 (+4.7% from the
accumulated stack); best measured 5.7466 vs RKLLM 5.785 = 0.66% behind. Trial-to-trial spread
within an arm is 5-8%, so these need the clean 55 degC paired A/B. Remaining emphasis:
host-fuse's MiniCPM3 flags (~0.8-1.2 ms) + that paired soak; ONPU_DECODE_HOST_FAST (~0.13 ms)
is available as a fourth additive element if wanted.

Probe status: `probe_external_breakdown.py --recipe {minicpm3,chatglm3} --selftest` verified
after the final edits (NativeReplay rebuild counter, fallback-token walls, label census);
`analyze_probe.py` runs clean on the sample JSON. It remains a documented ~2 min option.
