"""Readiness and admission contracts for the bounded MiniCPM3 MLA recipe."""
import re
from types import FunctionType


def validate_placement(model, placement: dict) -> None:
    config = model.config
    fields = ("num_blocks", "dim", "n_heads", "head_dim", "rope_dim", "kv_lora_rank", "v_head_dim", "hidden_dim")
    if (tuple(getattr(config, key, None) for key in fields) != (62, 2560, 40, 96, 32, 256, 64, 6400)
            or model.max_context != 512 or len(model.blk) != 62):
        raise ValueError("This model's MLA geometry differs from the qualified recipe")
    counts = {"layers": 435, "prefill_layers": 435, "decode_layers": 435,
              "cpu_mla_weights": 124, "cpu_mla_attention_blocks": 62, "cpu_mla_projection_blocks": 62,
              "fused_swiglu_ffn_blocks": 62, "fused_swiglu_decode_blocks": 62,
              "prepared_qkv_blocks": 0, "cpu_attention_blocks": 0, "npu_mla_projection_blocks": 0}
    if (any(placement.get(key) != value for key, value in counts.items()) or placement.get("cpu_mla_pack_once") is not True
            or placement.get("cpu_mla_decode_pool") is not True
            or not all(placement.get(key) for key in ("cpu_pool", "cpu_prefill_pool", "native_replay", "share_projection_weights"))
            or placement.get("shared_host_pool")):
        raise ValueError("This model's prepared MLA placement was not initialized")
    for block in model.blk:
        attention = getattr(block, "cpu_mla_attention", None)
        projections = getattr(block, "cpu_mla_projections", None)
        if (attention is None or not getattr(attention, "fused_softmax", False) or not getattr(attention, "causal_work", False)
                or attention._pool() is None or projections is None or projections._pool() is not attention._pool()
                or getattr(projections, "decode_pool", False) is not True):
            raise ValueError("This model's fused MLA softmax and projection workers were not initialized")


def host_wait_policy(model, expected: bool) -> dict:
    """Observe the shared C pool rather than its cached constructor metadata."""
    block_pools = [block.cpu_mla_attention._pool() for block in model.blk]
    pools = {id(pool): pool for pool in block_pools}
    if type(expected) is not bool or not block_pools or any(pool is None for pool in block_pools) or len(pools) != 1:
        raise ValueError("This model's shared MLA wait policy was not initialized")
    pool = next(iter(pools.values()))
    mode = pool.lib.pool_wait_mode()
    if not pool.started or mode != int(expected):
        raise ValueError("This model's shared MLA wait policy was not initialized")
    return {"event_wait": expected, "observed_mode": mode, "shared_pool_blocks": len(model.blk)}


def native_execution(model, *, decode_pool: bool = False) -> dict:
    from tinygrad.engine.jit import _TinyJit
    from tinygrad.uop.ops import Ops

    result = {}
    for attribute in ("greedy_prefill_jit", "greedy_rollout_jit", "prefill_jit", "rollout_jit"):
        captures, seen = [], set()

        def visit(value, *, captures=captures, seen=seen):
            if id(value) in seen:
                return
            seen.add(id(value))
            if isinstance(value, _TinyJit):
                if value.captured is not None:
                    captures.append(value.captured)
            elif isinstance(value, FunctionType) and value.__closure__:
                cells = dict(zip(value.__code__.co_freevars, value.__closure__))
                if "jit" in cells:
                    visit(cells["jit"].cell_contents)
                if "variants" in cells:
                    for jit in cells["variants"].cell_contents.values():
                        visit(jit)

        visit(getattr(model, attribute))
        expected = {"CPU:rockchip_int8_swiglu_pack": 62, "CPU:rockchip_cpu_mla_softmax": 62,
                    "CPU:rockchip_cpu_mla_projection": 124, "CPU:rockchip_cpu_mla_qk": 62, "CPU:rockchip_cpu_mla_pv": 62}
        matches = [capture for capture in captures if getattr(capture, "native", None) is not None
                   and getattr(capture, "reason", None) is None
                   and capture.native_runs > 0 and not capture.native.profiling and capture.native.gpu_calls == 0
                   and any(label.startswith("ROCKCHIP:") for label in capture.native.labels)
                   and all(capture.native.labels.count(label) == count for label, count in expected.items())]
        if len(matches) != 1:
            raise ValueError("This model's warmed MLA native execution was not initialized")
        result[attribute] = {"native_runs": matches[0].native_runs, **expected}
        if decode_pool:
            pool = model.blk[0].cpu_mla_attention._pool()
            address = pool.address if "rollout" in attribute else pool.prefill_address
            addresses = []
            for call in matches[0].native.calls:
                if call.body.op is Ops.PROGRAM and call.body.src[0].arg.function_name == "rockchip_cpu_mla_projection":
                    source = next(node.arg for node in call.body.src if node.op is Ops.SOURCE)
                    match = re.search(r"mla_project\(.*,(\d+)ULL\)", source)
                    addresses.append(int(match.group(1)) if match else 0)
            if not address or len(addresses) != 124 or any(actual != address for actual in addresses):
                raise ValueError("This model's warmed MLA projection dispatch was not initialized")
            result[attribute].update(projection_pool_calls=124, projection_pool_address=address)
    return result


def prefill_capacity(remaining: int, limit: int, fixed: int | None = None) -> int:
    """Retain a scalar token input while keeping MLA prefill at one capacity."""
    if fixed is None:
        raise ValueError("A fixed MLA prefill capacity is required")
    if fixed != 128 or limit != 128:
        raise ValueError("Unqualified fixed MLA prefill capacity")
    return 1 if remaining <= 1 else fixed
