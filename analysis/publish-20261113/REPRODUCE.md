# Reproducing the oNPU numbers — exact commands

**Purpose:** anyone with this board can re-derive every published number. No step requires
interpretation. Where a step needs root, it says so.

---

## 0. Machine state to check first

```bash
# /tmp is tmpfs on this host — never put work there
findmnt -no FSTYPE,SIZE /tmp

# disk: this box runs near-full; conversions need ~15 GB free
df -h /

# box must be free: single-owner rule for hardware runs
ls ~/oNPU/.hw-lock        # must be absent
free -g                   # ~15 GB total; a 4B soak holds ~9.6 GB RSS
```

**Clocks — REQUIRED before any timing claim.** Needs root, run manually:

```bash
sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh          # also: --check (report only), --status
```

Verify (this is the check that actually matters — `min_freq`, not just `max_freq`):

```bash
cat /sys/class/devfreq/fdab0000.npu/min_freq          # must be 1000000000
cat /sys/devices/system/cpu/cpufreq/policy6/scaling_cur_freq   # must be 2256000
cat /sys/class/devfreq/dmc/min_freq                   # must be 2112000000
```

Two traps, both measured:
- The NPU drops to **800 MHz under sustained load even with min==max** (the rknpu driver bypasses
  devfreq; there is no npu cooling device). Cost **≈0.3–0.5%**. **Do not reject a run for it** —
  group trials by the clock they *finished* at and compare within the bucket.
- **Pre-warm before a cold-start soak**, or the >2 °C start-gap gate rejects the pair.

---

## 1. Reproduce a oNPU-vs-local-RKLLM paired cohort (the authoritative Level-2 number)

```bash
cd ~/oNPU
python3 scripts/run_soak_coldstart.py --recipe <chatglm3|minicpm3> --pairs 3 --trials 5 --tokens 64
```

The script sets the full shipped env (see `RECIPES` in that file — the ChatGLM3 and MiniCPM3
`onpu_env` blocks are the recorded references). Protocol it enforces:
- prewarm the checkpoint page cache, then cooldown to the target before **each** arm
- both comparator passes run **before** the oNPU arm (15 GB RAM cannot hold 9.4 GB oNPU RSS +
  4.51 GB `.rkllm`, so an `rk_after` would start cold and is deliberately omitted)
- gate checker rejects: temperature gap >2 °C, any trial below 1 GHz, non-identical ids

Its output dir contains `p<n>-onpu/*.json`, `p<n>-rkllm/*.json`, `gate.json`, `soak.json`.

---

## 2. Reproduce the headline cohorts without re-running anything

```bash
# ChatGLM3-6B, both phases, same window (soak-v18)
python3 - <<'PY'
import json,glob,statistics
p=glob.glob('/home/orangepi/vlm-bench/rkllm-target-reproduction-20261106/runs/soak-v18-20261110/*.json')[0]
d=json.load(open(p))
for i,pr in enumerate(d['pairs'],1):
  o=pr['onpu']['raw']; r=pr['rkllm']['raw']
  print(i, round(o['median_first_token_ms'],1), round(r['median_first_token_ms'],1),
        round(o['median_decode_tps'],4), round(r['median_decode_tps'],4))
PY

# MiniCPM3-4B fp16-attention win (cohort-224828)
python3 -c "
import json
o=json.load(open('/home/orangepi/oNPU/analysis/minicpm3/prefill/cohort-224828/onpu/onpu.json'))
r1=json.load(open('/home/orangepi/oNPU/analysis/minicpm3/prefill/cohort-224828/rkllm/rk_before.json'))
r2=json.load(open('/home/orangepi/oNPU/analysis/minicpm3/prefill/cohort-224828/rkllm/rk_before2.json'))
print('oNPU ttft', o['median_first_token_ms'], 'decode', o['median_decode_tps'])
print('rival', r1['median_prefill_ms'], r2['median_prefill_ms'])
print('ids distinct:', len(set(o['trials'][0]['generated_ids'])))
"
```

Expected: ChatGLM3 prefill **1123.5 vs 1352.1** (0.831 ⇒ ≈1.20×), decode **5.1212 vs 5.0630**
(1.0115×); MiniCPM3 **1304.3 vs 1397.748 / 1392.293** (1.0701×), decode **6.160 vs 5.921/5.930**
(1.0400×), ids **4 distinct/64**.

---

## 3. Reproduce the exact-build LOSE (must stay in the record)

```bash
python3 -c "
import json,glob,statistics
for n in ('soak5-prefill-paired-20261111-164702','soak6-prefill-paired-20261112-000751'):
  o=[json.load(open(p))['median_first_token_ms'] for p in sorted(glob.glob(f'/home/orangepi/oNPU/analysis/minicpm3/prefill/{n}/p*-onpu/*backend*.json'))]
  r=[json.load(open(p)).get('median_prefill_ms') or json.load(open(p))['median_first_token_ms'] for p in sorted(glob.glob(f'/home/orangepi/oNPU/analysis/minicpm3/prefill/{n}/p*-rkllm/*.json'))]
  print(n, 'onpu', statistics.median(o), 'rkllm', statistics.median(r))
"
```

Expected: soak-v5 **1477.5 vs 1427.3**, soak6 **1466.1 vs 1403.0**.

---

## 4. Backend comparison — CPU and Mali

**tinygrad CPU on a real GGUF** (no NPU, safe):

```bash
cd ~/tinygrad
DEV=CPU ROCKCHIP_TEST=0 .venv/bin/python -m tinygrad.llm.cli \
  --model ~/vlm-bench/baseline-20261021/checkpoints/LFM2.5-VL-450M/LFM2.5-VL-450M-Q8_0.gguf \
  --no_chat_template --benchmark 64
```

Expected: prefill ~7588 ms; decode settles at **1.29 tok/s / 773 ms / 0.50 GB/s**.
(`--no_chat_template` is required — the bundled LFM template fails to parse in jinja2.)

**Mali OpenCL matmul roofline:**

```bash
cd ~/tinygrad && DEV=CL .venv/bin/python -c "
from tinygrad import Tensor, Device
import time
for n in (512,1024,2048):
  a=Tensor.rand(n,n,device='CL'); b=Tensor.rand(n,n,device='CL')
  for _ in range(3): (a@b).realize()
  Device['CL'].synchronize(); t=time.perf_counter()
  for _ in range(5): (a@b).realize()
  Device['CL'].synchronize()
  print(n, 'GFLOP/s', round(2*n**3/((time.perf_counter()-t)/5)/1e9,1))
"
```

Expected: **22.2 / 24.6 / 25.3 GF/s** (fp32, generic CL kernels; G610 MP4 @1 GHz ≈ 512 GF/s peak).
CPU reference from the same harness: **3.6 GF/s @512, 1.1 GF/s @1024**.

**llama.cpp CPU** — *not currently quotable on this box*. All four trees
(`ggml-org`, `alexinthesky`, `oRKLLM`, `Mojo24x7`) segfault on every model with exit 139 and empty
stderr, because `build/bin/libllama-cli-impl.so` (Oct 3) is older than `libggml-cpu.so` (Nov 13).
Fix by rebuilding that target, or a clean `cmake -S . -B build2`:

```bash
cd ~/rkllama/ggml-org_llama.cpp
cmake --build build --target llama-cli --parallel 3      # then re-test
# or clean:
# cmake -S . -B build2 -DLLAMA_BUILD_TOOLS=ON -DCMake_BUILD_TYPE=Release && cmake --build build2 --target llama-cli --parallel 3
```

**llama.cpp + Mali OpenCL** — not built; no Vulkan on this box at all:

```bash
# hardware: clinfo -> ARM Platform / Mali-LODX r0p0, 4 CUs @1000MHz, cl_arm_integer_dot_product_int8
# vulkan: NO loader (/usr/lib/aarch64-linux-gnu/libvulkan.so absent), NO headers, NO ICD, no panvk
cd ~/rkllama/ggml-org_llama.cpp
cmake -S . -B build-cl -DGGML_OPENCL=ON -DLLAMA_BUILD_TOOLS=ON -DCMAKE_BUILD_TYPE=Release
cmake --build build-cl --target llama-bench --parallel 3
```

Reality check before spending time on it: `ggml-opencl` is authored for **Adreno** and has **no
Mali-specific path** (`grep -ri mali ggml/src/ggml-opencl/` → 0 hits). The vendor blob is
`libmali-valhall-g610-g6p0-x11-wayland-gbm.so` (OpenCL only, no Vulkan ICD).

---

## 5. What each number is *not*

| number | do not claim |
|---|---|
| 1.087–1.465× vs published | that it is a controlled local experiment — published numbers are Level 1, cross-machine |
| 1.0701× MiniCPM3 prefill | that it is shippable — needs `ONPU_ATTN_FP16_NPU=1`, default-OFF, output diverges |
| 52× vs tinygrad CPU | that it is a competitor claim — CPU is the baseline, not a rival |
| Mali 25 GF/s | that the GPU is a viable engine — it is generic CL with no INT8 tiling |
| any llama.cpp number | anything at all, until the segfault is fixed |
