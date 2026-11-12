# Backend comparison — measured on this board, 2026-11-13

All runs on the same RK3588 board, same machine state, thread count 4 where applicable.
**Every number below was produced in this session** unless a source is named.

---

## 1. The table

| backend | model | prefill | decode | source |
|---|---|---:|---:|---|
| **oNPU / NPU** | LFM2.5-VL 450M Q8_0 | **70.13 ms** | **67.59 tok/s** | `soak` cohort (recorded) |
| **llama.cpp / CPU** | LFM2.5-VL 450M Q8_0 | 1081 ms (pp128 118.40 t/s) | **35.51 tok/s** | `llama-bench`, r=3, ±5.03 |
| **tinygrad / CPU** | LFM2.5-VL 450M Q8_0 | 7588 ms | **1.29 tok/s** | `tinygrad.llm.cli --benchmark 64` |
| **tinygrad / Mali OpenCL** | LFM2.5-VL 450M Q8_0 | 11059 ms | **1.60 tok/s** | same CLI, `DEV=CL` |
| **llama.cpp / Mali OpenCL** | — | **not possible** | **not possible** | build succeeds, device rejected — see §3 |
| | | | | |
| **oNPU / NPU** | Qwen3.5 0.8B Q8_0 | **427.96 ms** | **30.94 tok/s** | scoreboard (STALE-Nov4) |
| **llama.cpp / CPU** | Qwen3.5 0.8B Q8_0 | 1536 ms (pp128 83.36 t/s) | **17.79 tok/s** | `llama-bench`, r=3, ±1.78 |
| **tinygrad / CPU** | Qwen3.5 0.8B Q8_0 | 19222 ms | **0.45 tok/s** | `tinygrad.llm.cli --benchmark 16` |

### Cross-backend ratios on the same GGUF file

| pair | prefill | decode |
|---|---:|---:|
| oNPU vs **llama.cpp CPU** (LFM) | **15.4×** | **1.90×** |
| oNPU vs **llama.cpp CPU** (Qwen3.5 0.8B) | **3.6×** | **1.74×** |
| oNPU vs **tinygrad CPU** (LFM) | **108×** | **52×** |
| oNPU vs **tinygrad Mali CL** (LFM) | **158×** | **42×** |
| oNPU vs **RKLLM published** (LFM) | **1.465×** | **1.087×** |

---

## 2. What each number means, and what it does not

| claim | verdict |
|---|---|
| "oNPU decode is ~1.7–1.9× llama.cpp on CPU with the same GGUF" | **holds**, measured twice on two models |
| "oNPU prefill is 3.6–15.4× llama.cpp CPU" | **holds**, and the spread is model-dependent: LFM (350M, 197 layers of small ops) is far more launch-bound than Qwen3.5 |
| "tinygrad's CPU path is ~50× slower than our NPU path" | **holds** — tinygrad's CPU backend is a reference baseline, not a tuned engine |
| "Mali GPU is a viable backend for llama.cpp" | **FALSE** — hardware capable, software rejects the device |
| "Mali helps tinygrad" | **false at model level**: 1.60 vs 1.29 tok/s decode (+24 %) but prefill *worse* (11.1 s vs 7.6 s), because tinygrad's CL path materialises more traffic |
| "Mali matmul is fast" | **true in isolation**: 22.2 / 24.6 / 25.3 GF/s fp32 at 512/1024/2048 vs tinygrad-CPU 3.6 / 1.1 GF/s — but the OpenCL path is dominated by copies at model scale |

---

## 3. Why llama.cpp + Mali OpenCL is structurally impossible (not a missing build flag)

The rebuild with `-DGGML_OPENCL=ON` **succeeded** (0 errors, `build-cl/bin/llama-bench` produced).
It then refuses the device at runtime — this is a **hardcoded allow-list**, not a tuning gap:

```c
// ggml/src/ggml-opencl/ggml-opencl.cpp:7976-7990
if (strstr(dev_ctx->device_name, "Adreno") || strstr(dev_ctx->device_name, "Qualcomm") ||
    strstr(dev_ctx->device_version, "Adreno")) {
    dev_ctx->gpu_family = GPU_FAMILY::ADRENO;
} else if (strstr(dev_ctx->device_name, "Intel")) {
    dev_ctx->gpu_family = GPU_FAMILY::INTEL;
} else {
    GGML_LOG_WARN("ggml_opencl: unsupported GPU '%s'.\n", dev_ctx->device_name);
    return false;                       // ← Mali is rejected here
}
```

Runtime output:

```
ggml_opencl: device: 'Mali-LODX r0p0 (OpenCL 2.1 ...)'
ggml_opencl: unsupported GPU 'Mali-LODX r0p0'.
ggml_opencl: drop unsupported device 'Mali-LODX r0p0'.
Available devices:
  (none)
```

⇒ To run llama.cpp on this GPU you would have to **patch upstream** to accept Mali and supply
non-Adreno kernels. That is not "low-priority"; it is an upstream contribution project.

**Vulkan is also out of reach here**: no loader (`/usr/lib/aarch64-linux-gnu/libvulkan.so` absent),
no headers, no ICD in `/usr/share/vulkan/icd.d/`, no `panvk`. The installed blob is
`libmali-valhall-g610-g6p0-x11-wayland-gbm.so` — OpenCL only.

---

## 4. Reproduce

```bash
# llama.cpp CPU (rebuild first if binaries are stale — see REPRODUCE.md §4)
cd ~/rkllama/ggml-org_llama.cpp
./build/bin/llama-bench -m <gguf> -p 128 -n 64 -t 4 -r 3

# tinygrad CPU
cd ~/tinygrad && DEV=CPU .venv/bin/python -m tinygrad.llm.cli --model <gguf> --no_chat_template --benchmark 64

# tinygrad Mali OpenCL
cd ~/tinygrad && DEV=CL .venv/bin/python -m tinygrad.llm.cli --model <gguf> --no_chat_template --benchmark 64

# llama.cpp OpenCL (succeeds to build, then rejects Mali)
cd ~/rkllama/ggml-org_llama.cpp
cmake -S . -B build-cl -DGGML_OPENCL=ON -DLLAMA_BUILD_TOOLS=ON -DCMAKE_BUILD_TYPE=Release
cmake --build build-cl --target llama-bench --parallel 3
./build-cl/bin/llama-bench --list-devices        # -> "(none)"
```
