# MEASURED CANDIDATE: −17.0 ms — hot kernels spawn 3 threads per call instead of using the live pool

This is the first **measured, bit-exact, mechanism-backed** candidate large enough to matter since the
roofline rows were withdrawn. It came from a core-utilisation measurement, not from a structural guess.

## How it was found

Sampling `/proc/stat` per core every 0.2 s during a **valid** 55 °C prefill arm
(`../base55b-20261112-031809/cores.txt`, n=198/core):

| core | median util |
|---|---:|
| **cpu4** | **100 %** (143/198 samples >90 %) |
| cpu5 | 4 % |
| cpu6 | 4 % |
| cpu7 | 4 % |

Cluster utilisation ≈ **28 %**. My first hypothesis was that `parallel()` was silently failing. **It
was refuted:** an instrumented `parallel()` counted **117,001 successes, 0 `EBUSY`, 0 failures** in one
traced arm. The pool works perfectly.

The real cause: **the hot per-call kernels do not use that pool.** They `pthread_create` three threads
and `pthread_join` them **on every invocation** (`rockchip_int8.py:175-180`, and the same pattern at
`:325`, `:510`, `rockchip_cpu.py:683`):

```c
Work work[4]; thread_t threads[3]; int created[3];
for(int i=0;i<3;i++){ created[i]=pthread_create(&threads[i],0,worker,&work[i])==0; ... }
part(..., work[3].begin, work[3].end);
for(int i=0;i<3;i++) if(created[i]) pthread_join(threads[i],0);
```

## The measurement

Two independent benches, both 64×2560, real ops, stores observable, min-of-N, `taskset -c 4-7`:

| what | µs/call | source |
|---|---:|---|
| `pthread_create` + `join` of 3 threads (isolated) | **34.7 / 35.3** | `spawntest.c` |
| `part()` single-threaded (the whole work) | **174.0** | `poolvs.c` |
| ideal 4-way split (174.0 / 4) | 43.5 | derived |
| **shipped spawn-per-call pattern** | **77.6** | `poolvs.c` |

⇒ **spawn+join overhead = 34.1 µs/call = 44 % of the call.** The two independent measurements of the
overhead (34.7–35.3 and 34.1) agree.

## Applied to the valid 55 °C baseline

| kernel | calls | µs/call now | spawn overhead |
|---|---:|---:|---:|
| `rockchip_quantize` | 438 | 103.4 | **14.9 ms** |
| `rockchip_int8_swiglu_pack` | 62 | 1672 | **2.1 ms** |
| **total** | 500 | | **−17.0 ms** |

Against the measured deficit of **+90.5…+99.0 ms**, that is **≈18 % of the gap** — and it is *free* in
the sense that no arithmetic changes.

## Why it cannot be bit-exact-wrong

- The row partition is unchanged: `work[i] = {rows*i/4, rows*(i+1)/4}`, i.e. the same 4 ranges.
- Each worker still runs the identical `part()` over its rows; per-row arithmetic order (ascending `i`,
  4-lane vectors, same `maximum` reduction) is untouched.
- **But note the partition is not the same as the pool's** (`pool` uses `group=i+1` stepping by 4 over
  chunks). Moving these kernels onto the pool is a *structural* change, and if the split differs the
  per-row results are still identical (rows are independent) but the reduction order inside a row is
  not affected either. **Rows are independent, so any row partition is bit-exact.** That is why this
  candidate is safe where the softmax reorderings were not.

## The fix

Replace `pthread_create`/`pthread_join` in the hot kernels with the **existing** `parallel()` entry
point from `rockchip_pool.c` (already proven live: 117,001 calls, 0 failures). The pool needs a `part`
signature compatible with the kernels' worker; the pool's `part_fn(void**,int,int)` already matches the
`(group, groups)` shape these kernels use.

## Status — deliberately NOT a forecast row yet

**MEASURED mechanism, MEASURED magnitude, bit-exact by construction — but the end-to-end change is not
implemented, so −17.0 ms is still an upper bound.** Five previous rows built on structural arguments were
withdrawn after measurement; this one has real numbers, so it goes in the forecast as
**`MEASURED-CANDIDATE`**, not as `COUNTED`, until an A/B confirms it.

Even at the full −17.0 ms the deficit is **+73.5…+82.0 ms**, so it does not by itself reach a win. It is
the first row in many rounds that *does* move the number in the right direction with evidence.

Files: `spawntest.c` (isolated create/join), `poolvs.c` (the shipped pattern vs single-thread).
