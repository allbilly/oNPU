# Reviving the NPU MLA-projection lever for PREFILL (analysis, 2026-11-11)

The `ONPU_MLA_NPU_PROJECTION_PREFILL=1` patch (tree `/home/orangepi/tg-exp-mlaproj`) moves the
**absorbed MLA query+value projections** from the CPU kernel to grouped FP16 NPU matmuls during
prefill (decode stays on the CPU path). It was analysed but never hardware-qualified because the
route chosen then (blocked ABI) carried a 227.6 ms repack/unpack. The refactor to the **row-major
grouped ABI** (ABI 9) removed that: measured CPU pack is 0.2351 + 0.6243 ms/call = **53.3 ms/prefill**
(vs 227.6), and the output unpack is a view.

Current situation differs from that analysis in three ways that make this lever MUCH more attractive
than the recorded prediction (~1584 ms):

1. **The CPU projection kernel is now the single biggest host item after attention**: 258 ms /
   124 calls in the five-lever qualified profile (`../budget-20261111/README.md`). The lever removes
   ALL of it.
2. **The costs the old analysis charged against it are partly gone or smaller**: the row-major pack
   is 53 ms; the NPU grouped work streams 162.5 MB of weights ≈ 26 ms at the measured rate; the
   copies are the real cost (~60 ms, inherent: 203 MB fp16 up + 406 MB fp32 down).
3. **We do not need the full lever to win**: current oNPU is 1552.6 ms; RKLLM median 1529 (best
   1417). Removing projection (−258) + pack (+53) + NPU (+26) + copies (+60) = **−119 ms label-level**,
   and with the measured label-sum→TTFT offset that is ≈ **-100…-140 ms TTFT**, i.e. exactly the
   ~135 ms we still need. It also removes the `E_40_128_*` elementwise companions (~45 ms) that the
   CPU projection path pays, pushing the label total further down.

Risks / things to verify before spending a window:
- **Bit-exactness**: the NPU path computes the same math in FP16 CTA matmul. The absorbed projection
  weights are fp16 in the CPU kernel already (`MLAProjection` converts fp16 weights), and the
  accumulated result is FP32 — but the accumulation ORDER differs (NPU vs sequential ascending-k).
  This is NOT guaranteed bit-exact. It may be bit-exact in practice (the earlier row-major ABI was
  hardware-validated on grouped FP16 matmuls reproduces the reference within fp16-accumulation), but
  the ids gate must decide it. If the ids differ, this lever falls under the numerics-basis rule and
  would need the competitor-parity gate — i.e. it would be a SECOND numerics lever, not a bit-exact
  one.
- The patch tree is built on the pre-lever baseline (`tg-exp-stream` lineage), so it must be rebased
  onto the five-lever tree (`tg-exp-rfpool`) before any arm: 6 files differ from `tg-exp-be-clean`
  (rockchip.py, rockchip_mla_projections.py, model.py?, rockchip_int8.py, mla_cpu.{c,py},
  mla_attention.{c,py}), some of which the b1/b2/b4 bundles also touched.
- Decode must stay untouched (the patch already keeps CADA decode on CPU; the flag is prefill-only).

NEXT CONCRETE STEP (Lead, one hardware window): build a rebased tree
`tg-exp-rfproj = tg-exp-rfpool + the mla-projection files from tg-exp-mlaproj`, run the five-lever
arm with `ONPU_MLA_NPU_PROJECTION_PREFILL=1` and check (a) ids vs reference (bit-exact or not), (b)
TTFT, (c) profile: `CPU:rockchip_cpu_mla_projection` gone, `npu_mla_projection_phase_split=true`,
pack labels ≈53 ms, grouped NPU labels ≈13+13 ms, copies ≈+60 ms. Then decide:
- ids identical ⇒ new bit-exact lever, proceed to a paired soak;
- ids differ ⇒ treat as a numerics lever: run the competitor-parity protocol (128-token wikitext
  continuation vs RKLLM) before any claim, and expect it to pass where the fp16-attention lever
  failed because this projection has a much smaller dynamic range than the attention logits.
