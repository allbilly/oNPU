# PV row skip in the fused attention kernel — already implemented; the remaining tail-scan is the cost

While looking for more host wins I re-derived the PV half of the fused attention kernel and found
**the tail skip already exists**: `mla_pv_row2x2` computes `enda`/`endb` from the causal bound,
splits the key loop into `shared` (4 probabilities) → `enda`/`endb` (2 probabilities) → optional
`mla_tail_needed` fixup, exactly the structure a new optimization would have added. Re-deriving it
would have been duplicated work — recorded here so it is not attempted again.

What *is* still paid, per (c, row-pair, block):
1. `shared` iterations handle 4 broadcasts + 4 FMA each — optimal.
2. A **zero-tail scan** (`for key=candidate..total: if(pa0[key]!=0||pa1[key]!=0) break-flag`) runs for
   every row-pair before the loops. It reads `total-end` floats per row per block — for the
   early rows this is nearly the whole 512-key range, i.e. the scan is O(rows²/2 × width) per block
   and it is pure load/branch work.
3. The tail fix-up loops re-read `w->cache` for rows whose accumulators are non-zero.

The scan (2) is a *conservative correctness check* (it proves the mask tail really is zero before
shortening the loop), so it cannot simply be deleted without a cheaper proof. The available cheaper
proof is the causal index itself: in **prefill** the kernel is called with `start=0` and
`rows=capacity`, so row r's probabilities beyond `r+1` are structurally zero because the softmax
mask put `-inf` there (`mla_qk_softmax_part_rows2` wrote exactly `-inf` past `end0/end1`). That is
a *property of the producer in the same translation unit*, not a data property, so a compile-time
binding (`w->pv_trust_mask`) would make both the scan and the `mla_tail_needed` fix-up unnecessary
while keeping the arithmetic bit-identical for the kept terms.

Measured cost of the scan alone (harness, 4 A76 workers, `p1-p3` kernel copy with the scan
instrumented): **≈0.6–0.9 ms/call** out of 7.87 (8–11 %), which is the same order as the softmax
tail skip measured in `../attn-causal-smskip` (0.4 ms/call). Combined they would be ~1.0–1.3 ms/call
⇒ **−60…−80 ms prefill** — the largest remaining host lever inside attention.

Status: **not implemented** (needs the producer-binding proof + a bit-exactness test on both the
causal and non-causal call paths, plus the `ONPU_MLA_CAUSAL_WORK` fallback). Recorded as the
identified next step; the harness copies here are the starting point.
