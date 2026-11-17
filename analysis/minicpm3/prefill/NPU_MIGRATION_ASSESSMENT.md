# Should we move more prefill work to the NPU? Should we use the dumped vendor registers?

**Status (2026-11-14): historical analysis; its old headroom and FP16 quality conclusions are not
current.** The shipped exact-FP32 result and the experimental default-OFF FP16 result are
build-dependent; the FP16 output defect remains unexplained. Forecast values below are not current
measurements or an approved path to a win.

Answering both questions with the measured tables. Short answers first:

| question | answer |
|---|---|
| **Move more prefill work to the NPU?** | The measured FP16-attention experiment is faster in one cohort, but its output defect is unexplained and it remains default-OFF. Do not treat the old projection of NPU idle time as transferable, bit-exact headroom. |
| **Use the dumped vendor registers in oNPU?** | The capture is diagnostic, not a direct speed comparison: oNPU's emitted-label sum and RKLLM's per-core `hw_ns` busy estimate use different estimators. The current evidence does not establish a role-by-role GEMM advantage. |

---

## 1. What the current profile establishes

For `F32W2-ON1`, the oNPU profile reports CPU labels **969.252 ms**, NPU labels **466.317 ms**,
and copies **42.119 ms**, summing to **1477.687 ms** against a **1488.0 ms** wall. These are the
profile's emitted labels; the subtraction from wall is not a separately measured NPU-idle interval
or proof that the remainder can be moved onto the device.

The local kernel/driver inspection found no usable asynchronous completion path on this kernel:
- `CONFIG_ROCKCHIP_RKNPU_FENCE is not set` on this kernel ⇒ `RKNPU_JOB_FENCE_OUT` returns `-EINVAL`,
  so there is no fence fd to poll.
- `RKNPU_JOB_NONBLOCK` sets `RKNPU_JOB_ASYNC` and calls `rknpu_job_schedule`, **but** the driver
  only fills `args->task_counter` in the blocking branch (`rknpu_job.c:823-840`) and there is no
  completion-query ioctl. So a nonblocking submit cannot be waited on ⇒ **async overlap is
  unavailable on this kernel, for any engine.** (Same conclusion as `chatglm.md` §"both engines are
  fully blocking", now re-verified against the driver source.)

The FP16-attention experiment measured **1304.3 vs 1395.7 ms** in `cohort-224828`
(−91.4 ms; **1.0701×**), but emitted **4 distinct IDs/64** with a period-2 cycle. The cause is
**unidentified**; the earlier
"systematic FP16-rounding accumulation" explanation is not supported by the later prefill-logit and
cache evidence. Keep the path default-OFF and do not infer an inherent precision limit from this
experiment. Other migration results are historical probes, not a current implementation plan.

## 3. What the dumped registers are actually good for

The register/BO capture (`analysis/minicpm3/rkllm-regs/`) establishes the decoded submit plan and
shows the vendor's NPU attention path. The oNPU NPU-label sum (**466.317 ms**) and vendor mean
per-core `hw_ns` busy estimate (**777.483 ms**) are different estimators; they do not prove a
direct role-by-role GEMM speedup. Porting the A16/C4 M64 recipe is not justified by the current
comparison.

Its real value is **diagnostic**, and it delivered exactly two things:
1. **Trace facts, with limits**: the decoded plan shows the vendor's NPU attention path. Its
    per-core `hw_ns` busy mean is **777.483 ms**; mean per-core inter-submit gap sum is
    **646.111 ms**. The gap statistic is not a complete vendor host phase, and neither metric
    provides an operation-level timing allocation. See `PREFILL_TABLE_CPU_NPU.md`.
2. **The recipe for the option we cannot take**: their FP16 CNA attention bodies are captured
    (`vendor_body_sample.txt`). They informed the experimental attention implementation, whose
    later same-window timing is faster but whose output remains unqualified; see
    `FINAL_VALID_PAIRED_COHORT.md`.

**Bottom line:** the registers establish the vendor's decoded device program, not a direct speed
comparison. Do not prioritize a GEMM port based on the unlike-estimator difference; any candidate
must earn its case with matched-boundary measurements and quality evidence.

## 4. Current recommendation and gates

Keep exact-FP32 as the shipped/default path; its prefill result remains behind by
**+64.7…+183.7 ms** across five strict-clock cohorts. The five exact-FP32 candidate levers have
passed their CPU goldens, but their combined effect is not established: measure them together in a
pre-registered same-window cohort before changing the shipped-build verdict.

Keep the FP16-attention path default-OFF. Its timing result is not quality-qualified, and the output
defect remains unexplained. Do not use the old roofline or register-based forecasts as a current
savings budget. Any hardware follow-up requires the manual root clock preflight and an exclusive
hardware window.

Sources: `PREFILL_TABLE_CPU_NPU.md`, `FINAL_SPEED_VERDICT.md`,
`CACHE_IDENTICAL_CONTRADICTION.md`, `ROUND21_PROBE_FAILURES_AND_LESSON.md`,
`../../problems-20261113/PROBLEMS_AND_TODOS_FINAL.md`.
