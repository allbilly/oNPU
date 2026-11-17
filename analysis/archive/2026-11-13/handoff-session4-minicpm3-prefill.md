> **ARCHIVED 2026-11-13 — superseded by `~/oNPU/progress.md`.** This was a session-transfer file;
> its unique content has been merged there (fairness §11, protocol §12, validity gates §13,
> the rival-trace retraction §14/§15, and the ranked next actions §16). Retained as the
> measurement/protocol record only. Current status for MiniCPM3 prefill / ChatGLM3 decode /
> LFM: see `~/oNPU/benchmark.md` (`## READ THIS FIRST` at the top).

# HANDOFF — MiniCPM3-4B prefill gap (2026-11-12 17:0x)

Session moving to a new conversation. This file is the state transfer: what is proven, what is wrong,
what to do next. Read `~/oNPU/progress.md` §0.3–0.4f for the earlier decode history; **this file
supersedes the prefill framing** in that file and in `AGENTS.md`.

---

## 0.0 **READ THIS FIRST — the comparison is UNFAIR in a way that invalidates most win claims**

This supersedes any per-model "we beat RKLLM" statement in this file, `progress.md`, `benchmark.md`
and `AGENTS.md`, **except for LFM2.5-VL**.

### What the official table actually claims

`~/rkllm/benchmark.md`, RK3588 section: **all 21 LLM rows are `w8a8`** (zero exceptions), with
`optimization_level=0` and max CPU/NPU clocks. File-wide dtype counts: `w8a8` 51, `w4a16` 25,
`w4a16_g128` 23 — the `w4a16` blocks are a **separate quantisation for the same models** (e.g. MiniCPM3
w8a8 = 1408.49 ms / 5.94 tok/s vs w4a16 = 2536.68 / 4.87). **The only FP16 mention in the entire file is
the multimodal img/audio encoders on RKNN — no LLM row is FP16.**

### What we actually run on the oNPU side

**A Q8_0 GGUF from a third-party republisher, for every single model.** Full table with sources is in
`analysis/minicpm3/prefill/BENCHMARK_MODEL_INVENTORY.md` (committed `d74a725`).

### The five-way mismatch

| dimension | oNPU | RKLLM |
|---|---|---|
| container format | **GGUF Q8_0** | **`.rkllm`** |
| weight quantisation | block-wise, **~8.5 bits/weight** | per-channel, **8 bits** |
| activation quantisation | **per-token INT8, applied at runtime** | **8-bit, baked in by the converter** |
| calibration | **none** (runtime per-token max) | converter `normal` algorithm with a dataset |
| attention datapath | **exact FP32 on CPU** (or fp16 NPU with the lever) | **FP16 CNA on the NPU** |
| source checkpoint | a **GGUF republisher's repack** | the converter's input |

**Both are "8-bit weights", but they are not the same scheme and not the same source. That is why token
streams differ, and why the comparison is not like-for-like.**

### Coverage — we hold a w8a8 rival for **3 of 21** models

| model | oNPU side | RKLLM side | auditable? |
|---|---|---|---|
| **LFM2.5-VL 450M** | `LiquidAI` **official** GGUF → Q8_0 | **SELF-CONVERTED by us**: toolkit 1.3.1, w8a8, `normal`, `opt0`, ctx512, receipt on disk | ✅ **YES — the only one** |
| **ChatGLM3-6B** | `mradermacher` Q8_0 | **DOWNLOADED**, no `.provenance.json`, only a `.sha256` | ⚠️ **NO** |
| **MiniCPM3-4B** | `mradermacher` Q8_0 | **DOWNLOADED** `HanzoHuang/…`, toolkit 1.3.0, **`optimization_level` unstated** | ⚠️ **NO** |
| other 18 rows | `mradermacher`/`bartowski`/`unsloth`/`XHToken`/`ggml-org` Q8_0 (17 have a checkpoint; Qwen2/Qwen3/TinyLLAMA/Qwen2.5 have none; TeleChat2 is **F16**) | **we have no artifact at all** | ❌ **impossible** |

**Rule for reading anything from this campaign:** a per-model speed claim compares a **Q8_0 runtime
repack** against a **w8a8 artifact of unknown provenance**. Only **LFM** is a like-for-like w8a8
comparison. Do not present the others as w8a8-vs-w8a8 parity.

### What the MiniCPM3 numbers therefore mean

`cohort-224828` (clock-valid; partial thermal record) measured **prefill 1.0701× and decode 1.0400×** for *these two
artifacts*. **That is a real measurement of the two things on this box — it is not a claim that oNPU's
w8a8 beats RKLLM's w8a8**, because we never ran our own w8a8.

### How to fix the fairness (and why it is expensive)

`convert_gguf.py` **cannot ingest a quantised GGUF** — it rejected ours with
`ERROR: Not support GGMLQuantizationType: MOSTLY_Q8_0!` (`load_gguf failed: -1`, 118 s into the load
phase; this was *not* an OOM). It needs **F16/F32 input**, so each audited conversion is:

```
HF weights (`pytorch_model.bin`, 8.15 GB / 7.59 GiB) → F16 GGUF → w8a8 `.rkllm`
```

- **LFM's QEMU build took 2 h 08 m** for a 450M model.
- MiniCPM3 (4B) previously **OOM-killed at exit 137** from the HF bin; mitigations now identified but
  untried: `--memory=6g --memory-swap=10g`, `OMP_NUM_THREADS=2`, F16-GGUF intermediate, idle box.
- **A full 21-model audited sweep ≈ 40–60 h of box time** — not a single session.

**Cheapest auditable wins, in order:**

1. **MiniCPM3**: HF → F16 GGUF → w8a8. Makes the only *deficit-phase* model genuinely comparable.
2. **ChatGLM3**: same route. Currently a download of unknown provenance.
3. Where an **official** GGUF exists (LFM ✅ done, Qwen3-VL available), prefer it.

### Prerequisites for the conversion are ALL verified present

HF weights 8.15 GB (7.59 GiB) ✅ · converter image `qwen3-rkllm-converter:1.3.1-local` (2.74 GB) ✅ · Docker working ✅
· working recipe `run_lfm_convert.sh` (`--platform=linux/amd64 --entrypoint=/qemu` + python3.10) ✅
· 14.5 GB RAM free + 7.8 GB zram ✅. **Docker supplies the QEMU emulation, so the absent host
`qemu-x86_64` is irrelevant.**

## 0. The question the user just asked, and the answer

> *"why can't we just replay the dumped CPU and NPU work and replay them on oNPU and be on par with
> rkllm easily?"*

**We CAN replay the device work — the dump is good enough. That is not what stops us.**

The capture `~/oNPU/analysis/minicpm3/rkllm-regs/` contains real, replayable NPU programs:

- `bo/gem1.bin`, `gem5.bin` (1.82 MB) and `bo/gem2.bin`, `gem6.bin` (35.1 MB) — **verbatim CNA/PC task
  instruction streams**. Verified: non-zero command words decode as `0x3000000000d`, `0x1ffff`, `0x6c`,
  register-write pairs. These are byte-identical programs, 12 distinct ones, re-submitted thousands of
  times.
- `submits/run1.jsonl` — the full submit record: `start/number/counter/dom/mask/tobj/subcores` for all
  12,890 submits.
- `bo/manifest.json` — handle + `mmap_offset` per BO, so buffers can be re-created at the same addresses.

**Everything needed for a bit-perfect device replay is on disk.** And `DOM1_HELPERS.md` already decoded
what they are: 62 layers × 2 chunks × 40 heads × (QK + PV), each a 2-task chain
`[DPU 69-word staging] → [CNA FP16 matmul 108-word]`, **250.2 ms + 18.6 ms lm_head = 269 ms** of `dom1`.

### CORRECTION (2026-11-12 17:15) — the bar as previously stated in this file was WRONG

The paragraph above originally said replay is blocked by "the W8A8 bit-exact bar against RKLLM". **That
framing was wrong on two counts**, both now verified in `PROVENANCE_AUDIT.md`:

1. **We never compare against RKLLM's token ids, and we CANNOT.** `recorded_reference.json`
   (sha `69d2b997…`) pins `clean_cohort.dir = runs/clean-minicpm-onpu-20261106` — **an oNPU run**. And
   RKLLM's report (`rkllm/rkllm.json`) has **no `generated_ids` anywhere** (`has generated_ids: False`);
   `measured[0]` fields are `prefill_ms / decode_tps / first_token_ms / clocks` — **timing only**.
   ⇒ **"bit-exact" means *identical to our own recorded oNPU reference* (reproducibility), NOT parity
   with the competitor.**
2. **The rival is not uniformly W8A8 — it is MIXED precision.** Its **dom1 attention is FP16 CNA**
   (`[DPU staging] → [CNA FP16 matmul]`, weight stride `0x1034 = 192 = 2*96` ⇒ 2 B/element), while its
   **dom0 GEMMs are int8 A16/C4** (SDK recipe decoded in `DISPATCH.md` §5). LFM's artifact *does* prove
   `quantized_dtype: w8a8` via `provenance.json`; **MiniCPM3's W8A8 label is filename-only — there is no
   provenance.json for it** and that must be checked before being asserted again.

**What replay is actually blocked by:** replaying the dumped FP16 attention would move *our own* numbers
away from *our own* exact-FP32 reference — that is the real bar, and it is a policy choice. It is **not**
barred by any comparison to RKLLM, because no such comparison has ever existed.

**Consequence for strategy:** replaying the vendor's FP16 attention would put oNPU on the **same numeric
basis as the rival** (which is arguably *fairer*, not a violation). The user's replay idea is therefore
**more defensible than this file first stated**. The one thing that genuinely killed the all-FP16 lever is
the *quality evidence* — 4 distinct ids/128, max run 123, period-1 attractor vs the rival's coherent
36 — and that stands on its own, without the false W8A8 rationale.

#### Why replay still does not *automatically* reach parity

## 1. What is measured and valid

### The baseline (needs one more clean run — see §4)

Protocol that must be used (`~/oNPU/scripts/bench/pinned_paired_baseline.sh`, tracked):
clocks pinned, 5 measured trials per arm in **one process**, 3 warmups, page-cache pre-warm, cooldown
between arms, **comparator measured 3×**, decode-rate sentinel.

Last **valid, clocks-pinned** cohort `base55b-20261112-061207` (DDR **2,112 MHz**, rival NPU 1 GHz on
all 15 trials):

| engine | trials | median | sd |
|---|---|---:|---:|
| **RKLLM** (3 passes × 5 = n=15) | 1397–1410 | **1399.5** | **3.1** |
| **oNPU** (n=5) | 1469/1466/1467/1470/1468 | **1467.6** | **1.5** |

> **DEFICIT +68.1 ms · ratio 0.9536 · oNPU/RKLLM 1.0487**

### Decomposition (durably recomputed from `onpu/profile.jsonl`, last-two-cumulative delta)

`~oNPU/analysis/minicpm3/prefill/paired-decomp-061207.json` holds the raw label deltas.

**CPU 959.89 = attention 461.11 (62) + projection 195.54 (124) + pack 81.21 (62) + quantize 45.54 (438)
+ `E_*`/`r_toks` 102.16 + dequantize 13.81 + residual fold 31.47 + rmsnorm 15.39 + query head 13.63**
**NPU 462.58 = `64_12288_2560` 212.16 + `2560_4096` 82.24 + `2560_2560` 44.80 + `2560_2304` 41.20 +
`128_3840_768` 24.69 + `768_2560` 21.27 + `512_2560` 16.56 + `288_2560` 13.70 + lm_head 5.92 + tail 0.04**
**COPY 36.61** (ROCKCHIP→CPU 29.69 + CPU→ROCKCHIP 6.92)
**TOTAL 1459.08 vs wall 1467.6 = 99.42 %** ⇒ phases **serialize**.

### Rival phases — from the FULL 12,890-submit trace (NOT the first burst)

| | wall | Σhw/3 | host |
|---|---:|---:|---:|
| trial 1 | 1436.2 | **780.8** | **655.4** |
| trial 2 | 1427.6 | 778.1 | 649.5 |
| trial 3 | 1483.4 | 773.6 | 709.8 |

Per-class device (`Σhw/3`, full trace): dom0 tn3 **31.5**, dom0 tn6 **365.6**, dom0 tn12 **291.8**,
dom1 tn6 **82.3**, dom1 tn12 **6.0** ⇒ **777.2**, matching the independently reported vendor **777.5**.

---

## 2. THE FRAMING THAT MUST BE REWRITTEN (user's challenge, accepted)

The user is right about two structural defects in the published tables:

### Defect A — every rival row said `0.0 host`, but the rival host total is 655.4 ms

The table could not reconcile: `sum(rival per-kernel host rows) = 0.0` vs `rival host total = 655.4`.
655.4 ms was unbridged. **Do not repeat this.** Rival host rows were not separable because the vendor
trace has **no kernel names** — but that must be stated *in the row*, and the total must appear.

### Defect B — the two host columns are *different categories of work*

| | host ms | submits | µs/submit |
|---|---:|---:|---:|
| rival | 655.4 | 12,890 | **50.8** |
| oNPU | 959.89 | 932 | **1,029.9** |

Rival "host" is **submission plumbing** (~50.8 µs/submit ≈ the 34.6 µs per-ioctl cost + IOMMU switches).
oNPU "host" is **actual CPU compute** (attention 461 + projection 196 = 657 ms). **Row-matching them as
"the same work in a different place" is a category error.** Three phases must be tabulated separately per
engine: **(1) CPU compute, (2) submission plumbing, (3) device.** Never two mixed columns again.

### Defect C — the placement trade, stated arithmetically

```
host  : rival 655.4  vs oNPU  959.89  →  oNPU  +304.5 more host
device: rival 777.5  vs oNPU  462.58  →  rival +314.9 more device
                                       ──────────────────────
                          net ≈ −10.4 ms  →  the measured +68.1 deficit
```

The vendor does **many small device submits** (12,890) and little CPU compute; we do **few large submits**
(932) and lots of CPU compute. **Our device phase is 1.68× faster per-op.** The loss is the *trade*, not
a single wall.

### Confirmed: **oNPU drives the same NPU register set as RKLLM**

Verified in `~/tg-exp-h5/tinygrad/runtime/ops_rockchip.py`:
`DRM_IOCTL_RKNPU_SUBMIT` with `RKNPU_JOB_PC|RKNPU_JOB_BLOCK|RKNPU_JOB_PINGPONG` (line 250); same
`REG_CNA_FC_DATA_SIZE0/1`, `REG_CNA_DMA_CON2`, `REG_PC_BASE_ADDRESS`, `REG_PC_REGISTER_AMOUNTS`; same
device node, same `subcore_task` layout. Hardware is **identical**; only the programmed CNA/PC body and
the *which-regions* split differ. **This is what makes the FP16 attention path physically reachable.**

---

## 3. What to do next (ranked, with honest tags)

| # | action | value | tag |
|---|---|---|---|
| **1** | **Finish the clean gate-passing baseline** (§4) | replaces the +68.1 figure with a cohort whose every trial is 1 GHz | MEASURED |
| **2** | **Ship the verified zeroing deletion** (already implemented in tree, `ONPU_MLA_ATTN_ZERO_CAP`, default on, `=ZERO_KEEP=1` reverts) | **−8.9…−9.5 ms**, bit-exact, redundancy verified in `mla_pv_part_rows2` | MEASURED + IMPLEMENTED |
| **3** | **Rewrite the three-phase tables** per Defect A–C | makes the plan defensible | bookkeeping |
| **4** | **Decide the FP16 question** (option 4a/4b below) | the only route to a *win* | USER DECISION |
| 5 | packed transpose into the parallel phase | −2.3 ms (bounded 1.0–3.1), bit-exact | HYPOTHESIS |
| 6 | causal-safety scan into parallel phase | −0.6 ms | HYPOTHESIS |

### The FP16 options, spelled out

- **4a — all-attention FP16 NPU: MEASURED −157.1 ms, quality FAIL.** Do not retry; it is a documented
  CUT in `attn-npu/wiring/gate/debug/FINAL_VERDICT_task26.md`.
- **4b — QK-only FP16 on NPU, PV exact on CPU: UNTESTED, the only remaining candidate.**
  The codebase already separates qk/pv (`_run(..., qk:bool)`; the FP16 gate is `... and not qk`, so FP16
  is wired for PV only today). QK is **95.11 of 179.65 MMAC = 53 % of attention ≈ 241 ms of host work**.
  Rationale: QK's error enters the **softmax**, where `exp()` is contractive/saturating ⇒ **damped**;
  PV feeds the next residual and compounds across 62 layers — that is the path the CUT lever exercised.
  Projected **−91…−141 ms**, which clears +68.1. **Its gate is a QUALITY test, not a timing test.**

---

## 4. The immediate blocker: the box throttles inside one arm

**A 55 °C start throttles the NPU to 800 MHz inside a single RKLLM pass.** Measured: one pass heats the
box **55 → 79 °C**; every 55 °C-start cohort had NPU 800 MHz on 3 of 5 measured trials ⇒ **invalid**
(`pinned-20261112-161334` 1421.9, `pinned-20261112-162729` 1451.8 — both failed their own gate, `exit=9`).

The script is correct to refuse. `scripts/bench/pinned_paired_baseline.sh` now:
start at **45 °C** (`COOL=45`), cool **between** each comparator pass (`cool()`), gate on temp ≤60 °C,
DDR 2112 MHz, NPU 1 GHz, CPU6 2256000, and a **post-arm validity gate** that voids any trial at NPU
800 MHz or >84 °C.
Per `AGENTS.md`, an 800 MHz trial is normally *bucketed* not discarded — but here it hits 3 of 5, so the
arm is void.

**One arm heats the box ~24 °C, and cooling 79→45 °C takes ~8–9 min. A 4-arm cohort is ~45–50 min.**

---

## 5. Invalidated / retracted — do not re-quote

| claim | status |
|---|---|
| rival host **301.7 ms**, device **379.0 ms** | **WRONG** — half-burst error (6,439 of 12,890 submits). Correct: host **655.4**, device **777.5**. |
| "oNPU host is **3.29×** the rival" | **WRONG** → **1.46×** |
| "oNPU device is 1.23× the rival" | **WRONG** → oNPU is **1.68× FASTER** (462.58 vs 777.5) |
| `base55c` discarded as "transient" | **INDEFENSIBLE** — it was a contaminated cohort (ran *cooler*, 73.9–81.3 °C, at full clocks). Not an engine mode. |
| "two RKLLM modes" / "thermal ladder" | **WRONG both.** Root cause = contaminated cohorts. A hard cold-start control (45 °C) reproduces **1395.3/1396.2**. |
| "three of four cores idle during prefill" | **RETRACTED** — my 45 s `/proc/stat` sample covered the **49 s single-threaded `prepare`**, not prefill. Phase-gated: **cpu4 27.8 %, cpu5 88.7 %, cpu6 70.7 %, cpu7 80.5 %, cluster ≈67 %**, so "use idle cores" is **CLOSED**. |
| softmax `/sum` scalar fdiv, 22–45 ms | **REFUTED** — clang already emits `fdiv v1/v2`; measured 1.3 ms/prefill (17× over-costed). |
| `E_*`/`r_toks`, pack, quantize, projection, PV loop-order, roofline rows | **CLOSED / WITHDRAWN**, 0 ms each (see `PREFILL_FORECAST_NO_BLUFF.md` rev 12). |

---

## 6. Teammates — usable, but **NOT** on eco (measured, not assumed)

**They work.** `host-fuse`/`host-attn`/`verifier` all completed real tasks after the provider fix
(`reason: "completed"`, no recent 429 — the 18 `GoUsageLimitError` entries are historical).

**The fix that made them work** (in `~/.dsh/profiles/web/cordis.patch.yml`):
```yaml
      opencode-go:
        apiKeyEnv: DEEPSEEK_API_KEY
        baseURL: https://amr-link.open-design.ai/v1
```

**They are NOT on `-eco`, and this cannot be fixed from inside.** Self-report:
`ok=model=deepseek-v4.1-flash provider=deepseek-official`. `list_agents` shows `-eco` = **config intent**,
not the wire route. Every `request/header` carries the model id **pinned at session creation**; these 8
were created 2026-11-10. Attempts and outcomes:

| attempt | outcome |
|---|---|
| append `model/selection` to the session log (validated format, 2592 clean lines) | **session becomes `unavailable`** — handle breaks. Restore from backup, then `send_message` revives it. |
| rewrite `lastUsed` in the projection cache (all 8) | no effect (routing reads the log) |
| declare `-eco` first in the provider `models` list | no effect (pinned id forwarded verbatim) |
| **restart `dsh web`** | **no effect** — sessions stay pinned at creation |

**To get eco: a NEW roster (fresh session spawn). Not a restart, not a log edit.**
Backup of the good logs: `~/.dsh/sessions_backup_1646/` and `sessions_backup_*`.

**Teammate findings this stretch (audited):**
- `host-attn` **found the real one**: the fused attention kernel zeroed the whole 5.24 MB
  `out[heads*capacity*values]` on the main thread before pool dispatch; every byte was overwritten. I
  verified redundancy in `mla_pv_part_rows2`, measured **0.143–0.154 ms/call** (34–37 GB/s) ⇒
  **8.9–9.5 ms/prefill**, and implemented tail-only zeroing.
- `host-attn` **also over-claimed twice**, both refuted by measurement: the softmax `/sum` fdiv claim
  (already vectorised) and its per-element cost model (~17× too high). **Always compile-and-count.**
- `verifier` **correctly refuted my half-burst rival numbers and my `base55c` discard.** Both corrections
  were right. Trust it.

---

## 7. Apparatus rules learned the hard way (put these in the skill)

1. **Pin clocks or the run is void.** `sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh`. On 2026-11-12 a
   reboot left DDR at **528 MHz** and CPU6 oscillating 408 MHz–1.2 GHz — every memory-bound number
   (`E_*`, quantize) would have been garbage.
2. **Never keep scripts in `/tmp`.** A reboot wiped every soak/arm script and the exact env blocks;
   reconstructing cost a round. Runners now live in `~/oNPU/scripts/bench/` (tracked).
3. **Gate on the clocks/temperature *during* the arm, not only at launch.** In-arm drift is the failure
   mode. Post-arm validity gate: any trial at NPU 800 MHz or >84 °C voids the arm.
4. **Measure the comparator 3×.** Reproducibility is the control; single-pass cohorts produced the
   phantom "two modes".
5. **Phase-gate utilisation sampling** by the workload's own markers (`observe('begin'/'end')`). Blind
   `/proc/stat` samples measure `prepare`.
6. **Never take a prefix of a trace and call it the phase.** Count the whole trace; check the split gap.
7. **No empty cells, and no invented ones** — measure at the row's real resolution, or state the measured
   total plus why it cannot be finer. `grep -c '| |'` must be 0.
8. **State the derivation formula** for every cross-engine number (e.g.
   `host = (last t1 − first t0) − Σhw/3`, `/3` = mean per-core busy, valid because the three `core_mask`
   streams are concurrent).
9. **A teammate's mechanism claim is a hypothesis until compiled and counted.**

## 8. Key paths

| what | where |
|---|---|
| forecast (rev 12, **needs the Defect A–C rewrite**) | `~/oNPU/analysis/minicpm3/prefill/PREFILL_FORECAST_NO_BLUFF.md` |
| decomposition JSON (durable) | `~/oNPU/analysis/minicpm3/prefill/paired-decomp-061207.json` |
| valid cohort | `~/oNPU/analysis/minicpm3/prefill/base55b-20261112-061207/` |
| candidate: zeroing | `~/oNPU/analysis/minicpm3/prefill/redundant-zero/` |
| refuted: fdiv | `~/oNPU/analysis/minicpm3/prefill/softmax-fdiv-check/` |
| retractions | `RIVAL_TRACE_CORRECTION.md`, `CORES_FINDING.md`, `PREFILL_CORES_CORRECTED.md`, `RKLLM_MODE_ROOTCAUSE.md` |
| FP16 answer | `FP16_ATTENTION_ANSWER.md` |
| vendor capture + decode | `~/oNPU/analysis/minicpm3/rkllm-regs/` (`DOM1_HELPERS.md`, `DISPATCH.md`, `vendor-timing/`) |
| runners | `~/oNPU/scripts/bench/` (`pinned_paired_baseline.sh`, `probe_prefill_arm.sh`, `README.md`) |
| clock pin | `~/oNPU/scripts/prepare_clocks_rk3588.sh` |
| tree under edit | `~/tg-exp-h5/tinygrad/llm/kernels/rockchip_mla_attention.py` (+ `.c`) |
| skill | `~/.codex/skills/onpu-rkllm-performance/references/` |

## 9. First three actions for the new session

1. `sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh` — **verify** DDR 2112000000 / NPU min=max=1 GHz / CPU6
   2256000 / cpuidle state1 disabled.
2. `bash ~/oNPU/scripts/bench/pinned_paired_baseline.sh` from **45 °C**; require the post-arm gate to
   `PASS` (no trial at 800 MHz, none >84 °C). Report the three-phase tables with **no empty cells**.
3. Ask the user the **FP16 decision** (4a already failed, 4b untested). Under bit-exact W8A8 the verdict is
   **bounded at ≈ +56 ms behind**; only 4b can win, and only as a declared precision change.
