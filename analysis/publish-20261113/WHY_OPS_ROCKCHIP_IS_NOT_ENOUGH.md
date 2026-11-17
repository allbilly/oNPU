# Why `ops_rockchip.py` alone is not enough — and what we actually built

**Audience:** anyone publishing or reviewing the oNPU claim. Every measured number is traceable to
the tree or a named artifact; modelled bounds are labelled as such and are never presented as
measured improvements.

---

## 1. The question, stated precisely

tinygrad upstream has **no Rockchip NPU backend at all**. Verified:

```
$ git ls-tree origin/master tinygrad/runtime/ | grep -i rockchip
(no output)
```

So there are two separate claims to keep apart:

| claim | evidence |
|---|---|
| oNPU is "tinygrad plus a `ops_rockchip.py` device" | **false** — that device exists only in our fork, and by itself runs a generic interpreter loop over DRM submissions |
| oNPU is a **domain-knowledge layer** on top of a thin device | **true** — at the frozen decode-all source snapshot (`1107c67b`), the documented Rockchip scope has **149 Python/C files adding 23,267 lines** and 4 C++ tools adding 462; `ops_rockchip.py` itself is 656 lines. A wider `git diff --numstat` across every path containing `rockchip` gives 231 Python/C files / 34,140 added lines because it also picks up 80 test files, one autogen header and one `.c` file outside the three runtime scopes; the 149/23,267 figure is the conservative, reproducible scope used here. |

---

## 2. Sizes, measured from the tree

Counts below are from the frozen decode-all source commit
`1107c67b268ca3b7bee7f6b20b2de892046e54fe`, compared with `origin/master`. The scope is the
Rockchip device, support, kernel and `extra/rockchip` paths listed in §8; tests are not included.

| category | files | lines | what it is |
|---|---:|---:|---|
| **implementation** (`.py`, `.c`) | **149** | **23,267 added** | kernel/host/NPU orchestration and hand-written CPU kernels |
| **benchmark/quality tools** (`.cpp`) | **4** | **462 added** | helper programs, not runtime engine code |
| **evidence** (`.md`, `.json`) | **66** | **31,667 added** | measurement records — **not code** (57 `.md` + 9 `.json`) |
| **total added in these paths** | **219** | **55,396** | 149 implementation + 4 C++ tools + 66 evidence files |

The device remains a small part of the implementation:

| layer | lines | file |
|---|---:|---|
| the **device** (ioctl, DRM submit, buffer alloc) | **656** | `tinygrad/runtime/ops_rockchip.py` |
| NPU programming | **108 distinct register-address values** | `tinygrad/runtime/support/rockchip_int8.py` |
| model/kernel integration | **72 `custom_kernel(` call sites in 34 Rockchip kernel files** | `tinygrad/llm/kernels/rockchip_*.py` |
| configuration surface | **95 distinct `ONPU_*` names** | `tinygrad/` |

These are source-inventory counts at the named commit, not 95 independent or individually
successful optimizations. A `custom_kernel` call-site count is not a count of unique kernel
algorithms.

---

## 3. What the device alone can and cannot do

`ops_rockchip.py` gives you: open `/dev/dri/renderD*`, allocate buffers, submit one command buffer
per launch, read back. That is it. Everything that produces the win lives above it:

| capability | where it lives | why the device can't do it |
|---|---|---|
| **INT8 matmul on the NPU CNA** | `rockchip_int8.py` — **108 distinct register addresses**, written by hand (`0x1030` K·N, `0x1034` K, `0x1070` lhs, `0x4020` dst, …) | the NPU is programmed by *register fields*, not by an IR. `GGML`/tinygrad's codegen has no model of these registers, so no search can discover them |
| **graph capture & replay** | `rockchip_replay.py` (1,006 lines) | removes 171→113 ioctls/token; a device has no concept of "same graph as last token" |
| **weight placement across IOMMU domains** | `rockchip_bucketed.py` + `ONPU_BLOCK_DOMAIN_ORDER` | measured **111 → 4** domain switches/token; pure driver-level policy |
| **fused attention QK+softmax+PV** | `rockchip_attention.py`, `rockchip_causal_attention.c` | one kernel instead of three launches, with an exact-order CPU softmax |
| **MLA (MiniCPM3) unabsorbed path** | `rockchip_mla_*.py` | model-specific maths; generic codegen can't express it |
| **zero-copy NPU↔GPU FFN on Mali** | `rockchip_gpu.py` (476 lines) | the device knows DRM; OpenCL interop is above it |
| **quantize with rotation (Hadamard)** | `rockchip_hadamard.py` | numerically-specific; not a generic transform |

---

## 4. Why BEAM search cannot find these

`BEAM` in this fork is `tinygrad/codegen/opt/search.py:beam_search`. It generates schedule
variants using the configured `OptOps` actions and times the resulting compiled programs. It can
help tune kernels that are already expressible in that schedule representation. It does not search
over arbitrary hand-written NPU programs or end-to-end driver policy. Concretely:

- **The search operates on schedules of tensor ops.** The Rockchip CNA program is built from
  hand-written register fields and has its own tiling constraints (`m≤24576`, `k` depth limits,
  CBUF banks); BEAM's normal schedule actions do not synthesize or mutate that register program.
- **The winning transforms are not schedule transforms.** `ONPU_MERGE_SUBMITS=2` merges two
  *submits* into one ioctl by patching terminator instructions into a PC jump. `ONPU_BLOCK_DOMAIN_ORDER`
  reorders *which IOMMU domain a tensor lives in*. Neither is an `OptOp`; both are changes to
  **driver/queue structure**.
- **The search objective is not the whole request path.** BEAM measures candidate kernel runtimes,
  so it can observe memory cost for those candidates. It does not enumerate or optimize model-wide
  submit count, IOMMU attachment changes, weight placement, or the interaction of those choices.
- **The decisive driver cost was outside a kernel profile.** The 111 domain switches/token were
  found by reading `dmesg`; block-major placement reduced them to 4. That is a placement/ordering
  policy, not an `OptOps` schedule choice.
- **A flag count is not a search-space result.** The 95 `ONPU_*` names above include configuration
  and diagnostic controls; they are not 95 independent, measured performance levers.

---

## 5. Where the speed actually came from, ranked (measured)

| # | lever | measured effect | proof it's not noise |
|---|---|---|---|
| 1 | block-major weight placement (`ONPU_BLOCK_DOMAIN_ORDER`) | NPU phase 192.37 → **189.94 ms**; 111 → **4** domain switches/token | `dmesg \| grep -c "switch iommu domain"` before/after |
| 2 | submit merging (`ONPU_MERGE_SUBMITS=2`) | **−23…−36 µs per merged pair**; 171 → **113** submits/token | byte-identical output |
| 3 | group=16 fused GQA | **+2.43%** | 16× fewer KV re-reads |
| 4 | prepared INT8 QKV dequant+rope+KV-cache | **−0.6 ms/token** | one host launch instead of three |
| 5 | fused SwiGLU/down chain | **−0.9 ms/token** | byte-equal payloads |
| 6 | fast replay guard (`ONPU_REPLAY_FAST_VALID`) | `valid()` **0.425 → 0.0183 ms/token** | same verdict |
| 7 | vectorised Q8 embedding / gated activation | **+1.82% / +1.20%** | bit-exact |
| 8 | exp2 fast path | **+0.47%** | exactness proven first |

The levers above are **not additive**: each was measured in its own paired window, and later ones
were measured against stacks that already contained earlier ones. The only end-to-end trajectory
that can be quoted as a sum is ChatGLM3 decode **4.7711 → 5.1212 tok/s (+7.3%)**, with a recorded
cohort at each endpoint; do not add percentages across models or phases.

ChatGLM3 decode trajectory: **4.7711 → 5.1212 tok/s (+7.3%)**, all bit-exact.
MiniCPM3 decode: **5.3807 → 6.0195** (hb-v1, 1.0389× vs local rival).

---

## 6. What headroom is measured, and what is only modelled?

| phase / candidate | evidence and remaining headroom |
|---|---|
| ChatGLM3 decode | A measured profile streamed **5.9916 GB at 30.88 GB/s**, 91.4% of the **33.79 GB/s** LPDDR ceiling. A measured submit fit gave a **31.95 GB/s** asymptote and **34.8 µs** fixed cost per submit (R²=0.9998). The remaining **10.2 ms** to the bus ceiling is a **modelled bound**, not a measured gain. SDK-style tiling was measured as a null; no faster NPU result is claimed. |
| MiniCPM3 exact-build prefill | It loses by **+64.7…+183.7 ms** across five strict-bucket cohorts. A separate native-replay profile measured a **~462 ms NPU phase** and **553 ms CPU MLA attention**; these are profile attribution, not a same-cohort decomposition of the paired timing result. A bit-exact 128-row K-split added **150 ms** of NPU time, and extending the existing SDK path did not produce a valid faster run. The measured remaining candidates are host-side row-paired attention **−95 ms**, `E_*` layouts **~−55**, f16→f32 cast fold **~−39**, value-rowmajor+row-fold **~−35**, and quant reuse **−11**. They are separate measurements; **overlap must be measured, never summed**. |
| MiniCPM3 experimental FP16-attention prefill | **1.0701×** timing win against the local rival; the 1180-submit runtime signature matches the FP16 hook, but the raw environment flag is not recorded. Default-OFF and not quality-qualified: output divergence remains post-prefill with cause **UNIDENTIFIED**. It is a measured timing change, not evidence that a quality-safe faster NPU kernel exists. |
| NPU 800 MHz drop | The rknpu driver can lower the NPU clock under thermal load despite userspace min=max. Userspace cannot prevent it; compare trials within the same finishing-clock bucket. |

---

## 7. Backend comparison — what the evidence supports

The current model-level speed case is oNPU versus RKLLM, with local paired receipts where
available and published-table comparisons kept separate; see
[`SCOREBOARD.md`](../scoreboard-20261113/SCOREBOARD.md). The exact-FP32 MiniCPM3 build loses
prefill. The experimental FP16 timing is supported by the run's path-specific submit signature,
but its environment flag is not serialized and its output divergence remains unexplained.

No quality/provenance-qualified oNPU-versus-tinygrad-CPU, tinygrad-Mali, llama.cpp-CPU, or
llama.cpp-Mali **speed claim** is approved. An exploratory exact-ID LFM workload set now exists at
`analysis/backend-matched-20261113/`; it records three timing trials per available engine and a
llama.cpp/Mali runtime device-list receipt. The oNPU output diverges at token 9, precision differs,
and some per-run clock/hash/source metadata is absent, so its ratios remain timing-only. The runtime
receipt reports that the checked llama.cpp build rejects the Mali device; no Mali model timing exists.
See
[`BACKEND_COMPARISON.md`](BACKEND_COMPARISON.md); do not infer model performance from source
inspection or operator benchmarks.

---

## 8. Reproducibility contract

Every claim above is re-derivable from:

| thing | command / path |
|---|---|
| upstream has no Rockchip runtime | `git ls-tree origin/master tinygrad/runtime/ | grep -i rockchip` (no output) |
| source/evidence counts | `git diff --numstat origin/master...codex/freeze-tg-decode-all-20261113 -- tinygrad/runtime/ops_rockchip.py tinygrad/runtime/support/rockchip* tinygrad/llm/kernels/rockchip* extra/rockchip/*` → **149 Python/C files, 23,267 added lines; 4 C++ tools, 462** |
| NPU register-address values | `git show codex/freeze-tg-decode-all-20261113:tinygrad/runtime/support/rockchip_int8.py | grep -oE '0x[0-9a-f]{4}' | sort -u | wc -l` → **108** |
| `custom_kernel` call sites | `git grep -n -F 'custom_kernel(' codex/freeze-tg-decode-all-20261113 -- tinygrad/llm/kernels | grep '/rockchip' | wc -l` → **72 call sites in 34 files** (`... | cut -d: -f2 | sort -u | wc -l` → 34) |
| `ONPU_*` source names | `git grep -h -o -E 'ONPU_[A-Z0-9_]+' codex/freeze-tg-decode-all-20261113 -- tinygrad/ | sort -u | wc -l` → **95** |
| BEAM action space and timing | `tinygrad/codegen/opt/search.py` → `get_kernel_actions`, `beam_search`, `_time_program` |
| measured/modelled decode bound | `~/oNPU/progress.md` §§4, 8; 10.2 ms to the bandwidth ceiling is modelled, and SDK-style tiling did not produce a measured gain |
| MiniCPM3 prefill attribution | `~/oNPU/analysis/minicpm3/prefill/PREFILL_DECOMPOSITION_CURRENT.md`, `K128_REJECTED.md`, and `SDK_EXTENSION_REJECTED.md`; profile decomposition is separate from paired cohorts |
| cohorts and scorecard | `~/oNPU/analysis/scoreboard-20261113/SCOREBOARD.md` and its named receipts |
