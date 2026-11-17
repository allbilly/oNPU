"""Time generated tokens independently of tokenizer text buffering."""
from __future__ import annotations

import time
from collections.abc import Callable, Iterator


class TokenTiming:
    def __init__(self, clock: Callable[[], float] = time.perf_counter):
        self.clock = clock
        self.reset(False)

    def reset(self, enabled: bool):
        self.enabled = enabled
        self.count = 0
        self.first: float | None = None
        self.last: float | None = None

    def observe(self, iterator: Iterator[int], is_end: Callable[[int], bool]) -> Iterator[int]:
        try:
            for token in iterator:
                if self.enabled and not is_end(token):
                    stamp = self.clock()
                    if self.first is None:
                        self.first = stamp
                    self.last = stamp
                    self.count += 1
                yield token
        finally:
            close = getattr(iterator, "close", None)
            if close is not None:
                close()

    def decode_tps(self, completion_tokens: int) -> float | None:
        if (self.count != completion_tokens or self.count < 2 or self.first is None
                or self.last is None or self.last <= self.first):
            return None
        return (self.count - 1) / (self.last - self.first)
