# Plan: make every new model fast — generic default path, batching, and beam search

Status: PLAN ONLY (no implementation started). Written 2026-11-10 after the MiniCPM3 FP16
attention CUT. Companion records: `benchmark.md`, `progress.md`, `analysis/minicpm3/`.

## 0. Two different questions behind "improve the default path / beam search"

1. **"Can the vendor RKLLM path be improved?"** No. `librknnrt.so` + `librkllmrt.so` are
   closed binaries; the vendor's own benchmark runner only exposes timing. We cannot make
   RKLLM faster. What we *can* do is: (a) run it in its best fair mode, (b) capture its
   ioctl/register behaviour as a reference design, (c) reproduce the mechanisms that matter
   in oNPU, and (d) treat it as the quality+speed baseline. That is already the method that
   found the FP16-attention mechanism (and then correctly rejected it on quality).
2. **"Can the default oNPU path be improved so future models are fast?"** Yes, and that is
   the real work: today every model has been won by hand. The plan below turns the proven
   levers into a generic, auto-applied pipeline, and adds the two big future-model
   multipliers that the current benchmark basis excludes (batched serving and beam search
   / speculative decoding).

## 1. Where the speed actually is (cost model that drives the plan)

- **Decode single-stream** is weight-streaming bound: ~5.98 GB INT8 weights per token over a
  33.79 GB/s DRAM ceiling = **~177 ms/token floor** (MiniCPM3). Measured: MiniCPM3 6.02 tok/s
  (166 ms) = win vs RKLLM 5.83; ChatGLM 5.12 tok/s (195 ms) = win. **There is only a few %
  of single-stream decode headroom left on any model** — every future model will land near
  this floor once the standard stack is applied. So "future models run fast" cannot come
  from more single-stream decode micro-optimisation; it comes from
  (a) applying the known stack automatically (removes weeks of per-model work), and
  (b) amortising the weight stream across work — batching, beams, speculation.
- **Prefill** is host-bound on the current stack (MiniCPM3: 462 ms NPU of ~1685 ms; attention
  and projections are the rest). Prefill can still be improved bit-exactly (host folds,
  submissions/domains), and for very long prompts, batching/chunking matters too.
- **NPU submit/IOMMU overhead** is the per-token fixed cost: ~34.6 µs/ioctl, ~113 submits on
  ChatGLM; 111 IOMMU domain switches/token before the block-major placement fix. Generic
  scheduling work here is worth ~2-4 ms/token on any model with many small plans.

## 2. Track A — generic default path for new models (highest long-term leverage)

**Goal:** onboarding a new GGUF model to a competitive `oNPU` stack in **≤1 session**, with no
bespoke kernel work unless the architecture genuinely needs a new primitive.

### A1. Lever library (all bit-exact, already proven on ChatGLM3-6B / LFM2.5-VL / MiniCPM3)

| lever | mechanism | measured | genericity |
|---|---|---|---|
| submit merging (`ONPU_MERGE_SUBMITS`) | merge adjacent plans into one ioctl by dependency analysis | −1.5…2 ms/token, 171→113 submits | model-agnostic |
| block-major domain placement (`ONPU_BLOCK_DOMAIN_ORDER`) | order weight domains along execution so IOMMU switches collapse | 111→4 switches, −2.4 ms | model-agnostic (graph-level) |
| replay fast-valid (`ONPU_REPLAY_FAST_VALID`) | cache the guard verdict per epoch | −0.4 ms/token | model-agnostic |
| deferred weight realization + file-backed CPU weights | avoid eager densify/copies | −(1-2) ms prefill | model-agnostic |
| host pool + WFE (`ONPU_CPU_DECODE_POOL`, `HOST_POOL_WFE`) | parallel host kernels without spin cost | +0.45%..+3% | model-agnostic |
| narrow CBUF / row-fold / value-row-major | int8 buffer layout | −0.5…3 ms | int8-linear models |
| int8 activation reuse | reuse identical quantize payloads | −0.5…1 ms | model-agnostic |
| head-blocked MLA decode kernels | load shared K/V once per head group | qk 8.09→7.46, pv 8.07→4.11 ms/token | MLA family |
| fused MLA attention/query/projection kernels | fuse qk+softmax+pv, query split | −166 ms prefill | MLA family |
| fused SwiGLU FFN/down host chain | one raw SwiGLU pack per block | −0.9 ms/token | SwiGLU family |
| quantize-reuse / value-rowmajor / row-paired attention | prefill folds | −11 / −35 / −95 ms | MLA prefill |

### A2. Architecture adapters (one per family; scheduler is shared)

`attention adapter` (GQA / MHA / MLA / linear-recurrent), `FFN adapter` (SwiGLU, GeGLU, erf
GELU, MoE), `rope adapter` (standard, LongRoPE, none), `KV-cache adapter` (dense, latent,
paged). Each adapter provides: fused decode kernel(s), prefill kernel(s), cache layout, and a
bit-exact golden. The generic layer (plans, domains, submits, replay, pools) is reused 100 %.

### A3. Autotuner / model onboarding harness ("`onpu-autotune`")

One command per new model, all CPU-side planning + one short hardware window:
1. convert/load GGUF (existing path) and run a CPU forward → graph + label inventory;
2. capture one decode token and one prefill chunk with the profile labels;
3. enumerate the legal lever combinations from A1 (bit-exactness constraints derived from
   the graph: which fusions are provably order-preserving);
4. score with a cost model (bytes streamed, submits, host ms, fusion legality) and pick the
   top 3 candidate env manifests;
5. validate each on hardware: 64-token ids bit-exact vs the model's recorded reference,
   submit/task counts, placement signature; measure TTFT/decode with the warm-cache probe;
6. write `models/<name>/default.env` + `reference-ids.json` + soak config into a model
   registry, and record the artifacts.

Deliverables: `scripts/onpu_autotune.py`, `models/registry.json`, adapter packages under
`tinygrad/llm/kernels/`, and an onboarding runbook. Acceptance: re-running the 3 existing
models through the tuner reproduces their recorded stacks (±1 %) and picks the same flagship
levers; a 4th unseen model (e.g. Qwen2.5-3B) reaches ≥ vendor decode within a day.

## 3. Track B — work that makes the weight stream pay for more (new "serving mode")

These change the *workload*, not the arithmetic, so they are **not** part of the fair
single-stream W8A8 comparison in `benchmark.md`; they are a separate, clearly-labelled mode.

### B1. Batched decode (first, because everything else builds on it)
Weight streaming is per-token, independent of batch size → decoding N sequences together
amortises ~5.98 GB/token across N, so throughput scales ≈N until compute saturates (NPU CNA
or CPU host). Work: batch dim on the int8 grouped matmuls, N KV caches with per-sequence
masks, per-sequence sampling, bit-exact per-sequence gate (each sequence's ids must equal its
single-stream ids). Expected: 2-4× throughput at N=4-8 on this SoC (to be measured; NPU
compute and host pool are the limits).
### B2. Beam search (k hypotheses = batch of k)
Falls out of B1 almost for free: all beams share one prefill KV cache and are just a batch;
cost ≈ one batched forward per step. This is the honest answer to "quality dropped with a
fast numerics path": recover quality by search, not by pretending the fast path is exact.
Plan: implement after B1, expose `--beam k`, gate quality (BLEU/ΔNLL vs exact-model greedy)
and report throughput; keep out of fair-single-stream numbers.
### B3. Speculative decoding (largest single-stream opportunity)
A small draft model (LFM2.5-VL-450M or a token-level draft head) proposes k tokens; the
target verifies them in one batched forward; accepted tokens cost ~1/N of sequential decode
because verification is also weight-streaming-bound. Expected 1.5-3× on decode if acceptance
is good; needs a per-model draft + acceptance measurement. Keep in serving mode; this is the
one place the benchmark's "no speculative draft" rule justifies a separate number.
### B4. Prefix/prompt caching
Cache prefill KV for repeated system prompts / multi-turn chat; saves TTFT on every turn.

## 4. Track C — vendor-learning loop (cheap, keeps the next mechanism from being missed)

For each new model (and each vendor release): run the ioctl capture harness on RKLLM, auto-diff
against oNPU's execution: submit/task counts, per-submit sizes, weight-stream bytes, cache
layout, precision of each stage, host/device split. Emit a report "mechanisms the vendor uses
that we don't" + a numeric estimate. This is exactly how the FP16 CNA attention was found;
automating it means the next model's gap is explained in hours instead of days.

Deliverable: `scripts/vendor_capture_diff.py` + a template report. No vendor modification —
only observation of the vendor run (reference/capture only, as before).

## 5. Track D — faster-numerics modes (research, gated)

The FP16 attention attempt is the template for what NOT to do: it passed every stage
certification and still failed quality, because `ids`/logit parity vs FP32 is not the
question — **competitor parity on realistic prompts is**.
Policy for any future numerics lever (fp16 CTA attention, bf16/fp8-style paths, reduced
accumulation): (1) implement behind a default-OFF flag with certified stage math; (2) run the
pre-registered competitor-parity protocol (`attn-npu/verify/parity/PARITY_PROTOCOL.md`: 6
prompts, 128-token continuations, |ΔNLL| ≤ 0.05 nats vs RKLLM self-scored under the exact
model, plus degeneracy diagnostics); (3) only if parity passes may it become a *mode*; never a
default. Optional research: fp16×2 (hi/lo) compensated matmuls for the QK stage (+~54 ms NPU
prefill) if a future model ever needs precision at that layer.

## 6. Sequenced milestones (each ends with artifacts + gates; hardware single-owner)

| # | milestone | effort | acceptance |
|---|---|---|---|
| M1 | Bit-exact MiniCPM3 prefill margin. **Progress: row-fold + value-row-major + row-paired attention qualified (`bit-exact-b1/`), structural q_a/kv_a quantize share qualified but within noise (`bit-exact-b2/`). Paired 55 °C soak (round 3, 5 ABBA pairs, protocol `PREFILL_PAIRED_SOAK_PROTOCOL.md`): median Δ +148.8 ms / ratio 1.104 vs RKLLM, 4/5 pairs behind (one RKLLM outlier keeps CI straddling 0) ⇒ NO WIN YET on the bit-exact path (~10 % deficit).** Remaining levers: 8-unit qk blocking (~25-30 ms), softmax max-pass (~15-20), residual-fold fix (~25-30), projection weight repack (~17), swiglu pack fusion, 8-column pv re-measure (~30). Then re-soak. | 1-2 more sessions | prefill ≤1.4616 s (fair, bit-exact, paired soak WIN); soak PASS |
| M2 | Lever library + autotuner skeleton + model registry + onboarding runbook; replay 3 models | 1-2 sessions | 3 models reproduce ±1 %; unseen model ≥ vendor decode ≤1 day |
| M3 | Batched decode backend (N caches, masks, batched int8 plans) | 2-3 sessions | per-sequence ids bit-exact; ≥2-3× throughput at N=4 |
| M4 | Beam search on top of M3 | 1 session | quality/speed curve; serving-mode numbers |
| M5 | Speculative decoding (draft + verify), serving mode | 2-3 sessions | 1.5-3× decode at measured acceptance; quality gate |
| M6 | Vendor capture-diff tool roled out per new model | ongoing, cheap | mechanism report per model |
| M7 | Optional numerics-mode research, gated by competitor parity | as needed | only modes that pass parity |

Order rationale: M1 finishes the last benchmark phase honestly; M2 is the highest-leverage
long-term item; M3-M5 are where remaining real speedups live; M6/M7 are cheap insurance.

## 7. Fairness rules for `benchmark.md` (keep it honest)

- Fair single-stream track: W8A8 only, greedy, no draft model, no changed algorithm basis;
  bit-exact ids gate; soak at 55 °C with paired arms.
- Serving track: separate section, labelled "serving mode", reporting throughput/quality
  tradeoff with the SAME weights and quantization; never mixed into the speed-wins table.
- Any numerics-basis change: competitor-parity gate first (Track D policy); a lever that
  fails it is recorded as CUT (as the MiniCPM3 FP16 attempt is), not shipped.

## 8. Open questions to settle before M3

1. NPU plan/buffer limits for batch>1 (m dimension, CBUF size, descriptor counts) — needs a
   device probe like the earlier grouped-plan probes.
2. Does batched int8 decode stay bit-exact per sequence? (accumulation order per row is
   independent, but verify on hardware; if not, keep the gate.)
3. Thermal budget at N-batch: the 55 °C cold-start protocol assumed single-stream; define the
   serving-mode thermal policy.
4. Draft-model licensing/size for B3 (LFM2.5-VL-450M is already tested).
5. Do we want a request-level scheduler (continuous batching) or only static batch for the
   first iteration? Recommend static batch first.
