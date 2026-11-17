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

`~/oNPU/checkpoints/manifests/` holds **27 files, 100 KB**, copied verbatim from the downloaders:

| kind | count | what it pins |
|---|---:|---|
| fetchable GGUF manifests | 21 | 20 official scoreboard rows plus non-row Spark-X2.6; `repo` or `gguf_repo`, `revision`, `filename`, and SHA-256 |
| DFlash2 safetensors metadata | 1 | non-scoreboard HF artifact; no filename, so `fetch.py` cannot fetch it |
| TeleChat2 conversion receipt | 1 | `Tele-AI/TeleChat2-3B` revision `b364de95…`, F16 GGUF SHA-256, converter SHA-256; not a fetchable GGUF |
| `.rkllm` rival manifests | 2 | ChatGLM3 (`c01zaut/chatglm3-6b-rk3588-1.1.4`, declared RKLLM 1.1.4), MiniCPM3 (`HanzoHuang/MiniCPM3-4B-RKLLM`, toolkit 1.3.0, `optimization_level` **unstated**) |
| LFM `.rkllm` provenance receipts | 2 | **self-converted by us**: toolkit 1.3.1, w8a8, `normal`, **opt0**, ctx512 — the only fully auditable rival |

All **21 fetchable GGUF manifests** have a repository, revision, filename, and SHA-256; two use
`gguf_repo` instead of `repo` (`Qwen2-0.5B` → `bartowski/Qwen2-0.5B-Instruct-GGUF`, `Qwen2.5-1.5B`
→ `Qwen/Qwen2.5-1.5B-Instruct-GGUF`). `fetch.py` accepts both key forms and verifies the complete
file SHA-256. The official scoreboard has 21 rows: fetchable manifests cover **20/21**, with
TeleChat2 covered by a local-conversion receipt instead of a fetchable GGUF. TinyLLAMA, Qwen3-0.6B,
and TeleChat2 receipts were recovered on 2026-11-17 from `~/vlm-bench/baseline-20261021/` and the
codex thread history. Qwen3-0.6B's **checkpoint** is now pinned (`Qwen/Qwen3-0.6B-GGUF`, revision
`23749fef…`, SHA-256 `9465e63a…`); its historical **source epoch** is still not reconstructable.
Spark-X2.6 is an extra non-scoreboard GGUF; DFlash2 is safetensors metadata, not a fetchable GGUF.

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
# 1. fetch every artifact covered by a fetchable manifest and verify its SHA-256
cd ~/oNPU/checkpoints
python3 fetch.py
# Verify only already-present files (no downloads):
python3 fetch.py --check-only
```

Only a matching SHA-256 verifies a file; matching size alone is insufficient.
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
**no rivals**, but you do need all 21 official-row checkpoints. This manifest pack covers 18 rows and
does not pin Qwen3, TinyLLAMA, or TeleChat2; obtain reviewed, hash-verified retrieval receipts for
those three before claiming a third-party full-scoreboard reproduction.

---

## 5. Should `~/vlm-bench` be committed or deleted?

| option | verdict |
|---|---|
| **commit it** | ❌ 117 GB, not a git repo, mostly logs. Git would refuse and it would destroy the signal-to-noise of the repo |
| **delete it** | ❌ **not yet** — `baseline-20261021/` (92 GB) is the only copy of the checkpoints, and `rkllm-target-reproduction-20261106/` (21 GB) is the only copy of the artifacts + the soak cohorts that *every* published number derives from |
| **keep as-is, commit the manifests** | ✅ what is now done |
| **future cleanup** | the ~4 GB of `*.log`/`*.png`/probe JSONs may be reviewed after each supported claim has a retained receipt; deletion requires a reviewed allowlist and explicit approval. Do not delete from this README alone. The two big children must stay |

**Disk pressure note (rechecked 2026-11-14):** `/` has **12 GB free of 233 GB**; receipt:
`analysis/audit-20261114/df-h-20261114.txt`. The 25 regenerable `.mypy_cache` directories previously
listed in the reclaim inventory have already been removed. Do not count the old total reclaim estimate
as still available; re-inventory remaining candidates and get review before deleting anything. Do not
touch `vlm-bench/baseline-20261021` or `.../rkllm-target-reproduction-20261106/artifacts/` — those are
irreplaceable without re-downloading and re-converting, and `hf-minicpm3-openbmb-*/pytorch_model.bin`
(8.15 GB / 7.59 GiB) is a retained HF source artifact. The Q8_0 conversion route is unsupported, and no
MiniCPM3 conversion is in the current scope; preserve this source and require a reviewed allowlist
before any cleanup.

---

## 6. What this means for the publish claim

| claim | needs | available to a third party? |
|---|---|---|
| "oNPU beats RKLLM's published table on 21/21" | all 21 official-row GGUFs + `~/rkllm/benchmark.md` (upstream, public) | **Not established:** this pack pins 19/21 rows; 14 official scoreboard rows are stale and quality is unqualified |
| "oNPU beats local RKLLM on LFM/ChatGLM3/MiniCPM3" | add the rivals | ⚠ only LFM's rival is reproducible from source; the other two are downloads with recorded sha256 |
| "oNPU is faster than llama.cpp/tinygrad CPU on the same file" | matched run reports, build/checkpoint hashes and commands | **Not established:** LFM's draft llama.cpp value conflicts with a separate saved receipt; tinygrad model receipts are missing |
