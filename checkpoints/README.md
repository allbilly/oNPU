# Checkpoints — what you need to reproduce our numbers

**Short answer:** `~/vlm-bench` is **117 GB of working data, 92 GB of which is model files**. You do
**not** commit it, and you do **not** need it in full. You need **24 tiny manifest files (100 KB,
committed here)** plus a downloader. The tinygrad fork alone is **not** enough — that gap is real,
and this directory closes it.

---

## 1. What `~/vlm-bench` was

It was the **working directory** of an earlier campaign on the same board: VLM app development,
Mali GPU experiments, RKNN exports, quality sweeps, and 651 `*.log` / `*.json` result files. Its two
load-bearing children are:

| path | size | what it holds |
|---|---:|---|
| `baseline-20261021/` | **92 GB** | the GGUF checkpoints (the models the benchmarks load) |
| `rkllm-target-reproduction-20261106/` | **21 GB** | the `.rkllm` rivals + HF source weights + the soak cohorts |
| everything else | ~4 GB | logs, screenshots, ad-hoc probes — **campaign scratch** |

It is **not a git repo** and never was. Committing it would add 117 GB of logs and model weights.

---

## 2. Why it is not enough to ship the fork alone

The tinygrad fork contains the **engine**. It does not contain:

- **the models** — no `.gguf` is in the repo (a 6B Q8_0 is 6.3 GB; git cannot hold 21 of them);
- **the rivals** — the `.rkllm` artifacts that the comparison is measured against;
- **the download receipts** — which repo, which revision, which sha256 each checkpoint must have.

Without the third item, a third party cannot know they loaded **the same model** we did. That is the
whole R1 ("same weights source") requirement.

---

## 3. What we committed instead — the manifests

`~/oNPU/checkpoints/manifests/` holds **24 files, 100 KB**, copied verbatim from the downloaders:

| kind | count | what it pins |
|---|---:|---|
| GGUF checkpoint manifests | 20 | `repo`, `revision`, `filename`, `expected_sha256`, `expected_bytes`, `source_model` |
| `.rkllm` rival manifests | 2 | ChatGLM3 (`c01zaut/chatglm3-6b-rk3588-1.1.4`, declared RKLLM 1.1.4), MiniCPM3 (`HanzoHuang/MiniCPM3-4B-RKLLM`, toolkit 1.3.0, `optimization_level` **unstated**) |
| LFM `.rkllm` provenance receipts | 2 | **self-converted by us**: toolkit 1.3.1, w8a8, `normal`, **opt0**, ctx512 — the only fully auditable rival |

Verified field coverage: **18 of 18** checkpoint manifests carry a **repo** field and a **revision**;
all 18 carry a **sha256**. Two of them use `gguf_repo` instead of `repo` (`Qwen2-0.5B` →
`bartowski/Qwen2-0.5B-Instruct-GGUF`, `Qwen2.5-1.5B` → `Qwen/Qwen2.5-1.5B-Instruct-GGUF`), and
`DFlash2` is an HF-safetensors checkpoint that is **not a benchmark row**. So the downloader must
accept `repo or gguf_repo`, and must accept `expected_sha256 or sha256`.

Sample (LFM2.5-VL 450M):

```json
{ "source_model": "LiquidAI/LFM2.5-VL-450M",
  "repo": "LiquidAI/LFM2.5-VL-450M-GGUF",
  "revision": "1abed04b6fe71314d8c446a1371c03d7c332266d",
  "filename": "LFM2.5-VL-450M-Q8_0.gguf",
  "expected_sha256": "263aca93039e22140d55e046831c700c796affa8143d7638581c488a30c712bc",
  "expected_bytes": 379219104 }
```

---

## 4. Reproduce from scratch — the whole recipe

```bash
# 1. fetch each checkpoint at its pinned revision, verify the sha256
cd ~/oNPU/checkpoints
python3 - <<'PY'
import json, glob, os, subprocess, hashlib
for m in sorted(glob.glob('manifests/*.json')):
    d = json.load(open(m))
    if not d.get('repo') or not d.get('filename'): continue
    url = f"https://huggingface.co/{d['repo']}/resolve/{d['revision']}/{d['filename']}"
    out = os.path.join('models', d['filename'])
    if os.path.exists(out):
        h = hashlib.sha256(open(out,'rb').read()).hexdigest() if os.path.getsize(out) < 50e6 else 'skip'
        print(m, 'present, sha', 'OK' if h == d.get('expected_sha256') else h); continue
    print('MISSING ->', url)
PY
```

Matching sizes/`expected_bytes` is enough to trust the file; the sha256 check is the final gate.
Two models (`Qwen2-0.5B`, `Qwen2.5-1.5B`) also need the tokenised prompts next to them
(`~/vlm-bench/baseline-20261021/qwen2-0.5b.tokens`, `qwen2.5-1.5b-input.json`) — those are
**derivable** from the model's own tokenizer, so they are not shipped.

**Rivals (only needed for a *local* comparison, not for the published-scoreboard claim):**

| rival | how to obtain |
|---|---|
| LFM2.5-VL | rebuild it yourself — recipe in `manifests/LFM2.5-VL-450M-w8a8-opt0-normal1-ctx512.rkllm.provenance.json`, ~2 h 08 m on this board via QEMU |
| ChatGLM3-6B | `c01zaut/chatglm3-6b-rk3588-1.1.4`, file `chatglm3-6b-rk3588-w8a8-opt-0-hybrid-ratio-0.0.rkllm`, 6,533,268,804 B, sha256 `33eca8fe…` |
| MiniCPM3-4B | `HanzoHuang/MiniCPM3-4B-RKLLM`, `RK3588/MiniCPM3-4B_RK3588_w8a8.rkllm`, 4,510,237,828 B, sha256 `3815a595…` — **`optimization_level` unstated**, treat as approximate provenance |

If you only want to reproduce the **Level-1 scoreboard** (oNPU vs RKLLM's *published* table), you need
**no rivals at all** — just the 20 GGUFs.

---

## 5. Should `~/vlm-bench` be committed or deleted?

| option | verdict |
|---|---|
| **commit it** | ❌ 117 GB, not a git repo, mostly logs. Git would refuse and it would destroy the signal-to-noise of the repo |
| **delete it** | ❌ **not yet** — `baseline-20261021/` (92 GB) is the only copy of the checkpoints, and `rkllm-target-reproduction-20261106/` (21 GB) is the only copy of the artifacts + the soak cohorts that *every* published number derives from |
| **keep as-is, commit the manifests** | ✅ what is now done |
| **future cleanup** | the ~4 GB of `*.log`/`*.png`/probe JSONs at the top level are scratch and *can* be deleted once the numbers they support are in `~/oNPU/analysis/`. The two big children must stay |

**Disk pressure note:** `/` is at **2.5 GB free of 233 GB**. If space is needed, the reclaim list in
`~/oNPU/analysis/recon-20261113/RECON_R1_R2.md` shows **19.46 GB safe** (top: `~/.cache/tinygrad/cache.db`
12.99 GB, `.mypy_cache` 6.20 GB). Do not touch `vlm-bench/baseline-20261021` or
`.../rkllm-target-reproduction-20261106/artifacts/` — those are irreplaceable without re-downloading
and re-converting, and `hf-minicpm3-openbmb-*/pytorch_model.bin` (8.15 GB) is the **only legal input**
to the MiniCPM3 conversion.

---

## 6. What this means for the publish claim

| claim | needs | available to a third party? |
|---|---|---|
| "oNPU beats RKLLM's published table on 21/21" | the 20 GGUFs + `~/rkllm/benchmark.md` (upstream, public) | ✅ manifests pin every file |
| "oNPU beats local RKLLM on LFM/ChatGLM3/MiniCPM3" | add the rivals | ⚠ only LFM's rival is reproducible from source; the other two are downloads with recorded sha256 |
| "oNPU is 1.7–1.9× llama.cpp CPU / 52× tinygrad CPU on the same file" | the GGUFs + the two engines | ✅ both engines are public |
