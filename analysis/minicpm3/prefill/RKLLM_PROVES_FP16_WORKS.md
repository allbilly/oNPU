# RKLLM proves FP16 attention does NOT have to degenerate — so our failure is implementation, not physics

**Status (2026-11-14): the causal conclusion in this historical Round-3 title is unsupported.**
RKLLM's coherent output does not identify why the oNPU experimental path diverges; current evidence
leaves that cause unknown. Keep the listed observations scoped to their original run.

Round 3, the decisive reframe.

## The four facts, all measured

| # | fact | evidence |
|---|---|---|
| 1 | **The NPU has no F32 path.** Every operand is forced fp16: `pack_grouped_weight → weight.half()` (rockchip.py:66), `lhs → x.half()` (:89), `grouped_matmul → x=x.half()` (:189). | grep, verified |
| 2 | **RKLLM must therefore use fp16 attention — it has no other option on this silicon.** Confirmed independently by its captured programs: `0x1034 = 192 = 2·96` ⇒ 2 bytes/element. | `DOM1_HELPERS.md` |
| 3 | **RKLLM with fp16 attention produces 29 distinct tokens/64, max run 1, ZERO adjacent repeats**, coherent prose. | token capture this session |
| 4 | **Our fp16 build produces 4 distinct/64 and a period-2 cycle** `73440 ↔ 1217`. | `fp16-repro-20261112-173823` |

**⇒ Fact 2 + Fact 3 together prove: fp16 attention is NOT inherently degenerate on this hardware.**
The vendor runs the same precision and gets coherent text. **So the degeneracy is specific to our
implementation's precision chain, not a property of fp16.**

That invalidates the CUT verdict's framing ("inherent systematic FP16-rounding accumulation … the route
from here is bit-exact host-side work"). The rounding *is* systematic, but the vendor tolerates it — so
our chain must be **more lossy than the vendor's**, or lossy in a **different place**.

## Where our chain differs from the vendor's, structurally

| stage | vendor | ours (FP16 lever) |
|---|---|---|
| expansion `k_nope = c_kv @ W_kb` | DPU staging + **fp16 CNA** | fp16 grouped_matmul ✅ same |
| expansion `v = c_kv @ W_vb` | fp16 CNA | fp16 ✅ same |
| **scores `q @ [k_nope\|k_rope]ᵀ`** | fp16 CNA, **m=64 chunked, ctx 64 and 128 separately** | fp16, **m=capacity 128, all keys at once** |
| softmax | **on CPU, exact** | on CPU, exact ✅ same |
| `ctx = P @ v` | fp16 CNA | fp16 ✅ same |
| **operands entering attention** | unabsorbed q, k, v (fp16-class) | **`c_kv` arrives as f32 that we re-round to fp16 via `mla_npu_pack_expand_lhs`** |

**The single biggest structural difference is the scores geometry:** the vendor computes QK in **two
64-row chunks** against **ctx-64 and ctx-128 separately**, while we compute **128 rows × all keys in one
fp16 matmul**. A 128-row fp16 m-dimension accumulates twice as many partial products per output element
as a 64-row one — the vendor's chunking is not arbitrary, it is **precision-motivated**.

`DISPATCH.md` §3 already documents this and I had not connected it to the quality problem:
> *"Two row passes are needed for a 128-token prompt (the surface is 64 rows) … the vendor prefill
> matmuls use M=64 A16/C4 surfaces with explicit chained row splits, just like oNPU's 2 × 64-row
> passes."*

So the repair is not "hi+lo on c_kv" — it is **compute the scores exactly the way the vendor does**: 
**M=64 chunked scores**, which halves the accumulation depth in the stage that directly decides the
argmax.

## Revised candidate ranking (replaces WHAT to try next)

| # | candidate | why |
|---|---|---|
| **C1′** | **fp16 scores with M=64 chunking** (two 64-row passes, matching the vendor) | the vendor's own geometry; halves accumulation depth in the argmax-deciding stage; **no new precision mechanism**, just the vendor's tiling |
| C2 | QK-only FP16 (expansion+PV exact) | removes 3 of 4 rounding points but keeps the 128-row geometry |
| C3 | hi+lo on `c_kv` | the verdict's proposal; narrows one stage |
| ~~C0~~ | F32 NPU | **does not exist** — closed by fact 1 |
| D | keep exact FP32 (+68.1 ms behind) | status quo |

**C1′ is now the lead candidate**: it is *exactly* what the captured vendor program does, it is the only
candidate that changes the argmax-deciding stage's *accumulation depth*, and the objective explicitly
authorises using the dumped NPU programs.

## The decisive gate

> **64/64 identical `generated_ids` vs the exact build.** 63/64 is a fail — one early flip re-seeds the
> cycle.

And a second, softer read: **distinct-token count and max run close to RKLLM's 29 / 1**.

## Honest status of the round

- **Speed parity holds and is exceeded**: FP16 lever 1287.9 ms (sd 1.5) vs RKLLM 1399.5 ⇒ **1.0867×**.
- **Quality still fails**, but the failure is now **bounded and explained**: not "fp16 is too lossy"
  (the vendor proves otherwise) but **"our scores geometry is 2× deeper than the vendor's"**.
- **No F32 escape hatch exists** — so the choice really is fp16-NPU (fast) or exact-CPU (slow), and the
  vendor's answer to that choice was fp16 + vendor tiling. That is the path.
