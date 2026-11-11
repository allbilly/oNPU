# `ONPU_MLA_PROJ_F32W` — fresh 2-vs-2 ABBA on the CORRECTED patch (2026-11-11 15:05–15:24)

Supersedes `../f32w-hw/` (whose arms ran against a half-patched tree: two real defects were fixed
afterwards — `ONPU_MLA_CPU_FP16=1` at capacity 1 was fed the fp32 table and indexed it as `__fp16`;
selector 3 could silently demote to an `__fp16`-indexed kernel on a bad shape). Tree
`/home/orangepi/tg-exp-h5` with the durable corrected patch
(`../f32w-wiring-h5/files/`, shas `e6d265fc…` / `3c6e6584…` / `850e9743…`).

Single variable (`ONPU_MLA_PROJ_F32W`), base env = the 7-bit-exact-lever set plus
`ONPU_MLA_PROJ_BLOCKED=1 ONPU_MLA_PROJ_KPAIR=1`. Single-owner precheck logged: `procs=0 load=0.12`;
memory notice: `mem_used_before 2468MB`, `mem_used_after 2252MB`. No stalls in any arm.

| order | arm | TTFT | projection label | label sum | ids |
|---|---|---:|---:|---:|---|
| 1 | OFF1 | 1521.1 | 235.4 | 1511 | 64/64 ✓ |
| 2 | ON1 | **1488.0** | **197.5** | 1478 | 64/64 ✓ |
| 3 | ON2 | **1508.8** | **200.1** | 1498 | 64/64 ✓ |
| 4 | OFF2 | 1549.3 | 239.8 | 1539 | 64/64 ✓ |

**ABBA estimator:** mean(ON) = 1498.38, mean(OFF) = 1535.19 ⇒ **−36.82 ms (−2.4 %)**.
Adjacent pairs: OFF1→ON1 **−33.1 ms**, ON2→OFF2 **−40.5 ms** — both brackets agree, the window
drift (+28.2 ms across the four arms) is cancelled by the ABBA structure.

**Projection label (the mechanism, and the cleanest number):** 235.4/239.8 (mean 237.6) →
197.5/200.1 (mean 198.8) = **−38.8 ms over 124 calls**, 1916 → 1603 µs/call (−16.3 %). That matches
the offline harness (−21…−24 %/call after the guard hoist; production carries 0.10–0.15 ms/call of
pool-dispatch overhead the harness does not model).

CPU proof (durable bundle, real tinygrad kernel path): **uint32-identical**, 0 mismatched elements
of 1,810,432, rows ∈ {1,7,128} × q/v × both production shapes, including under the full production
env composition. 75 passed / 6 skipped on the 8-file suite.

**Memory cost is real:** packed weights 162,529,280 → 487,587,840 B (+310 MiB); peak RSS
9,303,347,200 → 9,718,030,336 (+395 MiB incl. allocator overhead). Must be checked against the soak
budget before promotion to a cohort.

Files: `F32W2-{OFF1,ON1,ON2,OFF2}.json` (arm reports incl. source_sha256, clocks, ids, per-trial
TTFT), `prof-*.jsonl` (per-label prefill profiles used for the projection numbers).
