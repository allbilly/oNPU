# Independent audit: vendor (RKLLM) prefill NPU/host decomposition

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

## 2. Per-trial totals (recomputed)

| trial | runner prefill wall | JSONL span (first t0 -> last t1) | outside-submit host | submits | dom0 | dom1 | per-core hw busy, dom0+dom1 (core1/core2/core4) | util | host remainder |
|---|---:|---:|---:|---:|---:|---:|---|---:|---:|
| 1 | 1468.0 ms | 1436.21 ms | 31.8 ms | 12,890 | 2,967 | 9,923 | 769.32 / 790.67 / 782.43 ms | 53.6-55.1% | ~688 ms |
| 2 | 1446.1 ms | 1427.59 ms | 18.5 ms | 12,890 | 2,967 | 9,923 | 766.81 / 789.88 / 777.50 ms | 53.7-55.3% | ~668 ms |
| 3 | 1495.5 ms | 1483.39 ms | 12.1 ms | 12,890 | 2,967 | 9,923 | 762.70 / 783.98 / 774.05 ms | 51.4-52.8% | ~712 ms |

"host remainder" = runner wall - mean per-core hw busy (the Lead's ~690 ms estimator;
using the JSONL span gives 644-698 ms). The 12-32 ms outside-submit host is the work
before the first submit / after the last (prompt staging, embedding, first-token
bookkeeping) and is part of the host budget.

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

Interpretation: `dt-hw` is the host-side cost of the ioctl around the hardware interval
(driver job setup, IOMMU handling, wakeup/scheduling) - tiny per submit (~4-8 us), so
`hw_ns` is a good busy-time proxy. The lower dom1 ratio is simply the fixed overhead
relative to 25 us jobs, not queueing. Per-core totals of the overhead are 19-42 ms
(trial 3 is the outlier at 42/34/27 ms); per-mask sums never overlap themselves
(0 overlaps within a mask stream) while the three mask streams run concurrently
(sum(dt) across masks ~2.4 s > 1.44 s wall), i.e. the vendor submits from three
per-core threads. Therefore: **summing `hw_ns` per mask is a valid per-core NPU-busy
estimator; summing across cores is not** (it is 3x the device time because the cores
run in parallel).

## 5. Decode-token portion: NOT present in these captures

The three JSONLs contain exactly 12,890 submits each - the same count as the independent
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

None of the three can move the vendor NPU-busy estimate by more than ~45 ms/core
(measured bound: 19-42 ms of non-hw ioctl wall per core), and all sensible corrections
either increase the vendor host share or leave it unchanged.

## 7. Verdict

* Numbers reproduced exactly: per-(dom,mask) sums, 12,890 submits (dom0 2,967 /
  dom1 9,923), 124 cycles of 24 dom0 + 80 dom1, per-core vendor NPU busy
  **~774-791 ms** (mean 780.8 / 777.9 / 773.9 for trials 1/2/3).
* The vendor NPU is therefore **~315-330 ms busier per core than oNPU's measured NPU
  phase (461.7 ms)**, and its host share is ~688 ms vs oNPU's ~1222 ms.
* **Host gap ~534 ms >> measurement-artifact bound (~45 ms)**, so the conclusion
  "the remaining prefill gap is host-side (projections + per-layer EW/host chain), not
  NPU register tiling" is robust. (Cross-model NPU-busy numbers are not identical
  estimators - vendor = per-core hw sum, oNPU = profiled NPU-phase wall - so treat the
  NPU comparison as indicative; the host-side verdict does not depend on it.)
* Audit notes: (i) `dom1 x80` per cycle is confirmed exactly (9,920 = 80x124 plus the
  3-submit tail); (ii) the JSONLs contain prefill only - do not cite them for decode.
