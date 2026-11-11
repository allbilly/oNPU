# attn9 — where the fused attention time actually goes (depth-scan decomposition)

Question raised by the corrected roofline (attention is at **33 %** of its attainable floor, not
62 % — see `../roofline-correction/`): is the loss **fixed overhead** (loops, guards, score writes)
or **per-FMA inefficiency** (load slots / FMA issue)? Those need opposite fixes, so measure first.

Method: compile the INSTR variant (`-DSKIP_SOFTMAX -DSKIP_PV`) and scan the attention depth
(`nope` = 64 / 128 / 256, `width` = nope+32), same geometry otherwise (heads 40, rows 128, causal,
4 A76 workers). `-DINSTR` also exposes `-DSKIP_QK/-DSKIP_SOFTMAX/-DSKIP_PV` component builds.

| nope | full fused | **qk-only** | implied sm+pv |
|---:|---:|---:|---:|
| 64 | 5.930 | **1.357** | 4.573 |
| 128 | 6.402 | **2.257** | 4.145 |
| 256 | **7.520** | **3.362** | 4.156 |

**Fit of qk vs depth: `qk = 0.689 + 0.01044 × nope` (ms).**
- **fixed cost 0.69 ms (20 % of qk)** — loop/guard/score-write overhead independent of depth;
- **marginal cost 10.44 µs per depth unit**, against a causal-FMA-roof marginal of **4.57 µs**
  ⇒ the marginal runs at **44 % of the FMA roof**;
- at nope=256 the whole qk is **3.362 ms vs a 1.317 ms roof = 39 %**.

**sm+pv is essentially flat at ≈4.16 ms** across a 4× depth change (4.57/4.15/4.16) — it is softmax
(≈2.2 ms of transcendentals) plus PV over 128 keys, and **cannot be reduced by any depth-direction
tiling**.

## What this means for the forecast

Measured attention 7.542 ms/call (production label) decomposes as:
- **qk ≈ 3.36 ms** → roof 1.317, so **2.04 ms of headroom** (of which 0.69 is fixed overhead that a
  restructure can attack, and 1.35 is the 44 %-of-roof marginal);
- **sm+pv ≈ 4.16 ms** → PV roof ≈1.17, softmax ≈2.2 irreducible ⇒ ~0.8–1.0 ms of PV headroom.

So the **whole attention headroom is ≈2.9 ms/call = 180 ms/prefill**, matching the corrected
178.6 ms figure — and it is now *attributed*: **~2.0 ms from qk, ~0.9 ms from pv, ~0 from softmax.**
The 20 % fixed qk overhead (0.69 ms/call = 43 ms/prefill) is the cheapest slice to attack
(fewer key-loop iterations / hoisted guards), while the 44 %-marginal needs a register-economic
change (the armv8 16-live-accumulator ceiling documented in `../attn6/`).

## Conclusion

The earlier "attention is structurally closed at 62 %" verdict was wrong twice over: the efficiency
was 33 %, and the loss is **80 % marginal inefficiency, 20 % fixed overhead**. There is a
**43 ms/prefill** prize in the fixed-cost slice alone (qk loop overhead), which is the first
attention work worth doing since it needs no new register economics — it is pure loop-structure
(hoist the `mla_causal_safe_values` guards, cut per-iteration score-write striding, merge the two
k-loops over nope/rope).

Files: `attn_bench.c` + INSTR variant sources (harness), built binaries in `/tmp/ds`.
Measurements: `taskset -c 4-7 ./x_<nope>_<full|qk> bench 0 128`, min-of-7.
