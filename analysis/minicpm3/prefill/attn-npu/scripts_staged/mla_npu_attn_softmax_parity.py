"""Tree-kernel softmax parity test (CPU-only) for the FP16 NPU MLA prefill path.

Verifier audit item 3: prove the shipped `mla_npu_pack_prob` arithmetic against the tree's ACTUAL
reference kernel — `rockchip_cpu_mla_softmax` in tinygrad/llm/kernels/rockchip_mla_softmax.c,
compiled by tinygrad's own ClangRenderer — not merely against a numpy model of the documented order.

Reference path (non-fused shipped softmax, same arithmetic the fused kernel inlines): score is scaled
once by the score scale in the qk producer, so we feed pre-scaled scores with -inf on causal-future
keys (exactly what the shipped qk kernel writes), start=0, rows=capacity=128, stride=512+capacity-1.
The kernel output for keys 0..keys-1 is the reference probability row; we compare
fp16(reference) bit-for-bit against `rockchip_mla_npu_pack_prob`.

Run (CPU only, no NPU): DEV=CPU ROCKCHIP_TEST=0 python3 scripts/mla_npu_attn_softmax_parity.py
"""
from __future__ import annotations
import json, math
from pathlib import Path
import numpy as np
from tinygrad import Tensor, dtypes
from tinygrad.llm.kernels.rockchip_mla_softmax import _program
from tinygrad.runtime.support.rockchip_mla_npu_pack import mla_npu_pack_prob

HEADS, CAP, CONTEXT = 40, 128, 512
KEYS = 128
STRIDE = CONTEXT + CAP - 1            # 639, the shipped score stride
SCALE = np.float32(1.0 / math.sqrt(96.0))


def reference_probabilities(raw_scores:np.ndarray) -> np.ndarray:
  """Run the tree's shipped softmax kernel (CPU-only) on the shipped padded score layout."""
  padded = np.zeros((1, HEADS, CAP, STRIDE), dtype=np.float32)
  for r in range(CAP):
    padded[0, :, r, :r+1] = np.float32(raw_scores[:, r, :r+1] * SCALE)   # shipped qk stores score*scale
    padded[0, :, r, r+1:] = -np.inf                                     # causal mask exactly as qk emits it
  scores = Tensor(padded, device='CPU', dtype=dtypes.float)
  start = Tensor(0, device='CPU', dtype=dtypes.int).reshape(1).clone()
  rows = Tensor(CAP, device='CPU', dtype=dtypes.int).reshape(1).clone()
  out = Tensor.empty(1, HEADS, CAP, STRIDE, device='CPU', dtype=dtypes.float).custom_kernel(
    scores.contiguous(), start, rows, fxn=lambda o, s, p, n: _program(o, s, p, n, CAP, None))[0]
  return np.array(out.numpy())[:, :, :, :KEYS]


def main() -> None:
  rng = np.random.default_rng(20261110)
  reports = []
  for sigma in (1.0, 3.0, 8.0):
    raw = np.asarray(rng.normal(0.0, sigma, (HEADS, CAP, KEYS)), dtype=np.float32)
    ref = reference_probabilities(raw)
    ref16 = ref.astype(np.float16)
    got = np.array(mla_npu_pack_prob(Tensor(raw, device='CPU', dtype=dtypes.float), 0, CAP).numpy())
    assert got.dtype == np.float16 and got.shape == (HEADS, CAP, KEYS), (got.dtype, got.shape)
    mism = np.count_nonzero(got.view(np.uint16) != ref16.view(np.uint16))
    # largest absolute difference in probability units (0 if bit-identical)
    diff = np.abs(got.astype(np.float32) - ref.astype(np.float32))
    row = {'sigma': sigma, 'elements': int(got.size), 'fp16_bit_mismatches': int(mism),
           'fp16_mismatch_pct': 100.0 * float(mism) / got.size,
           'max_abs_difference': float(np.max(diff)),
           'note': 'reference = tree rockchip_cpu_mla_softmax kernel compiled by ClangRenderer'}
    reports.append(row)
    print(json.dumps(row))
  out = {'schema': 'mla-npu-attn-softmax-parity-v1', 'NPU_used': False,
         'reference': 'tinygrad/llm/kernels/rockchip_mla_softmax.c rockchip_cpu_mla_softmax, '
                      'compiled by tinygrad ClangRenderer (non-fused shipped softmax arithmetic)',
         'candidate': 'tinygrad/runtime/support/rockchip_mla_npu_pack.mla_npu_pack_prob '
                      '(fp16 P, #pragma STDC FP_CONTRACT OFF)',
         'geometry': {'heads': HEADS, 'capacity': CAP, 'keys': KEYS, 'stride': STRIDE},
         'reports': reports}
  path = Path(__file__).with_name('mla_npu_attn_softmax_parity.json')
  path.write_text(json.dumps(out, indent=2) + '\n')
  print(f'wrote {path}')


if __name__ == '__main__':
  main()
