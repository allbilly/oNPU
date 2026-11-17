#!/usr/bin/env python3
"""Exact llama.cpp token ids for a text file, via ctypes on libllama.so.

Loads the vocabulary only (`vocab_only=True`): no weights, no context, no NPU.
Uses add_special=True / parse_special=False, which is exactly what
`common_tokenize(ctx, prompt, true)` does inside tools/perplexity/perplexity.cpp
(common.h declares parse_special=false by default).

This exists so the oNPU-side tokenizer can be diffed id-for-id against the
llama-perplexity reference instead of being assumed identical.
"""
from __future__ import annotations

import argparse
import ctypes
import json
import pathlib

LIB = pathlib.Path("/home/orangepi/rkllama/ggml-org_llama.cpp/build/bin/libllama.so")


class ModelParams(ctypes.Structure):
  _fields_ = [
    ("devices", ctypes.c_void_p),
    ("tensor_buft_overrides", ctypes.c_void_p),
    ("n_gpu_layers", ctypes.c_int32),
    ("split_mode", ctypes.c_int),
    ("load_mode", ctypes.c_int),
    ("lazy_mode", ctypes.c_int),
    ("main_gpu", ctypes.c_int32),
    ("tensor_split", ctypes.c_void_p),
    ("progress_callback", ctypes.c_void_p),
    ("progress_callback_user_data", ctypes.c_void_p),
    ("kv_overrides", ctypes.c_void_p),
    ("vocab_only", ctypes.c_bool),
    ("check_tensors", ctypes.c_bool),
    ("use_extra_bufts", ctypes.c_bool),
    ("no_host", ctypes.c_bool),
    ("no_alloc", ctypes.c_bool),
    ("load_mtp", ctypes.c_bool),
  ]


def load_vocab(model_path: str, lib_path: pathlib.Path = LIB):
  lib = ctypes.CDLL(str(lib_path))
  lib.llama_backend_init.restype = None
  lib.llama_backend_init.argtypes = []
  lib.llama_model_default_params.restype = ModelParams
  lib.llama_model_default_params.argtypes = []
  lib.llama_model_load_from_file.restype = ctypes.c_void_p
  lib.llama_model_load_from_file.argtypes = [ctypes.c_char_p, ModelParams]
  lib.llama_model_get_vocab.restype = ctypes.c_void_p
  lib.llama_model_get_vocab.argtypes = [ctypes.c_void_p]
  lib.llama_tokenize.restype = ctypes.c_int32
  lib.llama_tokenize.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_int32,
                                 ctypes.POINTER(ctypes.c_int32), ctypes.c_int32,
                                 ctypes.c_bool, ctypes.c_bool]
  lib.llama_vocab_bos.restype = ctypes.c_int32
  lib.llama_vocab_bos.argtypes = [ctypes.c_void_p]
  lib.llama_vocab_n_tokens.restype = ctypes.c_int32
  lib.llama_vocab_n_tokens.argtypes = [ctypes.c_void_p]

  lib.llama_backend_init()
  params = lib.llama_model_default_params()
  params.vocab_only = True
  params.n_gpu_layers = 0
  model = lib.llama_model_load_from_file(model_path.encode(), params)
  if not model:
    raise SystemExit(f"failed to load vocabulary from {model_path}")
  vocab = lib.llama_model_get_vocab(model)
  return lib, model, vocab


def tokenize(lib, vocab, text: str, add_special: bool = True, parse_special: bool = False) -> list[int]:
  raw = text.encode()
  buf = (ctypes.c_int32 * (len(raw) + 64))()
  count = lib.llama_tokenize(vocab, raw, len(raw), buf, len(buf), add_special, parse_special)
  if count < 0:
    buf = (ctypes.c_int32 * (-count))()
    count = lib.llama_tokenize(vocab, raw, len(raw), buf, len(buf), add_special, parse_special)
  if count < 0:
    raise SystemExit(f"tokenize failed: {count}")
  return [buf[i] for i in range(count)]


def main() -> int:
  parser = argparse.ArgumentParser()
  parser.add_argument("--ckpt", required=True)
  parser.add_argument("--text", required=True)
  parser.add_argument("--out", required=True)
  parser.add_argument("--limit", type=int, default=0, help="keep only the first N ids in the stored array")
  args = parser.parse_args()

  lib, model, vocab = load_vocab(args.ckpt)
  text = pathlib.Path(args.text).read_text()
  ids = tokenize(lib, vocab, text)
  bos = lib.llama_vocab_bos(vocab)
  record = {
    "kind": "llama-cpp-token-ids",
    "lib": str(LIB),
    "checkpoint": args.ckpt,
    "text": args.text,
    "add_special": True,
    "parse_special": False,
    "bos_id": bos,
    "n_vocab": lib.llama_vocab_n_tokens(vocab),
    "tokens": len(ids),
    "ids_head": ids[:args.limit] if args.limit else ids,
  }
  pathlib.Path(args.out).write_text(json.dumps(record) + "\n")
  print(json.dumps({k: record[k] for k in ("bos_id", "n_vocab", "tokens")}))
  return 0


if __name__ == "__main__":
  raise SystemExit(main())
