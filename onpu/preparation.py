"""Bound startup scratch without changing the allocator policy used for requests."""
from __future__ import annotations


def configure_with_preparation_cache(configure, *args, cache_allocator=None, **kwargs):
    """Suppress retained CPU scratch only during exclusive model configuration.

    The caller owns this process's model startup. Live buffers keep their owners;
    only freed storage bypasses the allocation cache. Restore the previous policy
    even if configuration or cache cleanup fails. NPU/GPU allocators are untouched.
    """
    if cache_allocator is None:
        return configure(*args, **kwargs)
    previous = cache_allocator.lru
    try:
        cache_allocator.lru = False
        cache_allocator.free_cache()
        return configure(*args, **kwargs)
    finally:
        try:
            cache_allocator.free_cache()
        finally:
            cache_allocator.lru = previous

def native_captures(value):
    """Collect static captures through the worker's cancellation and phase wrappers."""
    from types import FunctionType

    from tinygrad.engine.jit import _TinyJit

    captures, seen = [], set()

    def visit(item):
        if id(item) in seen:
            return
        seen.add(id(item))
        if isinstance(item, _TinyJit):
            if item.captured is not None:
                captures.append(item.captured)
        elif isinstance(item, FunctionType) and item.__closure__:
            cells = dict(zip(item.__code__.co_freevars, item.__closure__))
            if "jit" in cells:
                visit(cells["jit"].cell_contents)
            if "variants" in cells:
                for jit in cells["variants"].cell_contents.values():
                    visit(jit)

    visit(value)
    return captures


def warm_cached_prefix(model, prompt_length: int, *, native: bool = False) -> dict:
    """Warm the real cached Tensor-input path before accepting requests."""
    if type(prompt_length) is not int or not 1 < prompt_length < model.max_context:
        raise ValueError("Cached-prefix warmup requires a bounded multi-token prompt")
    prefix = [0] * prompt_length
    calls = 4 if native else 2

    def first_token():
        iterator = model.generate(prefix.copy(), temperature=0.0)
        try:
            next(iterator)
        finally:
            iterator.close()

    try:
        model._cached_tokens = []
        first_token()
        positions = []
        for _ in range(calls):
            position = model.get_start_pos(prefix)
            if position != prompt_length - 1:
                raise ValueError("Cached-prefix warmup did not reuse the completed prefix")
            positions.append(position)
            first_token()
        proof = []
        if native:
            for capture in native_captures(model.greedy_rollout_jit):
                replay = getattr(capture, "native", None)
                if replay is not None and capture.native_runs > 0 and capture.reason is None:
                    proof.append({"native_runs": capture.native_runs, "variables": list(replay.variables),
                                  "roots": len(replay.roots)})
            if not proof:
                raise ValueError("Cached-prefix native replay was not initialized")
        return {"ready": True, "prompt_tokens": prompt_length, "cached_tokens": positions[-1],
                "warm_calls": calls, "native_captures": proof}
    finally:
        model._cached_tokens = []
