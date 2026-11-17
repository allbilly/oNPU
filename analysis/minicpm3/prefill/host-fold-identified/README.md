# The two biggest foldable host labels — identified with the label-semantics key

**Status (2026-11-14): historical diagnosis; the proposed `E_40_128_64_4` fold target was
misidentified.** Production-graph instrumentation found the copy occurs upstream of the proposed
fold site, which is therefore a no-op. See `../attn-direct-value/README.md`; do not count its
projected saving.

Target: `CPU:E_40_128_64_4` **26.64 ms / 62 calls** and `CPU:E_40960_4` **5.10 ms / 124 calls**
(re-profile `../arms/F32W2-ON1/profile.jsonl`, prefill submit-event counter `submits=932`; that
profile's captured/native NPU-label counts are 934, an unresolved two-call difference). Together
≈**31.7 ms** on a 1488 ms TTFT.

## The key that unlocks them: what an `E_*` label actually means

Previously these labels were unidentifiable because everyone (me included) read the numbers as
logical element counts. They are not. From `tinygrad/codegen/opt/postrange.py::get_optimized_ast`:

```python
k_type = "r" if self.reduceop is not None else "E"
name = k_type + "_".join(['']+special_ops+[x.src[0].render() for x in self.rngs])
```

i.e. `E_<r0>_<r1>_...` is the **product of the non-DEVICE loop ranges after vectorization is folded
into the last range** — the kernel's iteration shape, not the tensor's shape. Verified against the
profile:

| label | ranges × vec | elements | matches |
|---|---|---:|---|
| `E_128_640_4` | 128×640×4 | 327,680 | 128 rows × 2560 hidden (the residual add) ✓ |
| `E_40_128_64_4` | 40×128×64×4 | 1,310,720 | heads 40 × rows 128 × 256 (query out, 256=64×4) ✓ |
| `E_40960_4` | 40,960×4 | 163,840 | 128 rows × 1280 (one k-tile of the 12800 joint) ✓ |
| `E_128_960_4` | 128×960×4 | 491,520 | 128×3840 (q_a output) ✓ |

## Historical chain diagnoses and their disposition

- `E_40_128_64_4`: the label and execution-order observations remain historical profile evidence,
  but the proposed fold site was wrong. Real-call instrumentation found the production input was
  already a `COPY` before reaching attention; removing `capacity_input(...).contiguous()` downstream
  removes no work. The guarded direct-value path measured **0 ms** and must not be counted.
- `E_40960_4`: the proposed standalone down-quantize slice did not reproduce as a separate kernel in
  the later tree; it folded into producer/quantize work. Treat its saving as **0 ms until re-profiled**.
- No current fold target or saving is established by this file. Keep the label-semantics key above as
  a historical aid, not as a wiring plan or current prefill budget.

## Status

The original profile locations were real, but the inferred copy site was wrong. The later production
graph diagnosis and zero-saving result in `../attn-direct-value/README.md` supersede the proposed
26.6 ms direct-value fold. Rejected: do not implement or re-test that fold; the down-quantize idea
also has no measured standalone saving in the later tree.

Evidence: `../arms/F32W2-ON1/profile.jsonl` (execution-order positions), `tinygrad/codegen/opt/
postrange.py` (label semantics), `tinygrad/llm/kernels/rockchip_mla_attention.py:224` (the copy
site), `rockchip_padding.py:37` (`capacity_input`).
