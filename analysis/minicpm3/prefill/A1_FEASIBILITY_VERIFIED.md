# A1 conversion proposal — Q8_0 route rejected; conversion is not in scope

**Current status (2026-11-14):** This historical prerequisite check did not establish a supported
conversion path. `convert_gguf.py` rejects the available Q8_0 input and requires F16/F32
(`INVENTORY_FINAL.md`, blocker 2). No A1 conversion was run. The current TODO explicitly excludes
w8a8 conversion; do not treat the proposal or its time estimate below as current guidance.

Round 27 historical prerequisite snapshot. Item A1 had been carried as "blocked: ~2 h QEMU,
previously OOM-killed at exit 137." The checks below recorded available infrastructure, not successful
conversion feasibility.

## Historical prerequisite snapshot (not proof of a supported conversion)

| requirement | state |
|---|---|
| **HF source weights** | ✅ `.../hf-minicpm3-openbmb-d6b14dda/` — `pytorch_model.bin` is **8.15 GB (7.59 GiB)**; config + tokenizer present |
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
| HF weights on disk | ~1 GB | **8.15 GB (7.59 GiB)** |
| QEMU memory footprint | small | **large** — the 137 kill |

**Historical mitigation ideas; none establishes a currently supported route:**
1. The proposed **Q8_0 GGUF input route is rejected**: `convert_gguf.py` reports
   `Not support GGMLQuantizationType: MOSTLY_Q8_0` and `load_gguf failed: -1`. The current inventory
   says this converter needs F16/F32 input; do not repeat the rejected Q8_0 attempt.
2. **`--memory=6g --memory-swap=10g` on the container** to keep QEMU inside limits instead of triggering
   the host-global killer.
3. **`OMP_NUM_THREADS=2`** (the LFM recipe used 4) to cut converter parallelism and peak RSS.
4. Run it when the box is otherwise idle — no benchmark, no compile.

## Historical hypothetical benefits (projected; never measured)

| | now | after A1 |
|---|---|---|
| weights | oNPU Q8_0 GGUF vs RKLLM **third-party** w8a8 download (`optimization_level` unstated) | **both self-converted from the SAME source**, with a real `provenance.json` |
| "tokens ref to rkllm" | impossible — different models | **finally checkable** |
| logit comparison | 92.2 % top-1 across different models | meaningful same-model comparison |

This rationale is superseded: rival emitted-ID capture is a separate C6 task, and conversion alone
would not establish independent output-quality sign-off.

## Recommendation

Do not run A1 under the current scope. The proposed Q8_0 route is unsupported, conversion is explicitly
out of scope, and the historical ~2 h estimate is not a qualified estimate for this 4B conversion.
Any future reconsideration would need a supported F16/F32 input plan, fresh disk/RAM measurements, and
separate authorization.

## Historical status of related items (not current TODOs)

| # | item | state |
|---|---|---|
| **1** | **A1 conversion** | **not run; Q8_0 route rejected; out of current scope** |
| **2** | Port vendor DPU/CNA attention programs (A3) | historical, unattempted idea; not in the current ranked TODO and not a quality verdict |
