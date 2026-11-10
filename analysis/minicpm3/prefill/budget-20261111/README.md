# Where the remaining ~135 ms must come from (measured budgets, 2026-11-11)

Target: beat local RKLLM in a paired soak. RKLLM's observed range in soak v2 was **1417–2109 ms**
(median 1529); oNPU is **1543–1566 ms**. A robust win therefore needs oNPU ≈ **≤1420 ms**, i.e.
~**−135 ms** from the current 1552.6 ms median.

## Current label budget (five-lever config, `arms/RFPOOL-A` profile, prefill, label sum 1557 ms)

| item | ms | calls | note |
|---|---:|---:|---|
| `CPU:rockchip_cpu_mla_fused_attn` | 467 | 62 | qk 239 / pv 147 / softmax 126 (attn3-b component split); qk at **38 % of the 2.00-FMLA/cycle A76 roofline** ⇒ issue-bound |
| `CPU:rockchip_cpu_mla_projection` | 258 | 124 | absorbed query+value projection |
| `ROCKCHIP:rockchip_int8_64_12288_2560` (+`:1` sibling) | 212 | 104+20 | NPU matmul (not host; part of the 465 ms NPU share) |
| `CPU:rockchip_int8_swiglu_pack` | 77 | 62 | dequant+activation+quantize in one kernel |
| `CPU:rockchip_quantize` | 46 | 438 | after quant-share (was 58/562) |
| `CPU:rockchip_dequantize` | 34 | 314 | after residual fold (was 40/376) |
| `CPU:E_28toks2A256029` | 24 | 123 | ffn residual adds (unfused form) |
| `CPU:E_128_640_4` | 24 | 248 | attention-side residual adds (not folded — see b4 note) |
| copies | 52 | 1558 | 780+520+154+104 |
| rmsnorm / query_head / other E_* | 48 | | |
| NPU labels (all ROCKCHIP) | 465 | | 30 % of the phase |

## Closed levers (measured negatives — do not retry)

- **8-unit qk blocking**: impossible — 32 M4 accumulators cannot be resident in armv8's 32 v-regs;
  the only load-ratio-improving shape spills every c iteration (attn6, `../attn6/`).
- **8-column weighted value / vectorised softmax max**: bit-exact but ≤1 % (attn-round4).
- **Pointer-increment addressing**: −1 %, inside noise; LLVM already strength-reduces (attn7).
- **Compact packed stride**: +8.5 % slower (K re-read is not the qk bottleneck).
- **Projection branch hoisting**: lost to row-pointer spills (+2…+6 % / −4 %).
- **Mixed exact/FP16 attention**: still degenerate and 2× slower (hybrid-exact-fp16).
- **`ONPU_SHARED_HOST_POOL=1`**: slower than per-call dispatch at this granularity (RFPOOL-C).
- **NPU sysfs `load`** reads 100 % throughout an arm ⇒ cannot be used to prove idle gaps
  (`../npu-load-during-prefill.md`).

## Honest expectation for the remaining levers

| candidate | plausible ms | status |
|---|---:|---|
| Attention-site residual fold (the 62 unfused sites) | 15–25 | diagnosis in progress (host-fuse) |
| Projection kernel: true-efficiency audit → potential fold/tiling | 0–25 | audit in progress (host-attn) |
| SwiGLU pack traffic/vectorisation | 0–20 | audit queued |
| Quantize further structural dedupe | 5–15 | needs another sharing opportunity |
| Copy reduction (1558 copies / 52 ms) | 5–10 | not yet investigated |
| Attention qk issue-slot reduction (fixed 16 accs) | 0–20 | several attempts already negative |

Sum of plausible wins: **25–110 ms** — i.e. reaching parity (~1420 ms) is plausible but **not
guaranteed** on the bit-exact path; the measured floor for this stack is the 465 ms NPU phase plus
~1000 ms of host work. This budget sheet exists so the next round does not chase closed levers.
