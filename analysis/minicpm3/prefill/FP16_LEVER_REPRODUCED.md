# FP16 attention lever REPRODUCED on pinned clocks: **1287.9 ms** — MiniCPM3 prefill now BEATS RKLLM

**Status (2026-11-14): this is a historical single-window result, not the current verdict.** The
later cohort attributed to the experimental FP16 path is faster but emits 4 distinct IDs/64 with a
period-2 cycle; the cause remains unidentified. Its receipt does not serialize the raw FP16 env value.
The shipped exact-FP32 build loses by +64.7…+183.7 ms across five strict-clock cohorts. Do not use
this file's broad cross-model win or causal claims as current.

Round 1 of the new objective. Clocks pinned (NPU min=max=1 GHz, DDR min=max=2112 MHz, CPU6 2.256 GHz,
governor `performance`, cpuidle state1 disabled), box idle, 54 °C start.

## Validity — no gates failed

| gate | result |
|---|---|
| trials off-target clocks | **0 of 8** |
| `initial_clocks` NPU / DDR | 1 GHz / 2112 MHz ✅ |
| sd across 5 measured trials | **1.5 ms** |
| tree integrity | **12/12 files match `manifest.json` sha256** |
| decode sentinel | 6.14–6.16 tok/s ✅ |

## Result

| build | TTFT (ms) | vs RKLLM 1399.5 | decode |
|---|---:|---:|---:|
| **FP16 NPU attention (this arm)** | **1287.9** (sd 1.5) | **−111.6 ⇒ 1.0867× FASTER** | **6.16 tok/s** |
| recorded CUT figure | 1305.4 | −94.1 | 6.02 |
| shipped exact-FP32 | 1467.6 | **+68.1 behind** | 5.78 |
| RKLLM comparator (n=15) | 1399.5 | — | 5.90 |

On this historical single-window run, the FP16 arm measured 1287.9 ms / 6.16 tok/s against the
recorded comparator. This is not the current qualifying cohort and does not establish a shipped-build
result.

The earlier claim that this established a win for all three tracked models is withdrawn; this
single-model, single-window result cannot support a portfolio-wide conclusion.

## The quality failure, characterised more precisely than the old record

The CUT record said "period-1 attractor, max run 123". The actual generated ids from this run:

```
1544, 59324, 73440, 73440, 1217, 73440, 73440, 1217, 73440, 1217, 73440, 1217, ...
```

- **distinct tokens: 4 / 64**, **longest run: 2** — it is a **period-2 limit cycle** (`73440 ↔ 1217`),
  *not* a period-1 attractor. The earlier "max run 123 / 4 distinct" wording was from a **different
  prompt** (`r1_wikitext`, 128 tokens), so both records can be true of their own prompt — but the
  phenomenon is a **limit cycle**, which matters for the repair strategy.
- The first token in this custom run matches the token recorded for its RKLLM comparator. This is
  not competitor-token parity from the audited benchmark artifacts; the current comparison basis
  does not establish RKLLM generated-ID parity.

## Historical implementation path (not a root-cause finding)

`rockchip_mla_npu_attn.py:110-122` shows the hook's data flow:

```python
exp_lhs = pack.mla_npu_pack_expand_lhs(dense_k, rows)          # (heads,cap,256) **fp16**
k_nope  = _grouped_fp16(exp_lhs, self.kb, ...)                 # (heads,cap,64) f32 from fp16 lanes
v_exp   = _grouped_fp16(exp_lhs, self.vb, ...)                 # (heads,cap,64) f32 from fp16 lanes
ka = pack.mla_npu_pack_k(k_nope, dense_kr, self.capacity)      # -> ROCKCHIP  (the K the scores use)
va = pack.mla_npu_pack_v(v_exp, self.capacity)                 # -> ROCKCHIP  (the V the ctx uses)
scores = _grouped_fp16(qa, ka, self.capacity)                   # fp16 lanes
prob = pack.mla_npu_pack_prob(scores, 0, rows, addr)            # fp16 probabilities
ctx = _grouped_fp16(prob, va, self.v_dim)                       # fp16 lanes
```

This code excerpt records the historical hook's FP16 stages; it does not identify the output defect.
Later evidence shows FP16-vs-exact prefill top-1 agreement at 128/128, bit-identical `cache_k` tensors,
and a post-prefill divergence. The cause remains unidentified; do not attribute it to these stages
without new evidence.

## Current status and required gate

The experimental path remains default-OFF. `cohort-224828` reports 1304.3 vs 1395.7 ms (1.0701×)
and 6.160 vs 5.923 tok/s (1.0400×); source hashes and the submit signature support experimental-path
attribution, but the raw env value was not serialized. The run emits 4 distinct IDs/64 with a period-2
cycle. The cause is unidentified and the result is not quality-qualified. Do not count isolated repair
costs or historical projections as a measured win; use `FINAL_VALID_PAIRED_COHORT.md` and `PUBLISH.md`.

## Historical run status

- The 1287.9 ms / 6.16 tok/s values above are measurements from this named historical run only.
- Current exact-FP32 shipped-build prefill loses by +64.7…+183.7 ms across five strict-clock cohorts.
- Experimental FP16 timing is faster in `cohort-224828`, but output divergence remains unexplained;
  the feature stays default-OFF and is not quality-qualified.
