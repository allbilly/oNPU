# Static regression audit — session-3 changes vs the 24-model status table

Session-3 changed only: runner scripts (run_soak_coldstart/run_decode_arms/verify/build scripts),
docs, analysis, and the benchmark tree `rockchip.py` (block-order patch, flag default OFF).
The oNPU app (`onpu/`) was NOT touched by this session (last commits touching it predate the session;
working-tree modifications there are pre-existing). All five session levers are `ContextVar(...,0)` /
`getenv(...,0)`, so default-path dispatch is unchanged for any model that does not set a new flag.
Only the three target-model runners set the new flags.

| model | recorded slug | TTFT ms | decode tok/s | evidence file | verdict |
|---|---|---:|---:|---|---|
| Qwen2/0.5B | qwen-current-api-20261102-qwen2 | 141.62 | 48.778 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| MiniCPM4/0.5B | minicpm4-current-api-20261101 | 130.07 | 57.558 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| Qwen3/0.6B | qwen-current-api-20261102-qwen3 | 184.83 | 40.485 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| TinyLLAMA/1.1B | tinyllama-generic-runtime-api-oct31 | 235.18 | 27.042 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| Qwen2.5/1.5B | qwen-current-api-20261102-qwen25 | 355.97 | 17.417 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| RWKV7/1.5B | rwkv-event-wait-default-api-20261102 | 563.9 | 15.115 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| InternLM2/1.8B | internlm2-generic-runtime-api-oct31 | 339.19 | 16.158 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| Gemma2/2B | gemma2-event-wait-api-20261101-v3 | 543.21 | 10.677 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| Gemma3n/2B | gemma3n-e2b-cached-ready-api-20261103 | 1051.5 | 10.638 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| TeleChat2/3B | telechat2-hadamard-production-api-20261103 | 536.7 | 10.447 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| Phi3/3.8B | phi3-calibrated-api-20261101-v2 | 748.45 | 7.682 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| MiniCPM3/4B | minicpm3-wfe-active-api-20261102 | 3503.6 | 5.417 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| ChatGLM3/6B | chatglm3-6b-mapped-v1 | 2298.5 | 4.32 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| Qwen3-VL/2B | qwen-current-api-20261102-vl | 361.86 | 16.082 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| DeepSeekOCR/3B(A570M) | deepseek-api-current-20261105 | 617.63 | 37.242 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| Qwen3.5/0.8B | qwen-current-api-20261102-gdn08 | 427.96 | 30.937 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| Qwen3.5/2B | qwen-current-api-20261102-gdn2 | 544.88 | 14.391 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| Qwen3.5/4B | qwen4b-inner-head-production-api-20261103 | 1263.09 | 6.479 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| Gemma4/E2B | gemma4-api-current-20261105 | 479.08 | 11.366 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| LFM2.5-VL/450M | lfm450-upload-policy-default-20261103 | 105.85 | 69.68 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| Spark-X2.5/1.7B | spark-shared-default-api-20261102 | 351.24 | 15.807 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| Spark-X2.6/4B | raw-erf-gelu-models-v1-spark-x26-4b-3-candidate | 1506.13 | 6.144 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| Spark-X2.6/1.7B | raw-erf-gelu-models-v1-spark-x26-17b-3-candidate | 532.96 | 14.559 | yes | no regression path (API app untouched; code changes default-OFF) — confirmed by audit |
| LFM3 (checkpoint pending) | — | — | — | — | checkpoint pending — no number to regress |
