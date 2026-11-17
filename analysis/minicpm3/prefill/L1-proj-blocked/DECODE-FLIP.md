# L1 on the DECODE side - correct numbers and the flip arithmetic

Status: 2026-11-10 ~06:00. Written after retracting a harness units bug (the
earlier "~6 ms/token of pool dispatch" claim is **wrong**; do not chase it).

## Correct units

My standalone harness printed the SUM of one query + one value projection call,
but I read it as "124 calls/token". Correct reading for the CPU MLA projection
(`tinygrad/llm/kernels/rockchip_mla_cpu.c`, capacity=1 decode shape):

```
kernel-only, 4-worker model (pinned CPU4-7 @2.256 GHz, DDR 2112, min-of-5):
  old   0.114 ms per (query+value) pair  -> 62 x 0.114 = 7.07 ms/token
  new   0.098 ms per (query+value) pair  -> 62 x 0.098 = 6.08 ms/token
  delta -0.99 ms/token (-14.0%)
production profile label CPU:rockchip_cpu_mla_projection = 7.316 ms/token
  -> pool dispatch + decode-pool handshake is only ~0.25 ms/token
```

So the 59.0 us/call in the profile is genuine kernel work:
- INLINE (no pool) route: per-call work is one worker's share x4 -> ~230 us/call,
  i.e. ~+21 ms/token. The pool is a ~4x win. **Do not disable it.**
- BATCHING the 124 projection call-sites: not possible bit-exactly - within a
  layer the query projection feeds attention and the value projection consumes
  the pv output; every layer depends on the previous one. No dispatch fix exists.

## L1 decode gain

| change | ms/token | basis |
|---|---:|---|
| 8r x 8c retile | -0.99 | measured, kernel-only, same-shape A/B in one binary |
| skipped output zero-fill (rows==capacity==1) | -0.2 .. -0.4 | removed write volume: (40x1x256 + 40x1x64) x4 B x 124 calls = 3.2 MB/token, single-thread memset ~8-15 GB/s |
| **total** | **-1.2 (-1.0 .. -1.4)** | |

Arithmetic against the 55 C paired A/B comparator (Lead's current best
oNPU decode 5.7466 tok/s = 174.0 ms/token; RKLLM 5.785 tok/s):

```
new token = 174.0 - 1.2 = 172.8 ms  -> 5.787 tok/s   (range 5.780 .. 5.794)
RKLLM     =                              5.785 tok/s
```

i.e. the point estimate lands **+0.03% ahead of RKLLM, with the interval
straddling parity**. This is the same order as the paired A/B noise floor, so it
must be measured as a paired block (n>=2 rounds) and judged on the paired median
ratio, not on one arm.

## Exact next arm

Winning stack env (from the current A/B) **plus**:

```
ONPU_MLA_PROJ_BLOCKED=1
```

Everything else unchanged (recorded MiniCPM recipe flags; if the decode block is
run prefill-on/decode-on keep both, since the same flag gives -165..-180 ms
prefill and one arm then tests both phases).

Gates:
1. `generated_ids` identical to the reference and across arms (bit-exact by
   construction; the decode cap=1 path is covered by
   `test_cpu_mla_projection_blocked_tiling_is_bitwise_identical` and the
   standalone harness).
2. Submit counters unchanged vs the paired control: the run JSON's
   `prefill_submits` field is 934 (or 932 with merge), `decode_submits` unchanged;
   placement unchanged.
3. Optional attribution: profiled decode should show
   `CPU:rockchip_cpu_mla_projection` 7.32 -> ~6.1-6.3 ms/token.
4. Clock bucket by finishing NPU clock; paired rounds at 55 C start.

## Honest risk

- If the win lands inside noise, do not claim it: report the paired median and
  the interval; the decode "flip" claim needs the paired ratio > 1 across rounds.
- The patch is default-off; flag unset = byte-identical behaviour to today.
- No tree outside `/home/orangepi/tg-exp-minicpm` is modified; the patch
  (`patch-vs-tg-exp-stream.diff`) applies cleanly to a fresh copy of
  `/home/orangepi/tg-exp-stream`.
