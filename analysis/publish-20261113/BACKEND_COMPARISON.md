# Backend comparison — provisional report, 2026-11-13

**INTERNAL — HOLD FROM RELEASE.** An exploratory exact-ID LFM timing set exists, but no
quality/provenance-qualified cross-backend speed claim is approved. `analysis/backend-matched-20261113/` contains three-trial receipts for
oNPU, tinygrad CPU/Mali, and llama.cpp CPU, plus a llama.cpp/Mali runtime device-list receipt. The
oNPU and tinygrad receipts record matching prompt IDs, checkpoint SHA, and clock samples; llama
exact-run text omits per-trial clocks and checkpoint hash, and tinygrad receipts omit source revision.
The separate llama-bench receipt's build metadata does not establish exact-run provenance; the missing
llama and tinygrad fields are not recoverable from the retained exact-run artifacts. The runners also
configure different context capacities (oNPU 512, llama.cpp 768, tinygrad CPU/Mali 4096); only prompt
IDs and token budget match.
Tinygrad's no-warmup trials include first-call JIT while oNPU has three warmups, so the timing
boundaries are not qualified. llama.cpp CPU and tinygrad CPU/Mali streams agree, while oNPU diverges
at token 9; precision paths also differ. Treat the derived ratios as exploratory evidence, not a
quality result, matched-boundary speed claim, or portfolio claim. Source inspection also shows that
the llama.cpp prompt timer covers only `llama_decode` plus synchronization and excludes its first
argmax, while oNPU's first-token timer wraps `model.generate` through the first yielded token; the
llama runner has no request warmup, versus three oNPU warmups. The llama-specific boundary mismatch
is detailed in `../backend-matched-20261113/README.md`.

---

## 1. The table

| backend | model | prefill / decode | evidence status |
|---|---|---|---|
| **oNPU / NPU** | LFM2.5-VL 450M Q8_0 | **70.13 ms / 67.59 tok/s** | separate production-profile cohort used for published/local RKLLM comparisons; not the exact-ID backend set below |
| **oNPU / NPU** | LFM2.5-VL 450M Q8_0 | **71.434040 ms / 66.656000 tok/s** | exact-ID backend set; three warmups + three measured trials; timing-only exploratory, and the basis of the cross-backend arithmetic below |
| **llama.cpp / CPU** | LFM2.5-VL 450M Q8_0 | **304.523 ms / 61.957 tok/s** | Exact-ID set; 128 prompt IDs and 64 outputs. Per-trial clock and checkpoint hash are absent and not recoverable from retained receipts; separate llama-bench build metadata does not establish exact-run provenance; timing boundary is not qualified; output differs from oNPU at token 9 |
| **tinygrad / CPU** | LFM2.5-VL 450M Q8_0 | **not a matched model ratio** | old tinygrad CPU runs exist for this checkpoint (`docs/benchmark-lfm450-options-models-v1-lfm25-vl-450m-1-control.json` 59.88 tok/s decode; `...-narrow-cbuf-models-v1-*-candidate.json` up to 61.55 tok/s), but all report **DDR 528 MHz** and `model_speed_qualified: false`, with a different timing boundary and source epoch; they are not a paired comparison |
| **tinygrad / CPU** | LFM2.5-VL 450M Q8_0 | **73,537.114 ms / 1.190538 tok/s** | Exact-ID set; matching prompt/hash/clocks in raw JSON; `--no-warmup` includes first-call JIT while oNPU has three warmups; source revision absent and not recoverable from retained receipts; output differs from oNPU at token 9 |
| **tinygrad / Mali OpenCL** | LFM2.5-VL 450M Q8_0 | **25,542.139 ms / 3.889923 tok/s** | Exact-ID set; matching prompt/hash/clocks in raw JSON; `--no-warmup` includes first-call JIT while oNPU has three warmups; FP16 path and tinygrad source revision absent and not recoverable from retained receipts; output differs from oNPU at token 9 |
| **llama.cpp / Mali OpenCL** | — | **no model timing** | Runtime receipt `analysis/backend-matched-20261113/mali-list-devices.txt` logs `unsupported GPU 'Mali-LODX r0p0'` and lists no devices |
| **oNPU / NPU** | Qwen3.5 0.8B Q8_0 | 427.96 ms / 30.94 tok/s | scoreboard row is STALE-Nov4 |
| **llama.cpp / CPU** | Qwen3.5 0.8B Q8_0 | **not established** | No matching llama-bench receipt found |
| **tinygrad / CPU** | Qwen3.5 0.8B Q8_0 | **not established** | no matching CPU model-run receipt found |
| **oNPU / NPU** | Qwen2 0.5B Q8_0 | 141.62 ms / 48.78 tok/s | scoreboard row is STALE-Nov4 (not a current matched measurement) |
| **tinygrad / Mali OpenCL** | Qwen2 0.5B Q8_0 | **10.21 tok/s decode / 1.28 s TTFT** | `docs/benchmark-results.json` — measured FP16 OpenCL baseline; no matched oNPU pair, no quality sign-off |
| **tinygrad / Mali OpenCL** | ChatGLM3 6B Q8_0 | **1.51 tok/s decode / 300.8 s TTFT** | `docs/benchmark-results.json` — measured FP16 OpenCL baseline; no matched oNPU pair, no quality sign-off; it is **not** the oNPU NPU result |
| **tinygrad / Mali OpenCL** | MiniCPM3 4B Q8_0 | **0.19 tok/s decode / 388.8 s TTFT** | `docs/benchmark-results.json` — measured FP16 OpenCL baseline; no matched oNPU pair, no quality sign-off; it is **not** the oNPU NPU result |
| **tinygrad / Mali OpenCL** | Qwen3.5 0.8B Q8_0 | **4.54 tok/s decode / 2.74 s TTFT** | `docs/benchmark-results.json` — measured FP16 OpenCL baseline, but the oNPU side is STALE-Nov4 and no paired run exists |

### Exploratory arithmetic on median timings (not publishable speed ratios)

| pair | prefill ratio | decode ratio |
|---|---:|---:|
| oNPU vs llama.cpp CPU (LFM exact-ID set) | **4.263× arithmetic only** | **1.076× arithmetic only** |
| oNPU vs tinygrad CPU (LFM exact-ID set) | **1029× arithmetic only** | **56.0× arithmetic only** |
| oNPU vs tinygrad Mali (LFM exact-ID set) | **357.6× arithmetic only** | **17.1× arithmetic only** |
| oNPU vs RKLLM published (LFM) | **1.465×** | **1.087×** |

The first three rows divide recorded medians; their timing boundaries, contexts, provenance, and/or
output quality are not matched. They are diagnostic arithmetic, **not publishable speed ratios**.
The RKLLM published-table ratios are a separate comparison and do not fix the cross-backend gaps.

---

## 2. What each number means, and what it does not

| claim | verdict |
|---|---|
| "these exploratory ratios establish an approved speed win" | **false** — timing boundaries differ (tinygrad includes first-call JIT; oNPU is warmed), output streams diverge at token 9, precision paths differ, and per-run provenance is incomplete |
| "oNPU is faster than llama.cpp CPU on these models" | **not qualified** — one LFM exact-ID timing set exists; per-trial llama clock/checkpoint provenance is absent and unrecoverable from retained receipts, and Qwen3.5 has no matching receipt |
| "tinygrad CPU/Mali model ratios are quality-qualified" | **not qualified** — an LFM exact-ID timing set exists, but output diverges from oNPU and source revisions are absent and unrecoverable from retained receipts |
| "the checked llama.cpp OpenCL build supports Mali" | **false for this build** — the runtime device-list receipt reports unsupported GPU and no devices; this is not proof about every build |
| "Mali helps tinygrad at model level" | **not established** — no independent quality sign-off; the measured paths differ in precision and output |
| "Mali matmul is fast" | no operator result is cited here because its raw command receipt and provenance are not bundled; in any case, an operator result would not establish model throughput |

---

## 3. What the inspected llama.cpp OpenCL source says about Mali

In the inspected source, the default device classifier recognizes Adreno/Qualcomm and Intel. For
other GPU families it logs “unsupported GPU” and returns false (`ggml-opencl.cpp:7967–7990`):

```c
// ggml/src/ggml-opencl/ggml-opencl.cpp:7976-7990
if (strstr(dev_ctx->device_name, "Adreno") || strstr(dev_ctx->device_name, "Qualcomm") ||
    strstr(dev_ctx->device_version, "Adreno")) {
    dev_ctx->gpu_family = GPU_FAMILY::ADRENO;
} else if (strstr(dev_ctx->device_name, "Intel")) {
    dev_ctx->gpu_family = GPU_FAMILY::INTEL;
} else {
    GGML_LOG_WARN("ggml_opencl: unsupported GPU '%s'.\n", dev_ctx->device_name);
                    return false;                       // unlisted family rejected by this source
}
```

This supports the narrow statement that the inspected classifier rejects a Mali device not matching
those names. The claimed successful build and runtime transcript have no attached receipt, so this
does not establish what a particular binary did, prove that all llama.cpp versions reject Mali, or
show that upstream cannot be extended.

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

# the existing descriptive baselines (same 128 in / 64 out / ctx512 protocol, 3 warmups + 3 runs)
python3 - <<'PY'
import json
d=json.load(open('/home/orangepi/oNPU/docs/benchmark-results.json'))
for name in ('LFM2.5-VL/450M','Qwen2/0.5B','TinyLLAMA/1.1B','Qwen2.5/1.5B','Qwen3.5/0.8B'):
    v=d[name]
    print(name, v['device'], v['precision'], v['ttft_ms'], v['decode_tps'], v['report_sha256'])
print('reports are named next to each row; check their sha256 before quoting')
PY

# llama.cpp OpenCL source inspection only; no completed build/runtime receipt is attached
cd ~/rkllama/ggml-org_llama.cpp
cmake -S . -B build-cl -DGGML_OPENCL=ON -DLLAMA_BUILD_TOOLS=ON -DCMAKE_BUILD_TYPE=Release
cmake --build build-cl --target llama-bench --parallel 3
./build-cl/bin/llama-bench --list-devices        # capture output as a receipt before making a runtime claim
```
