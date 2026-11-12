"""Compare `cache_k` after a real generate() prefill between the exact and fp16 builds.

This is the single-target test from round 20: the logits dumps prove the prefill LOGITS are near-exact,
yet the arms' first token differs, and the only state the dump bypasses is `cache_k` (written by
generate() at model.py:481-482). So hash cache_k after prefill.

Usage: python cache_probe.py TREE CKPT TOKENS OUT.json   (env sets the lever)
"""
import json, sys, os, hashlib
TREE, CKPT, TOKENS, OUT = sys.argv[1:5]
sys.path.insert(0, TREE)
from tinygrad import Tensor, dtypes                       # noqa: E402
from tinygrad.llm.model import Transformer                # noqa: E402
from tinygrad.llm.kernels.rockchip_mla_npu_attn import configure_prefill  # noqa: E402
from tinygrad.helpers import Context, ALLOW_DEVICE_USAGE  # noqa: E402

ids = [int(x) for x in open(TOKENS).read().split()]
model, _ = Transformer.from_gguf(CKPT, max_context=512)
with Context(ALLOW_DEVICE_USAGE=1):
    n = configure_prefill(model)
print(f'configure_prefill -> {n} blocks', flush=True)

# Run ONE prefill chunk through the real graph (no argmax extraction needed): call the
# block-level path the way generate() does, then hash every cache_k.
toks = Tensor(ids, dtype=dtypes.int32).reshape(1, len(ids))
x = model.token_embd(toks.to(model.token_embd.weight.device)).float()*model.config.embedding_scale
with Context(ALLOW_DEVICE_USAGE=1):
    model._hidden_from_embeddings(x, 0)      # populates cache_k via the block forward

hashes = {}
for i, b in enumerate(model.blk):
    ck = getattr(b, 'cache_k', None)
    if ck is None: continue
    try:
        arr = ck.numpy()
        hashes[i] = {'sha': hashlib.sha256(arr.tobytes()).hexdigest()[:16],
                     'shape': list(arr.shape),
                     'max': float(arr.max()), 'sum': float(arr.sum())}
    except Exception as e:
        hashes[i] = {'err': f'{type(e).__name__}: {e}'}
json.dump(hashes, open(OUT, 'w'))
print(f'hashed {len(hashes)} cache_k tensors -> {OUT}')
