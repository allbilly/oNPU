"""Readiness proofs for the measured exact CPU/NPU preparation recipes."""
from __future__ import annotations

import math
from collections.abc import Iterable


def exact_preparation_execution(model, decoder, captures: Iterable) -> dict:
    from tinygrad import nn
    from tinygrad.uop.ops import Ops

    if len(model.blk) != 30 or sum(not math.isfinite(b.sparsity) for b in model.blk) != 20:
        raise ValueError("This recipe requires 20 nonsparse and 10 sparse Gemma3n blocks")
    original_embedding = isinstance(model.token_embd, nn.Embedding)
    if not original_embedding:
        raise ValueError("This recipe requires the original embedding")

    def proof(capture):
        native = getattr(capture, "native", None)
        if native is None or getattr(capture, "reason", None) is not None or capture.native_runs < 1:
            return None
        sources = [u.arg for call in native.calls if call.device == "CPU" and call.body.op is Ops.PROGRAM
                   for u in call.body.src if u.op is Ops.SOURCE]
        aliases = 0
        for index, call in enumerate(native.calls):
            if (call.device != "CPU" or call.body.op is not Ops.PROGRAM
                    or call.body.src[0].arg.function_name != "rockchip_int8_gelu_pack"):
                continue
            output = call.src[1].buffer
            key = (output.base, output.offset, output.nbytes)
            aliases += (index, key) in native.aliases
        return {"native_runs": capture.native_runs, "fallback_reason": capture.reason,
                "row_calls": sum("ONPU_EXACT_ROW_PARTITION" in source for source in sources),
                "lookup_calls": sum("ONPU_EXACT_SPARSE_LOOKUP" in source for source in sources),
                "tanh_pack_calls": sum("void rockchip_int8_gelu_pack(" in source for source in sources),
                "tanh_output_aliases": aliases,
                "standalone_gelu_calls": sum("void rockchip_cpu_gelu_gate(" in source for source in sources),
                "static8_calls": sum("for(;row+8<=rows;row+=8)" in source for source in sources)}

    def common(item):
        return (item is not None and item["tanh_pack_calls"] == item["tanh_output_aliases"] == 20
                and item["standalone_gelu_calls"] == 10 and item["static8_calls"] == 6)

    prefills = [item for capture in captures if common(item := proof(capture))
                and item["row_calls"] == 338 and item["lookup_calls"] == 0]
    decode = proof(decoder.captured) if decoder is not None else None
    if not prefills or not common(decode) or decode["row_calls"] != 0 or decode["lookup_calls"] != 1:
        raise ValueError("This recipe requires native exact-row, lookup, tanh and alias execution")
    return {"original_embedding": True, "dense_blocks": 20, "sparse_blocks": 10,
            "prefill_captures": prefills, "decode": decode}


_GEMMA4_SHARED_PROFILE = "gemma4-e2b-shared-prefill-context512"
_GEMMA4_SIDE_PROFILE = "gemma4-e2b-side-querynorm-context512"
_GEMMA4_TILE_PROFILE = "gemma4-e2b-tile-pack-context512"
_GEMMA4_WIDE_PROFILES = (_GEMMA4_TILE_PROFILE, _GEMMA4_SIDE_PROFILE, _GEMMA4_SHARED_PROFILE)
_GEMMA4_PACKED_PROFILES = ("gemma4-e2b-packed-sdk-gelu-context512", *_GEMMA4_WIDE_PROFILES)
_GEMMA4_SDK_PROFILES = ("gemma4-e2b-sdk-gelu-context512", *_GEMMA4_PACKED_PROFILES)
_GEMMA4_PROFILES = ("gemma4-e2b-context512", *_GEMMA4_SDK_PROFILES)


def validate_exact_row_placement(placement: dict, profile: str) -> None:
    """Check the row-only recipe without weakening the sparse Gemma3n contract."""
    sdk_gelu = profile in _GEMMA4_SDK_PROFILES
    if (profile not in _GEMMA4_PROFILES
            or not placement.get("cpu_exact_rows") or placement.get("cpu_sparse_lookup") or not placement.get("cpu_pool")
            or not placement.get("cpu_prefill_pool") or placement.get("cpu_gelu_blocks") != 35
            or not placement.get("cpu_softcap") or placement.get("cpu_attention_blocks") != 35
            or placement.get("fused_gelu_ffn_blocks") != (35 if sdk_gelu else 0)
            or placement.get("fused_gelu_sdk_prefill_blocks", 0) != (35 if sdk_gelu else 0)
            or placement.get("fused_gelu_decode_blocks")
            or placement.get("cpu_static_projections")
            or profile == _GEMMA4_SHARED_PROFILE and not (placement.get("shared_host_pool") and placement.get("host_event_wait"))):
        raise ValueError("The exact Gemma4 row preparation recipe was not initialized")


def gemma4_row_execution(model, decoder, captures: Iterable, *, sdk_gelu_prefill: bool = False,
                         packed_embeddings: bool = False, wide_tile_pack: bool = False, side_querynorm: bool = False) -> dict:
    from tinygrad import nn
    from tinygrad.uop.ops import Ops

    if (len(model.blk) != 35 or model.config.dim != 1536 or model.config.vocab_size != 262144
            or model.max_context != 512 or model.side_dim != 256
            or (not packed_embeddings and not isinstance(model.token_embd, nn.Embedding))):
        raise ValueError("This recipe requires the checked Gemma4 geometry and original embedding")

    if wide_tile_pack and not (sdk_gelu_prefill and packed_embeddings):
        raise ValueError("The tile-pack recipe requires SDK fusion and packed embeddings")

    if side_querynorm and not wide_tile_pack:
        raise ValueError("The side/query-norm recipe requires the wide tile-pack profile")

    embedding_proof = {}
    if packed_embeddings:
        from tinygrad.llm.kernels.rockchip_embedding import (
            RockchipQ8Embedding,
            RockchipSegmentedQ8Embedding,
        )
        if type(model.token_embd) is not RockchipQ8Embedding or type(model.per_layer_token_embd) is not RockchipSegmentedQ8Embedding:
            raise ValueError("This recipe requires both packed Gemma4 embedding implementations")
        for name, helper, width, size in (("main", model.token_embd, 1536, 427819008),
                                          ("side", model.per_layer_token_embd, 8960, 2495610880)):
            meta = helper.metadata()
            if (not meta.get("enabled") or meta.get("vocabulary") != 262144 or meta.get("width") != width
                    or meta.get("raw_bytes") != size or not meta.get("fast_traces") or meta.get("fallback_traces")):
                raise ValueError("This recipe requires exact packed embedding fast paths without fallback")
            embedding_proof[name] = meta

    def proof(capture):
        native = getattr(capture, "native", None)
        if (native is None or getattr(capture, "reason", None) is not None or capture.native_runs < 1
                or native.profiling or not native.borrow_outputs):
            return None
        sources = [u.arg for call in native.calls if call.device == "CPU" and call.body.op is Ops.PROGRAM
                   for u in call.body.src if u.op is Ops.SOURCE]
        aliases = 0
        for index, call in enumerate(native.calls):
            if (call.device != "CPU" or call.body.op is not Ops.PROGRAM
                    or call.body.src[0].arg.function_name != "rockchip_int8_gelu_pack"):
                continue
            output = call.src[1].buffer
            aliases += (index, (output.base, output.offset, output.nbytes)) in native.aliases
        packs = [source for source in sources if "void rockchip_int8_gelu_pack(" in source]
        return {"native_runs": capture.native_runs, "fallback_reason": capture.reason,
                "lookup_calls": sum("void cpu_packed_q8_embedding(" in source for source in sources),
                "gelu_gate_calls": sum("void rockchip_cpu_gelu_gate(" in source for source in sources),
                "tanh_pack_calls": len(packs), "tanh_output_aliases": aliases,
                "four_row_pack_calls": sum("batch_values" in source for source in packs),
                "batched_tanh_calls": sum("void rockchip_exp2_batch4(" in source for source in packs),
                "prefetch_pack_calls": sum("__builtin_prefetch(raw[" in source for source in packs),
                "attention8_calls": sum("row+8<=active_rows" in source and "void rockchip_cpu_attention(" in source
                                        for source in sources),
                "row_calls": sum("ONPU_EXACT_ROW_PARTITION" in source for source in sources),
                "sdk_calls": sum(label == "ROCKCHIP:rockchip_int8_128_12288_1536_sdk" for label in native.labels),
                "output_borrows": len(native.output_copies), "invalidate_sites": native.invalidate_sites,
                "variables": list(native.variables), "roots": len(native.roots)}

    prefills = [item for capture in captures if (item := proof(capture)) is not None
                and item["row_calls"] == (245 if side_querynorm else 210) and item["sdk_calls"] == 55
                and (not side_querynorm or item["gelu_gate_calls"] == 35) and item["variables"] == []
                and item["lookup_calls"] == (2 if packed_embeddings else 0)
                and all(item[key] == (35 if wide_tile_pack else 0)
                        for key in ("batched_tanh_calls", "prefetch_pack_calls", "attention8_calls"))
                and item["output_borrows"] > 0 and item["invalidate_sites"] > 0
                and item["tanh_pack_calls"] == item["tanh_output_aliases"] == item["four_row_pack_calls"]
                == (35 if sdk_gelu_prefill else 0)]
    decode = proof(decoder.captured) if decoder is not None else None
    if (not prefills or decode is None or decode["row_calls"] or decode["sdk_calls"] or decode["roots"]
            or decode["variables"] != ["start_pos", "tokens"]
            or not decode["output_borrows"] or not decode["invalidate_sites"]
            or decode["tanh_pack_calls"] or decode["tanh_output_aliases"]
            or decode["lookup_calls"] != (2 if packed_embeddings else 0)
            or side_querynorm and decode["gelu_gate_calls"] != 35
            or any(decode[key] for key in ("batched_tanh_calls", "prefetch_pack_calls", "attention8_calls"))):
        raise ValueError("This recipe requires native Gemma4 row, SDK and scalar execution")
    return {"original_embedding": not packed_embeddings, "packed_embeddings": embedding_proof,
            "blocks": 35, "prefill_captures": prefills, "decode": decode}


def exact_preparation_placement(model, decoder, captures: Iterable, profile: str) -> dict:
    """Publish the profile label together with its actual native execution proof."""
    if profile == _GEMMA4_SHARED_PROFILE:
        from tinygrad.llm.kernels.rockchip_shared_pool import model_shared_host_pool
        state = model_shared_host_pool(model)
        if state is None or not state.pool.started or not state.pool.event_wait or state.scope_calls < 1 or not state.changes:
            raise ValueError("Gemma4 shared prefill requires executed shared CPU helpers and event waiting")
    if profile in _GEMMA4_PROFILES:
        return {"prefill_profile": profile,
                "exact_preparation_execution": gemma4_row_execution(
                    model, decoder, captures, sdk_gelu_prefill=profile != "gemma4-e2b-context512",
                    packed_embeddings=profile in _GEMMA4_PACKED_PROFILES, wide_tile_pack=profile in _GEMMA4_WIDE_PROFILES,
                    side_querynorm=profile in (_GEMMA4_SIDE_PROFILE, _GEMMA4_SHARED_PROFILE))}
    if profile != "gemma3n-e2b-context512":
        raise ValueError("Unknown exact CPU preparation profile")
    return {"prefill_profile": profile,
            "exact_preparation_execution": exact_preparation_execution(model, decoder, captures)}
