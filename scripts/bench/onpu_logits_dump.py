"""Dump oNPU prefill logits at EVERY prompt position, for a like-for-like comparison with
`rkllm_logits_probe`. Uses the model's own `_hidden_from_embeddings` + `_project_logits` so the
token positions never pass through the argmax-only JIT.

Usage: DEV=CPU python onpu_logits_dump.py TREE CKPT TOKENS OUT.json [extra env via env]
"""
import json, os, sys
TREE = sys.argv[1]; CKPT = sys.argv[2]; TOKENS = sys.argv[3]; OUT = sys.argv[4]
sys.path.insert(0, TREE)
from tinygrad import Tensor, Device, dtypes           # noqa: E402
from tinygrad.llm.model import Transformer           # noqa: E402

ids = [int(x) for x in open(TOKENS).read().split()]
max_ctx = 512
model, _ = Transformer.from_gguf(CKPT, max_context=max_ctx)
t = Tensor(ids + [0]*(max_ctx-len(ids)), dtype=dtypes.int32).reshape(1, max_ctx)
toks = Tensor(ids, dtype=dtypes.int32).reshape(1, len(ids))
x = model.token_embd(toks.to(model.token_embd.weight.device)).float()*model.config.embedding_scale
hidden, _ = model._hidden_from_embeddings(x, 0)          # (1, T, D)
logits = model._project_logits(hidden).realize()          # (1, T, V) -- every position
arr = logits.numpy()
json.dump({'vocab': int(arr.shape[-1]), 'ntok': int(arr.shape[1]),
           'logits': [float(v) for v in arr.reshape(-1)]}, open(OUT, 'w'))
print(f'wrote {OUT}: {arr.shape}')
