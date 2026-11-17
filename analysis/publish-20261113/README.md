# Publish pack — oNPU vs RKLLM

**Scoped timing claims are supported; the portfolio-wide pack is not release-ready:** 16 official
scoreboard rows still use Nov-4 measurements. Qwen2 and Qwen2.5 now have exact-128 standalone
retimes; only TinyLLAMA's newer app-API retime remains non-qualifying. No model has independent
quality sign-off.
An exploratory exact-ID LFM workload bundle is retained at
[`../backend-matched-20261113/`](../backend-matched-20261113/). It includes three CPU and Mali
trials, three llama.cpp CPU trial logs, an oNPU cohort, and a llama.cpp/Mali device-list receipt.
This is **not** a quality/provenance- or timing-boundary-qualified speed comparison: the oNPU stream
diverges at token 9, precision paths differ, tinygrad's no-warmup trials include first-call JIT while
oNPU has three warmups, configured context capacities differ (512/768/4096), and the llama exact-run
logs omit per-trial clocks and checkpoint hash.
The separate llama-bench build receipt and current tinygrad checkout do not recover the missing exact-run
provenance fields.
Older descriptive runs (including tinygrad CPU at DDR 528 MHz) remain separate; do not mix their
numbers with the exact-ID bundle.

| file | answers |
|---|---|
| `WHY_OPS_ROCKCHIP_IS_NOT_ENOUGH.md` | why the claim "tinygrad + a device file" is false: at frozen source commit `1107c67b`, 149 Python/C files add 23,267 lines and 4 C++ tools add 462; the device file is 656 lines. That snapshot has 108 distinct register-address values, 72 `custom_kernel` call sites, and 95 `ONPU_*` names (not 95 independently validated wins). BEAM's schedule search and measured/modelled headroom are distinguished. |
| `../../analysis/scoreboard-20261113/SCOREBOARD.md` | the 21-model table with historical/current evidence distinguished, stale rows, local vs published results, LFM discrepancy, and quality status |

## Status of each backend number

| backend | value | status |
|---|---|---|
| **oNPU NPU** (LFM2.5-VL 450M) | **67.59 tok/s**, 70.13 ms prefill | MEASURED, cohort on disk |
| oNPU NPU (ChatGLM3-6B) | 5.1212 tok/s, 1123.5 ms | MEASURED, `soak-v18` |
| oNPU NPU (MiniCPM3-4B, shipped exact build; decode) | 6.0195 vs local RKLLM 5.8260 tok/s | MEASURED, paired median ratio 1.0389; 3/3 pairs ahead; reference IDs bit-exact |
| oNPU NPU (MiniCPM3-4B, experimental FP16 path) | 6.160 tok/s, 1304.3 ms | MEASURED experimental-path timing; 1180-submit signature matches the FP16 hook; environment flag not serialized; output diverges |
| **tinygrad CPU** | exploratory LFM exact-ID run: median **73.54 s prefill / 1.19 tok/s** | same prompt IDs, model hash, and recorded clock samples as the oNPU/tinygrad Mali receipts; configured context capacity 4096; each no-warmup run includes first-call JIT while oNPU has three warmups; output differs from oNPU at token 9; source revision absent and not recoverable from retained receipts |
| **tinygrad Mali-OpenCL** | exploratory LFM exact-ID run: median **25.54 s prefill / 3.89 tok/s** | same prompt IDs, model hash, and recorded clock samples as the oNPU/tinygrad CPU receipts; configured context capacity 4096; each no-warmup run includes first-call JIT while oNPU has three warmups; different precision path; output differs from oNPU at token 9; source revision absent and not recoverable from retained receipts |
| **llama.cpp CPU** | exploratory LFM exact-ID run: median **304.52 ms / 61.96 tok/s** | exact-ID trial logs use configured context capacity 768 but omit per-run clocks and checkpoint hash; the separate llama-bench `0893ec9` build receipt does not establish exact-run provenance; timing boundaries are not qualified; output differs from oNPU at token 9 |
| **llama.cpp Mali OpenCL** | no model timing | `analysis/backend-matched-20261113/mali-list-devices.txt` is a runtime receipt: the checked build logs `unsupported GPU 'Mali-LODX r0p0'` and lists no devices |

## The one-line answer

The current evidence does **not** support a quality/provenance- or timing-boundary-qualified
oNPU-versus-llama.cpp/tinygrad CPU or Mali speed claim. An exact-ID LFM timing set exists, but
tinygrad includes first-call JIT in the no-warmup trials while oNPU has three warmups; the output
streams diverge at token 9, precision paths differ, and some per-engine provenance is absent. See
`analysis/backend-matched-20261113/`; do not infer quality from its timing ratios. The scoreboard also does **not** establish a current
21/21 win: 16 official rows are stale, TinyLLAMA's newer API retime misses the official prompt length, and quality
remains unqualified. MiniCPM3's local RKLLM receipt has conflicting sampling metadata; its measured
timing is not a claim of sampling or output parity.

**The minimum defensible sentence is:** *oNPU beats a locally reproduced RKLLM on LFM2.5-VL
(1.479× prefill / 1.238× decode) and ChatGLM3-6B (1.203× / 1.0115×), and on MiniCPM3-4B decode
only (1.0389× paired median, shipped exact build). MiniCPM3 prefill does not win on that shipped
build; the 1.0701× prefill timing exists only on a default-OFF fp16 build whose output diverges for
an unidentified reason.*
