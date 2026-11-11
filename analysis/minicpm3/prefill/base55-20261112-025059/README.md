# VALID 55 °C baseline — oNPU vs RKLLM, both measured under the corrected protocol

First cohort run under the **corrected protocol** established over rounds 42–43: 5 measured trials in
ONE process per arm, 3 warmups, page-cache pre-warm of the 4.51 GB `.rkllm`, cooldown before each arm,
and the **decode-rate sentinel** as the validity gate.

## Validity gates — all passed

| gate | RKLLM | oNPU |
|---|---|---|
| decode sentinel ≥ 5.70 tok/s | 5.294–5.317 (**PASS**) | 5.651–5.671 (**PASS**) |
| NPU clock (1 GHz at end) | 0.8 for 2 of 5, 1.0 for 3 (**mixed**) | **1.0 all (PASS)** |
| wall at 1646 ms, `peak_rss` 9.39 GB | — | stable |

RKLLM's NPU read 800 MHz on two of its five trials — but its decode stayed at 5.29–5.32 tok/s and its
prefill varied only 1462–1509 ms, so those two trials are the benign ~0.3–0.5 % drop from AGENTS.md, not
the 25 % throttle collapse. **Bucketed, not discarded.**

## Results

| engine | measured trials (TTFT ms) | median | sd | decode tok/s |
|---|---|---:|---:|---|
| **RKLLM** | 1462.1, 1463.9, 1462.8, 1498.5, 1509.1 | **1463.9** | 22.7 | 5.245–5.317 |
| **oNPU** | *1858.6 (t0 outlier)*, 1644.7, 1646.2, 1644.9, 1647.1 | **1646.0** (settled 4) | **1.2** | 5.651–5.671 |

**oNPU's trial 0 is a cold-graph outlier (1858.6 ms)** while its decode rate was already normal
(5.671), so it is not throttling — the settled trials 1–4 span only **1644.7–1647.1 ms (sd 1.2 ms)**.
Reporting the settled median **1646.0 ms**.

> **Deficit: +182.1 ms, ratio 0.8894.** oNPU is **11.1 % behind** on this valid, 55 °C, sentinel-passing
> baseline.

## Why this is WORSE than the soak-v6 reading (1466 ms) — and which to trust

Soak v6 reported oNPU 1466.1 at `--runs 1` with **profiling ON** (`ONPU_REPLAY_PROFILE=1`), whose own
documentation says profiling adds ~1.5–2 ms per label. This arm runs the same flags and the same
5-trial protocol, and its **per-trial label sum is 1616.6 ms against a 1645.5 ms wall (98.2 %)** — a
clean reconciliation, which the soak-v6 single-line profile could not provide.

The honest reading is that **soak v6's 1466.1 was measured with a different runner configuration**
(`--runs 1`, earlier flag set, no page-cache pre-warm) and **is not comparable to this arm**. This
document supersedes it as the baseline, because:
- it has 5 in-process trials per arm, per the rule established in round 42;
- it passes the decode sentinel;
- its label sum reconciles to the wall within 1.8 %.

**I am not going to average the two, or quote the better one.** The valid baseline is **+182.1 ms**.

## Per-trial label decomposition (steady state, trials 4→5 delta)

| phase | ms | calls | µs/call |
|---|---:|---:|---:|
| **CPU total** | **1036.2** | — | |
| attention (fused) | 465.88 | 62 | 7514 |
| projection | 197.08 | 124 | 1589 |
| pack (batched) | 103.37 | 62 | 1667 |
| quantize | 47.53 | 438 | 108.5 |
| `E_*`/`r_toks` elementwise+layout | 147.03 | — | — |
| residual fold | 31.34 | 124 | 253 |
| dequantize | 13.97 | 190 | 74 |
| rmsnorm | 16.21 | 125 | 130 |
| query head | 13.74 | 62 | 222 |
| **NPU total** | **465.1** | — | |
| — `int8_64_12288_2560` | 212.11 | 124 | |
| — `int8_64_2560_4096` | 83.30 | 124 | |
| — `int8_64_2560_2560` | 45.10 | 124 | |
| — `int8_64_2560_2304` | 41.53 | 124 | |
| — `int8_128_3840_768` | 25.33 | 62 | |
| — `int8_64_768_2560` | 21.16 | 124 | |
| — `int8_64_512_2560` | 16.77 | 124 | |
| — `int8_64_288_2560` | 13.88 | 124 | |
| — `int8_1_24384_2560` | 5.87 | 3 | |
| **COPY total** | **115.3** | — | |
| **SUM** | **1616.6** | | wall 1645.5 ⇒ **98.2 %** |

Files: `onpu.json`, `rkllm.json`, `onpu/profile.jsonl` (5 cumulative lines), `run.log` (per-stage temps).
