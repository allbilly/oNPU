# PV loop-order experiment: refuted. The "32 cache re-reads" premise was wrong.

Round-44's attempt to find a feasible path. I read the shipped PV stage in
`rockchip_mla_attention.c:116-134`:

```c
for(int c=0;c<w->values;c+=4) {            // 32 c-iterations (values=128)
  M4 a0..a3 = {0};
  for(int key=0;key<end;key++) {            // 128 keys
    M4 value=*(const M4*)(w->cache+key*w->width+c);
    float p=p0[key]; a0=a0+p*value; ...
  }
}
```

I hypothesised that the cache block is **re-read 32 times** (once per c-iteration), that this is
2,684 MB of L2 traffic per call, and that swapping to a key-outer loop with 6–8 c-vectors resident
would cut it 4–6× for **−80…−117 ms/prefill**. I explicitly checked the register budget: rows=4,
cvec=6 needs 24 accumulators + 8 overhead = 32 registers, which *just* fits armv8's 32 v-registers.

**The experiment refutes it.** `pvbench.c` — the real shapes (KEYS=128, VALUES=128, rows=4), both loop
orders, 200 reps, min of 7, stores made observable:

| loop order | ms/call | vs c-outer |
|---|---:|---:|
| **c-outer (shipped)** | **0.0132** | — |
| key-outer, cvec=4 | 0.0211 | **+59.3 %** |
| key-outer, cvec=6 | 0.0185 | **+40.0 %** |
| key-outer, cvec=8 | 0.0129 | **−2.4 %** |

Key-outer is **slower** at every register-fitting width except cvec=8, where it is 2.4 % faster — i.e.
noise-level, and cvec=8 does **not** actually fit the budget (32 accumulators + overhead = 40 > 32).

## Why the premise was wrong

1. **The 4-row structure means each `p0[key]` load feeds FOUR accumulators**, and each `value` load
   feeds one — so the c-outer loop's inner body has a favourable load:FMA ratio already. LLVM hoists
   what it can across the unrolled c-iterations.
2. **The "64 KB re-read 32 times" arithmetic counted logical loads, not misses.** The block is 64 KB and
   the A76 L2 is 512 KB, so it stays resident; the second and later sweeps are L2 hits whose latency
   the out-of-order engine hides behind the 4-row FMA work. Traffic isn't the limiting resource here.
3. My L2-bandwidth model predicted **4.65 ms/call** for a stage that measures **2.46 ms/call** — the
   model was already inconsistent with reality by 1.9×, which should have stopped me before proposing it.

## Status

**Closed as a negative, with the harness kept.** The shipped c-outer order is already the better one.
This is the fifth path row withdrawn after measurement, and the second in this stretch where a
plausible cache-reuse story did not survive a micro-benchmark.

Files: `pvbench.c` (reproduce with `clang -O2 -mcpu=native -fno-math-errno pvbench.c -o pvbench -lm`).
