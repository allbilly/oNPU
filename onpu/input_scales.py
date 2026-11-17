"""Load packaged channel scales only for a checkpoint-bound execution recipe."""
from __future__ import annotations

import hashlib
from pathlib import Path


def load_text_input_scales(layout: dict, checkpoint_sha256: str | None):
    name = layout.get("input_scales_asset")
    if name is None:
        return None
    if not isinstance(name, str) or name in ("", ".", "..") or Path(name).name != name or not checkpoint_sha256:
        raise ValueError("Invalid input-channel calibration recipe")
    path = Path(__file__).parent / "calibration" / name
    if hashlib.sha256(path.read_bytes()).hexdigest() != layout.get("input_scales_asset_sha256"):
        raise ValueError("Input-channel calibration asset changed")
    try:
        from tinygrad.llm.kernels.rockchip_calibration import load_input_scales
    except ImportError as exc:
        raise ValueError("This calibrated model requires a newer channel-scaling backend") from exc
    scales = load_input_scales(path, checkpoint_sha256)
    if len(scales) != layout.get("input_scales_layers"):
        raise ValueError("Input-channel calibration coverage changed")
    return scales
