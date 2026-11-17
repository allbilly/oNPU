"""Dump oNPU prefill logits at EVERY prompt position, for a like-for-like comparison with
`rkllm_logits_probe`. Uses the model's own `_hidden_from_embeddings` + `_project_logits` so the
token positions never pass through the argmax-only JIT.

Usage: DEV=CPU python onpu_logits_dump.py TREE CKPT TOKENS OUT.npz|OUT.json [extra env via env]
"""
import hashlib
import json
import os
import sys

import numpy as np

TREE = sys.argv[1]; CKPT = sys.argv[2]; TOKENS = sys.argv[3]; OUT = sys.argv[4]
sys.path.insert(0, TREE)
from tinygrad import Tensor, dtypes
from tinygrad.llm.model import Transformer

with open(TOKENS, 'rb') as token_file:
    token_bytes = token_file.read()
ids = [int(x) for x in token_bytes.split()]
max_ctx = 512
model, _ = Transformer.from_gguf(CKPT, max_context=max_ctx)

# CRITICAL: the FP16-attention lever is installed by `configure_prefill`, which the benchmark
# runner calls but this dump did NOT -- so the flag had no effect and two dumps came out
# bit-identical. Install it here, exactly as benchmark_inference.py does.
from tinygrad.llm.kernels.rockchip_mla_npu_attn import configure_prefill

# The arm installs with attention_pool(); use a real pool by default to mirror that instrumentation.
# ONPU_DUMP_NO_POOL=1 keeps the pool-off diagnostic available. Later pooled/no-pool captures were
# bit-identical, so the pool is refuted as the cause of the post-prefill output divergence.
pool = None
if not int(os.environ.get('ONPU_DUMP_NO_POOL', '0')):
    try:
        from tinygrad.llm.kernels.rockchip_pool import attention_pool
        pool = attention_pool()
        print(f'attention_pool created: prefill_address={getattr(pool, "prefill_address", None)}', flush=True)
    except Exception as exc:  # noqa: BLE001 - the dump can still capture the exact path without the optional pool
        print(f'attention_pool unavailable: {type(exc).__name__}: {exc}', flush=True)
n_installed = configure_prefill(model, pool=pool)
print(f'configure_prefill installed hook on {n_installed} MLA block(s)', flush=True)
t = Tensor(ids + [0]*(max_ctx-len(ids)), dtype=dtypes.int32).reshape(1, max_ctx)
toks = Tensor(ids, dtype=dtypes.int32).reshape(1, len(ids))
x = model.token_embd(toks.to(model.token_embd.weight.device)).float()*model.config.embedding_scale
hidden, _ = model._hidden_from_embeddings(x, 0)          # (1, T, D)
logits = model._project_logits(hidden).realize()          # (1, T, V) -- every position
arr = logits.numpy()
metadata = {'vocab': int(arr.shape[-1]), 'ntok': int(arr.shape[1]),
            'input_ids': ids, 'tokens_sha256': hashlib.sha256(token_bytes).hexdigest()}
if OUT.endswith('.npz'):
    np.savez(OUT, **metadata, logits=arr.reshape(-1))
else:
    with open(OUT, 'w') as output_file:
        json.dump({**metadata, 'logits': [float(v) for v in arr.reshape(-1)]}, output_file)
print(f'wrote {OUT}: {arr.shape}')
