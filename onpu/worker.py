"""Single-owner tinygrad inference worker. JSON lines are the only stdout protocol.

All model operations run on one thread; the input thread only queues commands and
sets cancellation flags. No changes are made to the user's tinygrad checkout.
"""
from __future__ import annotations

import argparse
import hashlib
import itertools
import json
import os
import queue
import sys
import threading
import time
import traceback
from pathlib import Path
from types import SimpleNamespace

from .execution import (
    QUALIFIED_MALI_CHECKPOINTS,
    QUALIFIED_MALI_RECURRENT_CHECKPOINTS,
    qualified_mali_options,
    qualified_mali_profile,
)
from .input_scales import load_text_input_scales
from .mla import host_wait_policy as mla_host_wait_policy
from .mla import native_execution as mla_native_execution
from .mla import prefill_capacity as mla_prefill_capacity
from .mla import validate_placement as validate_mla_placement
from .preparation import configure_with_preparation_cache
from .rockchip_options import (
    TEXT_INT8_CONTEXTS,
    TEXT_INT8_EXACT_CONTEXTS,
    checked_text_profile,
    qwen3_prefill_profile,
    replay_upload_features,
    require_sdk_gateup,
    require_text_backend,
    text_load_options,
    text_projection_options,
)
from .speculation import MODE as SPECULATIVE_MODE
from .speculation import (
    configure_request_retention,
    decoder_metrics,
    draft_memory,
    load_decoder,
    prefix_cache_template,
    prepare_target_table,
    prepared_target_options,
    route_speculation,
    speculative_chunks,
    validate_speculation,
)


class Cancelled(Exception):
    pass


# Pinned CPU/NPU execution profiles, with bounded functional qualification.
# These entries do not assert comparable-quality RKLLM performance or accuracy.
QUALIFIED_INT8_CHECKPOINTS: frozenset[str] = frozenset({
    "6782193cfc9dc18b3ab1db4479893ef2d554650df7b33b460aeefe349e4ce035",
    "74dea5904032e5ae99a2e0eef5179e6ac0f1dedc3ab0c7c2a5d4d387c843203e",
    "2d448a9aab894b8e8e18168cf3f490cb9f65632222f29f93514ac9ecc754debe",
} | TEXT_INT8_CONTEXTS.keys())
QUALIFIED_INT8_CONTEXTS: dict[str, int] = {
    "74dea5904032e5ae99a2e0eef5179e6ac0f1dedc3ab0c7c2a5d4d387c843203e": 8192,
    "2d448a9aab894b8e8e18168cf3f490cb9f65632222f29f93514ac9ecc754debe": 512,
    **TEXT_INT8_CONTEXTS,
}
# SmolVLM-256M: complete prepared encoder and W8A8 decoder qualified at context 512.
QUALIFIED_GPU_VISION_CHECKPOINTS: frozenset[str] = frozenset({
    "74dea5904032e5ae99a2e0eef5179e6ac0f1dedc3ab0c7c2a5d4d387c843203e",
})

def mali_options(path: Path, context: int, profile: str, npu_prefill: str, npu_decode: str, *, realize: bool = True) -> dict:
    return qualified_mali_options(path, context, profile, npu_prefill, npu_decode, realize=realize,
                                  checkpoints=QUALIFIED_MALI_CHECKPOINTS,
                                  recurrent_checkpoints=QUALIFIED_MALI_RECURRENT_CHECKPOINTS)


def mali_profile(path: Path, context: int, profile: str, npu_prefill: str, npu_decode: str, *, realize: bool = True) -> tuple[str | None, dict]:
    return qualified_mali_profile(path, context, profile, npu_prefill, npu_decode, realize=realize,
                                  checkpoints=QUALIFIED_MALI_CHECKPOINTS,
                                  recurrent_checkpoints=QUALIFIED_MALI_RECURRENT_CHECKPOINTS)


def npu_profile(path: Path, profile: str, context: int, *, prefill: str = "auto", decode: str = "on") -> tuple[str, str | None]:
    if profile != "ROCKCHIP" or context > 8192 or not QUALIFIED_INT8_CHECKPOINTS:
        return "fp16", None
    with path.open("rb") as source:
        checksum = hashlib.file_digest(source, "sha256").hexdigest()
    precision = "int8" if checksum in QUALIFIED_INT8_CHECKPOINTS and context <= QUALIFIED_INT8_CONTEXTS.get(checksum, 512) else "fp16"
    if precision == "int8" and checksum in TEXT_INT8_EXACT_CONTEXTS:
        recipe = checked_text_profile(checksum, context, profile, prefill, decode=decode,
                                      cpu_npu=True, text_checkpoint=True, precision=precision)
        if context not in TEXT_INT8_EXACT_CONTEXTS[checksum] or not recipe:
            precision = "fp16"
    return precision, checksum


def npu_precision(path: Path, profile: str, context: int) -> str:
    return npu_profile(path, profile, context)[0]


def validate_recurrent_placement(model, placement: dict) -> None:
    from tinygrad.llm.model import GatedDeltaNetBlock
    from tinygrad.llm.rwkv import RWKV7Block

    expected = sum(isinstance(block, (GatedDeltaNetBlock, RWKV7Block)) for block in model.blk)
    if not expected or placement.get("cpu_recurrent_blocks") != expected:
        raise ValueError("The selected backend did not prepare every recurrent block")


def native_prefill_captures(model):
    from .preparation import native_captures
    return native_captures(model.greedy_uncached_jit)


def hadamard_execution(model, decoder) -> dict:
    """Require warmed native graph evidence, not just an environment variable."""
    from tinygrad.llm.kernels.rockchip_hadamard import ONPU_INT8_HADAMARD
    from tinygrad.uop.ops import Ops
    if int(ONPU_INT8_HADAMARD.value) != 128 or decoder is None:
        raise ValueError("This model's rotated quantization backend was not initialized")
    bias_blocks = sum(getattr(getattr(block, "ffn_down", None), "bias", None) is not None for block in model.blk)
    if bias_blocks != 24 or len(model.blk) != 24:
        raise ValueError("This model requires all 24 down-projection biases")
    def proof(capture):
        native = getattr(capture, "native", None)
        if native is None or getattr(capture, "reason", None) is not None or capture.native_runs < 1:
            return None
        sources = [u.arg for call in native.calls if call.device == "CPU" and call.body.op is Ops.PROGRAM
                   for u in call.body.src if u.op is Ops.SOURCE]
        quant = sum("cpu_hadamard_3072(rotated,input+row*3072)" in source for source in sources)
        ffn = sum("cpu_hadamard_4096(values,values)" in source and "cpu_hadamard_2048(values,values)" in source
                  for source in sources)
        weights = sum("_weight(rotated" in source for source in sources)
        return {"activation_quantizers": quant, "fused_ffn_calls": ffn, "weight_preparation_calls": weights,
                "native_runs": capture.native_runs, "fallback_reason": capture.reason}
    prefills = [item for capture in native_prefill_captures(model) if (item := proof(capture)) is not None
                and item["activation_quantizers"] > 0 and item["fused_ffn_calls"] == 24 and item["weight_preparation_calls"] == 0]
    decode = proof(decoder.captured)
    if (not prefills or decode is None or decode["activation_quantizers"] < 1 or decode["fused_ffn_calls"] != 24
            or decode["weight_preparation_calls"]):
        raise ValueError("This model's native rotated prefill/decode graphs were not initialized")
    return {"block": 128, "down_bias_blocks": bias_blocks, "prefill_captures": prefills, "decode": decode}


def split_prefill_execution(model, columns: int = 896) -> dict:
    """Require a warmed static capture that actually uses the split NPU tasks."""
    if columns not in (896, 1024):
        raise ValueError("Unsupported split prefill output width")
    captures = native_prefill_captures(model)
    expected = 2 * len(model.blk)
    matches = [capture for capture in captures
               if getattr(capture, "native", None) is not None and capture.native_runs > 0
               and capture.native.variables == [] and getattr(capture, "reason", None) is None
               and capture.native.labels.count(f"ROCKCHIP:rockchip_int8_128_{columns}_2048") == expected]
    if expected <= 0 or len(matches) != 1:
        raise ValueError("This model's split prefill native execution was not initialized")
    capture = matches[0]
    return {"native_runs": capture.native_runs, "k2048_calls": expected,
            "k4096_calls": capture.native.labels.count(f"ROCKCHIP:rockchip_int8_64_{columns}_4096")}


def shortconv_static_execution(model) -> dict:
    from tinygrad.llm.model import (
        ONPU_SHORTCONV_STATIC_PREFILL,
        ONPU_STATIC_PREFILL,
        _static_prefill_supported,
    )

    captures = [capture for capture in native_prefill_captures(model)
                if getattr(capture, "native", None) is not None and capture.native_runs > 0
                and capture.reason is None and not capture.native.variables]
    if not ONPU_STATIC_PREFILL or not ONPU_SHORTCONV_STATIC_PREFILL or not _static_prefill_supported(model) or not captures:
        raise ValueError("Static short-convolution native prefill is unavailable")
    return {"captures": len(captures), "runs": sum(c.native_runs for c in captures),
            "variables": [], "fallback_reasons": [c.reason for c in captures]}


def driver_upload_alias_execution(model, decoder) -> dict:
    captures = [capture for capture in native_prefill_captures(model)
                if getattr(capture, "native", None) is not None and capture.native_runs > 0 and capture.reason is None
                and not capture.native.variables
                and capture.native.labels.count("ROCKCHIP:rockchip_int8_128_1024_2048") == 32]
    native_decode = getattr(getattr(decoder, "captured", None), "native", None)
    if (len(captures) != 1 or captures[0].native.clean_sites != 0 or len(captures[0].native.input_copies) != 67
            or native_decode is None or native_decode.clean_sites != 83):
        raise ValueError("Driver-synchronized upload aliases were not initialized")
    native = captures[0].native
    return {"input_aliases": len(native.input_copies), "native_prefill_clean": native.clean_sites,
            "native_decode_clean": native_decode.clean_sites, "direct_provenance": len(native.extra_pack_uploads)}


def vision_gpu_enabled(path: Path, precision: str, requested: bool) -> bool:
    if precision != "int8" or not requested or not QUALIFIED_GPU_VISION_CHECKPOINTS:
        return False
    with path.open("rb") as source:
        if hashlib.file_digest(source, "sha256").hexdigest() not in QUALIFIED_GPU_VISION_CHECKPOINTS:
            return False
    try:
        from tinygrad import Device
        extensions = Device["CL"].device_exts
    except (RuntimeError, OSError, AttributeError, ImportError, IndexError):
        return False
    return {"cl_arm_import_memory_dma_buf", "cl_khr_fp16"}.issubset(extensions)


def prefill_chunks(context: int) -> list[int]:
    return sorted({min(32, context), *(size for size in (64, 128, 256) if size <= context)})


def prefill_chunk(remaining: int, context: int) -> int:
    if remaining <= 1:
        return 1
    buckets = prefill_chunks(context)
    return next((size for size in buckets if remaining <= size), buckets[-1])


def prepare_prompt(body: dict, model, tok, template, vision_session=None) -> tuple[str, list[int]]:
    if vision_session:
        from .vlm import render_messages
        if body.get("tools"):
            raise ValueError("This vision model does not support tool calls")
        rendered, _ = render_messages(body["messages"], vision_session.vlm.image_tokens)
    else:
        from tinygrad.llm.serve import normalize_messages
        normalize_messages(body["messages"])
        rendered = template.render(messages=body["messages"], tools=body.get("tools"), add_generation_prompt=True,
                                   preserve_thinking=True, enable_thinking=body.get("enable_thinking", False))
    ids = tok.encode(rendered)
    limit = body["max_tokens"]
    if len(ids) + limit > model.max_context:
        raise ValueError(f"Prompt ({len(ids)} tokens) + reply limit ({limit}) exceeds context ({model.max_context}). "
                         "Reduce the reply limit or start a new chat.")
    if vision_session:
        vision_session.prepare(body["messages"], limit)
    return rendered, ids


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--model", required=True)
    parser.add_argument("--context", type=int, required=True)
    parser.add_argument("--realize", type=int, default=1)
    parser.add_argument("--speculation", choices=("off", SPECULATIVE_MODE), default="off")
    parser.add_argument("--draft-path", default="")
    parser.add_argument("--probe", action="store_true")
    args = parser.parse_args()
    protocol = sys.stdout
    sys.stdout = sys.stderr
    write_lock = threading.Lock()

    def emit(event: str, **data):
        with write_lock:
            protocol.write(json.dumps({"event": event, **data}, ensure_ascii=False) + "\n")
            protocol.flush()

    try:
        import tinygrad
        from tinygrad import Device, Tensor
        from tinygrad.helpers import GlobalCounters
        if args.probe:
            if os.environ.get("ONPU_PROFILE") == "ROCKCHIP":
                from tinygrad.llm.kernels.rockchip import pack_weight, packed_matmul
                weight = pack_weight(Tensor.ones(32, 32, device="CPU")).realize()
                result = packed_matmul(Tensor.ones(1, 32, device="CPU"), weight, 32).tolist()
                if result != [[32.0] * 32]:
                    raise ValueError("NPU matmul smoke test failed")
                emit("probe", available=True, device="ROCKCHIP", name="RK3588 NPU dense projections + CPU")
                return
            result = (Tensor([1., 2., 3.]) + 1).tolist()
            if result != [2., 3., 4.]:
                raise ValueError("Tensor smoke test failed")
            name = Device.DEFAULT
            if name.startswith("CL"):
                device = Device[name]
                name = device.device_name
            emit("probe", available=True, device=Device.DEFAULT, name=name,
                 driver=getattr(Device[Device.DEFAULT], "driver_version", None))
            return

        from jinja2.sandbox import ImmutableSandboxedEnvironment
        from tinygrad import nn

        start = time.perf_counter()
        emit("state", state="loading", message="Reading model weights")
        vision_session = None
        scalar_jit = None
        checkpoint_path = Path(args.model)
        speculative_options = {"speculation": args.speculation, "draft_path": args.draft_path,
                               "profile": os.environ.get("ONPU_PROFILE", "CL"), "context": args.context, "realize": bool(args.realize),
                               "npu_prefill": os.environ.get("ONPU_NPU_PREFILL", "off"),
                               "npu_decode": os.environ.get("ONPU_NPU_DECODE", "off")}
        validate_speculation({"path": args.model}, speculative_options)
        if args.speculation != "off" and Device.DEFAULT.split(":")[0] != "CL":
            raise ValueError("Experimental DFlash2 requires the OpenCL worker")
        text_checkpoint = not checkpoint_path.is_dir()
        cpu_npu = Device.DEFAULT == "CPU"
        npu_prefill, npu_decode = os.environ.get("ONPU_NPU_PREFILL", "off"), os.environ.get("ONPU_NPU_DECODE", "off")
        precision = "fp16"
        input_scales = None
        precision_checksum = None
        if npu_prefill != "off" or npu_decode != "off":
            precision_path = checkpoint_path if text_checkpoint else checkpoint_path / "model.safetensors"
            precision, precision_checksum = npu_profile(precision_path, os.environ.get("ONPU_PROFILE", "CPU"), args.context,
                                                        prefill=npu_prefill, decode=npu_decode)
        cpu_layout = checked_text_profile(precision_checksum, args.context, os.environ.get("ONPU_PROFILE", "CPU"), npu_prefill,
            cpu_npu=cpu_npu, text_checkpoint=text_checkpoint, precision=precision,
            expected_checksum=os.environ.get("ONPU_CPU_INT8_CHECKPOINT"), decode=npu_decode)
        if cpu_npu and text_checkpoint and precision == "int8":
            cpu_layout.update(qwen3_prefill_profile(precision_checksum, args.context, os.environ.get("ONPU_PROFILE", "CPU"),
                                                    npu_prefill, npu_decode))
        if cpu_layout and cpu_npu and text_checkpoint and precision == "int8":
            npu_prefill = cpu_layout["prefill"]
            required_environment = cpu_layout.get("environment", {})
            if os.environ.get("ONPU_CPU_INT8_CHECKPOINT") and any(os.environ.get(key) != value
                    for key, value in required_environment.items()):
                raise ValueError("CPU/NPU execution options changed after memory admission")
            os.environ.update(required_environment)
        # Tokenizer/model imports can initialize backend ContextVars too.
        from tinygrad.llm.cli import FallbackTemplate, SimpleTokenizer
        from tinygrad.llm.model import Transformer
        from tinygrad.llm.serve import Handler
        if cpu_layout and cpu_npu and text_checkpoint and precision == "int8":
            from tinygrad.llm.kernels.rockchip import configure as configure_text
            require_text_backend(Transformer.from_gguf, configure_text,
                                 recurrent_scan=cpu_layout.get("cpu_recurrent_scan", False),
                                 fast_prefill=cpu_layout.get("qwen3_fast_prefill", False),
                                 swiglu=cpu_layout.get("dense_swiglu", False) or cpu_layout.get("gdn_fast", False)
                                        or cpu_layout.get("qwen3_fast_prefill", False) or cpu_layout.get("wide_swiglu", False),
                                 recurrent_fast=cpu_layout.get("gdn_fast", False),
                                 shortconv_weights=cpu_layout.get("cpu_shortconv_weights", False),
                                 rwkv_weights=cpu_layout.get("cpu_rwkv_weights", False),
                                 mla=cpu_layout.get("mla_swiglu", False),
                                 erf_gelu=cpu_layout.get("erf_gelu", False),
                                 gelu=cpu_layout.get("gelu_fast", False),
                                 exact_preparation=cpu_layout.get("cpu_exact_preparation", False),
                                 exact_rows_only=cpu_layout.get("exact_rows_only", False),
                                 sdk_gelu_prefill=cpu_layout.get("sdk_gelu_prefill", False),
                                 npu_experts=cpu_layout.get("npu_experts", False),
                                 gelu_decode=cpu_layout.get("tanh_gelu_decode", False))
            if cpu_layout.get("wide_swiglu"):
                from tinygrad.llm.kernels.rockchip import ONPU_CPU_RMS_ALL_ROWS
                from tinygrad.llm.kernels.rockchip_gelu_ffn import ONPU_WIDE_RAW_SWIGLU
                if not ONPU_WIDE_RAW_SWIGLU or not ONPU_CPU_RMS_ALL_ROWS:
                    raise ValueError("Wide SwiGLU and phase-consistent normalization must both be enabled")
            if cpu_layout.get("npu_experts"):
                from tinygrad.runtime.support.rockchip_int8 import padded_depth
                if (padded_depth(896), padded_depth(1280)) != (896, 1280):
                    raise ValueError("This model requires initialized natural-depth NPU experts")
            if cpu_layout.get("side_querynorm"):
                from tinygrad.llm.kernels import rockchip_exact_prepare, rockchip_gelu
                if not (bool(getattr(rockchip_gelu, "ONPU_CPU_SMALL_GELU_PREFILL", False))
                        and bool(getattr(rockchip_exact_prepare, "ONPU_CPU_QUERY_NORM_ROWS", False))):
                    raise ValueError("This model requires initialized small-gate and query-norm row backends")
            if cpu_layout.get("wide_tile_pack"):
                from tinygrad.llm.kernels import rockchip_cpu
                if not bool(getattr(rockchip_cpu, "ONPU_CPU_PREFILL_WIDE_TILE", False)):
                    raise ValueError("This model requires the initialized wide prefill tile backend")
            if cpu_layout.get("cpu_q8_side_embedding"):
                from tinygrad.llm.kernels import rockchip_embedding
                if not callable(getattr(rockchip_embedding, "configure_segmented", None)):
                    raise ValueError("This model requires the packed side-embedding backend")
            if cpu_layout.get("driver_upload_aliases"):
                from tinygrad.llm.kernels import rockchip_replay as upload_replay
                upload_features = replay_upload_features(cpu_layout["environment"], upload_replay)
            if cpu_layout.get("gelu_fast"):
                from tinygrad.llm.kernels import rockchip_softcap
                if not getattr(rockchip_softcap, "SHARED_POOL_SUPPORTED", False):
                    raise ValueError("This model requires a newer shared-worker soft-cap backend")
            input_scales = load_text_input_scales(cpu_layout, precision_checksum)
            if cpu_layout.get("qwen3_fast_prefill") and not bool(getattr(sys.modules[Transformer.__module__], "ONPU_CPU_TOKEN_INPUTS", False)):
                raise ValueError("This model's accelerated prefill requires a newer token-input backend")
            if shape := cpu_layout.get("sdk_gateup") or cpu_layout.get("sdk_silu_gateup") or cpu_layout.get("sdk_erf_gateup"):
                from tinygrad.llm.kernels.rockchip_gelu_ffn import (
                    SDK_ERF_GELU_PREFILL_SHAPES,
                    SDK_SILU_DIV_PREFILL_SHAPES,
                    SDK_SILU_PREFILL_SHAPES,
                )
                from tinygrad.runtime.support.rockchip_int8 import sdk_prefill_supported
                qualified_shapes = SDK_SILU_PREFILL_SHAPES if cpu_layout.get("sdk_silu_gateup") else SDK_SILU_DIV_PREFILL_SHAPES
                if cpu_layout.get("sdk_erf_gateup"):
                    qualified_shapes = SDK_ERF_GELU_PREFILL_SHAPES
                require_sdk_gateup(shape, qualified_shapes, sdk_prefill_supported)
        if not text_checkpoint:
            from tinygrad.llm.vision import SmolVLM

            from .vlm import VisionSession, load_tokenizer
            vlm = SmolVLM.from_hf(checkpoint_path, args.context)
            vision_session = VisionSession(vlm, load_tokenizer(checkpoint_path))
            model, kv = vlm.text, {"general.name": "SmolVLM (Idefics3)"}
            vision_session.prepare_prefill()
            checkpoint_path = checkpoint_path / "model.safetensors"
            if os.environ.get("ONPU_PROFILE") == "ROCKCHIP":
                from tinygrad.llm.kernels.rockchip_decode import prepare_scalar_decode
                scalar_jit = prepare_scalar_decode(model)
        else:
            model, kv = Transformer.from_gguf(args.model, args.context,
                **text_load_options(Transformer.from_gguf, cpu_npu=cpu_npu, precision=precision, realize=bool(args.realize)))
            if cpu_layout.get("scalar_decode_loop"):
                from tinygrad.llm.kernels.rockchip_decode import prepare_scalar_decode
                scalar_jit = prepare_scalar_decode(model)
        gpu_kernels = None
        if Device.DEFAULT.split(":")[0] == "CL":
            from tinygrad.llm.kernels.mali import configure as configure_mali
            checksum, target_options = mali_profile(checkpoint_path, args.context, os.environ.get("ONPU_PROFILE", "CL"),
                                                   npu_prefill, npu_decode, realize=bool(args.realize))
            gpu_kernels = configure_mali(model, **prepared_target_options(target_options, args.speculation,
                                                                        checkpoint_sha256=checksum, context=args.context))
            if shared_table := prepare_target_table(model, checkpoint_path, args.speculation, checkpoint_sha256=checksum):
                gpu_kernels["q8_shared_table"] = shared_table
        placement = None
        if npu_prefill != "off" or npu_decode != "off":
            from tinygrad.llm.kernels.rockchip import configure
            if cpu_npu and hasattr(os, "sched_getaffinity"):
                cores = os.sched_getaffinity(0).intersection({4, 5, 6, 7})
                if cores:
                    os.sched_setaffinity(0, cores)
            emit("state", state="preparing", message="Preparing NPU weights and measuring optional placement")
            long_cpu = cpu_npu and args.context > 512
            packed_cpu = cpu_npu and precision == "int8" and args.context >= 4096
            placement_rows = (gpu_kernels["prefill_chunk"] if gpu_kernels else
                              vision_session.prefill_chunk if vision_session else prefill_chunks(model.max_context)[-1])
            placement_rows = min(placement_rows, cpu_layout.get("prefill_chunk", placement_rows))
            placement = configure_with_preparation_cache(configure, model,
                                  cache_allocator=Device["CPU"].allocator if cpu_layout.get("trim_preparation_cache") else None,
                                  prefill=npu_prefill, decode=npu_decode, tile_columns=cpu_layout.get("tile_columns", 24576),
                                  prefill_rows=placement_rows,
                                  fuse_projections=cpu_npu, cpu_attention=cpu_npu,
                                  native_replay=cpu_npu, fused_ffn=cpu_npu, fused_qkv=cpu_npu,
                                  cpu_norm=cpu_npu, split_down=cpu_npu, precision=precision,
                                  cpu_pool=precision == "int8", cpu_fast_softmax=precision == "int8" or long_cpu,
                                  cache_cleaning=precision == "int8" or long_cpu, wake_helper=precision == "int8" or long_cpu,
                                  cpu_packed_attention=packed_cpu, cpu_int8_qk=packed_cpu,
                                  **({"input_scales": input_scales} if input_scales is not None else {}),
                                  **text_projection_options(configure, cpu_npu=cpu_npu, precision=precision,
                                      text_checkpoint=text_checkpoint, prefill=npu_prefill, decode=npu_decode,
                                      recurrent_scan=cpu_layout.get("cpu_recurrent_scan", False),
                                      fast_prefill=cpu_layout.get("qwen3_fast_prefill", False),
                                      swiglu=cpu_layout.get("dense_swiglu", False),
                                      wide_swiglu=cpu_layout.get("wide_swiglu", False),
                                      recurrent_fast=cpu_layout.get("gdn_fast", False),
                                      share_projection_weights=cpu_layout.get("share_projection_weights"),
                                      shortconv_weights=cpu_layout.get("cpu_shortconv_weights", False),
                                      rwkv_weights=cpu_layout.get("cpu_rwkv_weights", False),
                                      mla=cpu_layout.get("mla_swiglu", False),
                                      erf_gelu=cpu_layout.get("erf_gelu", False),
                                      gelu=cpu_layout.get("gelu_fast", False),
                                      exact_preparation=cpu_layout.get("cpu_exact_preparation", False),
                                      exact_rows_only=cpu_layout.get("exact_rows_only", False),
                                      sdk_gelu_prefill=cpu_layout.get("sdk_gelu_prefill", False),
                                 npu_experts=cpu_layout.get("npu_experts", False),
                                      gelu_decode=cpu_layout.get("tanh_gelu_decode", False)))
            if cpu_layout.get("npu_experts") and (
                    placement.get("npu_expert_blocks") != 11 or placement.get("cpu_expert_layers") != 0
                    or placement.get("npu_expert_packed_weight_bytes") != 2422210560):
                raise ValueError("The DeepSeekOCR NPU experts were not initialized")
            if cpu_layout.get("exact_rows_only"):
                from .exact_preparation import validate_exact_row_placement
                validate_exact_row_placement(placement, cpu_layout["prefill_profile"])
            elif cpu_layout.get("cpu_exact_preparation") and (
                    not placement.get("cpu_exact_rows") or not placement.get("cpu_sparse_lookup")
                    or placement.get("cpu_static_row_block") != 8
                    or placement.get("fused_gelu_ffn_blocks") != 20
                    or placement.get("fused_gelu_decode_blocks") != 20
                    or cpu_layout.get("cpu_q8_embedding")):
                raise ValueError("The selected exact CPU preparation recipe was not initialized")
            if cpu_layout.get("erf_gelu"):
                expected = len(model.blk)
                if (any(placement.get(key) != expected for key in (
                        "cpu_erf_gelu_blocks", "fused_erf_gelu_ffn_blocks", "fused_erf_gelu_decode_blocks",
                        "cpu_head_gate_blocks", "cpu_attention_blocks")) or not placement.get("cpu_prefill_pool")):
                    raise ValueError("This model's erf-GELU and head-gate execution was not initialized")
                placement["prefill_profile"] = cpu_layout["prefill_profile"]
            if cpu_layout.get("mla_swiglu"):
                from tinygrad.helpers import getenv
                from tinygrad.llm.kernels.rockchip_padding import ONPU_ZERO_PAD_VIEWS

                validate_mla_placement(model, placement)
                features = {name: bool(getenv(key, 0)) for name, key in (
                    ("borrow_outputs", "ONPU_REPLAY_BORROW_OUTPUTS"), ("borrow_batch", "ONPU_REPLAY_BORROW_BATCH"),
                    ("native_from", "ONPU_REPLAY_NATIVE_FROM"), ("large_native_from", "ONPU_REPLAY_NATIVE_FROM_LARGE"),
                    ("packed_upload", "ONPU_FFN_PACKED_UPLOAD"), ("projection_pool", "ONPU_CPU_MLA_PROJECTION_POOL"))}
                features.update(zero_pad_views=bool(ONPU_ZERO_PAD_VIEWS),
                                cpu_token_inputs=bool(getattr(sys.modules[Transformer.__module__], "ONPU_CPU_TOKEN_INPUTS", False)))
                if not all(features.values()) or getenv("ONPU_SWIGLU_PREFILL_ROWS", 1) != 4:
                    raise ValueError("This model's MLA execution features were not initialized")
                placement["prefill_features"] = features
                placement["prefill_profile"] = cpu_layout["prefill_profile"]
            if cpu_layout.get("cpu_rwkv_weights"):
                if (placement.get("cpu_rwkv_weight_tensors") != cpu_layout["rwkv_weight_tensors"]
                        or not placement.get("shared_host_pool")):
                    raise ValueError("This model's prepared RWKV7 execution was not initialized")
                placement["prefill_profile"] = cpu_layout["prefill_profile"]
            if input_scales is not None:
                if placement.get("scaled_layers") != len(input_scales):
                    raise ValueError("This model's input-channel scaling was not initialized")
                placement["input_channel_scaling"] = {
                    "asset": cpu_layout["input_scales_asset"], "sha256": cpu_layout["input_scales_asset_sha256"],
                    "layers": len(input_scales),
                }
            if cpu_layout.get("share_projection_weights") and not placement.get("share_projection_weights"):
                raise ValueError("This model's shared projection weights were not initialized")
            if cpu_layout.get("trim_preparation_cache"):
                from tinygrad.llm.kernels.rockchip import trim_cpu_preparation_cache
                placement["cpu_preparation_cache_policy"] = "disabled-during-configuration"
                placement["cpu_preparation_cache_trim_bytes"] = trim_cpu_preparation_cache()
            if cpu_layout.get("gdn_fast"):
                expected_wait = cpu_layout["environment"].get("ONPU_HOST_POOL_WFE", "0") == "1"
                if placement.get("host_event_wait", False) != expected_wait:
                    raise ValueError("This model's host event-wait policy is unavailable in the selected backend")
                expected_decode_prep = cpu_layout["environment"].get("ONPU_GDN_DECODE_PREP_POOL", "0") == "1"
                if placement.get("cpu_decode_preparation_pool_requested", False) != expected_decode_prep:
                    raise ValueError("This model's decode preparation policy is unavailable in the selected backend")
            if cpu_layout.get("sdk_split_prefill"):
                from tinygrad.runtime.support.rockchip_int8 import sdk_prefill_supported

                if not all(sdk_prefill_supported(128, width, 1536) for width in (12288, 5632)):
                    raise ValueError("This model's accelerated prefill requires the split SDK gate/up backend")
                placement["sdk_split_prefill"] = True
            if cpu_layout.get("dense_swiglu"):
                if (placement.get("fused_swiglu_ffn_blocks") != len(model.blk)
                        or npu_decode == "on" and placement.get("fused_swiglu_decode_blocks") != len(model.blk)):
                    raise ValueError("This model's fused SwiGLU execution is unavailable in the selected backend")
                if (placement.get("prepared_qkv_blocks") != cpu_layout.get("attention_blocks", len(model.blk))
                        or not placement.get("shared_host_pool")):
                    raise ValueError("This model's shared prefill and prepared QKV execution is unavailable")
                if (cpu_layout.get("cpu_shortconv_weights")
                        and placement.get("cpu_shortconv_weight_tensors") != cpu_layout["shortconv_blocks"]):
                    raise ValueError("This model's CPU short-convolution coefficients were not prepared")
                from tinygrad.helpers import getenv
                from tinygrad.llm.kernels import rockchip_gelu_ffn as ffn_backend
                from tinygrad.llm.kernels.rockchip_cpu import (
                    ONPU_CPU_DECODE_POOL,
                    ONPU_CPU_GQA_PREFILL,
                    ONPU_CPU_PREFILL_LAYOUT,
                    ONPU_EXP2_FAST_PATH,
                )
                from tinygrad.llm.kernels.rockchip_gelu_ffn import (
                    ONPU_SWIGLU_C4_PREFETCH,
                )
                from tinygrad.llm.kernels.rockchip_padding import ONPU_ZERO_PAD_VIEWS
                from tinygrad.llm.kernels.rockchip_shared_pool import (
                    ONPU_PREFILL_CPU_TUNING,
                    ONPU_SHARED_HOST_POOL,
                )
                placement["prefill_features"] = {
                    "cpu_prefill_layout": bool(ONPU_CPU_PREFILL_LAYOUT), "zero_pad_views": bool(ONPU_ZERO_PAD_VIEWS),
                    "shared_host_pool": bool(ONPU_SHARED_HOST_POOL), "cpu_tuning": bool(ONPU_PREFILL_CPU_TUNING),
                    "cpu_token_inputs": bool(getattr(sys.modules[Transformer.__module__], "ONPU_CPU_TOKEN_INPUTS", False)),
                    **{name: bool(getenv(key, 0)) for name, key in (
                        ("borrow_outputs", "ONPU_REPLAY_BORROW_OUTPUTS"), ("borrow_batch", "ONPU_REPLAY_BORROW_BATCH"),
                        ("native_from", "ONPU_REPLAY_NATIVE_FROM"))},
                }
                if not all(placement["prefill_features"].values()):
                    raise ValueError("This model's CPU prefill features were not initialized")
                extra_features = {"large_native_from": ("ONPU_REPLAY_NATIVE_FROM_LARGE", bool(getenv("ONPU_REPLAY_NATIVE_FROM_LARGE", 0))),
                                  "decode_pool": ("ONPU_CPU_DECODE_POOL", bool(ONPU_CPU_DECODE_POOL)),
                                  "exp2_fast_path": ("ONPU_EXP2_FAST_PATH", bool(ONPU_EXP2_FAST_PATH)),
                                  "gqa_prefill": ("ONPU_CPU_GQA_PREFILL", bool(ONPU_CPU_GQA_PREFILL)),
                                  "sdk_prefill": ("ONPU_INT8_SDK_PREFILL", bool(getenv("ONPU_INT8_SDK_PREFILL", 0))),
                                  "packed_upload": ("ONPU_FFN_PACKED_UPLOAD", bool(getenv("ONPU_FFN_PACKED_UPLOAD", 0))),
                                  "batched_pack": ("ONPU_SWIGLU_BATCHED_PACK", bool(getattr(ffn_backend, "ONPU_SWIGLU_BATCHED_PACK", False))),
                                  "ksplit_prefill": ("ONPU_SWIGLU_K_SPLIT", bool(getattr(ffn_backend, "ONPU_SWIGLU_K_SPLIT", False)))}
                for name, (key, actual) in extra_features.items():
                    if actual != (cpu_layout["environment"].get(key, "0") == "1"):
                        raise ValueError("This model's CPU execution features were not initialized")
                    placement["prefill_features"][name] = actual
                placement["prefill_features"]["c4_prefetch_channels"] = ONPU_SWIGLU_C4_PREFETCH.value
                if cpu_layout.get("driver_upload_aliases"):
                    placement["prefill_features"].update(upload_features)
                if placement["prefill_features"]["c4_prefetch_channels"] != int(cpu_layout["environment"].get("ONPU_SWIGLU_C4_PREFETCH", "0")):
                    raise ValueError("This model's C4 prefetch policy was not initialized")
                placement["prefill_profile"] = cpu_layout["prefill_profile"]
            if cpu_layout.get("gelu_fast"):
                if (placement.get("fused_gelu_ffn_blocks") != len(model.blk)
                        or placement.get("cpu_attention_blocks") != len(model.blk)
                        or not placement.get("shared_host_pool") or not placement.get("cpu_softcap")
                        or placement.get("cpu_static_projections") != 0
                        or placement.get("cpu_norms", 0) < 2 * len(model.blk)):
                    raise ValueError("This model's shared GELU execution is unavailable in the selected backend")
                placement["prefill_profile"] = cpu_layout["prefill_profile"]
            if cpu_layout.get("gdn_fast"):
                recurrent_blocks = placement.get("cpu_recurrent_blocks", 0)
                if (not recurrent_blocks or placement.get("fused_recurrent_projection_blocks") != recurrent_blocks
                        or placement.get("fused_swiglu_ffn_blocks") != len(model.blk)
                        or placement.get("fused_swiglu_decode_blocks") != len(model.blk) or not placement.get("shared_host_pool")):
                    raise ValueError("This model's recurrent acceleration is unavailable in the selected backend")
                from tinygrad.llm.kernels.rockchip_prepare_pool import (
                    ONPU_GDN_PREP_POOL,
                )
                from tinygrad.llm.kernels.rockchip_recurrent import ONPU_GDN_DECODE_SPIN

                placement["prefill_features"] = {"gdn_decode_spin": bool(ONPU_GDN_DECODE_SPIN),
                                                 "gdn_preparation_pool": bool(ONPU_GDN_PREP_POOL)}
                if not all(placement["prefill_features"].values()) or not placement.get("cpu_preparation_pool_requested"):
                    raise ValueError("This model's recurrent execution features were not initialized")
                placement["prefill_profile"] = cpu_layout["prefill_profile"]
            if cpu_layout.get("qwen3_fast_prefill"):
                from tinygrad.runtime.support.rockchip_int8 import sdk_prefill_supported

                if not sdk_prefill_supported(128, 6144, 1024) or placement.get("fused_swiglu_ffn_blocks") != len(model.blk):
                    raise ValueError("This model's accelerated prefill requires the SDK gate/up backend")
                if placement.get("npu_prefill_attention_blocks") != len(model.blk) or not placement.get("shared_host_pool"):
                    raise ValueError("This model's accelerated prefill is unavailable in the selected backend")
                from tinygrad.helpers import getenv
                from tinygrad.llm.kernels.rockchip_padding import ONPU_ZERO_PAD_VIEWS
                from tinygrad.llm.kernels.rockchip_shared_pool import (
                    ONPU_PREFILL_CPU_TUNING,
                    ONPU_SHARED_HOST_POOL,
                )
                placement["prefill_features"] = {
                    "shared_host_pool": bool(ONPU_SHARED_HOST_POOL), "zero_pad_views": bool(ONPU_ZERO_PAD_VIEWS),
                    "cpu_tuning": bool(ONPU_PREFILL_CPU_TUNING),
                    "cpu_token_inputs": bool(getattr(sys.modules[Transformer.__module__], "ONPU_CPU_TOKEN_INPUTS", False)),
                    **{name: bool(getenv(key, 0)) for name, key in (
                        ("borrow_outputs", "ONPU_REPLAY_BORROW_OUTPUTS"), ("borrow_batch", "ONPU_REPLAY_BORROW_BATCH"),
                        ("native_from", "ONPU_REPLAY_NATIVE_FROM"), ("static_layout", "ONPU_SWIGLU_PACK_STATIC_LAYOUT"),
                        ("sdk_gate_up", "ONPU_INT8_SDK_PREFILL"), ("packed_upload", "ONPU_FFN_PACKED_UPLOAD"))},
                }
                if not all(placement["prefill_features"].values()):
                    raise ValueError("This model's accelerated prefill options were not initialized")
                placement["prefill_profile"] = "qwen3-0.6b-context512"
            if cpu_layout.get("cpu_recurrent_scan"):
                validate_recurrent_placement(model, placement)
            if cpu_layout.get("cpu_q8_embedding"):
                from tinygrad.llm.kernels.rockchip_embedding import (
                    configure as configure_embedding,
                )
                placement["cpu_q8_embedding"] = configure_embedding(model, checkpoint_path)
                if not placement["cpu_q8_embedding"]:
                    raise ValueError("This model's packed CPU embedding is unavailable in the selected backend")
            if cpu_layout.get("cpu_q8_side_embedding"):
                from tinygrad.llm.kernels.rockchip_embedding import configure_segmented
                placement["cpu_q8_side_embedding"] = configure_segmented(model, checkpoint_path)
                if not placement["cpu_q8_side_embedding"]:
                    raise ValueError("This model's packed CPU side embedding is unavailable")
            if not placement["decode_layers"] and not placement["prefill_layers"]:
                if os.environ.get("ONPU_PROFILE") == "ROCKCHIP":
                    raise ValueError("This model has no supported NPU projections. Choose the GPU or CPU profile.")
                if placement["layers"]:
                    Device["ROCKCHIP"].finalize()
        tok = vision_session.tokenizer if vision_session else SimpleTokenizer.from_gguf_kv(kv)
        if vision_session:
            if os.environ.get("ONPU_PROFILE") == "ROCKCHIP":
                from tinygrad.llm.kernels.rockchip_vision_pipeline import StagedVision
                vision_placement = configure(vision_session.vlm.vision, prefill="on", decode="off")
                gpu_vision = vision_gpu_enabled(checkpoint_path, precision, os.environ.get("ONPU_VISION_GPU", "1") == "1")
                vision_session.encoder = StagedVision(vision_session.vlm, "ROCKCHIP", npu_connector=True, fused_mlp=True,
                                                      gpu_softmax=gpu_vision, prepared_mlp=gpu_vision)
                vision_placement.update(gpu_vision=gpu_vision, prepared_mlp=len(vision_session.encoder.prepared_mlps))
                vision_session.reset_vision = precision == "int8"
                placement["vision"] = vision_placement
                if scalar_jit is not None:
                    from tinygrad.llm.kernels.rockchip_decode import ScalarDecoder
                    from tinygrad.llm.kernels.rockchip_idle import idle_helper
                    from tinygrad.llm.kernels.rockchip_pool import attention_pool
                    vision_session.scalar_decoder = ScalarDecoder(model, scalar_jit,
                        pool=attention_pool() if placement.get("cpu_pool") else None,
                        helper=idle_helper() if placement.get("wake_helper") else None)
            elif Device.DEFAULT == "CPU":
                from tinygrad.llm.kernels.rockchip_vision import vision_attention
                for block in vision_session.vlm.vision.layers:
                    block.self_attn.attention = vision_attention
        template = FallbackTemplate(tok)
        if source := kv.get("tokenizer.chat_template"):
            source = prefix_cache_template(source, args.speculation,
                                           checkpoint_sha256=checksum if gpu_kernels is not None else None)
            from .templates import GenerationExtension
            env = ImmutableSandboxedEnvironment(extensions=[GenerationExtension])
            env.filters["tojson"] = lambda obj, **kwargs: json.dumps(obj, **kwargs)
            env.globals.update(raise_exception=lambda msg: (_ for _ in ()).throw(ValueError(msg)),
                               strftime_now=lambda fmt: time.strftime(fmt),
                               bos_token=tok.decode([tok.bos_id]) if tok.bos_id is not None else "", eos_token=tok.decode([tok.eos_id]))
            template = env.from_string(source)
        if cpu_layout.get("initial_bos"):
            from .templates import InitialBosTemplate
            if kv.get("tokenizer.ggml.add_bos_token") is not True or tok.bos_id is None:
                raise ValueError("This model requires its declared initial BOS token")
            template = InitialBosTemplate(template, tok.decode([tok.bos_id]))


        commands: queue.Queue = queue.Queue()
        cancellations: dict[str, threading.Event] = {}
        active_cancel = threading.Event()
        generation_options = {"limit": None, "batch": 4}
        if cpu_layout.get("scalar_decode_loop"):
            from tinygrad.llm.kernels.rockchip_pool import ONPU_DECODE_HOST_WFE
            expected_decode_wait = cpu_layout.get("environment", {}).get("ONPU_DECODE_HOST_WFE", "0") == "1"
            if bool(ONPU_DECODE_HOST_WFE) != expected_decode_wait:
                raise ValueError("This model's decode wait policy was not initialized")
            placement["decode_host_event_wait"] = bool(ONPU_DECODE_HOST_WFE)
            if cpu_layout.get("environment", {}).get("ONPU_ASYNC_IRQ_WAKE", "0") == "1":
                from tinygrad.llm.kernels.rockchip_idle import ONPU_ASYNC_IRQ_WAKE
                if not ONPU_ASYNC_IRQ_WAKE:
                    raise ValueError("This model's IRQ wake policy was not initialized")
                placement["async_irq_wake"] = True

        # Check between prefill chunks and decode operations, rather than waiting
        # for a complete prompt to produce its first token before honoring Stop.
        def checkpoint(jit):
            def run(*a, **kw):
                if active_cancel.is_set():
                    raise Cancelled()
                return jit(*a, **kw)
            return run
        if cpu_layout.get("uncached_prefill"):
            from tinygrad.llm.model import ONPU_STATIC_PREFILL
            if not ONPU_STATIC_PREFILL or not getattr(model.greedy_uncached_jit, "_rockchip_base_jit", None):
                raise ValueError("This model's uncached prefill backend was not initialized")
            placement["uncached_prefill"] = True
        for attr in ("prefill_jit", "rollout_jit", "greedy_prefill_jit", "greedy_uncached_jit", "greedy_rollout_jit", "embeddings_prefill_jit",
                     "greedy_embeddings_prefill_jit", "sampled_embeddings_prefill_jit"):
            if hasattr(model, attr):
                setattr(model, attr, checkpoint(getattr(model, attr)))

        adaptive_prefill = bool(placement and placement.get("native_replay") and placement["prefill_layers"])
        prefill_limit = cpu_layout.get("prefill_chunk", model.max_context)
        if adaptive_prefill:
            original_generate = model.generate
            def generate(tokens, chunk_size=None, **kwargs):
                if chunk_size is None:
                    remaining = len(tokens) - model.get_start_pos(tokens)
                    chunk_size = (mla_prefill_capacity(remaining, prefill_limit, cpu_layout["fixed_prefill_chunk"])
                                  if cpu_layout.get("fixed_prefill_chunk") else
                                  prefill_chunk(remaining, min(model.max_context, prefill_limit)))
                return original_generate(tokens, chunk_size=chunk_size, **kwargs)
            model.generate = generate
        elif gpu_kernels and gpu_kernels.get("linear_layers"):
            original_generate = model.generate
            def generate(tokens, chunk_size=None, **kwargs):
                return original_generate(tokens, chunk_size=chunk_size or gpu_kernels["prefill_chunk"], **kwargs)
            model.generate = generate

        text_scalar_decoder = None
        if text_checkpoint and scalar_jit is not None and cpu_layout.get("scalar_decode_loop"):
            from tinygrad.llm.kernels.rockchip_decode import (
                ScalarDecoder,
                install_text_generation,
            )
            from tinygrad.llm.kernels.rockchip_idle import idle_helper
            from tinygrad.llm.kernels.rockchip_pool import attention_pool

            text_scalar_decoder = ScalarDecoder(model, scalar_jit,
                pool=attention_pool() if placement.get("cpu_pool") else None,
                helper=idle_helper() if placement.get("wake_helper") else None)
            stop_tokens = tuple(sorted({token for token in (tok.eos_id, tok.eot_id, tok.eom_id) if token is not None}))

            def generation_check():
                if active_cancel.is_set():
                    raise Cancelled()

            install_text_generation(model, text_scalar_decoder, stop_tokens=stop_tokens,
                                    limit=lambda: generation_options["limit"], batch=lambda: generation_options["batch"],
                                    check=generation_check)

        emit("state", state="preparing", message="Compiling and warming the model")
        model.warmup()
        # Warm the separate sampling/greedy prompt and token graphs before ready.
        # Optional CPU/NPU placement also prepares each adaptive prompt size.
        chunks_to_warm = ([cpu_layout["fixed_prefill_chunk"]] if cpu_layout.get("fixed_prefill_chunk") else
                          prefill_chunks(model.max_context) if adaptive_prefill else
                          [gpu_kernels["prefill_chunk"]] if gpu_kernels and gpu_kernels.get("linear_layers") else [min(32, model.max_context)])
        chunks_to_warm = [chunk for chunk in chunks_to_warm if chunk <= prefill_limit]
        native = bool(placement and placement.get("native_replay") and (placement["decode_layers"] or placement["prefill_layers"]))
        stages = len(chunks_to_warm) * 2
        stage = 0
        for temperature in (0.0, 0.6):
            for chunk in chunks_to_warm:
                stage += 1
                emit("state", state="preparing", message=f"Preparing inference ({stage}/{stages})")
                prompt_length = min(chunk, model.max_context - 2)
                for _ in range(4 if native else 2):
                    model._cached_tokens = []
                    list(itertools.islice(model.generate([0] * prompt_length, chunk_size=chunk, temperature=temperature), 2))
                if temperature == 0 and cpu_layout.get("uncached_prefill") and prompt_length > 1:
                    # Static full chunks and dynamic partial chunks have separate
                    # captures; qualify both before accepting user requests.
                    for _ in range(4 if native else 2):
                        model._cached_tokens = []
                        list(itertools.islice(model.generate([0] * (prompt_length - 1), chunk_size=chunk, temperature=0.0), 2))
                if cpu_layout.get("trim_preparation_cache"):
                    placement["cpu_preparation_cache_trim_bytes"] += trim_cpu_preparation_cache()
        if cpu_layout.get("cached_prefix_warmup"):
            from .preparation import warm_cached_prefix
            placement["cached_prefix_preparation"] = warm_cached_prefix(
                model, min(prefill_limit, model.max_context - 2), native=native)
        model._cached_tokens = []
        if text_scalar_decoder is not None:
            length = min(prefill_limit, model.max_context - 10)
            warm = model.generate([0] * length, chunk_size=length, temperature=0.0)
            try:
                token = next(warm)
            finally:
                warm.close()
            # First qualify/capture a bounded fixed-count loop even if a dummy
            # prompt predicts EOS; then compile the real stop-token variant.
            generated = text_scalar_decoder(token, length, min(8, model.max_context - length - 1))
            text_scalar_decoder(generated[-1], length + len(generated), 1, stop_tokens=stop_tokens)
            model._cached_tokens = []
            if text_scalar_decoder.loop is None or not text_scalar_decoder.loop.tokens:
                raise ValueError("Native text generation is unavailable in the selected backend")
            placement["scalar_decode_loop"] = {"ready": True, "stream_batch": 4, "nonstream_batch": 32,
                                               "warm_tokens": text_scalar_decoder.loop.tokens}
            if cpu_layout.get("gelu_fast"):
                from tinygrad.uop.ops import Ops
                native_decode = text_scalar_decoder.captured.native
                cap_sources = [src.arg for call in native_decode.calls
                               if call.body.op is Ops.PROGRAM and call.body.src[0].arg.function_name == "rockchip_cpu_softcap"
                               for src in call.body.src if src.op is Ops.SOURCE]
                if not cap_sources or not all("shared_work_callback" in source for source in cap_sources):
                    raise ValueError("This model's shared soft-cap decoder was not initialized")
                placement["softcap_shared_pool"] = True
        if cpu_layout.get("environment", {}).get("ONPU_NORM_QUANT") == "1":
            from tinygrad.llm.kernels.rockchip_norm_quant import norm_quant_stats
            placement["norm_quantization"] = norm_quant_stats()
            if not placement["norm_quantization"]["ordinary"] or not placement["norm_quantization"]["sdk"]:
                raise ValueError("This model's fused normalization/quantization was not initialized")
        if cpu_layout.get("environment", {}).get("ONPU_SWIGLU_BATCHED_PACK") == "1":
            from tinygrad.llm.kernels.rockchip_gelu_ffn import batched_pack_stats
            placement["batched_pack"] = batched_pack_stats()
            if not placement["batched_pack"]["traces"]:
                raise ValueError("This model's batched activation packing was not initialized")
        if cpu_layout.get("mla_swiglu"):
            placement["mla_native_execution"] = mla_native_execution(model, decode_pool=True)
            placement["mla_host_wait_policy"] = mla_host_wait_policy(
                model, cpu_layout["environment"].get("ONPU_HOST_POOL_WFE", "0") == "1")
        if cpu_layout.get("environment", {}).get("ONPU_SWIGLU_K_SPLIT") == "1":
            from tinygrad.llm.kernels.rockchip_swiglu_ksplit import split_prefill_stats
            placement["ksplit_prefill"] = split_prefill_stats()
            if (placement["ksplit_prefill"]["prepared_blocks"] != len(model.blk)
                    or not placement["ksplit_prefill"]["traces"]):
                raise ValueError("This model's split prefill execution was not initialized")
            placement["ksplit_prefill"]["native_execution"] = split_prefill_execution(model, model.config.dim)
        if cpu_layout.get("cpu_q8_embedding"):
            placement["cpu_q8_embedding"] = model.token_embd.metadata()
            if not placement["cpu_q8_embedding"].get("fast_traces"):
                raise ValueError("This model's packed CPU embedding was not initialized")
        if cpu_layout.get("cpu_q8_side_embedding"):
            placement["cpu_q8_side_embedding"] = model.per_layer_token_embd.metadata()
            if not placement["cpu_q8_side_embedding"].get("fast_traces") or placement["cpu_q8_side_embedding"].get("fallback_traces"):
                raise ValueError("This model's packed CPU side embedding was not initialized")
        if cpu_layout.get("cpu_exact_preparation"):
            from .exact_preparation import exact_preparation_placement
            placement.update(exact_preparation_placement(
                model, text_scalar_decoder, native_prefill_captures(model), cpu_layout["prefill_profile"]))
        if cpu_layout.get("wide_swiglu"):
            from .wide_swiglu import verify_wide_swiglu
            placement["wide_swiglu_execution"] = verify_wide_swiglu(model, placement)
            placement["prefill_profile"] = cpu_layout["prefill_profile"]
        if cpu_layout.get("npu_experts"):
            from .experts import npu_expert_execution
            from .preparation import native_captures
            placement["prefill_profile"] = cpu_layout["prefill_profile"]
            placement["npu_expert_execution"] = npu_expert_execution(
                model, native_captures(model.greedy_prefill_jit) + native_captures(model.greedy_uncached_jit),
                native_captures(model.greedy_rollout_jit))
        if cpu_layout.get("hadamard_block"):
            placement["hadamard_quantization"] = hadamard_execution(model, text_scalar_decoder)
        if cpu_layout.get("gdn_fast"):
            programs = placement.get("cpu_preparation_programs", [])
            if len([p for p in programs if p.get("phase", "prefill") == "prefill"]) < cpu_layout.get("preparation_programs", 6):
                raise ValueError("Qualified recurrent preparation is unavailable in the selected backend")
            if len([p for p in programs if p.get("phase") == "decode"]) < cpu_layout.get("decode_preparation_programs", 0):
                raise ValueError("Qualified decode preparation is unavailable in the selected backend")
        if vision_session:
            def vision_checkpoint():
                if active_cancel.is_set():
                    raise Cancelled()
            vision_session.check = vision_checkpoint
            vision_session.cancelled = lambda: active_cancel.is_set()
            emit("state", state="preparing", message="Preparing image encoding")
            pixels = Tensor.zeros(1, 3, 512, 512, device=vision_session.vlm.vision.embeddings.patch_embedding.weight.device).realize()
            for _ in range(4 if os.environ.get("ONPU_PROFILE") == "ROCKCHIP" else 2):
                vision_session.encode(pixels)
            emit("state", state="preparing", message="Preparing image prompt and generation")
            if native:
                vision_session.prefill_buckets = tuple(size for size in (32, 64, 96, 128) if size <= vision_session.prefill_chunk)
            for capacity in vision_session.prefill_buckets or (vision_session.prefill_chunk,):
                length = min(capacity, model.max_context - 10)
                embeddings = Tensor.zeros(1, length, model.config.dim, device=model.token_embd.weight.device).contiguous().realize()
                for _ in range(4 if native else 2):
                    first_token = vision_session.prefill(embeddings, greedy=True)
                emit("state", state="preparing", message=f"Preparing image prompt ({capacity} positions, sampled)")
                for _ in range(4 if native else 2):
                    vision_session.prefill(embeddings, temperature=.6)
            if vision_session.scalar_decoder is not None:
                first = int(first_token.item())
                vision_session.scalar_decoder(first, length, min(8, model.max_context - length))
            vision_session.install()
        decoder = None
        if args.speculation == SPECULATIVE_MODE:
            emit("state", state="preparing", message="Loading experimental greedy DFlash2 draft")
            decoder = load_decoder(model, checkpoint_path, args.draft_path, gpu_kernels["prefill_chunk"])
        actual_device = nn.state.get_parameters(model)[0].device
        base_device = actual_device
        if placement and (placement["decode_layers"] or placement["prefill_layers"]):
            gpu_vision = bool(placement.get("vision", {}).get("gpu_vision"))
            actual_device = f"{base_device}+{'CL+' if gpu_vision else ''}ROCKCHIP"
        if cpu_layout.get("shortconv_static_prefill"):
            placement["shortconv_static_prefill"] = shortconv_static_execution(model)
        if cpu_layout.get("driver_upload_aliases"):
            placement["driver_upload_aliases"] = driver_upload_alias_execution(model, text_scalar_decoder)
        from .token_timing import TokenTiming
        token_timing = TokenTiming()
        timed_generate = model.generate

        def track_tokens(*a, **kw):
            yield from token_timing.observe(timed_generate(*a, **kw), tok.is_end)

        model.generate = track_tokens
        handler = object.__new__(Handler)
        handler.server = SimpleNamespace(model=model, tok=tok)
        emit("ready", device=actual_device, context=model.max_context, name=kv.get("general.name", args.model), supports_images=bool(vision_session),
             load_seconds=time.perf_counter() - start, weight_bytes=GlobalCounters.mem_used,
             base_device=base_device, placement=placement, gpu_kernels=gpu_kernels,
             speculation={"mode": args.speculation, "greedy_only": decoder is not None and not callable(getattr(decoder,"sample",None)),
                          "sampled": decoder is not None and callable(getattr(decoder,"sample",None)),
                          "reserved_bytes": draft_memory(args.context, speculative_options),
                          "setup": getattr(decoder, "serving_setup", None)},
             backend_path=str(Path(tinygrad.__file__).resolve().parents[1]))

        def input_loop():
            try:
                for line in sys.stdin:
                    command = json.loads(line)
                    if command["op"] == "cancel":
                        if flag := cancellations.get(command["id"]):
                            flag.set()
                    else:
                        if command["op"] == "generate":
                            cancellations[command["id"]] = threading.Event()
                        commands.put(command)
            finally:
                for flag in list(cancellations.values()):
                    flag.set()
                commands.put({"op": "shutdown"})

        threading.Thread(target=input_loop, daemon=True).start()
        while True:
            command = commands.get()
            if command["op"] == "shutdown":
                return
            if command["op"] != "generate":
                continue
            key, body = command["id"], command["body"]
            active_cancel = cancellations[key]
            generation_options.update(limit=body["max_tokens"], batch=4 if body.get("stream") else 32)
            chunks = None
            terminal = None
            started = first = last = None
            try:
                prep = time.perf_counter()
                rendered, ids = prepare_prompt(body, model, tok, template, vision_session)
                limit = body["max_tokens"]
                if not body.get("cache_prompt", True):
                    model._cached_tokens = []
                routing = route_speculation(decoder, body["temperature"], body.get("speculation", "auto"),
                                            prompt_tokens=len(ids), max_tokens=limit, max_context=model.max_context,
                                            cached_tokens=model.get_start_pos(ids))
                speculative = routing["selected"] == SPECULATIVE_MODE
                cached = routing["cached_tokens"]
                if speculative:
                    configure_request_retention(decoder, routing["requested"])
                    cache_query = getattr(decoder, "get_start_pos", None)
                    cached = cache_query(ids) if callable(cache_query) else 0
                    if type(cached) is not int or not 0 <= cached < len(ids) or cached > routing["cached_tokens"]:
                        raise RuntimeError("Invalid speculative prefix cache accounting")
                    routing = {**routing, "speculative_cached_tokens": cached}
                npu_before = Device["ROCKCHIP"].submit_count if placement else 0
                if active_cancel.is_set():
                    raise Cancelled()
                emit("started", id=key, prompt_tokens=len(ids), cached_tokens=cached, preparation_seconds=time.perf_counter() - prep,
                     generation_mode=routing["selected"], speculation_routing=routing)
                started = time.perf_counter()
                token_timing.reset(not speculative)
                if speculative:
                    chunks = speculative_chunks(handler, decoder, ids.copy(), body["model"], max_tokens=limit,
                                                reasoning=rendered.rstrip().endswith("<think>"),
                                                cancelled=active_cancel.is_set, cancel_error=Cancelled,temperature=body["temperature"],
                                                cached_tokens=cached)
                else:
                    chunks = handler.run_model(ids.copy(), body["model"], include_usage=True, max_tokens=limit,
                                               temperature=body["temperature"], reasoning=rendered.rstrip().endswith("<think>"))
                usage = None
                for chunk in chunks:
                    if active_cancel.is_set():
                        raise Cancelled()
                    if chunk.get("usage"):
                        usage = chunk["usage"]
                    for choice in chunk.get("choices", []):
                        if any(choice.get("delta", {}).get(field) for field in ("content", "reasoning_content", "tool_calls")):
                            first = first or time.perf_counter()
                            last = time.perf_counter()
                    emit("chunk", id=key, data=chunk)
                if active_cancel.is_set():
                    raise Cancelled()
                if speculative and getattr(getattr(decoder, "stats", None), "cached_tokens", cached) != cached:
                    raise RuntimeError("Speculative cached-token count changed during generation")
                ended = time.perf_counter()
                tokens = (usage or {}).get("completion_tokens", 0)
                # TTFT measures the first emitted text; token timings are not fabricated
                # from the role event, which is emitted before inference begins.
                elapsed = ended - started
                metrics = {"prompt_tokens": len(ids), "cached_tokens": cached, "completion_tokens": tokens,
                           "ttft_ms": (first - started) * 1000 if first else None, "total_seconds": elapsed,
                           "decode_tps": (token_timing.decode_tps(tokens) if not speculative else
                                          (tokens - 1) / (last - first) if tokens > 1 and first and last and last > first else None),
                           "first_token_ms": ((token_timing.first - started) * 1000
                                              if not speculative and token_timing.first is not None else None),
                           "decode_timing_basis": "generated_tokens" if not speculative else "visible_text",
                           "prefill_tps": (len(ids) - cached) / (first - started) if first and first > started else None,
                           "device": actual_device, "allocated_bytes": GlobalCounters.mem_used,
                           "generation_mode": routing["selected"], "speculation_routing": routing}
                if speculative:
                    metrics["speculation"] = decoder_metrics(decoder)
                if placement:
                    metrics["npu_submissions"] = Device["ROCKCHIP"].submit_count - npu_before
                if vision_session and vision_session.timings:
                    metrics.update(vision_session.timings)
                    metrics["prefill_tps"] = (len(ids) - cached) * 1000 / vision_session.timings["prefill_ms"]
                    metrics["image_to_answer_seconds"] = time.perf_counter() - prep
                terminal = {"event": "done", "metrics": metrics}
            except Cancelled:
                terminal = {"event": "cancelled"}
            except ValueError as exc:
                # Rejected input has not written KV state. Preserve the prefix
                # so a reply-budget error does not force another cold prefill.
                if started is not None:
                    model._cached_tokens = []
                terminal = {"event": "error", "message": str(exc), "status": 400}
            except Exception as exc:  # noqa: BLE001 - report any request failure through terminal IPC
                model._cached_tokens = []
                traceback.print_exc()
                terminal = {"event": "error", "message": str(exc), "status": 500}
            finally:
                try:
                    if chunks is not None:
                        chunks.close()
                except Exception as exc:  # noqa: BLE001 - any cleanup failure must reach the request owner
                    model._cached_tokens = []
                    traceback.print_exc()
                    terminal = {"event": "error", "message": str(exc), "status": 500}
                token_timing.enabled = False
                cancellations.pop(key, None)
                generation_options.update(limit=None, batch=4)
            # Runtime may admit another request after this event. Finish stream
            # rollback and release all target ownership before acknowledging it.
            if terminal is not None:
                emit(terminal.pop("event"), id=key, **terminal)
    except Exception as exc:  # noqa: BLE001 - report any worker startup or protocol failure through fatal IPC
        traceback.print_exc()
        emit("fatal", message=str(exc))
        raise SystemExit(1)


if __name__ == "__main__":
    main()
