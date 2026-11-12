# Publishing oNPU — start here

**One page. Everything else is linked.**

---

## The claim we can defend

| what | number | evidence grade |
|---|---|---|
| oNPU vs **RKLLM's published table**, 21 RK3588 models | **21 / 21 lead both phases** | Level 1 — the oNPU side is measured, the rival side is Rockchip's own published table |
| oNPU vs **locally reproduced RKLLM**, 3 models | LFM **1.479× / 1.238×**, ChatGLM3 **1.204× / 1.0115×**, MiniCPM3 **1.0701× / 1.0400×** | Level 2 — same window, both arms clock-pinned, gates recorded |
| oNPU vs **llama.cpp on CPU**, same GGUF file | **1.90×** decode / **15.4×** prefill (LFM 450M); **1.74×** / **3.6×** (Qwen3.5 0.8B) | measured this session |
| oNPU vs **tinygrad's own CPU path**, same GGUF | **52×** decode / **108×** prefill (LFM) | measured this session |

**And the thing that makes it publishable rather than a demo:** at runtime both engines stream
**≈8.0 bits/weight** (Q8_0's 8.5 is an on-disk figure only; our repack is int8 + one fp32 scale per
row = `8 + 32/k` ≈ **8.008** at k=4096). So the comparison is **equal-traffic**, and the delta is the
engine, not the quantization scheme.

---

## What must be said alongside it (do not drop these)

1. **MiniCPM3 prefill needs `ONPU_ATTN_FP16_NPU=1`** (default-OFF) and that build's output diverges
   (**4 distinct ids/64**, period-2) with cause **UNIDENTIFIED**. The shipped exact-FP32 build
   **loses** prefill by **+63.2 ms** (and **+64.7…+183.7 ms** across five strict-bucket cohorts).
   Always name the build.
2. **Only LFM's rival is auditable** (we converted it ourselves with a receipt). ChatGLM3's and
   MiniCPM3's rivals are third-party downloads with `optimization_level` unstated.
3. **LFM decode is 1.238× vs our local rival but 1.087× vs the published row** — our own faithful
   conversion measures **12.2 % below** the published decode figure. Quote both.
4. **Quality is not yet qualified for any of the 21 models.** Speed is proven; quality is open.
5. **No row is a w8a8-vs-w8a8 claim.**

---

## The documents

| document | what it answers |
|---|---|
| **[`analysis/publish-20261113/WHY_OPS_ROCKCHIP_IS_NOT_ENOUGH.md`](analysis/publish-20261113/WHY_OPS_ROCKCHIP_IS_NOT_ENOUGH.md)** | why the backend is not "tinygrad + one device file": **148 code files / 20,415 lines** (device alone = 651); **108 hand-written NPU register fields**; **73 `ONPU_*` levers**; **90 `custom_kernel` sites**. Plus **why BEAM cannot find these** — its action space is `OptOps`, its cost model is arithmetic-op count, while the wins are ioctl merging, IOMMU domain placement, and DRAM traffic. Plus the ranked measured levers and the remaining headroom. |
| **[`analysis/publish-20261113/BACKEND_COMPARISON.md`](analysis/publish-20261113/BACKEND_COMPARISON.md)** | the four-backend table (oNPU/NPU, llama.cpp/CPU, tinygrad/CPU, tinygrad/Mali-CL) with every number measured on this board, and the hard proof that **llama.cpp+Mali is impossible** (`ggml-opencl.cpp:7976` hardcodes an Adreno/Qualcomm/Intel allow-list; Mali is rejected at runtime). |
| **[`analysis/scoreboard-20261113/SCOREBOARD.md`](analysis/scoreboard-20261113/SCOREBOARD.md)** | the 21-model scoreboard: published vs measured, `MEASURED`/`STALE` tags, local vs published kept separate, LFM discrepancy, quality column. |
| **[`analysis/publish-20261113/REPRODUCE.md`](analysis/publish-20261113/REPRODUCE.md)** | exact commands with **expected values** for every published number, incl. the clock requirement and the two hardware traps. |
| **[`checkpoints/README.md`](checkpoints/README.md)** + **[`checkpoints/fetch.py`](checkpoints/fetch.py)** | how a third party gets the **same models**: 24 pinned manifests (repo + revision + sha256) and a fetcher that refuses any file whose hash doesn't match. |
| **[`benchmark.md`](benchmark.md)** | the full measurement ledger. Its top section is the authoritative "READ THIS FIRST". |

---

## Reproduce in three commands

```bash
# 1. models (hash-verified from the pinned manifests; needs ~40 GB)
python3 checkpoints/fetch.py

# 2. clocks — REQUIRED, needs root, manual
sudo ~/oNPU/scripts/prepare_clocks_rk3588.sh

# 3. the authoritative paired cohort
python3 scripts/run_soak_coldstart.py --recipe chatglm3 --pairs 3 --trials 5 --tokens 64
```

Every number without a hardware window is re-derivable from the committed artifacts — see
`REPRODUCE.md` §2–§3.

---

## Two facts about the box that cost real time

- **The NPU drops to 800 MHz under sustained load even with `min_freq == max_freq`** (the rknpu
  driver bypasses devfreq; there is no npu cooling device). Cost ≈ **0.3–0.5 %**. **Never reject a
  run for it** — bucket trials by the frequency they *finished* at.
- **`/tmp` is tmpfs** on this host. Work there is lost on reboot. Also `/` runs near-full
  (2.5 GB free of 233 GB); the safe reclaim list is 19.46 GB (`analysis/recon-20261113/RECON_R1_R2.md`).

---

## What I would do next, in order

1. **Re-time the 17 `STALE-Nov4` scoreboard rows** on the current lever stack. The 3 rows refreshed
   this campaign each moved **+30 % to +170 %** prefill — that is where the remaining headroom is.
   Needs one hardware window.
2. **Close the MiniCPM3 shipped-build prefill deficit** — measured bit-exact margin: row-paired
   attention **−95 ms**, `E_*` layouts **~−55**, f16→f32 cast fold **~−39**, value-rowmajor +
   row-fold **~−35**, quant reuse **−11** (overlap must be measured, **do not sum**). If ~150 ms
   lands, the shipped build wins prefill and the fp16 gate stops mattering.
3. **Quality harness** — the scoreboard's weakest column is quality, not speed. The cheap path is a
   llama.cpp CPU reference on the same GGUF file (same bytes, deterministic), then logit comparison
   against `onpu_logits_dump.py`.
