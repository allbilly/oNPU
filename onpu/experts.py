"""Verify actual DeepSeekOCR NPU expert execution before accepting requests."""

from __future__ import annotations

from tinygrad.llm.kernels.rockchip_npu_experts import NPUExperts

PACKED_BYTES_PER_BLOCK = 220_200_960


def _capture_counts(capture, phase: str) -> dict:
    native = getattr(capture, "native", None)
    if (
        native is None
        or getattr(capture, "reason", None) is not None
        or getattr(capture, "native_runs", 0) <= 0
        or getattr(native, "profiling", None) is not False
    ):
        raise ValueError(
            f"{phase} capture lacks successful unprofiled native execution"
        )
    labels = getattr(native, "labels", None)
    if not isinstance(labels, (list, tuple)) or any(
        not isinstance(label, str) for label in labels
    ):
        raise ValueError(f"{phase} native labels are unavailable")
    counts = {"bucketed_int8": 0, "routed_int8": 0, "route_map": 0, "cpu_expert": 0}
    for label in labels:
        device = label.split(":", 1)[0]
        kernel = label.rsplit(":", 1)[-1]
        if device == "ROCKCHIP":
            counts["bucketed_int8"] += kernel.startswith("rockchip_bucketed_int8")
            counts["routed_int8"] += kernel.startswith("rockchip_routed_int8")
        elif device == "CPU":
            counts["route_map"] += kernel == "rockchip_expert_route_map"
            counts["cpu_expert"] += kernel == "rockchip_cpu_expert"
    return {"native_runs": capture.native_runs, **counts}


def npu_expert_execution(model, prefills, decodes) -> dict:
    """Validate model geometry and native expert placement for full/cached prefill and decode."""
    config = getattr(model, "config", None)
    geometry = (
        getattr(model, "max_context", None) == 512
        and config is not None
        and getattr(config, "dim", None) == 1280
        and getattr(config, "vocab_size", None) == 129280
        and getattr(config, "num_blocks", None) == 12
        and getattr(config, "num_experts", None) == 64
        and getattr(config, "num_experts_per_tok", None) == 6
        and getattr(config, "hidden_dim", None) == 896
        and getattr(config, "leading_dense_blocks", None) == 1
    )
    blocks = getattr(model, "blk", None)
    if not geometry or not isinstance(blocks, (list, tuple)) or len(blocks) != 12:
        raise ValueError("Unsupported DeepSeekOCR model geometry")
    if getattr(blocks[0], "npu_experts", None) is not None:
        raise ValueError("The leading dense block must not have NPUExperts")
    packed = 0
    for index, block in enumerate(blocks[1:], 1):
        helper = getattr(block, "npu_experts", None)
        if (
            type(helper) is not NPUExperts
            or helper.experts != 64
            or helper.hidden != 896
            or helper.depth != 1280
            or helper.topk != 6
            or helper.use_npu_down is not True
            or helper.activation_residual is not False
            or helper.weight_residual is not False
            or helper.packed_bytes != PACKED_BYTES_PER_BLOCK
        ):
            raise ValueError(f"Unsupported NPU expert configuration at block {index}")
        packed += helper.packed_bytes

    prefill_proof = []
    full_prefill = False
    for capture in prefills:
        counts = _capture_counts(capture, "prefill")
        if (
            counts["bucketed_int8"] + counts["routed_int8"] != 22
            or counts["cpu_expert"] != 0
        ):
            raise ValueError("Prefill must execute 22 NPU and zero CPU expert kernels")
        if counts["route_map"] != counts["bucketed_int8"]:
            raise ValueError(
                "Prefill route-map count does not match bucketed expert execution"
            )
        if (
            counts["bucketed_int8"] == 22
            and counts["routed_int8"] == 0
            and counts["route_map"] == 22
        ):
            full_prefill = True
        elif not (
            counts["bucketed_int8"] == 0
            and counts["routed_int8"] == 22
            and counts["route_map"] == 0
        ):
            raise ValueError(
                "Prefill is neither full bucketed nor cached routed execution"
            )
        prefill_proof.append(counts)
    if not prefill_proof or not full_prefill:
        raise ValueError("At least one full bucketed prefill capture is required")

    decode_proof = []
    for capture in decodes:
        counts = _capture_counts(capture, "decode")
        if (
            counts["routed_int8"] != 22
            or counts["bucketed_int8"] != 0
            or counts["route_map"] != 0
            or counts["cpu_expert"] != 0
        ):
            raise ValueError(
                "Decode must execute 22 routed NPU and zero CPU expert kernels"
            )
        decode_proof.append(counts)
    if not decode_proof:
        raise ValueError("At least one decode capture is required")
    return {
        "blocks": 11,
        "packed_bytes": packed,
        "prefills": prefill_proof,
        "decodes": decode_proof,
    }
