# Causal softmax skip in the fused attention kernel — bit-exact, ~−2 % (below the bar)

Idea: in the rows2 fused kernel the causal mask fills the tail of each score vector with `-inf`;
softmax then computes `exp2(-inf)=0`, sums `0.0f` into the denominator and divides it — for every
key past the row's own causal end. With `MLA_CAUSAL_WORK=1` (on for prefill) the end index `end0/end1`
is known, so the max/exp/sum divide can stop at `end_r` and zero the tail directly.

Bit-exactness: the dropped terms are `+0.0f` additions in the same order, and `0/sum == 0`, so the
kept probabilities are unchanged. Verified: identical FNV-1a over the full 5 MB output buffer
(`87bd1a43` both variants, rows=128/start=0/context=512).

Timing (4 A76 workers, interleaved pairs, 5 samples each, quartile-wide run-to-run spread):

| run set | base median | candidate median | ratio |
|---|---:|---:|---:|
| 1st set (6 pairs) | 8.45 | 8.37 | 0.99 |
| 2nd set (5 pairs) | 8.68 | **8.49** | **0.978** |
| combined paired deltas | — | 0.03…0.56 ms | **median 0.397 ms/call** |

i.e. **≈ −0.4 ms/call ⇒ ≈ −25 ms over 62 prefill calls** if it holds — but the noise band on this
box is ±0.5 ms/call on a single harness run, so this is **not yet a defensible claim**. The
functional saving is bounded by the causal work fraction: with start=0 and rows=128 the average row
uses `(row+1)/total` of the key range, so the tail-skip removes ~half of the softmax work, but the
softmax is only ~26 % of the fused kernel (2.02 of 7.87 ms/call), so the ceiling is ≈ −0.5 ms/call.

Verdict: **real but small (~2 %), keep as a default-OFF candidate; needs a hardware ABBA arm to
confirm, and it alone cannot close the 91 ms gap.** Not wired into a tree yet.

Files: `attn_src.c` (candidate kernel copy with the skip), `kernel_base.c` (pristine shipped
kernel), `prologue.h`, `base.c`/`cand.c` (harness drivers), `driver_part.c`, binaries `attn_base`/
`attn_cand`, `build.sh`.
