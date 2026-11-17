"""Fail closed unless the qualified wide raw prefill path actually ran."""
from __future__ import annotations


def verify_wide_swiglu(model, placement: dict) -> dict:
    from tinygrad.llm.kernels.rockchip_gelu_ffn import (
        RockchipInt8SwiGLUFeedForward,
        wide_swiglu_supported,
    )

    from .preparation import native_captures

    config = model.config
    if (len(model.blk) != 28 or (config.dim, config.hidden_dim, config.max_context) != (4096, 13696, 512)
            or placement.get("fused_swiglu_ffn_blocks") != 28 or placement.get("fused_swiglu_decode_blocks") != 0):
        raise ValueError("The qualified wide SwiGLU model geometry was not initialized")
    for block in model.blk:
        kernel = getattr(block, "fused_swiglu_ffn", None)
        if (type(kernel) is not RockchipInt8SwiGLUFeedForward or kernel.decode_enabled
                or kernel.activation != "silu" or kernel.combined_scales is None
                or not wide_swiglu_supported(kernel.projections.joint, kernel.down)):
            raise ValueError("A wide SwiGLU block is missing or uses an unqualified path")

    def captures(jit):
        return [c for c in native_captures(jit) if getattr(c, "native", None) is not None
                and c.native_runs > 0 and c.reason is None]

    def packs(c):
        return sum(label.rsplit(":", 1)[-1] == "rockchip_int8_swiglu_pack" for label in c.native.labels)

    prefill, decode = captures(model.greedy_prefill_jit), captures(model.greedy_rollout_jit)
    if not any(packs(c) == 28 for c in prefill) or not decode or any(packs(c) for c in decode):
        raise ValueError("Wide SwiGLU native prefill or unchanged decode was not exercised")
    if any(sum(label.rsplit(":", 1)[-1] == "rockchip_cpu_rmsnorm" for label in c.native.labels) != 57 for c in decode):
        raise ValueError("Phase-consistent decode normalization was not exercised")
    return {"blocks": 28, "prefill_pack_calls": 28, "decode_pack_calls": 0, "decode_norm_calls": 57,
            "prefill_native_runs": sum(c.native_runs for c in prefill),
            "decode_native_runs": sum(c.native_runs for c in decode)}
