# Mixed exact/FP16 attention hybrid — NEGATIVE (2026-11-11)

Question: can we recover FP16-attention *quality* by keeping the numerically worst layer(s) exact
and running FP16 NPU attention everywhere else? Block 0 was the worst layer by construction
(scaled logits RMS ~212, ~half the rows near one-hot), so the cheapest test is exactly that layer
on the shipped FP32 CPU path and the remaining 61 blocks on FP16.

Run (Lead hardware, single window; debug tree `/home/orangepi/tg-debug-t2b` = frozen FP16 tree +
the env-gated `ONPU_ATTN_FP16_NPU_SKIP_LAYERS` diagnostic; all other files byte-identical to the
frozen manifest 12/12):

```
probe_prefill_arm.sh FP16-SKIP0 tg-debug-t2b 64 \
  "ONPU_ATTN_FP16_NPU=1 ONPU_ATTN_FP16_NPU_SKIP_LAYERS=0"
```

Result (measured trial): TTFT **3381.2 ms**, decode 4.398 tok/s,
ids `[1544, 16371, 1501, 3321, 19886, 19886, 19886, 19886, ...]` — **still degenerate** (5 distinct
tokens then a period-1 run of 19886), and nowhere near coherent text. Reference ids are
`[59320, 0, 1345, 28191, 1377, 1358, 2017, ...]`.

Interpretation: the quality loss is **not** attributable to one amplifier layer — it survives with
block 0 exact, so it is distributed across the FP16 layers (consistent with the earlier evidence:
two-block CPU-emulation also degenerates; the iid-noise control keeps 64/64 reference ids so it is
systematic rounding). Also the mixed arm is much slower (3381 ms) because skipping a layer forces
the non-native path, so even a correct hybrid would not keep the win.

**Verdict: the FP16-attention lever stays CUT.** No hybrid variant pursued further; the bit-exact
route (b1+b2 levers, currently ~1573 ms vs RKLLM ~1425 in a paired soak) remains the path to the
last benchmark phase.
