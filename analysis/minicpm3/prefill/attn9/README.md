# attn9 — where attention time goes (depth scan) + a fast-causal probe NOT publishable

## 1. The depth-scan decomposition (SOLID — this is the finding)

Question raised by the corrected roofline (attention is at **33 %** of its attainable floor, not
62 % — see `../roofline-correction/`): is the loss **fixed overhead** (loops, guards, score writes)
or **per-FMA inefficiency** (load slots / FMA issue)? Those need opposite fixes, so measure first.

Method: INSTR variant (`-DINSTR -DSKIP_SOFTMAX -DSKIP_PV`) over attention depth 64/128/256
(`nope`, `width=nope+32`); geometry otherwise production (heads 40, rows 128, causal, 4 A76).

| nope | full fused | **qk-only** | implied sm+pv |
|---:|---:|---:|---:|
| 64 | 5.930 | **1.357** | 4.573 |
| 128 | 6.402 | **2.257** | 4.145 |
| 256 | **7.520** | **3.362** | 4.156 |

**Fit: `qk = 0.689 + 0.01044 × nope` (ms).**
- **fixed cost 0.69 ms = 20 % of qk** — independent of depth (loop/guard/score-write overhead);
- **marginal 10.44 µs per depth unit** vs the causal-FMA-roof marginal **4.57 µs** ⇒ the marginal
  runs at **44 % of the FMA roof**;
- whole qk at nope=256: **3.362 ms vs a 1.317 ms roof = 39 %**.
- **sm+pv is FLAT at ≈4.16 ms** across a 4× depth change ⇒ softmax (≈2.2 ms transcendentals) + PV
  over 128 keys; **no depth tiling can reduce it**.

⇒ attention's 178.6 ms headroom is **attributed**: ~2.0 ms/call from qk, ~0.9 from pv,
~0 from softmax; and **43 ms/prefill is pure fixed qk overhead** (no new register economics needed).

## 2. Fast-causal probe (`mla_fast_causal`) — bit-exact, but UNMEASURABLE in this window

Observation: in the full-capacity prefill call (`start==0, rows==capacity`) each row's causal end is
`row+1` by construction (the softmax wrote `-inf` there), so the O(width) per-row
`mla_causal_safe_values` scan is provably redundant. Variant `fastcausal_kernel.c` skips it behind a
flag and is **bit-exact**: identical FNV over the full 5 MB output (`87bd1a43` both modes) and
`cmp` of the two output files is identical.

**Timing is not reportable.** The harness noise floor in this session, measured with the **same
binary** run twice alternately (8 pairs), was median −0.126 ms with a **spread of 2.235 ms/call** —
and the same binary drifted 8.13 → 10.33 ms within minutes (`kswapd0` active, memory pressure from a
concurrent 13 GB cache scan, 69 °C). The candidate effect is expected ≤0.69 ms/call, i.e. **18×
smaller than the noise**. A 2-vs-2 or even 8-pair A/B cannot resolve it here.

**Disposition:** keep as a default-OFF candidate, wire it only if a quiet box can resolve it, or fold
it into a change that is large enough to measure. Do **not** quote a number for it.

## 3. What this implies

The "attention is structurally closed at 62 %" verdict was wrong twice over: efficiency was 33 %,
and the loss is **80 % marginal inefficiency + 20 % fixed overhead**. The cheapest slice is the
**43 ms/prefill fixed overhead**, but this window cannot measure it, so the next attention work
should either (a) be bundled with the host levers into one arm big enough to measure, or (b) wait
for a quiet single-owner window with the 13 GB cache scan stopped.

Files: `bench_fast.c`, `fastcausal_kernel.c`, `base_kernel.c`, binaries `attn_a9`/`attn_fc`,
`out_slow.bin`/`out_fast.bin` (the `cmp` proof). Depth-scan binaries were built in `/tmp/ds`
(`x_<nope>_<full|qk>`), invoked `taskset -c 4-7 ./x_... bench 0 128`, min-of-7.
