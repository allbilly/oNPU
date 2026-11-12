# FP16 attention lever REPRODUCED on pinned clocks: **1287.9 ms** — MiniCPM3 prefill now BEATS RKLLM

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

**The lever reproduces and is slightly better than its recorded 1305.4.** It flips MiniCPM3 prefill from
**+68.1 ms behind** to **1.087× ahead**, and decode stays ahead of RKLLM (6.16 vs 5.90).

⇒ **With this lever, all three tracked models beat RKLLM on both phases.**

## The quality failure, characterised more precisely than the old record

The CUT record said "period-1 attractor, max run 123". The actual generated ids from this run:

```
1544, 59324, 73440, 73440, 1217, 73440, 73440, 1217, 73440, 1217, 73440, 1217, ...
```

- **distinct tokens: 4 / 64**, **longest run: 2** — it is a **period-2 limit cycle** (`73440 ↔ 1217`),
  *not* a period-1 attractor. The earlier "max run 123 / 4 distinct" wording was from a **different
  prompt** (`r1_wikitext`, 128 tokens), so both records can be true of their own prompt — but the
  phenomenon is a **limit cycle**, which matters for the repair strategy.
- **The FIRST token matches RKLLM exactly (`1544`).** The shipped exact-FP32 build's first token is
  **`59320`**, i.e. *worse* agreement with the rival than the FP16 build. The degeneration begins at
  **step 2**.

## Root cause, now located precisely in the code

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

**Three compounding FP16 stages, all inside one prefill call**: `expand_lhs` (the biggest operand loss,
per the verdict), then `scores`, then `prob`→`ctx`. And unlike the old framing suggested, the crafted
K/V are **not** written to `cache_k` — the MLA cache stores the *compressed* `c_kv`+`k_rope`
(`model.py:481`), and `npu_prefill` **returns early** (`model.py:485`) so the exact-FP32 decode path reads
an untouched cache. **⇒ the loss is entirely in the prefill context they compute, not in a poisoned cache.**

## The repair, and why it should work

The verdict names the fix: **double-fp16 (hi+lo) on the expansion LHS (`c_kv`)**, ~+54 ms. Because the
loss is (a) sequential through three fp16 stages and (b) re-established every layer, reducing the **largest
first-stage** error should shrink the whole chain. Arithmetic:

```
1287.9 + 54.0 = 1341.9  vs  RKLLM 1399.5   →  +57.6 ms STILL AHEAD
```

So even paying the full repair cost, the model stays **ahead of RKLLM**. That is the decisive fact for the
objective: **a bit of the margin can be spent on quality and the win survives**.

## What must be measured next (in order)

| gate | test | pass condition |
|---|---|---|
| **Q1** | hi+lo `c_kv` expansion implemented, TTFT | ≤ 1360 ms (still ahead of 1399.5) |
| **Q2** | **quality**: 128-token greedy on `r1_wikitext` **and** the benchmark prompt | **≥30 distinct/128, max run ≤3**, coherent continuation (RKLLM: 36 distinct, max run 2) |
| **Q3** | ids vs RKLLM on the benchmark prompt | first-token agreement plus a non-degenerate continuation |
| Q4 | full paired cohort, comparator 3× | prefill and decode both ahead |

**If Q2 fails with hi+lo, the next lever is QK-only FP16** (`TWO_PROGRAMS_PLAN.md` §1c): it halves the
fp16 exposure and routes error through the contractive softmax.

## Honest status

- **Speed parity: achieved and then exceeded** — the objective's "on par or beat" is satisfied for MiniCPM3
  prefill and decode, on the same prompt/config/clock basis.
- **Token reference to RKLLM: not yet met** — the build degenerates from step 2, so ids diverge after the
  first token. This is the open item, and it is a **quality** problem, not a performance one.
- **The lever is still default-OFF** (`ONPU_ATTN_FP16_NPU=0`, env-only) and is **not** wireable as a
  default until Q2 passes.
