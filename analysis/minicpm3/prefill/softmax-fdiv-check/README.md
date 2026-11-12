# REFUTED: the softmax `/sum` pass is already vectorised and costs ~1.3 ms/prefill, not 22–45 ms

`host-attn` proposed the largest remaining attention candidate: that `rockchip_mla_attention.c:622`
`for(k=0;k<total;k++) sc[r][h][k]/=sum;` runs **655,360 scalar divides per call** costing
**0.36–0.73 ms/call ⇒ 22–45 ms/prefill**, fixable by hand-vectorising to `fdiv v.4s`.

**Both the count and the cost are wrong, and I measured it directly.**

## The emitted instruction is already vector

`fdiv.c` reproduces the loop shape and I inspected the **compiled asm**:

```
$ objdump -d fdiv | grep -oE 'fdiv\s+v[0-9]|fdiv\s+s[0-9]' | sort | uniq -c
      2 fdiv	v1
      2 fdiv	v2
```

**clang emits `fdiv v1` / `fdiv v2` — vector divides, not scalar.** There is no hand-vectorisation
left to do; the proposed fix is already the shipped behaviour.

## The measurement

| quantity | value |
|---|---|
| one pass over 128 keys (min of 20 × 200 reps) | **0.0846 µs** |
| passes per call (4 `(r,h)` × 64 row-pair iterations) | **256** |
| per call | **0.022 ms** |
| per prefill (62 calls) | **1.3 ms** |

The claim of 0.36–0.73 ms/call is **16.6× too high**, so **22–45 ms does not exist**; the true
figure is **~1.3 ms/prefill (0.3 % of the 461 ms attention budget)**.

## Also refuted in the same message

- **Packed transpose**: the teammate bounded it correctly at **1.0–3.1 ms/prefill** after being asked
  to check, i.e. not a 60 ms path. Accepted as a small counted item.
- **Overlap host/device**: the teammate independently confirmed it is **impossible** — the replay emits
  one *blocking* ioctl per submit, so no host statement can run between submit and wait, and every host
  op consumes the immediately preceding device output. **0 ms, closed** (matches my own finding: no
  FENCE, no completion query).
- **Four-way `(r,h)` merge**: proposed as a second bit-exact item worth 9–18 ms by hiding the serial
  `sum` chain. That chain's exposure was never measured and the `/sum` estimate above shows the
  teammate's per-element costs are over-stated by ~17×, so this stays **unverified — not counted**.

## Why this matters

This is the sixth structural claim from a teammate that measurement has refuted, and the pattern is
identical each time: **a plausible instruction-level story, with plausible cycle counts, that does not
survive a compile-and-count.** The discipline that catches it costs one 30-second bench: reproduce the
loop shape, look at the emitted instructions, and time it.

Files: `fdiv.c` (reproduce: `clang -O2 -mcpu=native -fno-math-errno fdiv.c -o fdiv -lm`).
