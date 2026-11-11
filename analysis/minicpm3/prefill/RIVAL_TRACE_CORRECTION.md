# CORRECTION: the rival host/device numbers were a HALF-BURST error

The verifier independently refuted my Claim 2, and I reproduced the error myself. This is the most
consequential correction of the stretch, because it changes the headline host-gap conclusion.

## What I published

From `vendor_submits_{1,2}.jsonl` I took the **first contiguous burst** (the 6,439 submits before a
24.46 ms mid-prefill stall) and reported:

- wall **680.7**, NPU Σhw/3 **379.0**, host **301.7**
- and then built TABLE 1 and TABLE 2 on those numbers, including the claim
  *"oNPU host is 3.29× the rival"* and *"rival device 379.0"*.

## The error

The prefill **does not end at that stall** — it resumes. There are **12,890 submits**, and the 24 ms
stall merely splits the prefill into two bursts. Recomputing over the **whole trace**:

| quantity | my claim (half) | **full trace (correct)** |
|---|---:|---:|
| wall | 680.7 | **1,436.2** |
| Σhw/3 (mean per-core NPU busy) | 379.0 | **780.8** |
| host = wall − NPU | 301.7 | **655.4** |
| per-core NPU busy | — | 769.3 / 790.7 / 782.4 (fully concurrent) |

**Per-class device sums, full trace** (`Σhw/3`, all 12,890 submits):

| dom | tn | submits | ms |
|---:|---:|---:|---:|
| 0 | 3 | 753 | 31.46 |
| 0 | 6 | 1,848 | 365.62 |
| 0 | 12 | 366 | 291.77 |
| 1 | 6 | 9,920 | 82.29 |
| 1 | 12 | 3 | 6.05 |
| | | | **777.2** |

**777.2 is consistent with the independently reported vendor NPU wall of 777.5 ms** recorded earlier in
this campaign, and with the verifier's 780.8. My half-burst 379.0 was **exactly half** of it.

## Why the `/3` was right and the burst was wrong

Every `core_mask` is a single bit (1/2/4) and the three streams are **concurrent across the whole trace**
(769.3 / 790.7 / 782.4 ms busy each), so `Σhw/3` is the correct mean per-core NPU-busy figure. The
methodological failure was **selecting a prefix of the trace and calling it the phase**.

## What this invalidates, and what survives

**Invalid (do not quote):**
- rival host = 301.7 ms; rival device = 379.0 ms; *"oNPU host is 3.29× the rival"*; *"oNPU device is 1.23×
  the rival"*; *"650.2 ms of host asymmetry"*; and TABLE 1's *"1,099.6 ms = device 379.0 + 720.6 outside
  the traced burst"* — that 720.6 ms was **the second prefill burst**, not model load.
- TABLE 2's per-class rows (183.3 / 146.5 / 14.9 / 34.3) are **half** of the correct values.

**Survives:** the oNPU side of both tables (rows sum 954.72, labels reconcile to wall at **99.48 %**),
and the **no-empty-cells** property (`grep -c '| |'` = 0).

**Corrected host gap:** oNPU host **954.75** vs rival host **655.4** ⇒ **1.46×**, not 3.29×. The
asymmetry is real and still large, but a third the size I claimed — and the rival's true NPU wall
(777.5) is **larger** than oNPU's device phase (466.9), which reverses the per-phase advantage I had
asserted on the device side.

## The other finding that must be settled before any forecast

The verifier also showed my **`base55c` discard was not defensible**: RKLLM measured **1688.4 ms** there
with all trials at 1 GHz / CPU6 pinned / normal decode, and the *next* cohort I ran reproduced the same
high mode at **1698.7 ms**. So there are **two RKLLM prefill modes (~1401 vs ~1688–1699)** with no
clock or thermal discriminator, and in both high-mode cohorts **oNPU is ~220–231 ms faster**.

**⇒ The sign of the conclusion flips by ~300 ms depending on which mode is real.** Until the mode is
root-caused (page-cache/artifact residency and process contention are the candidates) and a
pre-registered paired baseline is run, **no deficit number is publishable** — not +64.4 and not −231.
