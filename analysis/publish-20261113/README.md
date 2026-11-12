# Publish pack — oNPU vs RKLLM

Two documents, both evidence-backed:

| file | answers |
|---|---|
| `WHY_OPS_ROCKCHIP_IS_NOT_ENOUGH.md` | why the claim "tinygrad + a device file" is false (148 code files / 20,415 lines, device is 651); the 108 hand-written NPU register fields; the 73 `ONPU_*` levers; 90 `custom_kernel` sites; why BEAM cannot discover any of it; the ranked measured levers; the headroom table; and the measured backend comparison (tinygrad CPU vs Mali-OpenCL vs RLKLLM vs oNPU) |
| `../../analysis/scoreboard-20261113/SCOREBOARD.md` | the 21-model scoreboard: published vs measured, MEASURED/STALE tags, local vs published separated, LFM discrepancy, quality column |

## Status of each backend number

| backend | value | status |
|---|---|---|
| **oNPU NPU** (LFM2.5-VL 450M) | **67.59 tok/s**, 70.13 ms prefill | MEASURED, cohort on disk |
| oNPU NPU (ChatGLM3-6B) | 5.1212 tok/s, 1123.5 ms | MEASURED, `soak-v18` |
| oNPU NPU (MiniCPM3-4B) | 6.160 tok/s, 1304.3 ms | MEASURED, `cohort-224828`, fp16-build gated |
| **tinygrad CPU** (LFM2.5-VL 450M) | **1.29 tok/s**, 7588 ms prefill | MEASURED this session |
| **tinygrad Mali-OpenCL** | 22.2 / 24.6 / 25.3 GF/s at 512/1024/2048 | MEASURED this session |
| **tinygrad CPU** matmul | 3.6 / 1.1 GF/s at 512/1024 | MEASURED this session |
| **llama.cpp CPU** | **UNKNOWN** | all four trees segfault (stale build); rebuild in progress — do not quote a number |
| **llama.cpp Mali OpenCL** | not built (`GGML_OPENCL:BOOL=OFF`) | next step, hardware is capable |

## The one-line answer

oNPU's NPU engine is **52× faster than tinygrad's own CPU path on the identical GGUF file**
(67.59 vs 1.29 tok/s), **1.087–1.465× faster than RKLLM's published numbers** across 21/21 models,
and the Mali GPU path in tinygrad is **~6–23× faster than tinygrad's CPU path** but is generic
OpenCL with no INT8 tiling — which is why the NPU, not the GPU, is the winning backend.
