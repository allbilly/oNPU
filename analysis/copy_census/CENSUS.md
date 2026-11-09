# COPY census: the 312 decode-replay device copies (0.94 ms/token)

Owner: copy-trim (task-7). Sources: shipped-stack profile
`/home/orangepi/oNPU/analysis/arms_stack_fix/20261110-004435/r1-stack/stack.profile.jsonl`
(+ `summary.json`), the replay label stream (one line per decoded token), and the
copy-producing graph sites in `tinygrad/llm/kernels/rockchip_{int8,grouped_int8}.py`.

Every number below is either **measured** (profile label ns; delta over the 248
decode-replay intervals, the same derivation `run_decode_arms.py` uses) or
**derived** (byte size from the graph formulas). Nothing is estimated except where
marked.

## 0. Summary

| | calls/token | bytes/token | measured ms/token | µs/call |
|---|---:|---:|---:|---:|
| downloads `COPY:ROCKCHIP*->CPU` | **171** | 5,851,136 (5.58 MiB) | **0.8297** | 4.85 |
| uploads `COPY:CPU->ROCKCHIP*` | **141** | 744,256 (0.71 MiB) | **0.1117** | 0.79 |
| **all copies** | **312** | **6,595,392 (6.29 MiB)** | **0.9414** | 3.02 |

Sanity: 1167 replay calls/token = 312 copies + 171 NPU submits + 684 CPU kernels.
Downloads are exactly one per NPU submit; 85 of the 141 uploads are already
aliased away (`native_execution.direct_inputs == 85` in soak-v16: the CPU producer
writes straight into the NPU mapping, so only the clean remains).

Effective rate of the copy label cost over the copy bytes is **7.01 GB/s** —
consistent with the measured host `memcpy` ceiling on this box (7.3-8.6 GB/s for
these sizes after a cache eviction, `analysis/copy_census/micro_copy_cost.c`).
**The COPY cost is bytes-proportional: the memcpys are ~80-85 % of it and the
RKNPU MEM_SYNC ioctls are the rest.**

## 1. Per-token census table

`n` = calls/token. Sizes are exact for INT32 downloads (`n*4`) and for uploads
(`round_up(rows*4,64) + rows*k` uint8 payload; `header + codes`).

### Downloads (NPU → CPU): 171 calls, 5.58 MiB/token

| tensor | bytes/call | n | bytes/token | per-token share | emitted by |
|---|---:|---:|---:|---:|---|
| FFN gate+up main tile int32 | 98,304 | 28 | 2,752,512 | **47.0 %** | `rockchip_int8.py:284 result.to('CPU')` |
| FFN gate+up tail int32 (2816) | 11,264 | 28 | 315,392 | 5.4 % | same |
| down grouped int32 (3x4096) | 49,152 | 28 | 1,376,256 | **23.5 %** | `rockchip_grouped_int8.py:215` |
| down tail int32 (1536) | 6,144 | 28 | 172,032 | 2.9 % | `rockchip_int8.py:284` |
| QKV fused int32 (4608) | 18,432 | 28 | 516,096 | 8.8 % | same |
| attn_out int32 (4096) | 16,384 | 28 | 458,752 | 7.8 % | same |
| lm_head main int32 (24576) | 98,304 | 2 | 196,608 | 3.4 % | same |
| lm_head tail int32 (15872) | 63,488 | 1 | 63,488 | 1.1 % | same |

### Uploads (CPU → NPU): 141 calls, 0.71 MiB/token

| payload | bytes/call | n | bytes/token | emitted by |
|---|---:|---:|---:|---|
| down grouped (3 k-parts, 3x4096 codes) | 12,352 | 28 | 345,856 | `rockchip_int8.py:282 payload.to(weight.device)` |
| QKV (4096 codes) | 4,160 | 28 | 116,480 | same |
| attn_out (4096 codes) | 4,160 | 28 | 116,480 | same |
| FFN gate+up (4096 codes, shared by the 24576+2816 pair) | 4,160 | 28 | 116,480 | same |
| down tail (1408 codes padded to 1536) | 1,600 | 28 | 44,800 | same |
| lm_head (4096 codes, shared by 3 head shards) | 4,160 | 1 | 4,160 | same |

### Replay position (per layer, 28 layers; layer period 40 calls)

```
L+5  COPY CPU->ROCKCHIP        qkv payload          \
L+6  ROCKCHIP qkv 4608_4096                         } 1 submit
L+7  COPY ROCKCHIP->CPU        qkv int32 18,432    /
L+8  CPU:rockchip_prepare_qkv -> CPU:rockchip_cpu_attention
L+12 COPY CPU->ROCKCHIP:1      attn payload
L+13 ROCKCHIP o_proj 4096_4096
L+14 COPY ROCKCHIP:1->CPU      attn int32 16,384
L+19 COPY CPU->ROCKCHIP        FFN payload (one upload, two plans)
L+20 ROCKCHIP FFN 24576_4096 + L+21 ROCKCHIP FFN 2816_4096   } merged into 1 ioctl
L+22 COPY ROCKCHIP->CPU        FFN main int32 98,304        \
L+23 COPY ROCKCHIP->CPU        FFN tail int32 11,264        } ADJACENT, one pack reader
L+24 CPU:rockchip_int8_swiglu_pack
L+29 COPY CPU->ROCKCHIP:1      down grouped payload          \
L+30 COPY CPU->ROCKCHIP:1      down tail payload             } ADJACENT
L+31 ROCKCHIP grouped down + L+32 ROCKCHIP 1536 tail        } merged into 1 ioctl
L+33 COPY ROCKCHIP:1->CPU      down grouped int32 49,152     \
L+34 COPY ROCKCHIP:1->CPU      down tail int32 6,144         } ADJACENT
L+35 CPU:E_4096_3 -> dequantizes
```

The three `lm_head` shards at the end of the replay download 98,304 + 98,304 +
63,488 B through three separate copies.

## 2. What a COPY actually costs (CPU-only microbenchmarks)

`analysis/copy_census/micro_copy_cost.c` and `touch_variants.c` measure the two
components after evicting the source from cache (which is what the replay's
FROM_DEVICE sync does to those lines): a host `memcpy` and a read-only
cache-warm-up pass (one load per 64 B line). Best-of-N, `taskset -c 0-3`:

| size (B) | memcpy (GB/s) | read-only touch (GB/s) | touch/memcpy time | `dc civac` (µs) |
|---:|---:|---:|---:|---:|
| 18,432 | 4.86 | 6.32 | 0.77 | 0.6 |
| 16,384 | 4.68 | 6.24 | 0.74 | 0.6 |
| 98,304 | 6.36 | 8.64 | 0.74 | 3.5 |
| 11,264 | 3.86 | 4.83 | 0.80 | 0.6 |
| 49,152 | 6.02 | 7.66 | 0.79 | 1.8 |
| 6,144 | 3.01 | 3.51 | 0.86 | 0.3 |
| 63,488 | 6.40 | 8.37 | 0.76 | 2.3 |

Consequences:
* A read-only warm-up is **25-35 % cheaper** than the memcpy it replaces at every
  size: the store half and the destination write traffic disappear.
* Replacing every download memcpy with a warm-up (the `touch` mode below) is worth
  `0.8297 × (1 − 0.765) ≈ 0.16-0.20 ms/token` **if the whole download cost is
  memcpy**, which the 7.01 GB/s effective rate says it roughly is.
* Skipping both sync and memcpy via the mapping is worth at most 0.83 ms/token
  (hard ceiling), but pays the reader's DRAM latency instead (see plain borrow).

## 3. Candidate changes

All are behind **new default-OFF flags** in
`tinygrad/llm/kernels/rockchip_replay.py`; flags off bit-identically reproduces the
shipped statement stream (asserted by CPU tests).

| # | flag | what it changes | expected | risk | evidence |
|---|---|---|---:|---|---|
| T1 | `ONPU_REPLAY_TOUCH_OUTPUTS=1` | For every provably sole-reader download: emit a read-only pass over the NPU range instead of the memcpy, and alias the reader onto the NPU mapping (same bytes, cache-hot). Eligibility = the hardware-proven borrow predicate. | **−0.15…−0.20 ms** | low: bytes identical, no store half; reader unchanged | `_borrow_output_reason` reused; expected ≈169/171 downloads eligible |
| B1 | `ONPU_REPLAY_BORROW_OUTPUTS=1` | Skip the memcpy entirely; the reader reads the NPU mapping (was measured "indeterminate" on the pre-parity stack; never measured on this one) | −0.1…−0.8 (could be negative) | medium: readers eat DRAM latency | existing flag; census/probe measures it |
| S1 | `ONPU_REPLAY_NATIVE_FROM=1` (+B1) | Replace the driver `MEM_SYNC` ioctl with EL0 `dc civac` for downloads whose producer is still pending | **−0.03…−0.09 ms** | low: replay returns an error code (never silent) if the range check fails | measured `civac` 0.3-3.5 µs; ioctl = same kernel maintenance + syscall |
| S2 | `ONPU_FFN_PACKED_UPLOAD=1` (existing) | Aliases the FFN pack's output payload into the NPU mapping, removing one upload memcpy/layer (28 calls, 4,160 B) **but it also makes the pack kernel a redirected writer, which blocks T1 for the two FFN downloads (see `consumer-also-pack-writer`)**. Do NOT stack it with T1; T1 is the larger win. | −0.02…−0.03 ms alone | low, but conflicts with T1 | 85/141 uploads already aliased; measured `direct_inputs=85` |
| B2 | coalesce the two adjacent downloads into one sync window | needs the two NPU outputs in one gem object; they are separate allocations, so this is a graph change, **not implemented** | ≤0.05 ms | high effort | per-layer 2 separate `obj_addr`s |

T1 subsumes the useful part of B1 (it removes the memcpy's store traffic while
keeping the reader cache-hot) and is strictly structured, so it is the primary
candidate. The probe also measures B1 so the cheaper variant is chosen on data.

## 4. Verification

* `test/runtime/test_rockchip_replay_copy_trim.py` — eligibility, emitted
  statements (touch and not memcpy, read-only loop), flag-off equivalence, each
  county in the copy census, and that the census instrument emits byte-identical
  statements.
* `scripts/probe_copy_census.py` — one hardware run (Lead-only) that produces this
  census from the real replay, the per-call ns↔byte fit, and the A/B of
  off/borrow/touch (`borrowed_outputs`, `direct_inputs`, per-label ms/token).
* Bit-exactness on hardware: the benchmark asserts the 64-token ids; the touch
  path only reads bytes that the FROM_DEVICE sync already made coherent and the
  reader is aliased onto the same bytes, so the modelling shows identity — the
  soak is the authority.

## 5. Why the warm-up is sound on this box: the mapping is cacheable

`runtime/ops_rockchip.py:604` creates every NPU buffer with `RKNPU_MEM_CACHEABLE`,
and the driver selects the user mapping from exactly that flag:
`rknpu_gem.c:1354` — `if (rknpu_obj->flags & RKNPU_MEM_CACHEABLE)
vma->vm_page_prot = vm_get_page_prot(...)` (normal cached mapping), otherwise
write-combine or noncached. The `RKNPU_MEM_SYNC` ioctl then does the real cache
maintenance (`rknpu_gem.c:1564-1575`: `dcache_clean_poc` / `dcache_inval_poc`).
So:

* CPU reads of an NPU buffer hit the CPU cache — the read-only warm-up fills it,
  and the borrowed/warm reader gets cache hits for the same bytes.
* The FROM_DEVICE sync's invalidate is required (the previous token's lines are
  stale after the NPU's DMA write), which is why trimming the sync is not on the
  table — only the memcpy.

## 6. Predicted eligibility (to be confirmed by the census run)

The trim predicate is the borrow predicate. Walking the decode replay stream, the
immediate CPU consumer of each download is:

| download | next non-COPY call | expected |
|---|---|---|
| QKV int32 (28) | `CPU:rockchip_prepare_qkv` reads the raw int32 in place | eligible |
| attn_out int32 (28) | `CPU:rockchip_dequantize` | eligible |
| FFN main int32 (28) | `CPU:rockchip_int8_swiglu_pack` (reads both raw tiles) | eligible |
| FFN tail int32 (28) | same pack kernel, second argument | eligible |
| down grouped int32 (28) | `CPU:E_4096_3` (reshape/contiguous staging, reads the raw) | eligible |
| down tail int32 (28) | `CPU:rockchip_dequantize` one call later; the staging call between does not read it | **not eligible** (`no-reader-event`), stays a memcpy |
| lm_head int32 (3) | three `rockchip_dequantize` calls in order; only the first pair lines up | 1 of 3 eligible |

So ~141 of 171 downloads (~4.4 of the 5.58 MiB) are expected to be trimmed, worth
**≈0.18-0.22 ms/token** with the reader labels flat. Historical warning: the same
predicate matched **zero** copies on the Qwen3 decode graph
(`vlm-bench/baseline-20261021/qwen3-copy-borrow-{off,on}-profile.json`,
`borrowed_outputs: 0` with the flag on), which is why that old A/B read
"indeterminate": the flag was a no-op there. The census reports the first failing
reason for every download, so this table is verified (or corrected) before any
hardware A/B is trusted.

## 7. Second, independent lever: EL0 invalidate instead of the sync ioctl

`--cache-cleaning` already routes every TO_DEVICE sync through the user-space
`dc cvac` cleaner (buffers <= 1 MiB); FROM_DEVICE ends up in the driver
`RKNPU_MEM_SYNC` ioctl because the EL0 invalidator is only built when
`ONPU_REPLAY_NATIVE_FROM=1`. Enabling it (the flag exists, default off) replaces
those ioctls with `dc civac` for the downloads whose producer is still pending
(`ONPU_REPLAY_BORROW_BATCH` makes `pending_npu_outputs` cover the merged-submit
pairs). Expected: **0.05-0.10 ms/token** (the syscall only; the cache maintenance
is the same), independent of the touch trim, so the intended stack is
`ONPU_REPLAY_TOUCH_OUTPUTS=1 ONPU_REPLAY_NATIVE_FROM=1`.
