# Extending the SDK A16/C4 prefill tiling to MiniCPM3 deep-K shapes — REJECTED

The "SDK M128/A16-C4 tiling port" was previously assumed to be the multi-week
item blocking the last prefill phase. This round tested whether the *existing*
SDK prefill machinery could simply be extended to MiniCPM3's deep-K geometries
(m=128, k=2560/4096/2304), since the SDK tiling streams A in 16-channel blocks
(so a deep-K 128-row tile should not need the whole-K A buffer that limits the
raw path to 64 rows).

What was done (all reverted):
1. Added the MiniCPM3 prefill geometries to `SDK_PREFILL_SHAPES`,
   `int8_sdk_body`'s qualification, the FFN pack's SDK_SILU set, and relaxed the
   128-row limits in `raw_projection`/the FFN pack/`raw_int8_matmul`/`int8_body`
   so the SDK path would actually be dispatched with 128-row deep-K tiles.
2. Ran the prefill probe with `ONPU_INT8_SDK_PREFILL=1`.

Result: the dispatch reached the SDK path, but the NPU job **timed out**
(`TimeoutError: Connection timed out` on `DRM_IOCTL_RKNPU_SUBMIT`, "Rockchip
geometry M=128, N=768, K=2560, cores=3, int8=True"). The SDK register recipe is
genuinely geometry-specific - the per-core register patches that make A16/C4
work are only valid for the qualified (m,n,k) set, so k=2560 with m=128 does not
execute. The NPU recovered (verified immediately after with LFM: 70.6 ms prefill,
68.3 tok/s decode).

Conclusion: extending the SDK tiling is NOT a quick win; the last prefill phase
still needs a real model-specific tiling port (deriving/validating the register
plan per geometry and per-core width). The full test harness for that is the
LFM-style "digital twin" capture work, not a shape-table change.
