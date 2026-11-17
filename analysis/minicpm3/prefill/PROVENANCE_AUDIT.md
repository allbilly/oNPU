# PROVENANCE AUDIT — what "bit-exact" actually compares, and whether the W8A8 bar is even checkable

**Status (2026-11-14): historical audit.** Its old W8A8-only fairness recommendations are retired;
the current declared basis is oNPU Q8_0 GGUF versus RKLLM w8a8. “Bit-exact” refers to oNPU versus
its own reference, not competitor token parity. See `PUBLISH.md`.

The user asked the sharpest question of the campaign: *"aren't we checking ref against RKLLM tokens? why
W8A8, is RKLLM running W8A8?"* Here is the verified answer, including one finding that invalidates part
of the record.

---

## 1. Is RKLLM running W8A8? **YES — for LFM and ChatGLM; UNVERIFIED for MiniCPM3.**

**Proven for LFM2.5-VL** — `artifacts/LFM2.5-VL-450M-text-w8a8-opt1-ctx512.rkllm.provenance.json`:
```json
{"do_quantization": true, "quantized_dtype": "w8a8", "quantized_algorithm": "normal",
 "target_platform": "rk3588", "toolkit_version": "1.3.1"}
```
**ChatGLM3-6B** artifact is named `chatglm3-6b-rk3588-w8a8-opt0.rkllm` (6.53 GB).

**MiniCPM3-4B** artifact is `MiniCPM3-4B_RK3588_w8a8.rkllm` — **name says w8a8, but there is NO
`provenance.json` for it** in `artifacts/`. The only provenance files present are for LFM variants.
**⇒ The MiniCPM3 W8A8 claim rests on the FILENAME, not on a conversion record.** This should be
checked (a conversion config or an `rkllm` artifact introspection) before the bar is quoted again.

## 2. Is the W8A8 bar real at the *kernel* level, or only at the *model* level? **Both, and they differ.**

The vendor's **dom0 GEMM stream IS int8 A16/C4** — `DISPATCH.md` §5 documents the SDK A16/C4 register
recipe (`0x107c` = surface M=64, `0x1010` = 32 A16 activation blocking, `0x1040` = weight banks), and oNPU
already implements nearly that exact override set in `int8_sdk_bodies()`. So for **projections/FFN**, vendor
and oNPU are both int8 → **comparable and bit-exactness is meaningful**.

The vendor's **dom1 attention stream IS FP16**, not int8 — `DOM1_HELPERS.md` decodes it as
`[DPU 69-word staging] → [CNA FP16 matmul 108-word]`, with weight stride `0x1034 = 192 = 2*96` proving
**2 bytes/element = FP16**, and states it outright: **"Exactness: NOT bit-exact."**

**⇒ RKLLM W8A8 is a mixed-precision pipeline: int8 for the GEMMs, FP16 for attention.** That is the fact
the whole campaign's framing missed. "The W8A8 bar" is therefore **not a like-for-like numeric bar**
against oNPU's all-INT8-plus-exact-FP32-attention stack. oNPU is *more* exact than the rival on attention
and *equally int8* on GEMMs.

## 3. Do we compare against RKLLM's token ids? **NO — and we CANNOT, because RKLLM emits none.**

`recorded_reference.json` (sha `69d2b997…`) defines `reference_ids` and its provenance block is:
```
"clean_cohort": {"dir": "runs/clean-minicpm-onpu-20261106", ...}
```
That is **an oNPU run**. So **"bit-exact" = oNPU-vs-oNPU reproducibility**, pinned to a recorded oNPU
cohort — *not* parity with the competitor.

And RKLLM's own report has **no ids at all**. `rkllm/rkllm.json` keys:
`schema, model, model_sha256, tokens, tokens_sha256, input_tokens, new_tokens, runner, protocol, sampling,
clocks_*, runs, warmups, measured, median_first_token_ms, median_prefill_ms, median_decode_tps, …`
`measured[0]` = `mode, run, prefill_tokens, prefill_ms, prefill_tps, decode_steps, decode_ms, decode_tps,
first_token_ms, memory_mb, t_rel_s, clocks`.
**`has generated_ids anywhere: False`.** The vendor runner measures **timing only**.

⇒ **The "identical generated_ids vs RKLLM" bar was never achievable**, because the rival never produced
token ids. Any statement of the form "we match RKLLM bit-exactly" is unsupported. The correct statement is
**"our ids equal our own recorded reference"** (reproducibility), plus a **separate, non-bit-exact
quality judgement** (coherence/uniq-count vs the rival's prose).

## 4. Was the FP16 attention lever rejected on the right test? **Partly — on the right *evidence*, the wrong *rationale*.**

The parity test that cut it was **correct and fair**: same prompt (`r1_wikitext`), 128 tokens, both engines'
*text*, not ids — oNPU-FP16 gave 4 distinct ids/128 (max run 123, period-1 attractor) vs RKLLM's coherent
36 distinct, max run 2. **That is a genuine quality failure and the CUT is justified on that evidence.**

**But the rationale attached to it — "replaying the vendor's FP16 is barred by the W8A8 bit-exact bar" —
is wrong**, because (a) the vendor *itself* uses FP16 attention, and (b) the bar was never a cross-engine
id comparison. The lever was also judged against **oNPU-FP32-attention** output as its reference, i.e. it
was made to fail *our* exactness standard while the rival operated on a looser one.

**⇒ The FP16 path deserves a fair re-evaluation**: keep it if it matches **oNPU's own reference ids** (it
does not, per the 4/128 attractor) — that finding stands — but stop describing it as "violating the W8A8
bar against RKLLM", which is a different and untrue claim. And **QK-only FP16 was never tested at all.**

## 5. Why this matters for the "replay" question

The user's replay idea is **more defensible than my handoff framed it**. I wrote that replay is barred by
"the W8A8 bit-exact bar". The accurate statement:

- Replay is barred because the **dumped attention math is FP16** and **our recorded reference is an exact
  FP32-attention oNPU run**, so replaying it changes *our own* numbers away from *our own* reference.
- It is **NOT** barred by any comparison to RKLLM, because that comparison has never existed and cannot
  (no rival ids).
- And since **the rival runs FP16 attention**, replaying it puts us on the **same numeric basis as the
  rival** — which is arguably the *fairer* comparison, not a violation.

**So the honest options are:**
| basis | fair? | achievable? |
|---|---|---|
| oNPU exact-FP32 attention vs rival FP16 attention | stricter for us | today's shipped state |
| oNPU FP16 attention (vendor-style) vs rival FP16 attention | **like-for-like** | measured **−157.1 ms**, but 4/128 degenerate |
| **oNPU QK-only FP16, PV exact** | in between | **untested** |

## 6. Concrete actions this audit demands

1. **Get MiniCPM3's real conversion provenance** (config or artifact introspection) — the W8A8 label is
   currently filename-only. Until then do not assert it.
2. **Restate the bar in every document**: "bit-exact" = *identical to our own recorded oNPU reference*
   (sha `69d2b997…`); it is **not** competitor parity, and the rival emits no ids.
3. **Re-title the FP16 CUT** with the evidence-based reason (4/128 attractor vs coherent prose) and
   **remove the "violates W8A8 bar vs RKLLM" claim** from all copies, including `AGENTS.md` and the skill.
4. **Test QK-only FP16** — it is now the only candidate that is both (i) physically reachable
   (same NPU registers, confirmed), (ii) precision-plausible (softmax damps QK error), and (iii) never run.
5. **Stop calling the rival "W8A8" without qualification.** Call it "**mixed: int8 GEMMs + FP16 attention**".
