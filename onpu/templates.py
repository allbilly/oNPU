"""Chat-template annotations that do not change rendered prompt text."""
from collections.abc import Callable
from typing import ClassVar

from jinja2 import nodes
from jinja2.ext import Extension
from jinja2.parser import Parser


class GenerationExtension(Extension):
    """Render HF assistant-mask blocks normally; serving needs text, not masks."""

    tags: ClassVar[set[str]] = {"generation"}

    def parse(self, parser: Parser) -> nodes.CallBlock:
        lineno = next(parser.stream).lineno
        body = parser.parse_statements(["name:endgeneration"], drop_needle=True)
        return nodes.CallBlock(self.call_method("_render"), [], [], body).set_lineno(lineno)

    def _render(self, caller: Callable[[], str]) -> str:
        return caller()


class InitialBosTemplate:
    """Honor an exact checkpoint's BOS requirement without duplicating its template prefix."""

    def __init__(self, template, bos: str):
        if not isinstance(bos, str) or not bos:
            raise ValueError("An initial BOS token must have a nonempty text representation")
        self.template, self.bos = template, bos

    def render(self, *args, **kwargs) -> str:
        text = self.template.render(*args, **kwargs)
        if not isinstance(text, str):
            raise TypeError("A chat template must render text")
        return text if text.startswith(self.bos) else self.bos + text
