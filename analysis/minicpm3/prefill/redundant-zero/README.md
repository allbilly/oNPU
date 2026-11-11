# VERIFIED CANDIDATE: delete the redundant 5.24 MB output zeroing — **9.5 ms/prefill**, bit-exact

Found by `host-attn` (the first teammate task to succeed after the provider fix), and **independently
verified by me** in both the source and with my own harness.

## The code

`rockchip_mla_attention.py:105` emits, in the **pv/fused** path, **before** dispatching the worker pool:

```c
for(unsigned long i=0;i<40UL*128*256;i++)out[i]=0;   /* 1,310,720 floats = 5.24 MB */
```

These examples are **out[heads*capacity*values]**, executed **once per call (62 per prefill)** on the **main
thread**.

## It is redundant — verified by reading the consumer

`mla_pv_part_rows2` (the rows path used when `heads%2==0 && rows%4==0 && HEAD_BLOCK==4`) writes:

```c
float *out=w->out+((size_t)head*w->capacity+row)*w->values+c;
*(M4*)out=a0;
if(count>1)*(M4*)(out+w->values)=a1;
if(count>2)*(M4*)(out+2*w->values)=a2;
if(count>3)*(M4*)(out+3*w->values)=a3;
```

It loops `head` over all heads and `row` over all rows in steps of 4, and `c` over all `values` in steps of
4, storing a full `M4` each time. **Every byte the zeroing writes is overwritten.** The only region the
consumer does *not* write is `row >= rows` (the unused capacity tail), and that is exactly what must
still be zeroed for a **partial final chunk**.

## The measurement (my own harness, `zero2.c`)

Same length and form as the shipped loop, 15 reps, min, `taskset -c 4`, with an explicit anti-elision sink:

| form | ms/call | GB/s | per prefill (62 calls) |
|---|---:|---:|---:|
| shipped scalar loop | **0.143–0.154** | 34–37 | **8.9–9.5 ms** |
| explicit `memset` (if clang converts) | 0.144 | 36.5 | 8.9 ms |

**⇒ −8.9 to −9.5 ms/prefill**, and clang does convert it to an efficient store sequence, so the
`memset` form is not faster — **the only way to get the time back is to stop doing it.**

## The change (bit-exact by construction)

- **Full chunk** (`rows == capacity`): delete the loop entirely.
- **Partial chunk** (`rows < capacity`): zero only `heads*(capacity-rows)*values` floats — the tail the
  consumer never writes. That preserves the exact loaded semantics.

## Cross-check against the measured kernel

Fused attention is **461.11 ms / 62 calls = 7,437 µs/call**. A 9.5 ms saving is **1.3 %** of that — small,
but it is a **deletion**, not a tuning, and it is on the critical path before the pool starts.

## Honest status

**MEASURED magnitude (my harness) + VERIFIED redundancy (my source read) ⇒ −9.5 ms projected**, but the
end-to-end change is **not implemented**, so it enters the forecast as a **candidate**, not a counted row.
Against the controlled baseline's **+68.2 ms** deficit it is 14 % of the gap.

Files: `zero2.c` (reproduce: `clang -O2 -mcpu=native -fno-math-errno zero2.c -o zero2 -lm`).
