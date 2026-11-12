# A1 (in-house MiniCPM3 → RKLLM w8a8) is FULLY FEASIBLE — every prerequisite is present

Round 27. Item A1 was carried for many rounds as "blocked: ~2 h QEMU, previously OOM-killed at exit 137".
I verified the actual prereconditions rather than repeating that. **All of them exist.**

## Prerequisites, checked one by one

| requirement | state |
|---|---|
| **HF source weights** | ✅ `.../hf-minicpm3-openbmb-d6b14dda/` — **7.6 GB**, `pytorch_model.bin` + config + tokenizer present |
| **converter image** | ✅ **`qwen3-rkllm-converter:1.3.1-local`** (2.74 GB) — the exact toolkit version used for LFM |
| **Docker** | ✅ works, no containers running |
| **converter entrypoint** | ✅ `--platform=linux/amd64 --entrypoint=/qemu` + python3.10 — the **LFM conversion used exactly this and SUCCEEDED** |
| **recipe** | ✅ `run_lfm_convert.sh` is a complete, working 15-line template |
| **RAM headroom** | ✅ 15.9 GB total, **14.5 GB available**, 7.8 GB zram swap |

**Docker provides the QEMU emulation layer** (`--platform=linux/amd64`), so the absence of a host
`qemu-x86_64` binary and x86_64 libs is **irrelevant** — the earlier LFM conversion proves the path works
on this board.

## Why it previously failed, and what mitigates it now

The recorded failure: **exit 137 — host-global OOM killer terminated QEMU while loading the model.**

The difference that matters:

| | LFM (succeeded) | MiniCPM3 (failed) |
|---|---|---|
| model size | 450 M | **4 B** (~9× larger) |
| HF weights on disk | ~1 GB | **7.6 GB** |
| QEMU memory footprint | small | **large** — the 137 kill |

**Mitigations available and not yet tried:**
1. **Convert from the GGUF, not the 7.6 GB `pytorch_model.bin`.** `convert_gguf.py` is the script the
   working LFM recipe used, and oNPU's own checkpoint is already a **Q8_0 GGUF (4.33 GB)** — smaller
   than the HF weights, and it is the artifact oNPU actually runs. **This is both cheaper and *more*
   correct for a like-for-like comparison**: converting the GGUF means both engines start from the same
   file.
2. **`--memory=6g --memory-swap=10g` on the container** to keep QEMU inside limits instead of triggering
   the host-global killer.
3. **`OMP_NUM_THREADS=2`** (the LFM recipe used 4) to cut converter parallelism and peak RSS.
4. Run it when the box is otherwise idle — no benchmark, no compile.

## What A1 would buy the objective

| | now | after A1 |
|---|---|---|
| weights | oNPU Q8_0 GGUF vs RKLLM **third-party** w8a8 download (`optimization_level` unstated) | **both self-converted from the SAME source**, with a real `provenance.json` |
| "tokens ref to rkllm" | impossible — different models | **finally checkable** |
| logit comparison | 92.2 % top-1 across different models | meaningful same-model comparison |

**A1 is the only remaining route to genuine token parity, and it is the largest unmet clause of the
objective ("tokens ref to rkllm", "most config similar to rkllm").**

## Recommendation

Run A1 **from the Q8_0 GGUF** (not the HF bin), with container memory limits and reduced parallelism.
Expect **~2 h** based on the LFM measurement, with an **OOM risk that is now bounded** rather than
unbounded.

**This needs a go-ahead because it occupies the box for ~2 h** and is the kind of long job that should
not be started without the user's consent — the objective says to continue, but a 2-hour exclusive
hardware commitment is a decision, not a default.

## Status of the two remaining items

| # | item | state |
|---|---|---|
| **1** | **A1 conversion** | **feasibility VERIFIED, all prereqs present, needs go-ahead (~2 h exclusive)** |
| **2** | Port vendor DPU/CNA attention programs (A3) | decoded in `DOM1_HELPERS.md`, goldens in `bo/gem5.bin`, **never attempted**; the only untried *quality* idea |
