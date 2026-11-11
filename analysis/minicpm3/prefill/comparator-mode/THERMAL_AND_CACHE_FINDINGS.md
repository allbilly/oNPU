# Two apparatus mechanisms that explain every unstable MiniCPM3 prefill measurement

Written 2026-11-12 02:05 after an investigation that invalidated a batch of my own runs. Both mechanisms
are **measured**, and together they explain the bimodality that made three soak verdicts unreliable.

## Mechanism 1: THERMAL THROTTLING — the box is at 86 °C and CPU6 drops to 1.80 GHz

After ~30 minutes of back-to-back benchmark processes the box reached **86 °C**, and the governor
dropped CPU6 from **2.256 GHz to 1.80 GHz** (and CPU4 to 2.21 from 2.256). The effect is large and
unmistakable in the decode phase:

| state | prefill | decode tok/s | CPU6 | temp |
|---|---:|---:|---:|---:|
| normal | ~1400–1475 ms | **5.79–5.90** | 2.256 | 76–83 °C |
| throttled | **~2450 ms** | **4.26** | **1.80** | **86 °C** |

**Decode is the tell**: it fell 5.88 → 4.26 tok/s (**−28 %**), far outside any prefill-mode variation.
A run whose decode rate is below ~5.7 tok/s is **thermally invalid** and must be discarded, not
"bucketed".

**Recovery is fast**: after 60 s idle the box fell to **64 °C** and CPU6 returned to 2.256 GHz. So the
rule is: **let the box cool to <75 °C before every arm, and check decode tok/s as the validity gate.**

## Mechanism 2: PAGE-CACHE RESIDENCY — the 4.51 GB RKLLM model re-reads at DISK speed

| read | rate |
|---|---:|
| cold (not cached) | **1.6 GB/s** |
| warm (cached) | **4.3 GB/s** |

The model is **4.51 GB**, and `free` shows ~8.6 GB cached, so it *can* stay resident — but only if
nothing evicts it. The oNPU arm holds ~9.7 GB RSS, so alternating oNPU/RKLLM arms is exactly the
pattern that evicts it. A cold page-in of 4.51 GB at 1.6 GB/s is **~2.8 s of I/O per fresh process**,
variable with readahead and eviction state — which is the most plausible source of the **70 ms
between-process prefill variance** observed at full clock
(process medians 1405.5 / 1419.1 / 1467.6 ms).

## What these explain collectively

| observation | explained by |
|---|---|
| soak v6 prefill bimodal (1399.8 sd 3.2 vs 1559.5) with flat decode | **page-cache residency**, since decode was unaffected and all arms ran at 1 GHz |
| the 800 MHz bucket's sd 243 ms | **thermal throttle** (CPU also drops to 1.80 GHz, slowing page-in further) |
| same-process trials stable to sd 4.0 ms | pages already resident after the 3 warmups; no re-read |
| fresh-process medians 1405…1475 ms | page residency varies per invocation |

**Neither mechanism is an engine property.** oNPU's own numbers were stable (sd 18.1 ms) throughout
because its 1478 MB of weights are resident in its own long-lived process.

## Validity gates this establishes (mandatory)

1. **Temperature**: arm start ≤ **75 °C**; discard any arm whose end temperature ≥ 85 °C.
2. **Clock ladder**: CPU6 **2.256 GHz** and NPU **1 GHz**; bucket or discard otherwise (a 1.80 GHz CPU6
   invalidates the arm outright, it is not a "bucket" case).
3. **Decode-rate sentinel**: DKLLM decode ≥ **5.70 tok/s** and oNPU decode ≥ **5.70 tok/s**; below that
   the arm is thermally invalid. This catches throttling **inside** the arm, which a start-temperature
   check would miss.
4. **Page-cache pre-warm**: read the 4.51 GB `.rkllm` once before the cohort, and **re-read before every
   RKLLM arm** if oNPU ran in between. Record whether a pre-warm was done.
5. **≥5 measured trials in ONE process per arm**, using that arm's internal median (established last
   round).

## Honest status of the deficit

The two mechanisms do not change the *direction* of the result, and they do not rescue it. Under
**valid** conditions the measured comparator level is **~1400–1475 ms** for RKLLM and **1466.1 ms** for
oNPU, i.e. **oNPU is roughly at parity to ~65 ms behind depending on which valid run one takes**.
**No future claim should cite a thermals-invalid arm, and I am not shrinking the deficit by picking the
slowest valid rival sample.** The honest planning number remains the rival's fast mode, ~1400 ms, i.e.
**+66.3 ms behind** as recorded in the forecast.

## What I am doing with the invalid runs

Discarding them, keeping them on disk, and recording them here **as invalid with the reason**:
`/tmp/warm{1,2,3}.json` (pre-warmed but 86 °C / 1.80 GHz / decode 4.26) and the 800 MHz rows in
`/tmp/cold{2,3}.json`. They are not evidence for anything except this document.
