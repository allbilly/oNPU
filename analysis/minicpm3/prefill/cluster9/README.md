# cluster9 — can the idle A55 cluster make prefill faster? MEASURED NEGATIVE

Context: MiniCPM3 prefill is host-bound and all host kernels run on the 4 A76 cores (cpu4–7,
2.256 GHz). The 4 A55 cores (cpu0–3, 1.8 GHz) are idle during a prefill arm. The obvious free
resource is therefore a hybrid 8-worker pool. This directory records the measurement that kills it.

## Per-core throughput on the two kernels (single worker, one core)

| kernel | 1 A76 worker | 1 A55 worker | A55 / A76 |
|---|---:|---:|---:|
| MLA projection (kpair, shape query) | **7.28 ms/call** | **43.70 ms/call** | **6.0× slower** |
| MLA projection at 40 heads | 7.36 ms | 43.70 ms | 5.9× |
| fused attention rows2 (1 core, 4 cores) | 27.7 / **7.87** ms/call | 147.1 / **39.5** ms/call | 5.3–5.4× |
| vector FMLA microbench | 36.0 GFLOP/s | 14.4 GFLOP/s | 2.5× |

The A55 is 2.5× slower on raw vector FMA and **5.3–6× slower end-to-end** on these kernels
(shorter pipeline, no 4-wide load/store, smaller L2, DDR path shared with the A76 cluster).

## Adding the A55 cluster makes it WORSE (measured)

| configuration | projection (ms/call) | attention (ms/call) |
|---|---:|---:|
| 4 A76 workers (shipped) | **2.04** | **7.87** |
| 4 A76 + 4 A55 workers (hybrid head split) | **4.63 (2.3× slower)** | **13.7 (1.7× slower)** |
| 4 A55 workers only | 11.15 | 39.5 |

Every hybrid split tried is slower than the 4-A76 baseline: 8/8/8/8 heads, A76-weighted
(7/7/7/6 + 3/3/3/3), 6/6/6/6+4/4/4/4, and dynamic block stealing (block-granularity: 19.6 ms vs
12.8 ms for 4 workers; unit-granularity: 21.7 ms). A static 16/4 block split reaches 13.9 ms
against the 7.87 ms baseline.

## Why (two mechanisms, both measured)

1. **The A55 workers take ~6× longer per unit of work**, so a balanced static split leaves the A76
   workers idle at the end; a dynamic split then has the A76 workers blocked on the slowest units.
2. **Shared DDR/L3 path.** A memcpy scaling probe on this box (4 MB buffers, pinned threads) reads
   **23.9 GB/s with 1 thread, 13.2 with 2, 7.6 with 4, 3.5 with 8** — the memory subsystem saturates
   long before 8 cores. Both kernels are already partly bandwidth-sensitive (projection reads
   7.9 MB/call; attention re-reads 576 KB of packed K per row-pair tile), so adding consumers on the
   same DDR path steals bandwidth from the fast cores.

## Conclusion

**The idle A55 cluster is not usable for this workload; closed as a measured negative.** Prefill
stays a 4-core A76 problem, and the remaining budget must come from per-core efficiency (the
projection kernel's 61 %-of-roofline state is the only ≥50 ms item left).

Files: `proj_ranges.c` (head-split sweep), `proj_hybrid.c`, `attn_pool8.c`, `attn_hybrid.c`,
`attn_static8.c`, `attn8_bench.c`, `attn_blk8.c`, `attn_src.c` (harness kernel copy with a
thread-local row filter), `proj_src.c`/`proj_src_range.c`, plus the pinned-copy build outputs.
Beware: the harness copies of the kernels are *harness-only* (row-filter + exported symbols for
experiment steering) — they are NOT the shipped sources and are not wired into any tree.
