# Plan: make the fast path the default path, and use search only where it can work

Status: PLAN ONLY (2026-11-10). Nothing here is implemented or committed to a
tree. Scope: after the ChatGLM3-6B decode win and the MiniCPM3-4B decode parity,
make *new* models reach oNPU-vs-RKLLM parity quickly, with as little
model-specific work as possible, and add search/automation only where the action
space and acceptance criterion make it sound.

## 0. What we learned that shapes the plan

1. The proven wins are *layers*, not kernels: codegen (vectorisation, scalar
   chains), host fusion (pack/epilogue, norm+quantize, prepared projection),
   runtime scheduling (submit merging, IOMMU-domain placement, fast valid),
   and the measurement protocol (paired, cooled, clock-bucketed, bit-exact).
2. The default tinygrad Rockchip path pays per-op driver overheads; RKLLM is not
   magic, it has the same NPU strategy for prefill/decode (verified on ChatGLM
   and MiniCPM3). We close the gap by amortising those overheads, not by
   changing GEMM math.
3. The measured wins were invisible to graph-level search: ioctl count, IOMMU
   domain of a tensor, emitted-C shape, dynamic dispatch reachability, and lazy
   weight realisation are *not* IR properties. A naive beam search over
   schedules cannot represent them, and reverts most are not bit-exact.
4. Transferability is uneven: runtime levers are model-agnostic (merge, domain
   placement, fast valid, borrow/alias); host fusions transfer with a geometry
   predicate; NPU tiling (prefill) is model-dependent and is the irreducible
   specialist work (MiniCPM3 prefill floor: NPU 1486 ms >= RKLLM whole 1461.6).

## 1. Track A - make the model-agnostic 80% the default (no per-model work)

Goal: a new model loaded with the standard recipe gets the driver/runtime
amortisations automatically, with zero new model-specific code and no flag.

| # | Workstream | Deliverable | Acceptance |
|---|---|---|---|
| A1 | Driver-cost instrumentation | profiler/report gains explicit buckets: ioctl count + fixed-cost model, IOMMU domain switches, sync ioctls, IRQ wake time; printed in every benchmark report | on ChatGLM/MiniCPM3 reproduces the known 34.6 us/submit and switch census; no NPU needed for the analysis |
| A2 | Placement planner (domain affinity) | explicit weight->domain assignment minimising per-token domain switches under the 3 GB budgets (block-major as the baseline, boundary-aware packing of straddling blocks); replaces reliance on prepare order | ChatGLM: <=4 switches/token; MiniCPM3: no regression vs the 44-switch recorded state; any model: switches/token reported and near-minimal |
| A3 | Automatic submit merging | dependency analysis on the captured call order (read/write sets) + PC-chain patching generalised to runs of N and multi-task groups; no per-model geometry needed | >=90% of mergeable adjacent independent submits merged automatically; 438->312 (MiniCPM3) and 171->113 (ChatGLM) reproduced without model hints |
| A4 | Fast replay validation default-on | epoch-gated guard as the default, full walk in debug mode | replay valid cost <=0.02 ms/token on both models; bit-exact ids unchanged |
| A5 | Generic host-fusion library | parameterised (geometry, activation kind, grouping, rotary) versions of: fused SwiGLU/GELU pack+epilogue+down-payload, norm+quantize (any width), prepared projection dequant+rope+KV-cache; pattern-matched from the graph, bit-exact tests per pattern | a fresh model with a standard SwiGLU/GELU FFN + norm+quantize chain gets the fusions without new code; ChatGLM/MiniCPM3 unchanged or better |
| A6 | Defaults rollout | after each soak passes, flip the flag default in the shipped runner config (not blind default-ON): the runner script is the config of record | every default-on change has a paired soak artifact + gate PASS + documented rollback |
| A7 | Regression harness | nightly (or per-run) sanity matrix: ids + submit/placement counts + a short paired check for each supported model; refuses to promote a config that regresses any model | matrix < 30 min; catches the class of bugs hit this session (unreachable branch, lazy densification, flag interaction) |

Effort: A1+A4 ~2-3 days; A3 ~3-5 days; A2 ~1 week; A5 ~1-2 weeks; A6/A7 ongoing.
Expected effect: the runtime/host amortisations (~2-6 ms/token on 6B-class, i.e.
the difference between parity and a loss on new models) become automatic.

## 2. Track B - codegen optimiser with a bit-exactness oracle (the codegen 10%)

Goal: automate the "read the emitted C" wins without violating exactness.

- B1 Peephole pass over emitted C, restricted to order-preserving rewrites:
  scalar-per-lane -> float4 (same per-element op order), dead predicate chains,
  loop-invariant hoisting, byte-at-a-time dequant -> vector dequant, redundant
  NaN/Inf select chains with a range-guarded fallback.
- B2 Oracle: per-kernel `max|diff|=0` on golden inputs + identical
  `generated_ids` per model; any pass that fails is not enabled.
- B3 Calibrated fast paths (fast exp2 class): only with an explicit range guard
  and a differential test over the normal and fallback ranges.
Effort: 2-4 weeks. Acceptance: recovers >=50% of the session-1 codegen wins
automatically on a held-out model; zero exactness failures.

## 3. Track C - search later, but a *guided* search, not blind beam

Beam search over schedules/programs cannot find the session-3 class of wins
(action space outside the IR, exactness prunes the natural moves, objective
noisy and expensive). What can work, in this order:

1. **C1 Offline autotune mode (highest value, lowest risk).** For a new model,
   a bounded sweep of the *runtime-level* knobs (placement policy, merge on/off,
   host-fusion set, pool/WFE, borrow/alias) evaluated with the cheap CPU
   exactness gate first and a short paired hardware check after: ~20-60 configs,
   cached per model/geometry as a recipe file. This is RKLLM's export-time
   autotune, made explicit. Effort 1-2 weeks after Track A.
2. **C2 Surrogate + racing, not top-k on noise.** A per-label timing model
   (kernel time vs shape + driver constants measured by A1) predicts candidate
   speed; only finalists get hardware time; paired-difference statistics and
   clock bucketing decide. Effort 2-3 weeks.
3. **C3 Extend the action space into the compiler.** Represent ioctl grouping,
   domain placement and fusion selection as schedule decisions in the IR, with
   the driver cost model attached, and search only over bit-exact-preserving
   rewrites. This is the only way "beam search" can see these wins. Effort
   4-8 weeks, research risk; do it after C1/C2 prove the surrogate.
4. **C4 What search still cannot do:** NPU tiling for unqualified k (prefill
   M128/A16-C4 for k=2560/4096/2304) needs specialist register work and
   numerical qualification per k; search can at best pick among implemented
   tilings, not invent them.

## 4. Sequence and budget

| Phase | Weeks | Content | Gate |
|---|---|---|---|
| 0 | 0.5 | A1 driver-cost instrumentation; write the transferability checklist | numbers reproduce on ChatGLM/MiniCPM3 |
| 1 | 2 | A3 merge-general, A4 default-on, A2 placement planner; A6 rollout machinery | fresh model gets merge+placement+valid with no model code; both current models bit-exact and not slower |
| 2 | 2 | A5 host-fusion library; A7 regression matrix | standard-FFN model gets fusions without new code |
| 3 | 2-4 | B1/B2 codegen peephole + oracle | >=50% of codegen wins automatic; zero exactness failures |
| 4 | 2-3 | C1 autotune mode + recipe cache; C2 surrogate | new model: time-to-parity < 1 day of machine time |
| 5 | research | C3 compiler action-space extension; prefill NPU tiling (model-dependent) | parity on held-out model + first unqualified-k tiling |

## 5. Guardrails (non-negotiable)

- Bit-exactness is the acceptance criterion for every automatic change: same
  `generated_ids`, per-kernel max|diff|=0, oracle-first then hardware.
- No default-on change without a paired soak (temperatures recorded, >2 C start
  gap rejected) and a gate PASS artifact.
- Clock bucketing and the I/O-fragility rule (no builds/tests during hardware
  windows) stay in force.
- Driver constants are re-calibrated by a cheap startup probe, not hard-coded:
  the rknpu version can change the per-ioctl and switch costs.
- Model-specific predicates are allowed only for genuine structural differences
  (e.g. no rotary, different activation), never as a substitute for a generic
  pattern match.

## 6. What "fast for all future models" realistically means

- Track A removes the per-op driver/host overheads that cost 2-6 ms/token on
  6B-class decoders -> new models land at or near parity without work.
- Track B recovers the remaining scalar-codegen wins automatically.
- Track C1 turns the last model-specific tuning into a bounded overnight sweep.
- NPU prefill tiling for unqualified k remains specialist, per-model work (the
  one honest exception; e.g. MiniCPM3 prefill is blocked until then).

Bottom line: yes - improve the default path (Tracks A+B) so most of what we did
by hand becomes automatic, and later use a *guided, exactness-constrained*
search (C1/C2, then C3) for what remains. Do not expect plain beam search to
find these wins; give it the runtime action space and a correct cost model
first.
