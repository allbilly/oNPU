# Quantize traffic traced: the 45.2 ms IS exactly two reads of the activation traffic

Row 11's remaining unknown was *which* calls are activation quantizes (foldable) versus weight
quantizes (prepare-time, not hot). Instrumented `quantize()` with `ONPU_QUANT_PRODUCER_TRACE=1`
(prints `rows/depth/padded` per call), ran one prefill arm (`QPROD-TRACE`, TTFT **1463.5 ms**,
ids **64/64**), and classified by row count.

## The split

| class | calls | input traffic | note |
|---|---:|---:|---|
| **WEIGHT** (rows > 128) | **438** | **16.0 GB** | prepare-time only, **not in the 45 ms** |
| **ACTIVATION** (rows ≤ 128) | **1132** | **538 MB** | the hot path |

Activation shapes:

| rows | depth | calls | MB |
|---:|---:|---:|---:|
| 64 | 2560 | **744** | 487.6 |
| 128 | 768 | 124 | 48.8 |
| 1 | 2560 | 140 | 1.4 |
| 1 | 768 | 124 | 0.4 |

Weight shapes (for context — these are `prepare()` cost, not prefill): `12800×2560` (62),
`2560×4096` (62), `2560×2560` (62), `2560×2304` (62), `3840×768` (62), `768×2560` (62),
`288×2560` (62), `24384×2560` (3).

## The reconciliation that closes the question

```
activation input traffic (rows<=128)   = 538.2 MB
one read at 23.9 GB/s                  =  22.5 ms
TWO reads (pass A + pass B)            =  45.0 ms
measured CPU:rockchip_quantize         =  45.2 ms   <-- 0.4 % match
```

**So `rockchip_quantize`'s cost is explained almost exactly by reading its activation input twice at
the memory ceiling.** There is no hidden inefficiency to find: the kernel is memory-bound on
*deliberately* doubled traffic.

⇒ **the entire saving is pass A, and its ceiling is one read = 22.5 ms, not 28.**
The earlier 60 %-of-kernel figure (28 ms) came from single-threaded micro-benches where the kernel is
compute/issue-bound; in production with the 4-worker pool it is **memory-bound**, so the honest
production bound is `538.2 MB / 23.9 GB/s` = **22.5 ms**.

## What must be true to collect it

Only the **1132 activation calls** (538 MB) can fold; the 438 weight calls are prepare-time and
irrelevant to prefill TTFT. All activation producers are dequantize / residual-add / elementwise
kernels that write `float4` rows, and the producer-side max reduction was proven bit-identical to pass A
(`../quant-pass-a/prove_producer_max_bitexact.c`: 6,400 row reductions, 0 mismatches).

## Revised row 11

| | |
|---|---|
| earlier bound (single-thread, 60 % of 46.6) | −28.0 ms |
| **production bound (memory-exact)** | **−22.5 ms** |
| reason for the change | the kernel is memory-bound on doubled traffic in production, not issue-bound |

**This is the tightest bound available without implementing it.** It is derived from a traced byte
count that reconciles to the measured kernel time within 0.4 %, so it is no longer an extrapolation.

Files: `quant_trace.txt` (1570 trace lines, full per-call rows/depth/padded),
`minicpm3-backend.log` (the arm log; profile.jsonl and the arm JSON remain under `../arms/QPROD-TRACE/`).
