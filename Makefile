# oNPU publish pack — the four verification tiers.
# `make check` is the one to put in front of a reviewer: it fails if a published ratio
# stops following from its bundled artifact or any required evidence is missing. No hardware.

.PHONY: help check test bench tier0 clean

help:
	@echo "make check   tier 0 — re-derive bundled claims; missing evidence fails (2 s, no hardware)"
	@echo "make test    tier 0+1 — also run tinygrad's CPU tests for the rockchip kernels (~1 min)"
	@echo "make bench   tier 2 — live paired cohort; REQUIRES pinned clocks (sudo) and the checkpoints"
	@echo "make tier0   alias for check"

check tier0:
	@python3 make_check.py --tier0

test:
	@python3 make_check.py

bench:
	@python3 make_check.py --tier2 --model $${MODEL:-chatglm3}

clean:
	@rm -rf checkpoints/models/*.part
