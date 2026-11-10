# attn3 (STOPPED, kept as the bit-exact fallback): row-paired fused MLA attention

Status: task stopped at the Lead's request (2026-11-10 16:11) because the user
authorized the vendor-style FP16 NPU attention path (new quality gate, see
`../attn-npu/verify/QUALIFICATION.md`). This artifact is kept because it is the best
measured **bit-exact** CPU-attention improvement and becomes relevant again if the FP16
quality gate fails.

What it is: `ONPU_MLA_ATTN_ROWS` (default 0) adds a row-paired variant of the fused
qk+softmax+pv prefill kernel (`mla_qk_softmax_part`): a 2-head block processes **two
rows** sharing each 16-key K tile (2*2*4 = 16 M4 accumulators), so the number of
equal-cost work units doubles (20 blocks -> 5/5/5/5 over the 4 pool workers instead of
10 blocks -> 3/3/2/2), removing the 33% pool imbalance. Per-output FP order is
unchanged (ascending c/key, same mask, same softmax arithmetic, same signed-zero /
non-finite tail guard), giving uint32-identical outputs.

Measured on this box (CPU-only harness that compiles the real emitted kernel for both
variants and runs it with 4 pthread workers at the production geometry: 40 heads,
128 rows, context 512/128 with start=0, causal):
* shipped kernel: median 8.72-8.86 ms/call
* row-paired kernel: median 7.19-7.25 ms/call -> **-1.53 ms/call = -95 ms/prefill**
  (62 fused-attention calls); from ~55% of the FP32 roofline to ~67%.
* exactness: **BIT-EXACT** (uint32 equality) over rows=1,2,3,4,7,8,16,32,64,128,
  context 128/512, chunk edges (start 64/384), and the real tinygrad MLAAttention
  path with the flag on vs off (max diff 0.0).
* not enough to close the prefill gap alone (-95 ms vs the 228 ms host gap), and below
  the -120 ms bar the Lead set; under the new FP16 basis it is not needed.

Files: `attn_rows2.patch` (rockchip_mla_attention.c), `attn_rows2_py.patch` (flag and
wiring: `ONPU_MLA_ATTN_ROWS`, `_attn_rows()`), applies to the shipped tree. Test copy of
the tree: `/home/orangepi/tg-exp-attn2` (hardlink copy; only those two files differ).
Reproduce measurement: compile both C variants with
`clang -O2 -mcpu=native -pthread -DMLA_ATTN_ROWS=0|2`, drive `mla_execute_qk_softmax`
with a 4-thread parallel function at rows=128, heads=40, heads/block=4, context=512.
