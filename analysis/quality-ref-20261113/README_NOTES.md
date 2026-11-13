# Scratch notes — provenance for QUALITY_REF.md

Not part of the deliverable; kept so the numbers can be re-derived.

## Scripts (all sequential; one llama-perplexity process at a time; CPU only)

| script | output | what it does |
|---|---|---|
| `read_headers.py` | `gguf_headers.json` | GGUF `general.architecture` + tensor count, header-only read |
| `probe_arch.py` | `arch_probe.json` | real-file load probe (`-p 1 -n 1`) for the 12 small models |
| `probe_arch_meta.py` | `arch_meta.json` | arch-name resolution for all 21 via zero-tensor GGUFs |
| `ppl8_sweep.py` | `ppl8.json` | **the cited protocol**: whole file, `-c 512 --chunks 8 -t 4 --seed 42` |
| `token_counts.py` | `token_counts.json` | per-tokenizer token count of the same corpus (`--ppl-stride` logging path) |
| `gen_sweep.py` | `gen_sweep.json` | 16-token greedy raw continuation, `-no-cnv` |
| `ctx2048.py` | `ctx2048.json` | Spark-X2.5 at `-c 2048` + Qwen3.5-2B control |
| `followup.py` | `followup.json` | 32-chunk Qwen3.5-0.8B; rotated-corpus controls |
| `ppl_sweep.py` | `ppl_sweep.json` | earlier `--chunks 4` pass — superseded by `ppl8_sweep.py`, not cited |
| `ppl_full.py` | `ppl_full.stdout`, `logs_ppl/FULL_Qwen3.5-0.8B.log.INCOMPLETE` | canonical 602-chunk run, killed at chunk 204 |
| `run_arch_probe.sh` | (never used) | first draft; needed `/usr/bin/time`, absent on this box |

`run_measured.py` is the shared runner: it records the verbatim argv, exit code, wall time
and true per-process peak RSS (`getrusage(RUSAGE_CHILDREN)` in a fresh child), which is why
each run has a JSON next to its log.

## Deliberately dropped

**Head-truncated-file arch probe.** Idea: read only a 16 MB head of each large GGUF and let
llama.cpp classify the architecture. **The method is invalid here** and its output was
deleted. `llama_model_loader` builds `weights_map` and range-checks every tensor's bytes
(`src/llama-model-loader.cpp:592-597`) *before* `llama_model_create` resolves the architecture
(`src/llama.cpp:325`), so every arch — supported or not — died on
"tensor '…' data is not within the file bounds". It returned seven false ARCH-SUPPORTED
verdicts before the ordering was noticed. Replacement: zero-tensor GGUFs carrying the file's
own `general.architecture` string, which reaches `load_hparams` iff the arch name is known.
That is `probe_arch_meta.py` / `arch_meta.json`.

Corpus note for the Spark caveat: `wikitext_offset400k.txt` is the same bytes rotated by
400 000 chars (sha256 `9dd2cf5020b17712b33d5303de7f3f87449acadf37a3a9e2e5c4599cb4829437`),
used only to show that Spark's score moves with content as well as window.

Other discarded runs: `logs_ppl/FULL_Qwen3.5-0.8B.log.INCOMPLETE` (204/602 chunks, killed,
no final PPL — the 16.011 in the doc is a partial-run cumulative value and is labelled so).
