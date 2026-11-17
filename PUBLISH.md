# Publishing oNPU — start here

**Status: scoped timing results are recorded; a portfolio-wide performance or quality claim is not
ready.** Fourteen official model rows still use Nov-4 values. MiniCPM4 has a newer source-pinned
1-warmup/3-measured direct timing run, but its TTFT proxy varies 18.719× across trials; keep its
selected full row stale while retaining the decode result (57.8397 tok/s) as current evidence.
Gemma4 and DeepSeekOCR have newer
source-manifested Nov-5 API timing cohorts already reflected in the selected table (3 warmups,
10 measured requests, 128/64); they are not members of the direct exact-protocol cohort, and their
quality/max-context limits remain. Qwen2 and Qwen2.5 have exact-128
standalone retimes; Qwen2 loses on TTFT (prefill proxy) but wins decode, while Qwen2.5 is favorable
on TTFT (prefill proxy) and decode. The earlier retained zero-warm-up samples for Qwen3.5 0.8B/2B/4B and
Spark-X2.5 lack native prefill replay; Spark-X2.5's request-begin temperature was also below the
requested band. The 0.8B warmed retime was blocked before warm-up when its 52–55 °C gate timed out
(maximum 51.769 °C; zero in-band samples), so it produced no timing result. The 2B warmed 1+3
retime passed path checks and measured **14.3259 tok/s** decode, but its TTFT proxy varies **11.038×**
(median **3,572.561 ms**); retain decode evidence only and keep the full selected row stale. The
source-pinned 4B retime also passed path checks and measured **6.3555 tok/s** decode, but its TTFT
proxy varies **15.804×** (median **9,335.780 ms**); keep that full row stale too. Spark-X2.5's
warmed retime measured **15.8878 tok/s** decode, but its TTFT proxy varies **17.592×** (median
**2,548.263 ms**); keep its full row stale as well. The warmed retime queue is complete. Gemma4's selected timing remains its
source-manifested Nov-5 API result. These are timing-only results.
TinyLLAMA now has a source-pinned 1-warmup/3-measured direct retime (decode median 26.7379 tok/s),
but its TTFT proxy varies 10.591× and measured-trial boundaries were 66.538–69.307 °C; retain the
decode evidence only and keep its selected full row stale. InternLM2 also has a new source-pinned
1-warmup/3-measured direct retime (decode median 16.7351 tok/s), but TTFT proxy varies 11.868× and
measured-trial boundaries were 67.461–72.076 °C; retain decode evidence only and keep its full row
stale. Gemma2 also has a source-pinned 1+3 retime (decode median 10.9515 tok/s) with active shared
pool, but its TTFT proxy varies 17.335× and measured-trial boundaries were 69.307–74.846 °C; retain
the decode evidence and keep the full row stale. Gemma3n's new 1+3 retime has decode median 10.6362
tok/s but a 29.030× TTFT-proxy spread and measured-trial boundaries 71.153–76.692 °C; retain decode
evidence only and keep its full row stale. Qwen3-VL also has a new direct 1+3 retime (decode median
16.2546 tok/s) with shared host pool active, but its TTFT proxy varies 12.597× and measured-trial
boundaries were 68.384–73.923 °C; retain decode evidence only and keep its full row stale. The
ChatGLM3 soak receipt lacks the historical outer-runner path/hash, so retain its timing result as
internal evidence only, not as a reproducible release claim.
No model has independent output-quality sign-off. The read-only
`scripts/prepare_clocks_rk3588.sh --status` and sysfs checks on 2026-11-14 reported NPU/GPU at 1 GHz
and DDR at 2.112 GHz (min=max=cur), CPU policies at performance/current at max, and cpuidle state1
disabled on all cores. This is a status snapshot, not the required manual clock preflight for a
future run. The NPU can still thermally drop to 800 MHz under sustained load, so bucket trials by
finishing clock.

**One page. Everything else is linked.**

---

## The claim we can defend

| what | number | evidence grade |
|---|---|---|
| oNPU vs **RKLLM's published table**, 21 RK3588 models | **No current 21/21 win claim** | 14 official model rows still use Nov-4 oNPU values; Gemma4 and DeepSeekOCR have source-manifested Nov-5 API timing cohorts (3 warmups, 10 measured 128/64 requests) but are outside the direct exact-protocol set; exact Qwen2 **151.301 ms TTFT / 43.6088 tok/s** (**0.964× TTFT proxy / 1.049× decode**) and Qwen2.5 **366.766 ms TTFT / 17.8547 tok/s** (**1.031× TTFT proxy / 1.070× decode**) retimes are timing-only; MiniCPM4, TinyLLAMA, InternLM2, Gemma2, Gemma3n, and Qwen3-VL have newer direct 1+3 timing evidence but unstable TTFT proxies, so their full rows remain stale; Qwen3.5 2B, 4B, and Spark-X2.5 also have direct warmed decode screens (**14.3259**, **6.3555**, and **15.8878 tok/s**) but unstable TTFT proxies (**11.038×**, **15.804×**, and **17.592×**), so their full rows remain stale. Qwen3.5 0.8B is the only row with cold-only R2 timing; its warmed attempt was blocked before warm-up. Gemma4's cold sample is separate from its selected Nov-5 API timing. |
| oNPU vs **locally reproduced RKLLM** | LFM **1.479× / 1.238×**; ChatGLM3 **1.204× / 1.0115×** (internal timing only; historical outer-runner provenance missing); MiniCPM3 shipped exact-build decode **1.0389× paired median** | MiniCPM3 exact-build prefill still loses. Its experimental FP16 path is default-OFF, output-divergent, and excluded from release performance claims; its cause remains unidentified. No listed model has independent quality sign-off |
| oNPU vs **llama.cpp on CPU**, same GGUF | **No qualified speed ratio** | An exact-ID LFM timing set exists, but its prompt/decode boundaries are not matched: the llama prompt timer covers `llama_decode` plus sync and excludes first-token argmax, while oNPU times `model.generate` through first yield; llama has no request warmup, oNPU has three. Context capacities also differ (512 vs 768), outputs diverge at token 9, and exact-run llama logs omit per-trial clocks/checkpoint hash. Keep its median arithmetic in the internal exploratory report, not as a published speedup. The separate llama-bench receipt's `0893ec9` build metadata does not establish exact-run provenance; Qwen3.5 has no matching receipt |
| oNPU vs **tinygrad CPU/Mali**, same GGUF | **No qualified speed ratio** | An exact-ID LFM timing set exists, but configured context capacities differ (512 vs 4096), tinygrad trials include first-call JIT while oNPU has warmups, outputs diverge at token 9, precision paths differ, and exact-run source revisions are absent and not recoverable from retained receipts. Keep the median arithmetic internal; do not present it as a speed, quality, or portfolio win |

At runtime both engines stream approximately **8.0 bits/weight** (Q8_0's 8.5 is an on-disk figure
only; our repack is int8 + one fp32 scale per row = `8 + 32/k` ≈ **8.008** at k=4096). This makes
weight traffic approximately matched, but the comparison remains **cross-scheme** (oNPU's Q8_0
repack versus RKLLM W8A8), not a same-quantization comparison. The scoreboard keeps that distinction
explicit.

---

## What must be said alongside it (do not drop these)

1. **MiniCPM3's registered shipped exact-FP32 local-comparator cohort** (`soak-minicpm3-hb-v1`):
   6.0195 vs 5.8260 tok/s, paired median ratio **1.0389 (+3.89%)**, 3/3 pair ratios ahead, and 312 submit ioctls per decode step
   (19,656 across each 63-step decode loop). All oNPU IDs match our recorded reference. This is
   not competitor token parity; the rival emits no IDs. This paired cohort is distinct from the
   source-pinned 5.7264 tok/s shipped exact-FP32 screening retime and is not reproduced by that
   retime. Its shipped exact-FP32 prefill still **loses** by **+64.7…+183.7 ms** across five
   strict-bucket cohorts.
2. **MiniCPM3 prefill's experimental path is default-OFF** (`ONPU_ATTN_FP16_NPU=1`) and that
   build's output diverges (**4 distinct ids/64**, period-2) with cause **UNIDENTIFIED**. The
    cohort receipt does not serialize the environment flag, but records 1180 prefill submits on
    every measured trial. The expected submit-count signature is 932 baseline submits + 4 matmuls ×
    62 MLA blocks = 1180. The corresponding F32W2-ON1 profile records 932 submits / 2,802 tasks,
    while its captured/native NPU-label counts are 934; that two-call difference is unresolved.
    The arithmetic supports runtime-path attribution only; it neither reconciles those counters nor
    proves the environment variable was logged. The receipt's source hashes match the cleaned
    experimental tree. Always name the build.
3. **Only LFM's rival is auditable** (we converted it ourselves with a receipt). ChatGLM3's and
   MiniCPM3's rivals are third-party downloads with `optimization_level` unstated. MiniCPM3's
   receipt also conflicts internally on sampling settings; do not claim sampling parity or
   competitor output parity.
4. **LFM decode is 1.238× vs our local rival but 1.087× vs the published row** — our own faithful
   conversion measures **12.2 % below** the published decode figure. Quote both.
5. **Quality is not yet independently qualified for any of the 21 models.** Timing wins are
   supported only for the named, measured cases; portfolio-wide speed and quality remain open.
6. **No row is a w8a8-vs-w8a8 claim.**
7. **ChatGLM3 timing is not release-reproducible yet.** The soak receipt records the backend hashes
   and a separate embedded RKLLM executable-runner hash, but not the historical outer soak/orchestration
   runner path/hash. Do not treat the current runner hash or embedded RKLLM hash as a substitute.

---

## The questions, answered in one line each

| question | short answer |
|---|---|
| **Can we say oNPU wins RKLLM?** | Only with scope and evidence limits: LFM2.5-VL has the auditable local timing comparison; ChatGLM3 has an internal same-window timing result but missing outer-runner provenance; MiniCPM3's shipped exact-FP32 build wins **decode** and loses **prefill**; its prefill win exists only on the default-OFF FP16 build whose output diverges for an unexplained reason. No model has independent quality sign-off. |
| **Why is `ops_rockchip.py` alone not enough?** | The device file is **656 lines** of ioctl/DRM/buffer plumbing. The measured wins live above it: **149 Python/C files / 23,267 added lines**, **108 hand-written register-address values**, **72 `custom_kernel` sites in 34 files**, and **95 `ONPU_*` names** (not 95 independent wins). See the dedicated document. |
| **Why can't normal BEAM search find these kernels?** | BEAM searches **schedules of tensor ops** and times compiled candidates. It has no model of the NPU's register-programmed CNA, and the decisive wins are driver/queue policy (submit merging, IOMMU placement, graph replay), not `OptOps`. |
| **What are the remaining improvements?** | Five separately measured exact-FP32 candidate levers exist for MiniCPM3 prefill (row-paired attention −95 ms, `E_*` layouts ~−55, f16→f32 cast fold ~−39, value-rowmajor+row-fold ~−35, quant reuse −11); their combined path is not hardware-qualified. They are **separate measurements; overlap must be measured, never summed**. ChatGLM3 decode has a **modelled** ~10.2 ms to the DRAM ceiling, not a measured gain. |
| **Can the NPU go faster?** | Not by an unqualified claim. The decode path is already weight-streaming-bound (~91 % of the 33.79 GB/s bus); the prefill path is host-bound on the exact build. SDK-style tiling was measured as a null, and the fp16 attention lever's speed is real but its output is withheld. |
| **oNPU vs llama.cpp on CPU?** | An exploratory exact-ID LFM timing set exists, but it is not a qualified speed/quality claim: timing boundaries are not qualified, the streams diverge at token 9, and exact-run llama logs omit per-trial clocks and checkpoint hash. The separate llama-bench build receipt cannot fill those exact-run provenance gaps. Qwen3.5 still has no matching receipt. See `analysis/backend-matched-20261113/`. |
| **oNPU vs tinygrad on CPU?** | An exploratory exact-ID LFM set exists with per-run clock samples and checkpoint hashes; tinygrad's no-warmup trials include first-call JIT while oNPU has warmups. It is not quality- or timing-boundary-qualified, oNPU diverges at token 9, and exact-run tinygrad source revisions are absent and not recoverable from retained receipts. Do not present its ratio as an approved speedup. |
| **oNPU vs llama.cpp on Mali?** | No model timing. A runtime `--list-devices` receipt in `analysis/backend-matched-20261113/mali-list-devices.txt` logs `unsupported GPU 'Mali-LODX r0p0'` and lists no devices. This is evidence about that checked build, not every build. |
| **oNPU vs tinygrad on Mali?** | An exploratory exact-ID LFM timing set exists, but tinygrad's no-warmup trials include first-call JIT while oNPU has warmups. It is not quality- or timing-boundary-qualified: the streams diverge at token 9, precision paths differ, and exact-run tinygrad source revisions are absent and not recoverable from retained receipts. The older **7.18 tok/s / 14.43 s** FP16 baseline is a separate run; do not mix it with this set. |

---

## The documents

| document | what it answers |
|---|---|
| **[`analysis/publish-20261113/WHY_OPS_ROCKCHIP_IS_NOT_ENOUGH.md`](analysis/publish-20261113/WHY_OPS_ROCKCHIP_IS_NOT_ENOUGH.md)** | why this is not "tinygrad + one device file": at the frozen source snapshot, **149 Python/C files / 23,267 added lines**, plus 4 C++ tools; the device is 656 lines. It inventories 108 register-address values, 72 custom-kernel call sites, and 95 configuration names (not 95 independent wins), explains BEAM's actual schedule search and timing limits, and separates measured headroom from projections. |
| `analysis/publish-20261113/BACKEND_COMPARISON.md` *(internal; hold from release)* | exploratory exact-ID LFM receipts with mismatched boundaries/provenance/quality; no qualified cross-backend ratio. Revisit only after a matched rerun. |
| **[`analysis/scoreboard-20261113/SCOREBOARD.md`](analysis/scoreboard-20261113/SCOREBOARD.md)** | the 21-model table with historical/current evidence separated, stale rows identified, local vs published kept separate, LFM discrepancy, and quality status. |
| **[`analysis/release-20261115/r2-lfm-20261116/QUICK_SCREEN_PUBLISHED_COMPARISON_20261116.md`](analysis/release-20261115/r2-lfm-20261116/QUICK_SCREEN_PUBLISHED_COMPARISON_20261116.md)** | exploratory one-off timing observations vs published RKLLM, including cold-start caveats; not release qualification. |
| **[`analysis/publish-20261113/REPRODUCE.md`](analysis/publish-20261113/REPRODUCE.md)** | reproduction commands and protocol. Link receipts and verify each expected value before treating the pack as release-ready. |
| **[`checkpoints/README.md`](checkpoints/README.md)** + **[`checkpoints/fetch.py`](checkpoints/fetch.py)** | hash-verified retrieval for **19 GGUF files covering 18/21 official rows**; three scoreboard checkpoints lack pinned retrieval manifests, so this pack does not reproduce every row. |
| **[`benchmark.md`](benchmark.md)** | the full measurement ledger. Its top section is the authoritative "READ THIS FIRST". |

---

## Reproduce a scoped local cohort

```bash
# 1. models (hash-verified from fetchable manifests; downloads all 19 GGUFs, needs ~40 GB)
#    The pack covers 18/21 official rows. Check free disk first; 12 GB free is not enough.
python3 checkpoints/fetch.py

# 2. clocks — REQUIRED, needs root, manual
sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh

# 3. inspect a fresh run's exact commands; run only after an exclusive hardware window is confirmed
OUT="runs/repro-chatglm3-$(date +%Y%m%d-%H%M%S)"
python3 scripts/run_soak_coldstart.py --recipe chatglm3 --pairs 3 --runs 5 --tokens 64 \
  --target-c 55 --prewarm --out "$OUT" --dry-run
# After reviewing the dry-run and verifying clocks, disk, and exclusive ownership:
python3 scripts/run_soak_coldstart.py --recipe chatglm3 --pairs 3 --runs 5 --tokens 64 \
  --target-c 55 --prewarm --out "$OUT"
```

The soak runs oNPU then RKLLM in each pair; it is not an ABBA/bracketed cohort and does not
automatically reject every throttled trial or gate on cross-engine IDs. See
[`analysis/publish-20261113/REPRODUCE.md`](analysis/publish-20261113/REPRODUCE.md) for its actual
acceptance limits and required raw-report review. Do not run the fetch command until sufficient
disk headroom exists.

The named oNPU-vs-RKLLM timing results are tied to artifacts in the scoreboard and reproduction
guide. The exploratory exact-ID CPU/Mali bundle is retained under `analysis/backend-matched-20261113/`;
it does not qualify a quality or provenance-complete cross-backend claim. The MiniCPM3 FP16 timing is
also not a quality-qualified result.

---

## Two facts about the box that cost real time

- **The NPU drops to 800 MHz under sustained load even with `min_freq == max_freq`** (the rknpu
  driver bypasses devfreq; there is no npu cooling device). Cost ≈ **0.3–0.5 %**. **Never reject a
  run for it** — bucket trials by the frequency they *finished* at.
- **`/tmp` is tmpfs** on this host. Work there is lost on reboot. `/` currently has about **12 GB
  free of 233 GB** (rechecked 2026-11-14; receipt `analysis/audit-20261114/df-h-20261114.txt`);
  recheck before heavy builds and use only the current status in
  `analysis/recon-20261113/RECON_R1_R2.md` if reclaiming space.

---

## What I would do next, in order

1. **Re-time the 14 `STALE-Nov4` scoreboard rows** on the current lever stack. Do not project the
   three refreshed models' gains to the stale rows; each needs its own exact-protocol hardware run.
2. **Close the MiniCPM3 shipped-build prefill deficit** — separately measured bit-exact candidate
   margins include row-paired
   attention **−95 ms**, `E_*` layouts **~−55**, f16→f32 cast fold **~−39**, value-rowmajor +
   row-fold **~−35**, quant reuse **−11**. These are isolated measurements, not additive savings;
   integration and overlap must be measured before claiming a shipped-build win.
 3. **Quality harness** — the offline fixed-window decoder/comparator is now implemented:
    `scripts/bench/compare_quality_logits.py`. It enforces exact input token-ID equality and compares
    127 aligned positions from one 256-token context. Synthetic tests pass, but no same-window model
    capture or independent quality review has run; quality remains unqualified.
4. **Review the exploratory matched CPU/Mali bundle** at `analysis/backend-matched-20261113/`.
   Before making a qualified comparison, capture missing per-trial llama clock/checkpoint provenance
   and tinygrad source revisions, then obtain independent quality review; the existing outputs diverge
   at token 9. The checked llama.cpp/Mali runtime receipt shows no device and no model timing.
