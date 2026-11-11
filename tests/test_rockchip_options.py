"""CPU/INT8 serving uses the qualified layouts without assuming a backend version."""
from onpu.rockchip_options import (
    checked_text_profile,
    require_text_backend,
    supported_options,
    text_execution_profile,
    text_load_options,
    text_projection_options,
)


def current_loader(path, context, *, realize=True, mapped_cpu=False):
    return path, context, realize, mapped_cpu


def test_erf_gelu_recipe_rejects_missing_head_gate_and_passes_phase_options():
    import pytest

    def missing_gate(model, *, share_projection_weights=False, cpu_erf_gelu=False,
                     fused_erf_gelu_ffn=False, fused_erf_gelu_decode=False):
        return locals()

    with pytest.raises(ValueError, match="head-gate"):
        require_text_backend(current_loader, missing_gate, erf_gelu=True)

    def backend(model, **options):
        return options

    require_text_backend(current_loader, backend, erf_gelu=True)
    for prefill, decode in (("on", "on"), ("off", "on"), ("on", "off")):
        options = text_projection_options(backend, cpu_npu=True, precision="int8", text_checkpoint=True,
                                          prefill=prefill, decode=decode, erf_gelu=True)
        assert options["cpu_erf_gelu"] and options["cpu_head_gate"]
        assert options["fused_erf_gelu_ffn"] == (prefill != "off")
        assert options["fused_erf_gelu_decode"] == (decode == "on")
        assert options["cpu_prefill_pool"] == (prefill != "off")
        assert not any(options[k] for k in ("cpu_gelu", "cpu_softcap", "fused_gelu_ffn", "cpu_static_gemm"))
    assert text_projection_options(backend, cpu_npu=False, precision="int8", text_checkpoint=True,
                                   prefill="on", decode="on", erf_gelu=True) == {}


def test_sdk_gateup_checks_both_split_commands_and_retains_shape_qualification():
    import pytest

    from onpu.rockchip_options import require_sdk_gateup

    shape = (128, 13312, 2048)
    tiles = {(128, 12288, 2048), (128, 1024, 2048)}
    seen = []

    def supported(*dimensions):
        seen.append(dimensions)
        return dimensions in tiles

    require_sdk_gateup(shape, frozenset({shape}), supported)
    assert seen == [(128, 12288, 2048), (128, 1024, 2048)]
    with pytest.raises(ValueError, match="A16/C4"):
        require_sdk_gateup(shape, frozenset({shape}), lambda *dims: dims == (128, 12288, 2048))
    with pytest.raises(ValueError, match="A16/C4"):
        require_sdk_gateup(shape, frozenset(), lambda *dims: True)
    ordinary = (128, 9216, 1024)
    require_sdk_gateup(ordinary, frozenset({ordinary}), lambda *dims: dims == ordinary)


def old_loader(path, context, *, realize=True):
    return path, context, realize


def test_gemma2_profile_uses_safe_head_width_and_shared_gelu_recipe():
    from onpu.rockchip_options import GEMMA2_CHECKPOINT

    for prefill in ("auto", "on"):
        recipe = text_execution_profile(GEMMA2_CHECKPOINT, 512, "ROCKCHIP", prefill)
        assert recipe["prefill_profile"] == "gemma2-2b-context512"
        assert recipe["tile_columns"] == 24384 and recipe["prefill_chunk"] == 128
        assert recipe["gelu_fast"] and recipe["share_projection_weights"] and recipe["trim_preparation_cache"]
        assert recipe["scalar_decode_loop"] and recipe["cpu_q8_embedding"] and recipe["uncached_prefill"]
        for key in ("ONPU_SHARED_HOST_POOL", "ONPU_CPU_TOKEN_INPUTS", "ONPU_STATIC_PREFILL",
                    "ONPU_EXP2_FAST_PATH", "ONPU_FFN_PACKED_UPLOAD", "ONPU_REPLAY_NATIVE_FROM_LARGE"):
            assert recipe["environment"][key] == "1"
        assert recipe["environment"]["ONPU_NPU_DOMAINS"] == "3"
        assert recipe["environment"]["ONPU_INT8_SDK_PREFILL"] == "0"
        assert recipe["environment"]["ONPU_HOST_POOL_WFE"] == "0"
        assert recipe["environment"]["ONPU_DECODE_HOST_WFE"] == "1"
    for args in ((GEMMA2_CHECKPOINT, 513, "ROCKCHIP", "auto"), (GEMMA2_CHECKPOINT, 512, "CL", "auto")):
        assert text_execution_profile(*args) == {}


def test_gelu_recipe_requires_capabilities_and_keeps_fp32_host_helpers():
    import pytest

    with pytest.raises(ValueError, match="GELU"):
        require_text_backend(current_loader, current_configure, gelu=True)

    def configure(model, **options):
        return options

    require_text_backend(current_loader, configure, gelu=True)
    options = text_projection_options(configure, cpu_npu=True, precision="int8", text_checkpoint=True,
                                      prefill="on", decode="on", gelu=True)
    assert options["cpu_static_gemm"] is False and options["cpu_gelu"] is True and options["cpu_softcap"] is True
    assert options["fused_gelu_ffn"] and options["fused_qkv_without_norm"] and options["cpu_prefill_pool"]


def test_lfm_text_profile_retains_shortconv_state_and_prepares_its_constants():
    from onpu.rockchip_options import LFM25_450M_CHECKPOINT, TEXT_INT8_CONTEXTS

    assert TEXT_INT8_CONTEXTS[LFM25_450M_CHECKPOINT] == 512
    for prefill in ("auto", "on"):
        recipe = text_execution_profile(LFM25_450M_CHECKPOINT, 512, "ROCKCHIP", prefill)
        assert recipe["prefill_profile"] == "lfm2.5-vl-450m-text-context512"
        assert recipe["share_projection_weights"] and recipe["scalar_decode_loop"] and recipe["cpu_q8_embedding"]
        assert recipe["cpu_shortconv_weights"] and recipe["shortconv_blocks"] == 10 and recipe["attention_blocks"] == 6
        assert recipe["dense_swiglu"] and recipe["prefill_chunk"] == 128
        for key in ("ONPU_SHARED_HOST_POOL", "ONPU_CPU_DECODE_POOL", "ONPU_EXP2_FAST_PATH", "ONPU_EXP2_SCALE_BITS",
                    "ONPU_FFN_PACKED_UPLOAD", "ONPU_ASYNC_IRQ_WAKE", "ONPU_SWIGLU_PACK_STATIC_LAYOUT", "ONPU_INT8_SDK_PREFILL",
                    "ONPU_STATIC_PREFILL", "ONPU_SHORTCONV_STATIC_PREFILL", "ONPU_SWIGLU_CHANNEL_SCRATCH",
                    "ONPU_SWIGLU_BATCHED_PACK", "ONPU_SWIGLU_K_SPLIT", "ONPU_REPLAY_EXTRA_PACK_ALIAS"):
            assert recipe["environment"][key] == "1"
        assert recipe["sdk_silu_gateup"] == (128, 9216, 1024)
        assert recipe["environment"]["ONPU_SWIGLU_C4_PREFETCH"] == "16"
        for key in ("ONPU_NORM_QUANT", "ONPU_CPU_GQA_PREFILL",
                    "ONPU_INT8_DECODE_NARROW_CBUF", "ONPU_HOST_POOL_WFE", "ONPU_DECODE_HOST_WFE",
                    "ONPU_REPLAY_EXTRA_PACK_NATIVE_CLEAN"):
            assert recipe["environment"][key] == "0"
        assert recipe["uncached_prefill"] and recipe["shortconv_static_prefill"] and recipe["driver_upload_aliases"]
    for args in ((LFM25_450M_CHECKPOINT, 513, "ROCKCHIP", "auto"),
                 (LFM25_450M_CHECKPOINT, 512, "CL", "auto"), (LFM25_450M_CHECKPOINT, 512, "ROCKCHIP", "off")):
        assert text_execution_profile(*args) == {}
    assert text_execution_profile(LFM25_450M_CHECKPOINT, 512, "ROCKCHIP", "auto", decode="off") == {}


def test_shortconv_recipe_requires_and_passes_explicit_backend_capability():
    import pytest

    with pytest.raises(ValueError, match="short-convolution"):
        require_text_backend(current_loader, current_configure, shortconv_weights=True)

    def configure(model, *, share_projection_weights=False, cpu_shortconv_weights=False):
        return locals()

    require_text_backend(current_loader, configure, shortconv_weights=True)
    options = text_projection_options(configure, cpu_npu=True, precision="int8", text_checkpoint=True,
                                      prefill="on", decode="on", shortconv_weights=True)
    assert configure(None, **options)["cpu_shortconv_weights"] is True
    assert "cpu_shortconv_weights" not in text_projection_options(
        configure, cpu_npu=False, precision="int8", text_checkpoint=True, prefill="on", decode="on", shortconv_weights=True)


def current_configure(model, *, share_projection_weights=False, cpu_prefill_pool=False,
                      cpu_static_gemm=False, cpu_gelu=False, cpu_softcap=False, fused_gelu_ffn=False,
                      cpu_recurrent_scan=False):
    return locals()


def test_int8_text_loader_borrows_file_weights_instead_of_decoding_a_second_model():
    options = text_load_options(current_loader, cpu_npu=True, precision="int8", realize=True)
    assert current_loader("weights", 512, **options) == ("weights", 512, False, True)
    assert text_load_options(current_loader, cpu_npu=False, precision="int8", realize=True) == {"realize": True}
    assert text_load_options(current_loader, cpu_npu=True, precision="fp16", realize=False) == {"realize": False}


def test_qwen2_profile_pins_the_measured_checkpoint_context_and_dense_execution():
    from onpu.rockchip_options import QWEN2_CHECKPOINT, TEXT_INT8_CONTEXTS

    assert TEXT_INT8_CONTEXTS[QWEN2_CHECKPOINT] == 512
    for prefill in ("auto", "on"):
        recipe = text_execution_profile(QWEN2_CHECKPOINT, 512, "ROCKCHIP", prefill)
        assert recipe["dense_swiglu"] is True and recipe["share_projection_weights"] is False
        assert recipe["prefill_profile"] == "qwen2-0.5b-context512"
        assert recipe["prefill_chunk"] == 128 and recipe["tile_columns"] == 24576
        for flag in ("ONPU_CPU_DECODE_POOL", "ONPU_EXP2_FAST_PATH", "ONPU_INT8_EXPERT_DEPTHS",
                     "ONPU_REPLAY_NATIVE_FROM_LARGE", "ONPU_SHARED_HOST_POOL", "ONPU_INT8_SDK_PREFILL",
                     "ONPU_FFN_PACKED_UPLOAD", "ONPU_CPU_GQA_PREFILL", "ONPU_NORM_QUANT", "ONPU_SWIGLU_BATCHED_PACK",
                     "ONPU_SWIGLU_K_SPLIT"):
            assert recipe["environment"][flag] == "1"
        assert recipe["environment"]["ONPU_SWIGLU_PREFILL_ROWS"] == "4"
    for args in ((QWEN2_CHECKPOINT, 513, "ROCKCHIP", "auto"), (QWEN2_CHECKPOINT, 512, "CL", "auto"),
                 (QWEN2_CHECKPOINT, 512, "ROCKCHIP", "off"), ("other", 512, "ROCKCHIP", "auto")):
        assert text_execution_profile(*args) == {}


def test_split_prefill_flag_is_scoped_to_the_exact_qwen2_recipe():
    from onpu.rockchip_options import (
        QWEN2_CHECKPOINT,
        QWEN3_PREFILL_CHECKPOINT,
        QWEN25_CHECKPOINT,
    )
    assert text_execution_profile(QWEN2_CHECKPOINT,512,"ROCKCHIP","auto")["environment"]["ONPU_SWIGLU_K_SPLIT"] == "1"
    for checksum in (QWEN25_CHECKPOINT,QWEN3_PREFILL_CHECKPOINT):
        recipe=text_execution_profile(checksum,512,"ROCKCHIP","auto")
        assert recipe.get("environment",{}).get("ONPU_SWIGLU_K_SPLIT","0") == "0"


def test_older_loader_keeps_its_original_loading_contract():
    options = text_load_options(old_loader, cpu_npu=True, precision="int8", realize=True)
    assert options == {"realize": True}
    assert old_loader("weights", 512, **options) == ("weights", 512, True)


def test_full_cpu_int8_text_profile_enables_shared_and_supported_host_kernels():
    options = text_projection_options(current_configure, cpu_npu=True, precision="int8", text_checkpoint=True,
                                      prefill="on", decode="on")
    assert options == {"share_projection_weights": True, "cpu_prefill_pool": True, "cpu_static_gemm": True,
                       "cpu_gelu": True, "cpu_softcap": True, "fused_gelu_ffn": True}
    assert current_configure(None, **options)["fused_gelu_ffn"] is True


def test_partial_placement_does_not_request_incompatible_weight_sharing():
    options = text_projection_options(current_configure, cpu_npu=True, precision="int8", text_checkpoint=True,
                                      prefill="auto", decode="off")
    assert "share_projection_weights" not in options
    assert options["cpu_prefill_pool"] is True


def test_gpu_fp16_and_vision_profiles_keep_existing_options():
    for changes in ({"cpu_npu": False}, {"precision": "fp16"}, {"text_checkpoint": False}):
        settings = {"cpu_npu": True, "precision": "int8", "text_checkpoint": True, "prefill": "on", "decode": "on", **changes}
        assert text_projection_options(current_configure, **settings) == {}


def test_optional_keywords_are_filtered_for_old_or_positional_only_signatures():
    def old_configure(model, *, cpu_softcap=False):
        return cpu_softcap
    options = text_projection_options(old_configure, cpu_npu=True, precision="int8", text_checkpoint=True,
                                      prefill="on", decode="on")
    assert options == {"cpu_softcap": True}
    assert old_configure(None, **options) is True
    def positional(cpu_gelu, /):
        return cpu_gelu
    assert supported_options(positional, {"cpu_gelu": True}) == {}
    assert supported_options(lambda **kwargs: kwargs, {"cpu_gelu": True}) == {"cpu_gelu": True}


def test_new_pinned_auto_profile_resolves_to_measured_npu_placement():
    from onpu.rockchip_options import GEMMA2_CHECKPOINT
    assert text_execution_profile(GEMMA2_CHECKPOINT, 256, "ROCKCHIP", "auto") == {
        "prefill": "on", "mapped_cpu": True, "share_projection_weights": True}
    for context, profile, prefill, digest in ((513, "ROCKCHIP", "auto", GEMMA2_CHECKPOINT),
                                             (512, "CL", "auto", GEMMA2_CHECKPOINT), (512, "ROCKCHIP", "off", GEMMA2_CHECKPOINT),
                                             (512, "ROCKCHIP", "auto", "different")):
        assert text_execution_profile(digest, context, profile, prefill) == {}


def test_required_memory_layout_features_fail_before_loading_on_old_backend():
    import pytest
    require_text_backend(current_loader, current_configure)
    with pytest.raises(ValueError, match="mapped CPU loading"):
        require_text_backend(old_loader, current_configure)
    def old_configure(model):
        raise AssertionError("Do not execute a backend while checking its signature")
    with pytest.raises(ValueError, match="shared projection weights"):
        require_text_backend(current_loader, old_configure)


def test_worker_rejects_changed_identity_or_incompatible_layout_before_loading():
    import pytest

    from onpu.rockchip_options import TEXT_INT8_CONTEXTS

    checksum = next(iter(TEXT_INT8_CONTEXTS))
    settings = {"cpu_npu": True, "text_checkpoint": True, "precision": "int8", "expected_checksum": checksum}
    assert checked_text_profile(checksum, 512, "ROCKCHIP", "auto", **settings)["mapped_cpu"] is True
    for changed in ({"cpu_npu": False}, {"text_checkpoint": False}, {"precision": "fp16"}):
        with pytest.raises(ValueError, match="after memory admission"):
            checked_text_profile(checksum, 512, "ROCKCHIP", "auto", **{**settings, **changed})
    with pytest.raises(ValueError, match="after memory admission"):
        checked_text_profile("changed", 512, "ROCKCHIP", "auto", **settings)
    with pytest.raises(ValueError, match="after memory admission"):
        checked_text_profile(checksum, 513, "ROCKCHIP", "auto", **settings)


def test_rwkv_profile_is_pinned_to_checked_identity_context_and_npu_mode():
    from onpu.rockchip_options import RWKV7_CHECKPOINT

    layout = text_execution_profile(RWKV7_CHECKPOINT, 512, "ROCKCHIP", "auto")
    assert layout["cpu_recurrent_scan"] is True
    assert layout["prefill_chunk"] == 128
    assert layout["environment"] == {"ONPU_INT8_SMALL_DEPTH": "1", "ONPU_RWKV_DECODE_SPIN": "1",
                                      "ONPU_HOST_POOL_WFE": "1", "ONPU_DECODE_HOST_WFE": "0", "ONPU_INT8_DECODE_NARROW_CBUF": "0",
                                      "ONPU_NPU_DOMAINS": "3", "ONPU_NPU_DOMAIN_BYTES": str(3 * 1024**3),
                                      "ONPU_SHARED_HOST_POOL": "1", "ONPU_CPU_TOKEN_INPUTS": "1", "ONPU_ZERO_PAD_VIEWS": "1",
                                      "ONPU_REPLAY_BORROW_OUTPUTS": "1", "ONPU_REPLAY_BORROW_BATCH": "1",
                                      "ONPU_REPLAY_NATIVE_FROM": "1", "ONPU_REPLAY_NATIVE_FROM_LARGE": "1", "ONPU_ASYNC_IRQ_WAKE": "1"}
    for checksum, context, profile, prefill in ((RWKV7_CHECKPOINT, 513, "ROCKCHIP", "auto"),
                                               (RWKV7_CHECKPOINT, 512, "CL", "auto"),
                                               (RWKV7_CHECKPOINT, 512, "ROCKCHIP", "off"),
                                               ("different", 512, "ROCKCHIP", "auto")):
        assert text_execution_profile(checksum, context, profile, prefill) == {}
    from onpu.rockchip_options import GEMMA2_CHECKPOINT
    assert "environment" not in text_execution_profile(GEMMA2_CHECKPOINT, 256, "ROCKCHIP", "auto")


def test_recurrent_profile_requires_supported_scan_before_loading():
    import pytest

    require_text_backend(current_loader, current_configure, recurrent_scan=True)
    def no_scan(model, *, share_projection_weights=False):
        raise AssertionError("Do not execute the backend while checking it")
    with pytest.raises(ValueError, match="native CPU recurrent scans"):
        require_text_backend(current_loader, no_scan, recurrent_scan=True)
    options = text_projection_options(current_configure, cpu_npu=True, precision="int8", text_checkpoint=True,
                                      prefill="on", decode="on", recurrent_scan=True)
    assert current_configure(None, **options)["cpu_recurrent_scan"] is True


def test_qwen3_prefill_recipe_requires_exact_checkpoint_context_and_explicit_npu_decode():
    from onpu.rockchip_options import QWEN3_PREFILL_CHECKPOINT, qwen3_prefill_profile

    for prefill in ("auto", "on"):
        recipe = qwen3_prefill_profile(QWEN3_PREFILL_CHECKPOINT, 512, "ROCKCHIP", prefill, "on")
        assert recipe["prefill"] == "on" and recipe["prefill_chunk"] == 128
        assert recipe["tile_columns"] == 24384 and recipe["qwen3_fast_prefill"]
        assert recipe["environment"]["ONPU_SHARED_HOST_POOL"] == "1"
        assert recipe["environment"]["ONPU_REPLAY_BORROW_BATCH"] == "1"
        assert recipe["environment"]["ONPU_CPU_TOKEN_INPUTS"] == "1"
        assert recipe["environment"]["ONPU_INT8_SDK_PREFILL"] == "1"
        assert recipe["environment"]["ONPU_SWIGLU_PREFILL_ROWS"] == "4"
    baseline = [QWEN3_PREFILL_CHECKPOINT, 512, "ROCKCHIP", "auto", "on"]
    for index, values in ((0, ("other-checkpoint", None)), (1, (128, 511, 513, 40960)),
                          (2, ("CPU", "CL")), (3, ("off",)), (4, ("off", "auto"))):
        for value in values:
            args = baseline.copy()
            args[index] = value
            assert qwen3_prefill_profile(*args) == {}


def test_qwen3_attention_profile_checks_backend_and_uses_shared_host_pool():
    import pytest

    def attention_backend(model, *, share_projection_weights=False, cpu_prefill_pool=False, npu_prefill_attention=False):
        return locals()
    require_text_backend(current_loader, attention_backend, fast_prefill=True)
    with pytest.raises(ValueError, match="accelerated prefill"):
        require_text_backend(current_loader, current_configure, fast_prefill=True)
    options = text_projection_options(attention_backend, cpu_npu=True, precision="int8", text_checkpoint=True,
                                      prefill="on", decode="on", fast_prefill=True)
    assert options == {"share_projection_weights": True, "cpu_prefill_pool": True, "npu_prefill_attention": True}


def test_qwen3_raw_ffn_keeps_the_persistent_prefill_pool():
    def backend(model, **kwargs):
        return kwargs
    options = text_projection_options(backend, cpu_npu=True, precision="int8", text_checkpoint=True,
                                      prefill="on", decode="on", fast_prefill=True)
    assert options["cpu_prefill_pool"] is True and options["fused_swiglu_ffn"] is True


def test_tinyllama_generic_runtime_recipe_is_checkpoint_and_context_scoped():
    from onpu.rockchip_options import TINYLLAMA_CHECKPOINT
    recipe = text_execution_profile(TINYLLAMA_CHECKPOINT, 512, "ROCKCHIP", "auto")
    assert recipe["uncached_prefill"] and recipe["scalar_decode_loop"] and recipe["cpu_q8_embedding"]
    for key in ("ONPU_ASYNC_IRQ_WAKE", "ONPU_STATIC_PREFILL", "ONPU_DECODE_HOST_WFE", "ONPU_FFN_PACKED_UPLOAD",
                "ONPU_CPU_DECODE_POOL", "ONPU_EXP2_FAST_PATH", "ONPU_REPLAY_NATIVE_FROM_LARGE"):
        assert recipe["environment"][key] == "1"
    assert not text_execution_profile(TINYLLAMA_CHECKPOINT, 513, "ROCKCHIP", "auto")
    assert not text_execution_profile(TINYLLAMA_CHECKPOINT, 512, "CL", "auto")


def test_internlm2_recipe_preserves_measured_sharing_and_execution_scope():
    from onpu.rockchip_options import INTERNLM2_CHECKPOINT, TEXT_INT8_CONTEXTS

    assert TEXT_INT8_CONTEXTS[INTERNLM2_CHECKPOINT] == 512
    recipe = text_execution_profile(INTERNLM2_CHECKPOINT, 512, "ROCKCHIP", "auto")
    assert recipe["prefill_profile"] == "internlm2-1.8b-context512"
    assert recipe["share_projection_weights"] and recipe["scalar_decode_loop"] and recipe["cpu_q8_embedding"]
    assert recipe["uncached_prefill"] and recipe["prefill_chunk"] == 128
    for flag in ("ONPU_SHARED_HOST_POOL", "ONPU_PREFILL_CPU_TUNING", "ONPU_CPU_TOKEN_INPUTS",
                 "ONPU_SWIGLU_PACK_STATIC_LAYOUT", "ONPU_EXP2_FAST_PATH", "ONPU_FFN_PACKED_UPLOAD",
                 "ONPU_REPLAY_NATIVE_FROM_LARGE", "ONPU_STATIC_PREFILL"):
        assert recipe["environment"][flag] == "1"
    assert recipe["environment"]["ONPU_SWIGLU_PREFILL_ROWS"] == "4"
    assert recipe["environment"]["ONPU_CPU_GQA_PREFILL"] == recipe["environment"]["ONPU_INT8_SDK_PREFILL"] == "0"
    assert recipe["environment"]["ONPU_DECODE_HOST_WFE"] == "0"
    options = text_projection_options(lambda **kwargs: None, cpu_npu=True, precision="int8", text_checkpoint=True,
                                      prefill="on", decode="on", swiglu=True,
                                      share_projection_weights=recipe["share_projection_weights"])
    assert options["share_projection_weights"] is True
    assert options["fused_qkv_without_norm"] and options["fused_swiglu_decode"]
    for context, profile in ((513, "ROCKCHIP"), (512, "CL")):
        assert not text_execution_profile(INTERNLM2_CHECKPOINT, context, profile, "auto")
    assert not text_execution_profile(INTERNLM2_CHECKPOINT, 512, "ROCKCHIP", "off")


def test_minicpm4_recipe_registers_only_qualified_context_and_keeps_gpu_selection():
    from onpu.rockchip_options import MINICPM4_CHECKPOINT, TEXT_INT8_CONTEXTS
    assert TEXT_INT8_CONTEXTS[MINICPM4_CHECKPOINT] == 512
    recipe = text_execution_profile(MINICPM4_CHECKPOINT, 512, "ROCKCHIP", "auto")
    assert recipe["prefill_profile"] == "minicpm4-0.5b-context512" and recipe["prefill_chunk"] == 128
    assert recipe["sdk_gateup"] == (128, 8192, 1024)
    assert recipe["environment"]["ONPU_INT8_SDK_PREFILL"] == "1"
    assert recipe["uncached_prefill"] and recipe["scalar_decode_loop"] and recipe["cpu_q8_embedding"]
    for key in ("ONPU_CPU_GQA_PREFILL", "ONPU_ASYNC_IRQ_WAKE", "ONPU_STATIC_PREFILL", "ONPU_DECODE_HOST_WFE",
                "ONPU_FFN_PACKED_UPLOAD", "ONPU_EXP2_FAST_PATH", "ONPU_REPLAY_NATIVE_FROM_LARGE", "ONPU_CPU_DECODE_POOL"):
        assert recipe["environment"][key] == "1"
    assert not text_execution_profile(MINICPM4_CHECKPOINT, 513, "ROCKCHIP", "auto")
    assert not text_execution_profile(MINICPM4_CHECKPOINT, 512, "CL", "auto")
    assert not text_execution_profile(MINICPM4_CHECKPOINT, 512, "ROCKCHIP", "off")


def test_tinyllama_profile_selects_measured_layout_and_rejects_other_devices():
    from onpu.rockchip_options import TINYLLAMA_CHECKPOINT
    for prefill in ("auto", "on"):
        options = text_execution_profile(TINYLLAMA_CHECKPOINT, 512, "ROCKCHIP", prefill)
        assert options["dense_swiglu"] is True
        assert options["prefill_chunk"] == 128
        assert options["mapped_cpu"] is True and options["share_projection_weights"] is False
        assert options["environment"]["ONPU_SWIGLU_PREFILL_ROWS"] == "4"
        for key in ("ONPU_CPU_PREFILL_LAYOUT", "ONPU_SHARED_HOST_POOL", "ONPU_CPU_TOKEN_INPUTS",
                    "ONPU_ZERO_PAD_VIEWS", "ONPU_REPLAY_NATIVE_FROM"):
            assert options["environment"][key] == "1"
    for context, profile, prefill, digest in ((513, "ROCKCHIP", "auto", TINYLLAMA_CHECKPOINT),
                                             (512, "CL", "auto", TINYLLAMA_CHECKPOINT),
                                             (512, "ROCKCHIP", "off", TINYLLAMA_CHECKPOINT),
                                             (512, "ROCKCHIP", "auto", "different")):
        assert text_execution_profile(digest, context, profile, prefill) == {}


def test_tinyllama_requires_swiglu_support_and_selects_both_phases():
    import pytest
    with pytest.raises(ValueError, match="fused SwiGLU"):
        require_text_backend(current_loader, current_configure, swiglu=True)
    def configure(model, *, share_projection_weights=False, fused_swiglu_ffn=False, fused_swiglu_decode=False,
                  fused_qkv_without_norm=False):
        return locals()
    require_text_backend(current_loader, configure, swiglu=True)
    for decode in ("on", "off"):
        options = text_projection_options(configure, cpu_npu=True, precision="int8", text_checkpoint=True,
                                          prefill="on", decode=decode, swiglu=True)
        assert options == {"share_projection_weights": False, "fused_swiglu_ffn": True,
                           "fused_swiglu_decode": decode == "on", "fused_qkv_without_norm": True}


def test_qwen25_profile_pins_all_measured_phase_options_and_context():
    from onpu.rockchip_options import QWEN25_CHECKPOINT, TINYLLAMA_CHECKPOINT
    for prefill in ("auto", "on"):
        layout = text_execution_profile(QWEN25_CHECKPOINT, 512, "ROCKCHIP", prefill)
        assert layout["dense_swiglu"] and layout["prefill_profile"] == "qwen2.5-1.5b-context512"
        assert layout["tile_columns"] == 24576
        assert layout["environment"]["ONPU_SWIGLU_PREFILL_ROWS"] == "4"
        assert layout["environment"]["ONPU_INT8_SDK_PREFILL"] == "1"
        assert layout["environment"]["ONPU_FFN_PACKED_UPLOAD"] == "1"
        assert layout["sdk_split_prefill"]
        for key in ("ONPU_REPLAY_NATIVE_FROM_LARGE", "ONPU_CPU_DECODE_POOL", "ONPU_EXP2_FAST_PATH"):
            assert layout["environment"][key] == "1"
            assert text_execution_profile(TINYLLAMA_CHECKPOINT, 512, "ROCKCHIP", prefill)["environment"][key] == "1"
    for context, profile, phase in ((513, "ROCKCHIP", "auto"), (512, "CL", "auto"), (512, "ROCKCHIP", "off")):
        assert not text_execution_profile(QWEN25_CHECKPOINT, context, profile, phase)


def test_dense_profile_does_not_prepare_unused_cpu_gemm_weights():
    options = text_projection_options(lambda **kwargs: kwargs, cpu_npu=True, precision="int8", text_checkpoint=True,
                                      prefill="on", decode="on", swiglu=True)
    assert options["cpu_static_gemm"] is False
    assert options["fused_gelu_ffn"] is False
    assert options["fused_swiglu_ffn"] and options["fused_swiglu_decode"]


def test_qwen35_fast_profiles_pin_checkpoint_context_and_keep_gpu_selection():
    from onpu.rockchip_options import (
        QWEN35_4B_CHECKPOINT,
        QWEN35_FAST_CHECKPOINTS,
        TEXT_INT8_CONTEXTS,
    )

    for checksum, name in QWEN35_FAST_CHECKPOINTS.items():
        assert TEXT_INT8_CONTEXTS[checksum] == 512
        for prefill in ("auto", "on"):
            recipe = text_execution_profile(checksum, 512, "ROCKCHIP", prefill, decode="on")
            assert recipe["gdn_fast"] is True and recipe["cpu_recurrent_scan"] is True
            assert recipe["mapped_cpu"] is True and recipe["share_projection_weights"] is True
            assert recipe["prefill_profile"] == name and recipe["prefill_chunk"] == 128
            assert recipe["environment"]["ONPU_GDN_DECODE_SPIN"] == "1"
            assert recipe["environment"]["ONPU_GDN_PREP_POOL"] == "1"
            assert recipe["environment"]["ONPU_EXP2_FAST_PATH"] == ("1" if checksum == QWEN35_4B_CHECKPOINT else "0")
            assert recipe["preparation_programs"] == (4 if checksum == QWEN35_4B_CHECKPOINT else 6)
            assert recipe["trim_preparation_cache"] is (checksum == QWEN35_4B_CHECKPOINT)
            assert recipe["tile_columns"] == (24384 if checksum == QWEN35_4B_CHECKPOINT else 24576)
            decode_prep = True
            assert recipe["decode_preparation_programs"] == (5 if decode_prep else 0)
            assert recipe["environment"]["ONPU_GDN_DECODE_PREP_POOL"] == str(int(decode_prep))
            assert recipe["environment"]["ONPU_GDN_DIRECT_DECODE"] == "1"
        assert not text_execution_profile(checksum, 511, "ROCKCHIP", "auto").get("gdn_fast")
        assert not text_execution_profile(checksum, 512, "ROCKCHIP", "auto", decode="off").get("gdn_fast")
        assert text_execution_profile(checksum, 513, "ROCKCHIP", "auto") == {}
        assert text_execution_profile(checksum, 512, "CL", "auto") == {}
        assert text_execution_profile(checksum, 512, "ROCKCHIP", "off") == {}
    assert text_execution_profile("unknown", 512, "ROCKCHIP", "auto") == {}


def test_recurrent_fast_options_match_the_measured_backend_and_require_new_capability():
    import pytest

    def backend(model, **options):
        return model, options

    require_text_backend(current_loader, backend, recurrent_scan=True, swiglu=True, recurrent_fast=True)
    with pytest.raises(ValueError, match="fused recurrent"):
        require_text_backend(current_loader, current_configure, recurrent_scan=True, recurrent_fast=True)
    options = text_projection_options(backend, cpu_npu=True, precision="int8", text_checkpoint=True,
                                      prefill="on", decode="on", recurrent_scan=True, recurrent_fast=True)
    assert options["fused_recurrent_projections"] is True
    assert options["cpu_recurrent_scan"] is True and options["cpu_prefill_pool"] is True
    assert options["fused_swiglu_ffn"] is True and options["fused_swiglu_decode"] is True
    assert options["share_projection_weights"] is True
    assert options["cpu_static_gemm"] is False and options["fused_gelu_ffn"] is False
    assert text_projection_options(backend, cpu_npu=False, precision="int8", text_checkpoint=True,
                                   prefill="on", decode="on", recurrent_fast=True) == {}


def test_qwen3vl_text_profile_matches_qualified_packed_embedding_cohort():
    from onpu.rockchip_options import QWEN3VL_CHECKPOINT, TEXT_INT8_CONTEXTS

    assert TEXT_INT8_CONTEXTS[QWEN3VL_CHECKPOINT] == 512
    recipe = text_execution_profile(QWEN3VL_CHECKPOINT, 512, "ROCKCHIP", "auto")
    assert recipe["prefill_profile"] == "qwen3vl-2b-text-context512"
    assert recipe["cpu_q8_embedding"] and recipe["dense_swiglu"]
    assert recipe["share_projection_weights"] is False
    assert recipe["prefill_chunk"] == 128 and recipe["tile_columns"] == 24576
    assert recipe["scalar_decode_loop"] is True
    assert recipe["environment"]["ONPU_HOST_POOL_WFE"] == "0"
    for key in ("ONPU_CPU_DECODE_POOL", "ONPU_CPU_GQA_PREFILL", "ONPU_EXP2_FAST_PATH",
                "ONPU_EXP2_SCALE_BITS", "ONPU_FFN_PACKED_UPLOAD", "ONPU_SWIGLU_PACK_STATIC_LAYOUT",
                "ONPU_REPLAY_NATIVE_FROM_LARGE", "ONPU_DECODE_HOST_WFE"):
        assert recipe["environment"][key] == "1"
    assert recipe["environment"]["ONPU_INT8_SDK_PREFILL"] == "0"
    for context, profile, prefill in ((513, "ROCKCHIP", "auto"), (512, "CL", "auto"), (512, "ROCKCHIP", "off")):
        assert text_execution_profile(QWEN3VL_CHECKPOINT, context, profile, prefill) == {}


def test_classic_qwen_selects_qualified_scalar_loop_and_embedding_scope():
    from onpu.rockchip_options import (
        QWEN2_CHECKPOINT,
        QWEN3_PREFILL_CHECKPOINT,
        QWEN25_CHECKPOINT,
        qwen3_prefill_profile,
    )

    for checksum in (QWEN2_CHECKPOINT, QWEN25_CHECKPOINT):
        recipe = text_execution_profile(checksum, 512, "ROCKCHIP", "auto")
        assert recipe["scalar_decode_loop"] is True and recipe["environment"]["ONPU_HOST_POOL_WFE"] == "0"
        assert recipe.get("cpu_q8_embedding", False) is (checksum == QWEN2_CHECKPOINT)
        assert recipe["environment"]["ONPU_DECODE_HOST_WFE"] == "1"
        if checksum == QWEN2_CHECKPOINT:
            assert recipe["environment"]["ONPU_SWIGLU_C4_PREFETCH"] == "16"
            assert recipe["environment"]["ONPU_ASYNC_IRQ_WAKE"] == "1"
            assert recipe["environment"]["ONPU_STATIC_PREFILL"] == "1" and recipe["uncached_prefill"]
        assert not text_execution_profile(checksum, 513, "ROCKCHIP", "auto")
    recipe = qwen3_prefill_profile(QWEN3_PREFILL_CHECKPOINT, 512, "ROCKCHIP", "auto", "on")
    assert recipe["scalar_decode_loop"] is True and recipe["environment"]["ONPU_HOST_POOL_WFE"] == "0"
    assert not recipe.get("cpu_q8_embedding", False)
    assert recipe["environment"]["ONPU_DECODE_HOST_WFE"] == "1"
    assert not qwen3_prefill_profile(QWEN3_PREFILL_CHECKPOINT, 513, "ROCKCHIP", "auto", "on")


def test_rwkv_preparation_profile_requires_the_exact_checkpoint_context_and_backend():
    import pytest

    from onpu.rockchip_options import (
        RWKV7_CHECKPOINT,
        require_text_backend,
        text_projection_options,
    )
    for prefill in ("auto", "on"):
        recipe = text_execution_profile(RWKV7_CHECKPOINT, 512, "ROCKCHIP", prefill)
        assert recipe["cpu_rwkv_weights"] and recipe["rwkv_weight_tensors"] == 339
        assert recipe["prefill_profile"] == "rwkv7-1.5b-context512"
        for key in ("ONPU_SHARED_HOST_POOL", "ONPU_CPU_TOKEN_INPUTS", "ONPU_REPLAY_BORROW_OUTPUTS",
                    "ONPU_REPLAY_NATIVE_FROM", "ONPU_REPLAY_NATIVE_FROM_LARGE"):
            assert recipe["environment"][key] == "1"
    for args in ((RWKV7_CHECKPOINT, 513, "ROCKCHIP", "auto"), (RWKV7_CHECKPOINT, 512, "CL", "auto"),
                 (RWKV7_CHECKPOINT, 512, "ROCKCHIP", "off"), ("unknown", 512, "ROCKCHIP", "auto")):
        assert not text_execution_profile(*args).get("cpu_rwkv_weights")
    assert not text_execution_profile(RWKV7_CHECKPOINT, 512, "ROCKCHIP", "auto", decode="off").get("cpu_rwkv_weights")
    def loader(*, mapped_cpu=False):pass
    def old(*, share_projection_weights=False, cpu_recurrent_scan=False):pass
    with pytest.raises(ValueError, match="prepared RWKV7"):
        require_text_backend(loader, old, rwkv_weights=True)
    def current(*, share_projection_weights=False, cpu_recurrent_scan=False, cpu_rwkv_weights=False, cpu_prefill_pool=False):pass
    require_text_backend(loader, current, rwkv_weights=True)
    kwargs = text_projection_options(current, cpu_npu=True, text_checkpoint=True, precision="int8",
                                     prefill="on", decode="on", rwkv_weights=True)
    assert kwargs["cpu_rwkv_weights"] and kwargs["cpu_prefill_pool"]
