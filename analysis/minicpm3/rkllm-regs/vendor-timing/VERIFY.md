# Independent audit: vendor (RKLLM) prefill ioctl and device-busy measurements

Source: `vendor_submits_{1,2,3}.jsonl` (LD_PRELOAD ioctl shim around the stock RKLLM
runner; one record per `DRM_IOCTL_RKNPU_SUBMIT`: seq, rc, dom, core_mask,
task_number, hw_ns = driver `hw_elapse_time`, t0_ns/t1_ns around the ioctl; summary
line at the end). Reference-only measurement; oNPU code never calls librknnrt.
Audit performed offline, CPU-only (2026-11-10 15:3x). Script: ad-hoc python reading
the three JSONLs; the numbers below are recomputed, not copied.

## 1. What `hw_elapse_time` measures (driver source, rknpu_job.c)

* `job->hw_commit_time = ktime_get()` is taken when the job is dequeued and committed to
  a subcore (`rknpu_job_subcore_commit`, line ~452).
* `job->hw_elapse_time = ktime_sub(now, job->hw_commit_time)` at job completion
  (`rknpu_job_done`, line ~481).
* So `hw_ns` = **hardware commit -> completion IRQ**, i.e. it excludes driver queue
  wait/host setup *before* the commit and includes completion-IRQ latency. The RK3588
  config has `max_submit_number = (1<<16)-1` (`rknpu_drv.c`), so a submit is never
  split into multiple hardware sub-submits at this task_number range; `hw_ns` covers
  the whole submit.

## 2. Per-trial totals (recomputed from event rows)

| trial | runner prefill wall | JSONL span (first t0 -> last t1) | outside-submit interval | submits | dom0 | dom1 | per-core hw busy, dom0+dom1 (core1/core2/core4) | util | wall-minus-busy residual |
|---|---:|---:|---:|---:|---:|---:|---|---:|---:|
| 1 | 1468.0 ms | 1436.21 ms | 31.8 ms | 12,890 | 2,967 | 9,923 | 769.32 / 790.67 / 782.43 ms | 53.6-55.1% | 687.2 ms |
| 2 | 1446.1 ms | 1427.59 ms | 18.5 ms | 12,890 | 2,967 | 9,923 | 766.81 / 789.88 / 777.50 ms | 53.7-55.3% | 668.0 ms |
| 3 | 1495.5 ms | 1483.39 ms | 12.1 ms | 12,890 | 2,967 | 9,923 | 762.70 / 783.98 / 774.05 ms | 51.4-52.8% | 721.9 ms |

`wall-minus-busy residual` = runner wall minus mean per-core `hw_ns` busy. It is an unallocated
residual, **not measured host CPU time**. Subtracting busy from JSONL span gives 655.4 / 649.5 /
709.8 ms; these are also residuals, not a host-phase total. The outside-submit interval is the
runner wall minus the JSONL span; its work is not classified here.

Each JSONL has **12,890 submit event rows**. Trial 2's final summary instead reports `submits: 12888`
and domain counts 2,967 + 9,922 = 12,889. Trial 2 has four duplicate `seq` values and trial 3 has
two; trial 1 has none. The derivations below use event rows ordered by `t0_ns`, not summary counters
or `seq`.

The reported inter-submit statistic is the **mean per-core gap sum**: for each trial, sort rows
separately by `core_mask` 1/2/4, sum `t0(next) − t1(previous)` within each stream, then average the
three stream sums. It is not the sum across all three concurrent streams:

| trial | mask 1 gap sum | mask 2 gap sum | mask 4 gap sum | mean per-core gap sum |
|---|---:|---:|---:|---:|
| 1 | 643.230 ms | 625.143 ms | 634.703 ms | **634.359 ms** |
| 2 | 639.194 ms | 618.854 ms | 631.958 ms | **630.002 ms** |
| 3 | 676.196 ms | 663.485 ms | 682.239 ms | **673.973 ms** |

Summing the three streams instead gives **1903.077 / 1890.006 / 2021.920 ms**; those aggregates
are not wall-time phase totals.

Per-(domain, core_mask) sums, trial 1 (matches the Lead's 680.2/702.8/690.6 and
89.1/87.8/91.8 exactly):

| domain | mask 1 | mask 2 | mask 4 | total hw | per-core (=total/3) |
|---|---:|---:|---:|---:|---:|
| dom0 | 680.18 ms | 702.84 ms | 690.62 ms | 2,073.64 ms | 691.21 ms |
| dom1 | 89.14 ms | 87.83 ms | 91.81 ms | 268.78 ms | 89.59 ms |

`core_mask` values are always a single bit (1/2/4) in all three trials; there is no
mask with several cores set, so each submit belongs to exactly one core stream and the
per-mask sum is that core's busy time (no double counting across cores).

## 3. Alternating-cycle structure

Run-length encoding of the submit stream ordered by `t0`:

* **250 runs**: startup `dom0 x12`, then **124 `dom1 x80` runs**, interleaved with
  dom0 runs of 24 (122 of them) plus edge runs of 12/15; final `dom1 x3`.
* **122 clean cycles** of `[dom0 x24 -> dom1 x80]`: median cycle **11.31 ms**
  (dom0 part **8.44 ms**, dom1 part **1.90 ms**; range of cycle spans 4.1-28.9 ms).
  That matches the decoded dispatch: 124 layer-chunks (62 layers x 2 chunks of 64 rows),
  each with 24 dom0 submits (8 per core: 5x tn=6, 1x tn=12, 2x tn=3) and 80 dom1
  helper submits. 124 x 11.3 ms ~= 1.40 s, plus startup/tail ~= the 1.436 s JSONL span.
* startup block: 12 dom0 submits (1.58 ms span); tail block: **12 dom0 submits +
  3 dom1 submits** (task_number 12 each), 25.06 ms hw total.

## 4. `hw_ns` vs `t1_ns - t0_ns` (queueing / overlap implications)

| domain | median hw/dt | p1 | p5 | p95 | p99 | sum(dt-hw) per core (trial 1) |
|---|---:|---:|---:|---:|---:|---:|
| dom0 | 0.974 | 0.837 | 0.926 | 0.997 | 0.998 | 23.65 / 20.40 / 19.07 ms |
| dom1 | 0.862 | 0.757 | 0.816 | 0.904 | 0.912 | (included above) |

Interpretation: `dt-hw` is the non-hardware interval within the ioctl wall time, including driver
setup, IOMMU handling, and wakeup/scheduling; it is not a complete measure of CPU work. The lower
dom1 ratio is consistent with fixed overhead relative to 25 us jobs. Per-core totals of `dt-hw` are
19-42 ms (trial 3 is the outlier at 42/34/27 ms); per-mask sums never overlap themselves
(0 overlaps within a mask stream) while the three mask streams run concurrently
(sum(dt) across masks ~2.4 s > 1.44 s wall), i.e. the vendor submits from three
per-core threads. Therefore: **summing `hw_ns` per mask is a valid per-core NPU-busy
estimator; summing across cores is not** (it is 3x the device time because the cores
run in parallel).

## 5. Decode-token portion: NOT present in these captures

The three JSONLs contain 12,890 submit event rows each - the same row count as the independent
deterministic prefill capture (`bo/` + `submits/run1.jsonl`), and the timeline is one
prefill pass (124 layer-chunks). The only post-cycle block is 15 submits / 25.06 ms hw
(12 dom0 tn=6/3 + 3 dom1 tn=12 at ~6.2 ms each), i.e. the final layer / first-token
(lm_head) tail. There is **no separate decode-step block**, so the vendor decode
reference (171.6 ms/token) cannot be verified from these files; it must stay attributed
to the paired soak. Any claim about vendor decode must not cite these JSONLs.

## 6. Three measurement artifacts and their effect on the "host gap" conclusion

1. **`hw_ns` boundary**: excludes driver queue wait before commit, includes completion
   IRQ latency. IRQ latency is counted as "NPU busy" although the core is already done,
   so it can only **overestimate** vendor NPU busy by at most the per-submit interrupt
   cost. Upper bound = per-core dt-hw (19-42 ms); direction makes the vendor host gap
   *larger*, not smaller.
2. **3-core overlap**: no mask ever has >1 bit, and each mask stream is strictly
   serialized (0 self-overlaps), so per-core sums are correct; the 3 streams are
   concurrent threads. No double counting in the per-core numbers; only a naive
   "sum all hw" would triple-count (2,342 ms for trial 1).
3. **IOMMU domain switches**: the domain alternates every cycle (dom0 -> dom1 -> ...),
   ~2 switches/cycle; the switch cost is inside the ioctl host time, *outside*
   `hw_ns` (the driver switches the domain before committing), so it inflates host
   time, not NPU busy. This is consistent with the per-cycle dt-hw overhead above.

The `dt-hw` interval is not a bound on total host CPU time. These artifacts support a per-core
device-busy estimate and submit-gap measurements; they do not support a complete host/device wall
decomposition.

## 7. Verdict

* Numbers reproduced from event rows: per-(dom,mask) sums, 12,890 event rows (dom0 2,967 /
  dom1 9,923 in trials 1 and 3; trial-2 summary counters disagree), 124 cycles of 24 dom0 + 80 dom1,
  per-core vendor NPU busy
  **~774-791 ms** (mean 780.8 / 778.1 / 773.6 for trials 1/2/3).
* The mean per-core `hw_ns` busy estimates are **780.806 / 778.065 / 773.579 ms**
  (trials 1–3); the mean per-core gap sums are **634.359 / 630.002 / 673.973 ms**
  (mean **646.111 ms**).
* Neither the per-core busy estimate nor `wall − busy` is a complete host/device wall
  decomposition. Do not compare the latter with oNPU CPU-label totals or allocate either
  measurement to individual operations. The current scoped ledger is
  `analysis/minicpm3/prefill/PREFILL_TABLE_CPU_NPU.md`.
* Audit notes: (i) `dom1 x80` per cycle is confirmed exactly (9,920 = 80x124 plus the
  3-submit tail); (ii) the JSONLs contain prefill only - do not cite them for decode.
