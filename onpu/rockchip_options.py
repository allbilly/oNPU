"""Optional CPU/INT8 text-worker options for compatible tinygrad backends."""
from __future__ import annotations

import inspect
from collections.abc import Callable

CHATGLM3_CHECKPOINT = "ff3a1fdb079623ce66db88c005d7cc4c03aa0640e01cac5418cdaa2e9271973b"
TELECHAT2_CHECKPOINT = "e7e7f746fcc2ee75217a722ce873c533b2c23d8db124af9b86fb945827eb4cbb"
TELECHAT2_SCALES_SHA256 = "b502b990e1a2baf2e10a96ca82f5cd4c7b6800b9d88ac13682b105975860408b"
SPARK25_CHECKPOINT = "cd77c03185a834bb1162a4b7713520be5838058bfc54873645beff470bb24442"
RWKV7_CHECKPOINT = "dfad28509a04d6ea719f441834fa33b1f53ef5471e927a7bcae847894ff07d1c"
TINYLLAMA_CHECKPOINT = "a4c9bb1dbaa372f6381a035fa5c02ef087aaa1ff1f843a56a22328114f03fc59"
MINICPM4_CHECKPOINT = "d69653113b3559808359cdac50644c54f7aa18bd31204c69310dc8a22725548f"
MINICPM3_CHECKPOINT = "a7741eca9cf158d51c7a55da432b0609382b16fe9134aa7e1308f09784f56215"
INTERNLM2_CHECKPOINT = "97e3d100a75859d751809e543efa50b2d5db1a9ae27df0469f8ee30a1bf131db"
PHI3_CHECKPOINT = "0ac8ee48aeebf7d1b354691fd1e29e91c32ad88bbad10ad45ac880dcd4372a47"
PHI3_SCALES_SHA256 = "5bf9fe3632ddf75a1ba91c0db0dee8cf1c307627c930d4a356adf6efcaf2d929"
QWEN25_CHECKPOINT = "d7efb072e7724d25048a4fda0a3e10b04bdef5d06b1403a1c93bd9f1240a63c8"
QWEN2_CHECKPOINT = "a07bd33b0e52babc1083e97d9bb6018197d7af25697552cc4d0b751e035158ff"
QWEN3VL_CHECKPOINT = "1e8db19207c8ce0733ddd78c2eff8a9e22c27c82f4443df94c25792ed8fe04f2"
LFM25_450M_CHECKPOINT = "263aca93039e22140d55e046831c700c796affa8143d7638581c488a30c712bc"
GEMMA2_CHECKPOINT = "2d448a9aab894b8e8e18168cf3f490cb9f65632222f29f93514ac9ecc754debe"
GEMMA3N_CHECKPOINT = "7cdd95b247bc16eba3c5d2eca52ad3573ea7817a2bd15c03be84bb96dba2ae98"
DEEPSEEK_OCR_CHECKPOINT = "81ede3e256230707dccf7fa052570c3a939d57db99de655f43cbb1a830d14d92"
GEMMA4_CHECKPOINT = "bb145c0e8c2ede3b6992b881f7eefe6b33275eeb9998f450b5c72f4eb1d78732"
QWEN3_PREFILL_CHECKPOINT = "6782193cfc9dc18b3ab1db4479893ef2d554650df7b33b460aeefe349e4ce035"
QWEN35_4B_CHECKPOINT = "10cc391b403021dd11c614679d2fd92f611c3681d29e29651b717316965d61e1"
QWEN35_FAST_CHECKPOINTS = {
    QWEN35_4B_CHECKPOINT: "qwen35-4b-context512",
    "0ad885ffd4bb022fc4f0d33a3308fa108ef8613159d3b3a67e23abca056b7a6c": "qwen35-0.8b-context512",
    "1b04acba824817554f4ce23639bc8495ff70453b8fcb047900c731521021f2c1": "qwen35-2b-context512",
}
TEXT_INT8_CONTEXTS: dict[str, int] = {
    CHATGLM3_CHECKPOINT: 512,
    DEEPSEEK_OCR_CHECKPOINT: 512,
    TELECHAT2_CHECKPOINT: 512,
    SPARK25_CHECKPOINT: 512,
    GEMMA2_CHECKPOINT: 512,
    GEMMA3N_CHECKPOINT: 512,
    GEMMA4_CHECKPOINT: 512,
    RWKV7_CHECKPOINT: 512,
    TINYLLAMA_CHECKPOINT: 512,
    MINICPM4_CHECKPOINT: 512,
    MINICPM3_CHECKPOINT: 512,
    INTERNLM2_CHECKPOINT: 512,
    PHI3_CHECKPOINT: 512,
    QWEN25_CHECKPOINT: 512,
    QWEN2_CHECKPOINT: 512,
    QWEN3VL_CHECKPOINT: 512,
    LFM25_450M_CHECKPOINT: 512,
    **dict.fromkeys(QWEN35_FAST_CHECKPOINTS, 512),
}
TEXT_INT8_EXACT_CONTEXTS = {key: frozenset({512}) for key in (
    CHATGLM3_CHECKPOINT, PHI3_CHECKPOINT, MINICPM3_CHECKPOINT, SPARK25_CHECKPOINT, TELECHAT2_CHECKPOINT, GEMMA3N_CHECKPOINT, GEMMA4_CHECKPOINT, DEEPSEEK_OCR_CHECKPOINT)}


def qwen3_prefill_profile(checksum: str | None, context: int, profile: str, prefill: str, decode: str) -> dict:
    """The measured dense Qwen3 recipe, limited to its checked checkpoint/context."""
    if (checksum != QWEN3_PREFILL_CHECKPOINT or context != 512 or profile != "ROCKCHIP"
            or prefill not in ("auto", "on") or decode != "on"):
        return {}
    return {"prefill": "on", "mapped_cpu": True, "share_projection_weights": True, "prefill_chunk": 128,
            "tile_columns": 24384, "qwen3_fast_prefill": True, "scalar_decode_loop": True, "environment": {
                "ONPU_HOST_POOL_WFE": "0", "ONPU_DECODE_HOST_WFE": "1",
                "ONPU_INT8_SDK_PREFILL": "1", "ONPU_SWIGLU_PREFILL_ROWS": "4",
                "ONPU_FFN_PACKED_UPLOAD": "1", "ONPU_EXP2_FAST_PATH": "1",
                "ONPU_SHARED_HOST_POOL": "1", "ONPU_ZERO_PAD_VIEWS": "1", "ONPU_PREFILL_CPU_TUNING": "1",
                "ONPU_CPU_TOKEN_INPUTS": "1",
                "ONPU_REPLAY_BORROW_OUTPUTS": "1", "ONPU_REPLAY_BORROW_BATCH": "1",
                "ONPU_REPLAY_NATIVE_FROM": "1", "ONPU_SWIGLU_PACK_STATIC_LAYOUT": "1",
            }}


def text_execution_profile(checksum: str | None, context: int, profile: str, prefill: str, *, decode: str = "on") -> dict:
    if checksum == CHATGLM3_CHECKPOINT:
        if context != 512 or profile != "ROCKCHIP" or prefill not in ("auto", "on") or decode != "on":
            return {}
        return {"prefill": "on", "mapped_cpu": True, "share_projection_weights": True,
                "wide_swiglu": True, "prefill_chunk": 128, "tile_columns": 24576,
                "memory_reserve": 2 * 1024**3, "prefill_profile": "chatglm3-wide-swiglu-context512",
                "environment": {"ONPU_WIDE_RAW_SWIGLU": "1", "ONPU_CPU_RMS_ALL_ROWS": "1", "ONPU_NPU_DOMAINS": "3",
                    "ONPU_NPU_DOMAIN_BYTES": str(3 * 1024**3), "ONPU_SHARED_HOST_POOL": "0",
                    "ONPU_EXP2_FAST_PATH": "0", "ONPU_EXP2_SCALE_BITS": "0", "ONPU_INT8_SDK_PREFILL": "0",
                    "ONPU_PREFILL_CPU_TUNING": "0", "ONPU_CPU_PREFILL_LAYOUT": "0",
                    "ONPU_SWIGLU_PREFILL_ROWS": "1", "ONPU_SWIGLU_K_SPLIT": "0",
                    "ONPU_CPU_TOKEN_INPUTS": "0", "ONPU_STATIC_PREFILL": "0",
                    "ONPU_HOST_POOL_WFE": "0", "ONPU_DECODE_HOST_WFE": "0",
                    "ONPU_REPLAY_BORROW_OUTPUTS": "0", "ONPU_REPLAY_BORROW_BATCH": "0",
                    "ONPU_FFN_PACKED_UPLOAD": "0", "ONPU_FUSED_GATE_MUL": "0"}}
    if checksum == DEEPSEEK_OCR_CHECKPOINT:
        if context != 512 or profile != "ROCKCHIP" or prefill not in ("auto", "on") or decode != "on":
            return {}
        # INT8 expert arithmetic is qualified by separate source-checkpoint and
        # llama.cpp text-likelihood screens, not the legacy exact-logit gate.
        return {"prefill": "on", "mapped_cpu": True, "npu_experts": True, "initial_bos": True,
                "share_projection_weights": False, "prefill_chunk": 128, "fixed_prefill_chunk": 128,
                "tile_columns": 24576, "trim_preparation_cache": True, "cached_prefix_warmup": True,
                "memory_reserve": 2 * 1024**3, "prefill_profile": "deepseek-ocr-npu-experts-context512",
                "environment": {"ONPU_NPU_DOMAINS": "3", "ONPU_NPU_DOMAIN_BYTES": str(3 * 1024**3),
                    "ONPU_INT8_EXPERT_DEPTHS": "1", "ONPU_INT8_SDK_PREFILL": "0",
                    "ONPU_EXP2_FAST_PATH": "0", "ONPU_SHARED_HOST_POOL": "0",
                    "ONPU_HOST_POOL_WFE": "0", "ONPU_DECODE_HOST_WFE": "0",
                    "ONPU_STATIC_PREFILL": "0", "ONPU_CPU_TOKEN_INPUTS": "0"}}
    if checksum == GEMMA4_CHECKPOINT:
        if context != 512 or profile != "ROCKCHIP" or prefill not in ("auto", "on") or decode != "on":
            return {}
        return {
            "prefill": "on",
            "mapped_cpu": True,
            "share_projection_weights": True,
            "prefill_chunk": 128,
            "fixed_prefill_chunk": 128,
            "tile_columns": 24576,
            "cpu_exact_preparation": True,
            "exact_rows_only": True,
            "sdk_gelu_prefill": True,
            "wide_tile_pack": True,
            "side_querynorm": True,
            "cpu_q8_embedding": True,
            "cpu_q8_side_embedding": True,
            "cached_prefix_warmup": True,
            "scalar_decode_loop": True,
            "uncached_prefill": True,
            "trim_preparation_cache": True,
            "memory_reserve": 2147483648,
            "prefill_profile": "gemma4-e2b-shared-prefill-context512",
            "environment": {
                "ONPU_EXP2_FAST_PATH": "1",
                "ONPU_EXP2_SCALE_BITS": "1",
                "ONPU_CPU_TOKEN_INPUTS": "1",
                "ONPU_ZERO_PAD_VIEWS": "1",
                "ONPU_REPLAY_BORROW_OUTPUTS": "1",
                "ONPU_REPLAY_BORROW_BATCH": "1",
                "ONPU_REPLAY_NATIVE_FROM": "1",
                "ONPU_REPLAY_NATIVE_FROM_LARGE": "1",
                "ONPU_CPU_DECODE_POOL": "1",
                "ONPU_STATIC_PREFILL": "1",
                "ONPU_REPLAY_SCALAR_COPY": "1",
                "ONPU_REPLAY_DEDUP_GUARDS": "1",
                "ONPU_ASYNC_IRQ_WAKE": "1",
                "ONPU_HOST_POOL_WFE": "1",
                "ONPU_DECODE_HOST_WFE": "1",
                "ONPU_SHARED_HOST_POOL": "1",
                "ONPU_INT8_SDK_PREFILL": "1",
                "ONPU_REPLAY_PROFILE": "0",
                "ONPU_PREFILL_CPU_TUNING": "0",
                "ONPU_CPU_PREFILL_LAYOUT": "0",
                "ONPU_FFN_PACKED_UPLOAD": "1",
                "ONPU_CPU_GQA_PREFILL": "0",
                "ONPU_INT8_EXPERT_DEPTHS": "0",
                "ONPU_INT8_SMALL_DEPTH": "0",
                "ONPU_INT8_HADAMARD": "0",
                "ONPU_SWIGLU_BATCHED_PACK": "1",
                "ONPU_SWIGLU_C4_PREFETCH": "16",
                "ONPU_CPU_PREFILL_WIDE_TILE": "1",
                "ONPU_CPU_SMALL_GELU_PREFILL": "1",
                "ONPU_CPU_QUERY_NORM_ROWS": "1",
                "ONPU_SWIGLU_K_SPLIT": "0",
                "ONPU_NORM_QUANT": "0",
                "ONPU_GDN_DIRECT_DECODE": "0",
                "ONPU_GDN_DECODE_PREP_POOL": "0",
                "ONPU_GDN_PREP_POOL": "0",
                "ONPU_INT8_DECODE_NARROW_CBUF": "0",
                "ONPU_REPLAY_TANH_PACK_ALIAS": "1",
                "ONPU_TANH_SINGLE_UPLOAD": "0",
                "ONPU_NPU_DOMAINS": "3",
                "ONPU_NPU_DOMAIN_BYTES": "3221225472",
                "ONPU_STATIC_GEMM_ROWS": "4",
                "ONPU_SWIGLU_PREFILL_ROWS": "4",
                "ONPU_SWIGLU_CHANNEL_SCRATCH": "1"
            }
        }
    if checksum == GEMMA3N_CHECKPOINT:
        if context != 512 or profile != "ROCKCHIP" or prefill not in ("auto", "on") or decode != "on":
            return {}
        return {"prefill": "on", "mapped_cpu": True, "share_projection_weights": True,
                "prefill_chunk": 128, "fixed_prefill_chunk": 128, "tile_columns": 24576,
                "cpu_exact_preparation": True, "tanh_gelu_decode": True, "cpu_q8_embedding": False,
                "cached_prefix_warmup": True,
                "scalar_decode_loop": True, "uncached_prefill": True, "trim_preparation_cache": True,
                "memory_reserve": 2 * 1024**3, "prefill_profile": "gemma3n-e2b-context512",
                "environment": {
                    "ONPU_REPLAY_PROFILE": "0",
                    "ONPU_SHARED_HOST_POOL": "0",
                    "ONPU_PREFILL_CPU_TUNING": "0",
                    "ONPU_CPU_PREFILL_LAYOUT": "0",
                    "ONPU_EXP2_FAST_PATH": "1",
                    "ONPU_CPU_TOKEN_INPUTS": "1",
                    "ONPU_ZERO_PAD_VIEWS": "1",
                    "ONPU_REPLAY_BORROW_OUTPUTS": "1",
                    "ONPU_REPLAY_BORROW_BATCH": "1",
                    "ONPU_REPLAY_NATIVE_FROM": "1",
                    "ONPU_REPLAY_NATIVE_FROM_LARGE": "1",
                    "ONPU_CPU_DECODE_POOL": "1",
                    "ONPU_INT8_SDK_PREFILL": "0",
                    "ONPU_FFN_PACKED_UPLOAD": "1",
                    "ONPU_CPU_GQA_PREFILL": "0",
                    "ONPU_INT8_EXPERT_DEPTHS": "0",
                    "ONPU_INT8_SMALL_DEPTH": "0",
                    "ONPU_INT8_HADAMARD": "0",
                    "ONPU_SWIGLU_BATCHED_PACK": "0",
                    "ONPU_SWIGLU_K_SPLIT": "0",
                    "ONPU_NORM_QUANT": "0",
                    "ONPU_STATIC_PREFILL": "1",
                    "ONPU_REPLAY_SCALAR_COPY": "1",
                    "ONPU_REPLAY_DEDUP_GUARDS": "1",
                    "ONPU_ASYNC_IRQ_WAKE": "1",
                    "ONPU_GDN_DIRECT_DECODE": "0",
                    "ONPU_GDN_DECODE_PREP_POOL": "0",
                    "ONPU_GDN_PREP_POOL": "0",
                    "ONPU_INT8_DECODE_NARROW_CBUF": "1",
                    "ONPU_EXP2_SCALE_BITS": "1",
                    "ONPU_NPU_DOMAINS": "3",
                    "ONPU_NPU_DOMAIN_BYTES": "3221225472",
                    "ONPU_STATIC_GEMM_ROWS": "8",
                    "ONPU_REPLAY_TANH_PACK_ALIAS": "1",
                    "ONPU_TANH_SINGLE_UPLOAD": "1",
                    "ONPU_HOST_POOL_WFE": "0",
                    "ONPU_DECODE_HOST_WFE": "1"
                }}
    if checksum == TELECHAT2_CHECKPOINT:
        if context != 512 or profile != "ROCKCHIP" or prefill not in ("auto", "on") or decode != "on":
            return {}
        return {'prefill': 'on',
         'mapped_cpu': True,
         'share_projection_weights': True,
         'prefill_chunk': 128,
         'tile_columns': 24384,
         'dense_swiglu': True,
         'scalar_decode_loop': True,
         'uncached_prefill': True,
         'trim_preparation_cache': True,
         'prefill_profile': 'telechat2-3b-hadamard-context512',
         'input_scales_asset': 'telechat2-full-cpu-20261103.json.gz',
         'input_scales_asset_sha256': 'b502b990e1a2baf2e10a96ca82f5cd4c7b6800b9d88ac13682b105975860408b',
         'input_scales_layers': 169,
         'hadamard_block': 128,
         'down_bias_blocks': 24,
         'memory_reserve': 2147483648,
         'environment': {'ONPU_NPU_DOMAINS': '3',
                         'ONPU_NPU_DOMAIN_BYTES': '3221225472',
                         'ONPU_INT8_SDK_PREFILL': '0',
                         'ONPU_HOST_POOL_WFE': '0',
                         'ONPU_DECODE_HOST_WFE': '1',
                         'ONPU_SWIGLU_PACK_STATIC_LAYOUT': '1',
                         'ONPU_INT8_EXPERT_DEPTHS': '0',
                         'ONPU_INT8_SMALL_DEPTH': '0',
                         'ONPU_CPU_GQA_PREFILL': '0',
                         'ONPU_NORM_QUANT': '0',
                         'ONPU_EXP2_SCALE_BITS': '1',
                         'ONPU_ASYNC_IRQ_WAKE': '1',
                         'ONPU_STATIC_PREFILL': '1',
                         'ONPU_REPLAY_SCALAR_COPY': '1',
                         'ONPU_REPLAY_DEDUP_GUARDS': '1',
                         'ONPU_SHARED_HOST_POOL': '1',
                         'ONPU_CPU_TOKEN_INPUTS': '1',
                         'ONPU_ZERO_PAD_VIEWS': '1',
                         'ONPU_REPLAY_BORROW_OUTPUTS': '1',
                         'ONPU_REPLAY_BORROW_BATCH': '1',
                         'ONPU_REPLAY_NATIVE_FROM': '1',
                         'ONPU_REPLAY_NATIVE_FROM_LARGE': '1',
                         'ONPU_CPU_DECODE_POOL': '1',
                         'ONPU_PREFILL_CPU_TUNING': '1',
                         'ONPU_CPU_PREFILL_LAYOUT': '1',
                         'ONPU_EXP2_FAST_PATH': '1',
                         'ONPU_FFN_PACKED_UPLOAD': '1',
                         'ONPU_INT8_DECODE_NARROW_CBUF': '1',
                         'ONPU_SWIGLU_CHANNEL_SCRATCH': '0',
                         'ONPU_SWIGLU_C4_PREFETCH': '0',
                         'ONPU_SWIGLU_BATCHED_PACK': '0',
                         'ONPU_SWIGLU_K_SPLIT': '0',
                         'ONPU_SWIGLU_K_SPLIT_TAIL_SDK': '0',
                         'ONPU_REPLAY_EXTRA_PACK_ALIAS': '0',
                         'ONPU_REPLAY_EXTRA_PACK_NATIVE_CLEAN': '1',
                         'ONPU_SHORTCONV_STATIC_PREFILL': '0',
                         'ONPU_INT8_HADAMARD': '128',
                         'ONPU_INT8_NATURAL2304': '1',
                         'ONPU_SWIGLU_PREFILL_ROWS': '4'}}
    if checksum == SPARK25_CHECKPOINT:
        if context != 512 or profile != "ROCKCHIP" or prefill not in ("auto", "on") or decode != "on":
            return {}
        return {'prefill': 'on',
         'mapped_cpu': True,
         'share_projection_weights': True,
         'prefill_chunk': 128,
         'tile_columns': 24576,
         'erf_gelu': True,
         'scalar_decode_loop': True,
         'cpu_q8_embedding': True,
         'uncached_prefill': True,
         'prefill_profile': 'spark-x2.5-1.7b-context512-shared',
         'sdk_erf_gateup': (128, 13312, 2048),
         'environment': {'ONPU_SWIGLU_PREFILL_ROWS': '4',
                         'ONPU_INT8_EXPERT_DEPTHS': '0',
                         'ONPU_INT8_NATURAL2304': '1',
                         'ONPU_INT8_DECODE_NARROW_CBUF': '0',
                         'ONPU_NPU_DOMAINS': '1',
                         'ONPU_NPU_DOMAIN_BYTES': '3221225472',
                         'ONPU_CPU_TOKEN_INPUTS': '1',
                         'ONPU_ZERO_PAD_VIEWS': '1',
                         'ONPU_REPLAY_BORROW_OUTPUTS': '1',
                         'ONPU_REPLAY_BORROW_BATCH': '1',
                         'ONPU_REPLAY_NATIVE_FROM': '1',
                         'ONPU_SHARED_HOST_POOL': '1',
                         'ONPU_PREFILL_CPU_TUNING': '1',
                         'ONPU_CPU_PREFILL_LAYOUT': '1',
                         'ONPU_REPLAY_NATIVE_FROM_LARGE': '1',
                         'ONPU_CPU_DECODE_POOL': '1',
                         'ONPU_EXP2_FAST_PATH': '1',
                         'ONPU_SWIGLU_PACK_STATIC_LAYOUT': '1',
                         'ONPU_INT8_SDK_PREFILL': '1',
                         'ONPU_FFN_PACKED_UPLOAD': '1',
                         'ONPU_CPU_GQA_PREFILL': '1',
                         'ONPU_HOST_POOL_WFE': '1',
                         'ONPU_GDN_DECODE_PREP_POOL': '0',
                         'ONPU_GDN_PREP_POOL': '0',
                         'ONPU_REPLAY_SCALAR_COPY': '1',
                         'ONPU_REPLAY_DEDUP_GUARDS': '1',
                         'ONPU_EXP2_SCALE_BITS': '1',
                         'ONPU_DECODE_HOST_WFE': '0',
                         'ONPU_ASYNC_IRQ_WAKE': '1',
                         'ONPU_STATIC_PREFILL': '1',
                         'ONPU_NORM_QUANT': '0',
                         'ONPU_INT8_SMALL_DEPTH': '0',
                         'ONPU_SWIGLU_CHANNEL_SCRATCH': '0',
                         'ONPU_SWIGLU_C4_PREFETCH': '0',
                         'ONPU_REPLAY_EXTRA_PACK_ALIAS': '0'}}
    if checksum in TEXT_INT8_EXACT_CONTEXTS and context not in TEXT_INT8_EXACT_CONTEXTS[checksum]:
        return {}
    if checksum == MINICPM3_CHECKPOINT:
        if context != 512 or profile != "ROCKCHIP" or prefill not in ("auto", "on") or decode != "on":
            return {}
        return {"prefill": "on", "mapped_cpu": True, "share_projection_weights": True,
                "prefill_chunk": 128, "fixed_prefill_chunk": 128, "tile_columns": 24384,
                "mla_swiglu": True, "mla_pack_once": True, "trim_preparation_cache": True, "memory_reserve": 2 * 1024**3,
                "prefill_profile": "minicpm3-4b-context512", "environment": {
                    "ONPU_NPU_DOMAINS": "3", "ONPU_NPU_DOMAIN_BYTES": str(3 * 1024**3),
                    "ONPU_INT8_NATURAL2304": "1", "ONPU_INT8_SDK_PREFILL": "0",
                    "ONPU_CPU_TOKEN_INPUTS": "1", "ONPU_ZERO_PAD_VIEWS": "1",
                    "ONPU_REPLAY_BORROW_OUTPUTS": "1", "ONPU_REPLAY_BORROW_BATCH": "1",
                    "ONPU_REPLAY_NATIVE_FROM": "1", "ONPU_REPLAY_NATIVE_FROM_LARGE": "1",
                    "ONPU_CPU_MLA_PROJECTION_POOL": "1", "ONPU_MLA_CAUSAL_WORK": "1",
                    "ONPU_MLA_FUSED_SOFTMAX": "1", "ONPU_SWIGLU_PREFILL_ROWS": "4",
                    "ONPU_FFN_PACKED_UPLOAD": "1", "ONPU_SHARED_HOST_POOL": "0",
                    "ONPU_PREFILL_CPU_TUNING": "0", "ONPU_CPU_PREFILL_LAYOUT": "0",
                    "ONPU_CPU_DECODE_POOL": "0", "ONPU_CPU_GQA_PREFILL": "0",
                    "ONPU_EXP2_FAST_PATH": "0", "ONPU_EXP2_SCALE_BITS": "1",
                    "ONPU_SWIGLU_K_SPLIT": "0", "ONPU_SWIGLU_BATCHED_PACK": "0",
                    "ONPU_SWIGLU_CHANNEL_SCRATCH": "0", "ONPU_SWIGLU_C4_PREFETCH": "0",
                    "ONPU_INT8_DECODE_NARROW_CBUF": "0", "ONPU_STATIC_PREFILL": "0",
                    "ONPU_NORM_QUANT": "0", "ONPU_ASYNC_IRQ_WAKE": "0",
                    "ONPU_HOST_POOL_WFE": "1", "ONPU_DECODE_HOST_WFE": "0"}}
    if (checksum == RWKV7_CHECKPOINT and context == 512 and profile == "ROCKCHIP"
            and prefill in ("auto", "on") and decode == "on"):
        return {"prefill": "on", "mapped_cpu": True, "share_projection_weights": True,
                "cpu_recurrent_scan": True, "prefill_chunk": 128, "cpu_rwkv_weights": True,
                "rwkv_weight_tensors": 339, "prefill_profile": "rwkv7-1.5b-context512", "environment": {
                    "ONPU_INT8_SMALL_DEPTH": "1", "ONPU_RWKV_DECODE_SPIN": "1",
                    "ONPU_HOST_POOL_WFE": "1", "ONPU_DECODE_HOST_WFE": "0", "ONPU_INT8_DECODE_NARROW_CBUF": "0",
                    "ONPU_NPU_DOMAINS": "3", "ONPU_NPU_DOMAIN_BYTES": str(3 * 1024**3),
                    "ONPU_SHARED_HOST_POOL": "1", "ONPU_CPU_TOKEN_INPUTS": "1", "ONPU_ZERO_PAD_VIEWS": "1",
                    "ONPU_REPLAY_BORROW_OUTPUTS": "1", "ONPU_REPLAY_BORROW_BATCH": "1",
                    "ONPU_REPLAY_NATIVE_FROM": "1", "ONPU_REPLAY_NATIVE_FROM_LARGE": "1", "ONPU_ASYNC_IRQ_WAKE": "1"}}
    if (checksum == GEMMA2_CHECKPOINT and context == 512 and profile == "ROCKCHIP"
            and prefill in ("auto", "on") and decode == "on"):
        return {"prefill": "on", "mapped_cpu": True, "share_projection_weights": True, "prefill_chunk": 128,
                "tile_columns": 24384, "gelu_fast": True, "scalar_decode_loop": True, "cpu_q8_embedding": True,
                "uncached_prefill": True, "trim_preparation_cache": True,
                "prefill_profile": "gemma2-2b-context512", "environment": {
                    "ONPU_NPU_DOMAINS": "3", "ONPU_NPU_DOMAIN_BYTES": str(3 * 1024**3),
                    "ONPU_INT8_NATURAL2304": "1", "ONPU_GELU_PACK_STATIC_LAYOUT": "1", "ONPU_INT8_SDK_PREFILL": "0",
                    "ONPU_SHARED_HOST_POOL": "1", "ONPU_CPU_TOKEN_INPUTS": "1", "ONPU_ZERO_PAD_VIEWS": "1",
                    "ONPU_REPLAY_BORROW_OUTPUTS": "1", "ONPU_REPLAY_BORROW_BATCH": "1", "ONPU_REPLAY_NATIVE_FROM": "1",
                    "ONPU_REPLAY_NATIVE_FROM_LARGE": "1", "ONPU_CPU_DECODE_POOL": "1", "ONPU_PREFILL_CPU_TUNING": "1",
                    "ONPU_CPU_PREFILL_LAYOUT": "1", "ONPU_EXP2_FAST_PATH": "1", "ONPU_EXP2_SCALE_BITS": "1",
                    "ONPU_FFN_PACKED_UPLOAD": "1", "ONPU_ASYNC_IRQ_WAKE": "1", "ONPU_STATIC_PREFILL": "1",
                    "ONPU_INT8_DECODE_NARROW_CBUF": "1", "ONPU_HOST_POOL_WFE": "0", "ONPU_DECODE_HOST_WFE": "1",
                    "ONPU_CPU_GQA_PREFILL": "0", "ONPU_NORM_QUANT": "0"}}
    if (checksum in QWEN35_FAST_CHECKPOINTS and context == 512 and profile == "ROCKCHIP"
            and prefill in ("auto", "on") and decode == "on"):
        large = checksum == QWEN35_4B_CHECKPOINT
        # Keep the K2560 vocabulary head below the 8192-column/core transition
        # that corrupts the next cached FP16 operation in the primitive check.
        return {"prefill": "on", "mapped_cpu": True, "share_projection_weights": True, "cpu_recurrent_scan": True,
                "prefill_chunk": 128, "tile_columns": 24384 if large else 24576, "gdn_fast": True,
                "cpu_q8_embedding": True, "scalar_decode_loop": True,
                "trim_preparation_cache": large, "preparation_programs": 4 if large else 6,
                "decode_preparation_programs": 5,
                "prefill_profile": QWEN35_FAST_CHECKPOINTS[checksum], "environment": {
                    "ONPU_SWIGLU_PREFILL_ROWS": "4", "ONPU_SWIGLU_PACK_STATIC_LAYOUT": "1",
                    "ONPU_CPU_TOKEN_INPUTS": "1", "ONPU_ZERO_PAD_VIEWS": "1", "ONPU_SHARED_HOST_POOL": "1",
                    "ONPU_PREFILL_CPU_TUNING": "1", "ONPU_CPU_PREFILL_LAYOUT": "1",
                    "ONPU_REPLAY_BORROW_OUTPUTS": "1", "ONPU_REPLAY_BORROW_BATCH": "1", "ONPU_REPLAY_NATIVE_FROM": "1",
                    "ONPU_REPLAY_NATIVE_FROM_LARGE": "1", "ONPU_GDN_DECODE_SPIN": "1", "ONPU_GDN_PREP_POOL": "1",
                    "ONPU_FFN_PACKED_UPLOAD": "1", "ONPU_EXP2_FAST_PATH": "1" if large else "0", "ONPU_CPU_DECODE_POOL": "0",
                    "ONPU_HOST_POOL_WFE": "1",
                    "ONPU_GDN_DECODE_PREP_POOL": "1",
                    "ONPU_GDN_DIRECT_DECODE": "1",
                    "ONPU_CPU_GQA_PREFILL": "0", "ONPU_INT8_SDK_PREFILL": "0", "ONPU_INT8_EXPERT_DEPTHS": "0",
                    "ONPU_INT8_DECODE_NARROW_CBUF": "1", "ONPU_REPLAY_SCALAR_COPY": "1", "ONPU_REPLAY_DEDUP_GUARDS": "1",
                    "ONPU_INT8_NATURAL2304": "1", "ONPU_NPU_DOMAINS": "3" if large else "1", "ONPU_NPU_DOMAIN_BYTES": str(3 * 1024**3),
                }}
    dense_profiles = {QWEN2_CHECKPOINT: ("qwen2-0.5b-context512", 4, 24576),
                      TINYLLAMA_CHECKPOINT: ("tinyllama-1.1b-context512", 4, 24384),
                      MINICPM4_CHECKPOINT: ("minicpm4-0.5b-context512", 4, 24576),
                      INTERNLM2_CHECKPOINT: ("internlm2-1.8b-context512", 4, 24576),
                      PHI3_CHECKPOINT: ("phi3-3.8b-context512", 4, 24384),
                      QWEN25_CHECKPOINT: ("qwen2.5-1.5b-context512", 4, 24576),
                      QWEN3VL_CHECKPOINT: ("qwen3vl-2b-text-context512", 4, 24576),
                      LFM25_450M_CHECKPOINT: ("lfm2.5-vl-450m-text-context512", 4, 24576)}
    if checksum in (LFM25_450M_CHECKPOINT, PHI3_CHECKPOINT) and decode != "on":
        return {}
    if (checksum in dense_profiles and context == 512 and profile == "ROCKCHIP"
            and prefill in ("auto", "on")):
        name, rows, tile_columns = dense_profiles[checksum]
        environment = {
            "ONPU_SWIGLU_PREFILL_ROWS": str(rows), "ONPU_INT8_EXPERT_DEPTHS": "0",
            "ONPU_INT8_NATURAL2304": "1", "ONPU_INT8_DECODE_NARROW_CBUF": "1",
            "ONPU_NPU_DOMAINS": "1", "ONPU_NPU_DOMAIN_BYTES": str(3 * 1024**3),
            "ONPU_CPU_TOKEN_INPUTS": "1", "ONPU_ZERO_PAD_VIEWS": "1",
            "ONPU_REPLAY_BORROW_OUTPUTS": "1", "ONPU_REPLAY_BORROW_BATCH": "1", "ONPU_REPLAY_NATIVE_FROM": "1",
            "ONPU_SHARED_HOST_POOL": "1", "ONPU_PREFILL_CPU_TUNING": "1", "ONPU_CPU_PREFILL_LAYOUT": "1",
        }
        if checksum in (QWEN2_CHECKPOINT, QWEN25_CHECKPOINT):
            environment.update(ONPU_REPLAY_NATIVE_FROM_LARGE="1", ONPU_CPU_DECODE_POOL="1", ONPU_EXP2_FAST_PATH="1")
        if checksum in (TINYLLAMA_CHECKPOINT, MINICPM4_CHECKPOINT):
            environment.update(ONPU_REPLAY_NATIVE_FROM_LARGE="1", ONPU_CPU_DECODE_POOL="1", ONPU_EXP2_FAST_PATH="1",
                               ONPU_EXP2_SCALE_BITS="1", ONPU_FFN_PACKED_UPLOAD="1", ONPU_ASYNC_IRQ_WAKE="1",
                               ONPU_STATIC_PREFILL="1")
        if checksum == MINICPM4_CHECKPOINT:
            environment["ONPU_CPU_GQA_PREFILL"] = "1"
            environment["ONPU_INT8_SDK_PREFILL"] = "1"
        if checksum == QWEN25_CHECKPOINT:
            environment.update(ONPU_INT8_SDK_PREFILL="1", ONPU_FFN_PACKED_UPLOAD="1")
        if checksum == QWEN2_CHECKPOINT:
            environment.update(ONPU_INT8_EXPERT_DEPTHS="1", ONPU_SWIGLU_PACK_STATIC_LAYOUT="1",
                               ONPU_SWIGLU_CHANNEL_SCRATCH="1",
                               ONPU_INT8_SDK_PREFILL="1", ONPU_FFN_PACKED_UPLOAD="1", ONPU_CPU_GQA_PREFILL="1",
                               ONPU_ASYNC_IRQ_WAKE="1", ONPU_STATIC_PREFILL="1", ONPU_NORM_QUANT="1")
            environment.update(ONPU_SWIGLU_C4_PREFETCH="16", ONPU_SWIGLU_BATCHED_PACK="1", ONPU_SWIGLU_K_SPLIT="1")
        if checksum == QWEN3VL_CHECKPOINT:
            environment.update(ONPU_REPLAY_NATIVE_FROM_LARGE="1", ONPU_CPU_DECODE_POOL="1",
                               ONPU_CPU_GQA_PREFILL="1", ONPU_EXP2_FAST_PATH="1", ONPU_EXP2_SCALE_BITS="1",
                               ONPU_SWIGLU_PACK_STATIC_LAYOUT="1", ONPU_FFN_PACKED_UPLOAD="1", ONPU_INT8_SDK_PREFILL="0",
                               ONPU_HOST_POOL_WFE="0")
        result = {"prefill": "on", "mapped_cpu": True, "share_projection_weights": False, "prefill_chunk": 128,
                  "tile_columns": tile_columns, "dense_swiglu": True, "prefill_profile": name, "environment": environment}
        if checksum == INTERNLM2_CHECKPOINT:
            result.update(share_projection_weights=True, scalar_decode_loop=True, uncached_prefill=True, cpu_q8_embedding=True)
            environment.update(ONPU_REPLAY_NATIVE_FROM_LARGE="1", ONPU_CPU_DECODE_POOL="1", ONPU_EXP2_FAST_PATH="1",
                               ONPU_EXP2_SCALE_BITS="1", ONPU_FFN_PACKED_UPLOAD="1", ONPU_ASYNC_IRQ_WAKE="1",
                               ONPU_STATIC_PREFILL="1", ONPU_SWIGLU_PACK_STATIC_LAYOUT="1", ONPU_CPU_GQA_PREFILL="0",
                               ONPU_INT8_SDK_PREFILL="0", ONPU_NORM_QUANT="0", ONPU_HOST_POOL_WFE="0",
                               ONPU_DECODE_HOST_WFE="0")
        if checksum == PHI3_CHECKPOINT:
            result.update(share_projection_weights=True, scalar_decode_loop=True, uncached_prefill=True,
                          cpu_q8_embedding=True, trim_preparation_cache=True,
                          input_scales_asset="phi3-0ac8ee48aeeb-sq05.json.gz",
                          input_scales_asset_sha256=PHI3_SCALES_SHA256,
                          input_scales_layers=193)
            environment.update(ONPU_NPU_DOMAINS="3", ONPU_REPLAY_NATIVE_FROM_LARGE="1", ONPU_CPU_DECODE_POOL="1",
                               ONPU_EXP2_FAST_PATH="1", ONPU_EXP2_SCALE_BITS="1", ONPU_FFN_PACKED_UPLOAD="1",
                               ONPU_ASYNC_IRQ_WAKE="1", ONPU_STATIC_PREFILL="1", ONPU_SWIGLU_PACK_STATIC_LAYOUT="1",
                               ONPU_CPU_GQA_PREFILL="0", ONPU_INT8_SDK_PREFILL="0", ONPU_NORM_QUANT="0",
                               ONPU_HOST_POOL_WFE="0", ONPU_DECODE_HOST_WFE="1")
        if checksum == LFM25_450M_CHECKPOINT:
            result.update(share_projection_weights=True, scalar_decode_loop=True, cpu_q8_embedding=True,
                          uncached_prefill=True, shortconv_static_prefill=True, driver_upload_aliases=True,
                          cpu_shortconv_weights=True, shortconv_blocks=10, attention_blocks=6,
                          sdk_silu_gateup=(128, 9216, 1024))
            environment.update(ONPU_REPLAY_NATIVE_FROM_LARGE="1", ONPU_CPU_DECODE_POOL="1", ONPU_EXP2_FAST_PATH="1",
                               ONPU_EXP2_SCALE_BITS="1", ONPU_FFN_PACKED_UPLOAD="1", ONPU_ASYNC_IRQ_WAKE="1",
                               ONPU_SWIGLU_PACK_STATIC_LAYOUT="1", ONPU_CPU_GQA_PREFILL="0",
                               ONPU_INT8_SDK_PREFILL="1", ONPU_INT8_DECODE_NARROW_CBUF="0", ONPU_INT8_SMALL_DEPTH="0",
                               ONPU_NORM_QUANT="0", ONPU_HOST_POOL_WFE="0", ONPU_DECODE_HOST_WFE="0",
                               ONPU_SWIGLU_C4_PREFETCH="16", ONPU_SWIGLU_CHANNEL_SCRATCH="1", ONPU_SWIGLU_BATCHED_PACK="1",
                               ONPU_SWIGLU_K_SPLIT="1", ONPU_STATIC_PREFILL="1", ONPU_SHORTCONV_STATIC_PREFILL="1",
                               ONPU_REPLAY_EXTRA_PACK_ALIAS="1", ONPU_REPLAY_EXTRA_PACK_NATIVE_CLEAN="0")
        if checksum in (QWEN2_CHECKPOINT, QWEN25_CHECKPOINT, QWEN3VL_CHECKPOINT, TINYLLAMA_CHECKPOINT, MINICPM4_CHECKPOINT):
            result["scalar_decode_loop"] = True
            environment["ONPU_HOST_POOL_WFE"] = "0"
            environment["ONPU_DECODE_HOST_WFE"] = "1" if checksum in (
                QWEN2_CHECKPOINT, QWEN25_CHECKPOINT, TINYLLAMA_CHECKPOINT, MINICPM4_CHECKPOINT, QWEN3VL_CHECKPOINT) else "0"
        if checksum == QWEN25_CHECKPOINT:
            result["sdk_split_prefill"] = True
        if checksum == MINICPM4_CHECKPOINT:
            result["sdk_gateup"] = (128, 8192, 1024)
        if checksum in (QWEN2_CHECKPOINT, TINYLLAMA_CHECKPOINT, MINICPM4_CHECKPOINT):
            result["uncached_prefill"] = True
        if checksum in (QWEN2_CHECKPOINT, QWEN3VL_CHECKPOINT, TINYLLAMA_CHECKPOINT, MINICPM4_CHECKPOINT):
            result["cpu_q8_embedding"] = True
        return result
    if (profile == "ROCKCHIP" and prefill == "auto" and checksum is not None
            and 1 <= context <= TEXT_INT8_CONTEXTS.get(checksum, 0)):
        # The pinned full-model comparison selected NPU projections for both
        # phases. Resolving auto before loading avoids materializing a second
        # CPU model just to repeat those placement measurements.
        options = {"prefill": "on", "mapped_cpu": True, "share_projection_weights": True}
        if checksum in QWEN35_FAST_CHECKPOINTS:
            options.update(cpu_recurrent_scan=True, prefill_chunk=128)
        if checksum == RWKV7_CHECKPOINT:
            options.update(cpu_recurrent_scan=True, prefill_chunk=128, environment={
                "ONPU_INT8_SMALL_DEPTH": "1", "ONPU_RWKV_DECODE_SPIN": "1",
                "ONPU_NPU_DOMAINS": "3", "ONPU_NPU_DOMAIN_BYTES": str(3 * 1024**3),
            })
        return options
    return {}


def checked_text_profile(checksum: str | None, context: int, profile: str, prefill: str, *, cpu_npu: bool,
                         text_checkpoint: bool, precision: str, expected_checksum: str | None = None, decode: str = "on") -> dict:
    layout = (text_execution_profile(checksum, context, profile, prefill, decode=decode)
              if cpu_npu and text_checkpoint and precision == "int8" else {})
    if expected_checksum and (checksum != expected_checksum or not layout):
        raise ValueError("Checkpoint or execution profile changed after memory admission")
    return layout


def replay_upload_features(environment: dict, backend) -> dict:
    features = {}
    for name, key in (("extra_pack_alias", "ONPU_REPLAY_EXTRA_PACK_ALIAS"),
                      ("extra_pack_native_clean", "ONPU_REPLAY_EXTRA_PACK_NATIVE_CLEAN")):
        if key not in environment:
            continue
        feature = getattr(backend, key, None)
        if feature is None or bool(feature) != (environment[key] == "1"):
            raise ValueError("Requested upload alias/cache policy is unsupported or uninitialized")
        features[name] = bool(feature)
    return features


def supported_options(function: Callable, options: dict) -> dict:
    """Pass optional keywords only when the selected backend advertises them."""
    try:
        parameters = inspect.signature(function).parameters
    except (TypeError, ValueError):
        return {}
    if any(parameter.kind == inspect.Parameter.VAR_KEYWORD for parameter in parameters.values()):
        return dict(options)
    names = {name for name, parameter in parameters.items()
             if parameter.kind in (inspect.Parameter.POSITIONAL_OR_KEYWORD, inspect.Parameter.KEYWORD_ONLY)}
    return {name: value for name, value in options.items() if name in names}


def text_load_options(loader: Callable, *, cpu_npu: bool, precision: str, realize: bool) -> dict:
    options = {"realize": realize}
    if cpu_npu and precision == "int8" and supported_options(loader, {"mapped_cpu": True}):
        # Prepared NPU weights and CPU kernels own their snapshots. Retaining
        # another fully decoded CPU model wastes the serving memory budget.
        options.update(realize=False, mapped_cpu=True)
    return options


def require_sdk_gateup(shape: tuple[int, int, int], qualified: frozenset[tuple[int, int, int]],
                       supported: Callable[[int, int, int], bool]) -> None:
    # The qualified Spark projection is split into two SDK commands. Checking
    # its combined width would reject the actual, supported command geometry.
    tiles = ((128, 12288, 2048), (128, 1024, 2048)) if shape == (128, 13312, 2048) else (shape,)
    if shape not in qualified or not all(supported(*tile) for tile in tiles):
        raise ValueError("This model requires the qualified A16/C4 gate/up backend")


def require_text_backend(loader: Callable, configure: Callable, *, recurrent_scan: bool = False, fast_prefill: bool = False,
                         swiglu: bool = False, recurrent_fast: bool = False, shortconv_weights: bool = False,
                         gelu: bool = False, rwkv_weights: bool = False, mla: bool = False,
                         erf_gelu: bool = False, exact_preparation: bool = False, gelu_decode: bool = False,
                         exact_rows_only: bool = False, sdk_gelu_prefill: bool = False, npu_experts: bool = False) -> None:
    if (not supported_options(loader, {"mapped_cpu": True})
            or not supported_options(configure, {"share_projection_weights": True})):
        raise ValueError("This CPU/NPU profile requires backend support for mapped CPU loading and shared projection weights")
    if npu_experts and len(supported_options(configure, {"npu_experts": True, "cpu_experts": True})) != 2:
        raise ValueError("This model requires routed and compact NPU expert support")
    if sdk_gelu_prefill and not supported_options(configure, {"fused_gelu_sdk_prefill": True}):
        raise ValueError("This model requires SDK-preserving tanh-GELU prefill support")
    if exact_rows_only:
        if len(supported_options(configure, {"cpu_exact_rows": True, "cpu_gelu": True, "cpu_softcap": True})) != 3:
            raise ValueError("This model requires exact CPU rows, GELU and soft-cap support")
    elif exact_preparation and len(supported_options(configure, {"cpu_exact_rows": True, "cpu_sparse_lookup": True})) != 2:
        raise ValueError("This model requires exact CPU row and sparse-lookup preparation support")
    if gelu_decode and not supported_options(configure, {"fused_gelu_decode": True}):
        raise ValueError("This model requires raw tanh-GELU decode support")
    if recurrent_scan and not supported_options(configure, {"cpu_recurrent_scan": True}):
        raise ValueError("This CPU/NPU profile requires backend support for native CPU recurrent scans")
    if recurrent_fast and not supported_options(configure, {"fused_recurrent_projections": True}):
        raise ValueError("This model requires backend support for fused recurrent projections")
    if fast_prefill and not supported_options(configure, {"npu_prefill_attention": True}):
        raise ValueError("This model's accelerated prefill requires a newer NPU backend")
    if shortconv_weights and not supported_options(configure, {"cpu_shortconv_weights": True}):
        raise ValueError("This model requires backend support for prepared CPU short-convolution weights")
    if rwkv_weights and not supported_options(configure, {"cpu_rwkv_weights": True}):
        raise ValueError("This model requires backend support for prepared RWKV7 CPU weights")
    if gelu and len(supported_options(configure, {"cpu_gelu": True, "cpu_softcap": True, "fused_gelu_ffn": True,
                                                "fused_qkv_without_norm": True})) != 4:
        raise ValueError("This model requires a newer GELU and soft-cap backend")
    if erf_gelu and len(supported_options(configure, {"cpu_erf_gelu": True, "fused_erf_gelu_ffn": True,
                                                    "fused_erf_gelu_decode": True, "cpu_head_gate": True})) != 4:
        raise ValueError("This model requires erf-GELU prefill/decode and CPU head-gate support")

    if swiglu and len(supported_options(configure, {"fused_swiglu_ffn": True, "fused_swiglu_decode": True,
                                                  "fused_qkv_without_norm": True})) != 3:
        raise ValueError("This model requires fused SwiGLU prefill and decode support")
    if mla and len(supported_options(configure, {"cpu_mla_weights": True, "cpu_mla_attention": True,
                                               "cpu_mla_projections": True, "cpu_prefill_pool": True,
                                               "fused_swiglu_ffn": True, "fused_swiglu_decode": True,
                                               "cpu_mla_pack_once": True, "cpu_mla_decode_pool": True})) != 8:
        raise ValueError("This model requires prepared CPU MLA and raw SwiGLU support")


def text_projection_options(configure: Callable, *, cpu_npu: bool, precision: str,
                            text_checkpoint: bool, prefill: str, decode: str, recurrent_scan: bool = False,
                            fast_prefill: bool = False, swiglu: bool = False, recurrent_fast: bool = False,
                            share_projection_weights: bool | None = None, shortconv_weights: bool = False,
                            gelu: bool = False, rwkv_weights: bool = False, mla: bool = False,
                            erf_gelu: bool = False, exact_preparation: bool = False, gelu_decode: bool = False,
                            exact_rows_only: bool = False, sdk_gelu_prefill: bool = False, npu_experts: bool = False,
                            wide_swiglu: bool = False) -> dict:
    if not cpu_npu or precision != "int8" or not text_checkpoint:
        return {}
    options = {"cpu_static_gemm": True, "cpu_gelu": True, "cpu_softcap": True,
               "fused_gelu_ffn": True, "cpu_prefill_pool": prefill != "off"}
    if prefill == decode == "on":
        options["share_projection_weights"] = True
    if recurrent_scan:
        options["cpu_recurrent_scan"] = True
    if fast_prefill:
        options.update(cpu_prefill_pool=True, npu_prefill_attention=True, fused_swiglu_ffn=True)
    if swiglu:
        options.update(fused_swiglu_ffn=True, fused_swiglu_decode=decode == "on", fused_qkv_without_norm=True,
                       share_projection_weights=False, cpu_static_gemm=False, cpu_gelu=False, cpu_softcap=False,
                       fused_gelu_ffn=False)
    if wide_swiglu:
        options.update(fused_swiglu_ffn=True, fused_swiglu_decode=False, fused_qkv_without_norm=False,
                       share_projection_weights=True, cpu_prefill_pool=True, cpu_static_gemm=False,
                       cpu_gelu=False, cpu_softcap=False, fused_gelu_ffn=False)
    if recurrent_fast:
        options.update(cpu_recurrent_scan=True, fused_recurrent_projections=True, fused_swiglu_ffn=True,
                       fused_swiglu_decode=decode == "on", cpu_prefill_pool=True,
                       cpu_static_gemm=False, cpu_gelu=False, cpu_softcap=False, fused_gelu_ffn=False)
    if share_projection_weights is not None:
        options["share_projection_weights"] = share_projection_weights
    if shortconv_weights:
        options["cpu_shortconv_weights"] = True
    if rwkv_weights:
        options.update(cpu_rwkv_weights=True, cpu_static_gemm=False, cpu_prefill_pool=True)
    if gelu:
        options.update(cpu_static_gemm=False, cpu_gelu=True, cpu_softcap=True, fused_gelu_ffn=True,
                       fused_qkv_without_norm=True, cpu_prefill_pool=True)
    if erf_gelu:
        options.update(cpu_static_gemm=False, cpu_gelu=False, cpu_softcap=False, fused_gelu_ffn=False,
                       cpu_erf_gelu=True, fused_erf_gelu_ffn=prefill != "off",
                       fused_erf_gelu_decode=decode == "on", cpu_head_gate=True, cpu_prefill_pool=prefill != "off")
    if mla:
        options.update(cpu_mla_weights=True, cpu_mla_attention=True, cpu_mla_projections=True,
                       cpu_mla_pack_once=True, cpu_mla_decode_pool=True,
                       fused_swiglu_ffn=True, fused_swiglu_decode=decode == "on", cpu_prefill_pool=True,
                       cpu_static_gemm=False, cpu_gelu=False, cpu_softcap=False, fused_gelu_ffn=False,
                       fused_qkv_without_norm=False, share_projection_weights=True)
    if npu_experts:
        options.update(npu_experts=True, cpu_experts=True, cpu_static_gemm=False, cpu_gelu=False,
                       cpu_softcap=False, fused_gelu_ffn=False, fused_gelu_decode=False,
                       fused_swiglu_ffn=False, fused_swiglu_decode=False, fused_qkv_without_norm=False,
                       cpu_prefill_pool=False, share_projection_weights=False)
    if exact_preparation:
        options.update(cpu_exact_rows=True, cpu_sparse_lookup=True)
    if gelu_decode:
        options.update(fused_gelu_ffn=True, fused_gelu_decode=True)
    if exact_rows_only:
        options.update(cpu_exact_rows=True, cpu_sparse_lookup=False, cpu_static_gemm=False,
                       cpu_gelu=True, cpu_softcap=True, fused_gelu_ffn=False, fused_gelu_decode=False,
                       fused_qkv_without_norm=False)
    if sdk_gelu_prefill:
        options.update(fused_gelu_ffn=True, fused_gelu_sdk_prefill=True, fused_gelu_decode=False)
    return supported_options(configure, options)
