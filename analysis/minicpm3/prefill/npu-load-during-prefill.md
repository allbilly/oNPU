# NPU duty during a MiniCPM3 prefill arm (passive probe, 2026-11-11 03:05)

Probe: `cat /sys/class/devfreq/fdab0000.npu/load` sampled at 10 Hz while one full arm ran
(3 warmups + 1 measured trial, five-lever config, TTFT 1563.3 ms). 400 samples, all inside the arm.

Result: **every sample reads `100@1000000000Hz`** — min = median = max = 100 %, zero idle samples.

Interpretation: the rknpu driver's `load` value is a *utilisation* figure that the submitted job
gives it, not a duty measurement of gaps — so it cannot be used to prove whether the NPU is idle
between submits (this was already suspected: AGENTS warns not to trust devfreq load). It does confirm
the NPU is clocked at 1 GHz throughout the arm (no 800 MHz step in this run).

Consequence for the remaining work: the "NPU is idle 70 % of the prefIll because we submit serially"
hypothesis cannot be confirmed or refuted from sysfs. The only remaining routes are (a) the
per-submit ioctl timing already recorded in the profile (`hw_elapse_time` is unreliable for a GEMM,
but submit counts are faithful: 932 submits / 2802 tasks for 465 ms of NPU labels = ~0.5 ms per
submit of NPU work), and (b) an explicit measurement in the replay layer (wall time between
consecutive `DRM_IOCTL_RKNPU_SUBMIT` calls vs the submit's own duration). Route (b) is a Lead-side
probe, not needed for the current lever batch.
