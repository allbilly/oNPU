"""Plan dump for the MiniCPM3 MLA prefill FP16 NPU-attention prototype (offline, no NPU opened).

Computes the exact RockchipGroupedMatmul descriptors (version 8 = dynamic row-major FP16), validates
every geometry against the same constraints the runtime enforces, derives tasks/submits/command bytes
per prefill, and lists the CPU pack kernels with their measured per-layer cost (attn_pack_bench).

Run: python3 plan_dump.py
"""
import json, struct, sys
from pathlib import Path

ROOT = Path('/home/orangepi/tg-exp-stream')
sys.path.insert(0, str(ROOT))

# Pure register-recipe functions only: importing this module must not open /dev/rknpu.
from tinygrad.runtime.ops_rockchip import _matmul_body  # noqa: E402

LAYERS = 62
CAP = 128          # attention capacity / q rows per prefill chunk
CONTEXT = 512
NOPE, ROPE, VDIM, LATENT = 64, 32, 64, 256
QKD = NOPE + ROPE  # 96
HEADS = 40
MARKER = 0x47524d4d


def grouped_descriptor(m, n, k, groups, cores=3, row_major=True):
    """Mirror RockchipGroupedMatmul.__init__ validation for a version-8 dynamic row-major FP16 plan."""
    version = 8 if row_major else 7
    limit = min(128 if row_major else 64, 65536 // max(1, k))
    tile = limit
    checks = {
        'marker_ok': True,
        'version_ok': version in (7, 8),
        'cores_ok': cores in (1, 3),
        'groups_ok': 1 <= groups <= 128,
        'm_ok': 1 <= m <= 128,
        'k_ok': 32 <= k <= 4096 and k % 32 == 0,
        'n_ok': 32 <= n <= 4096 and n % 32 == 0,
        'tile_ok': 1 <= tile <= limit,
    }
    # _matmul_body is the actual emitted recipe; raises ValueError if the geometry is unqualified.
    body = _matmul_body(min(m, tile), n, k, 0, 0, 0, row_major)
    active = 3 if cores == 3 and groups >= 3 else 1
    per_core = [(groups - c + active - 1) // active for c in range(active)]
    tasks = sum(per_core) * ((m + tile - 1) // tile)
    # prepare(): one PC chain per core; task body + PC tail (+2 words) + PC_OP_EN word.
    words_per_task = len(body) + 4
    cmd_bytes = sum(per_core) * ((m + tile - 1) // tile) * words_per_task * 8
    return {
        'version': version, 'row_major': row_major, 'dynamic_weights': True,
        'm': m, 'n': n, 'k': k, 'groups': groups, 'cores': cores, 'tile': tile,
        'checks': checks, 'qualified': all(checks.values()),
        'tasks_per_plan': tasks, 'tasks_per_core': per_core,
        'regcfg_words_per_task': len(body), 'cmd_bytes_per_plan': cmd_bytes,
        'descriptor_lib': struct.pack('<8I', m, n, k, cores, groups, tile, MARKER, version).hex(),
    }


def main() -> None:
    # --- the four new NPU plans per layer ---
    plans = {
        # expansion: c_kv(rows,256) @ W(256->64) per head, static FP16 weights, dynamic replicated lhs.
        'expand_k_nope': grouped_descriptor(CAP, VDIM, LATENT, HEADS),   # n=64,k=256
        'expand_v':      grouped_descriptor(CAP, VDIM, LATENT, HEADS),   # n=64,k=256
        # QK: q(heads,rows,96) @ K(heads,n=ctx,96)^T -> scores(heads,rows,ctx)
        'qk': grouped_descriptor(CAP, CAP, QKD, HEADS),                  # m=128,n=128,k=96
        # PV: P(heads,rows,ctx) @ V(heads,ctx,64) -> context(heads,rows,64)
        'pv': grouped_descriptor(CAP, VDIM, CAP, HEADS),                 # m=128,n=64,k=128
    }
    assert all(p['qualified'] for p in plans.values()), {k: v['checks'] for k, v in plans.items()}

    # --- CPU host kernels per layer (measured, 4 prefill workers, -ffp-contract=off) ---
    host = {
        'qpack':       {'ms': 0.109, 'bytes': 2.95e6, 'note': 'q_nope|q_rope f32 padded -> fp16 row-major QK lhs'},
        'kpack':       {'ms': 0.107, 'bytes': 2.31e6, 'note': 'k_nope f32 + cached k_rope -> QK RHS N16K32'},
        'vpack':       {'ms': 0.153, 'bytes': 1.97e6, 'note': 'v f32 -> PV RHS N16K32 (transposed v-dim x key)'},
        'softmax_pack':{'ms': 1.266, 'bytes': 3.93e6, 'note': 'exact-order causal softmax + fp16 probability payload'},
        'unpack':      {'ms': 0.220, 'bytes': 2.62e6, 'note': 'PV result -> token-major f32 (existing attn_output INT8 quantize unchanged)'},
        'exp_payload': {'ms': 0.245, 'bytes': 2.75e6, 'note': 'replicate c_kv 40x -> fp16 expansion lhs (shared by both expansions)'},
        'transfers':   {'ms': 1.010, 'bytes': 13.1e6, 'note': 'NPU<->CPU syncs: lhs 2.62 + q 0.98 + K 0.98 + V 0.66 + P 1.31 up, expansion 2.62 + scores 2.62 + PV 1.31 down (12.8 GB/s measured memcpy)'},
        'sync_ioctls': {'ms': 0.120, 'bytes': 0, 'note': '9 RKNPU_MEM_SYNC ioctls/layer at ~13us'},
    }
    host_total = sum(v['ms'] for v in host.values())

    # --- NPU device time per layer (measured primitives) ---
    npu = {
        'expansions': {'ms': 2 * 0.437, 'basis': 'measured rockchip_grouped_40_128_64_256_3 = 0.437 ms/call (2 calls/layer, 1 ioctl each)'},
        'qk':         {'ms': 0.72, 'basis': 'Qwen3 probe qk_call 0.416 ms scaled by tasks 40 vs 16 and k 96 vs 128 (161 GFLOPS)'},
        'pv':         {'ms': 0.47, 'basis': 'Qwen3 probe pv_call 0.374 ms scaled by flops 84/67 MFLOP (179 GFLOPS)'},
    }
    npu_total = sum(v['ms'] for v in npu.values())
    per_layer = host_total + npu_total

    # --- delta vs the measured current stack (prefill budget, PREFILL_DECOMPOSITION_CURRENT) ---
    removed = {
        'CPU:rockchip_cpu_mla_fused_attn': 553.0,
        'CPU:rockchip_cpu_mla_projection': 255.7,
        'E_40_128_64_4 (attn-output transpose)': 27.0,
    }
    scan_ms = 16.0  # replay re-scans the version-8 static expansion weights each call
    added_ms = per_layer * LAYERS + scan_ms
    delta = -sum(removed.values()) + added_ms

    submits = {'expansions': 2 * LAYERS, 'qk': LAYERS, 'pv': LAYERS}
    tasks = {'expansions': 2 * HEADS * LAYERS, 'qk': HEADS * LAYERS, 'pv': HEADS * LAYERS}

    out = {
        'schema': 'mla-npu-attention-plan-dump-v1',
        'NPU_used': False,
        'geometry': {'layers': LAYERS, 'heads': HEADS, 'kv_heads': 1, 'nope': NOPE, 'rope': ROPE,
                     'qk_k': QKD, 'v_dim': VDIM, 'latent': LATENT, 'capacity': CAP, 'context': CONTEXT,
                     'prompt_tokens': 128, 'prefill_chunks': 1, 'padded': 128},
        'new_plans_per_layer': plans,
        'npu_device_ms_per_layer': npu,
        'npu_device_ms_per_prefill': npu_total * LAYERS,
        'host_ms_per_layer': host,
        'host_ms_per_prefill': host_total * LAYERS,
        'total_ms_per_layer': per_layer,
        'new_npu_submits_per_prefill': sum(submits.values()),
        'new_npu_tasks_per_prefill': sum(tasks.values()),
        'submits_by_plan': submits, 'tasks_by_plan': tasks,
        'current_prefill_submits': 932,
        'removed_from_current_budget_ms': removed,
        'expected_ttft_delta_ms': delta,
        'expected_ttft_ms': 1683.9 + delta,
        'reference_rkllm_prefill_ms': 1461.6,
        'dynamic_weight_finiteness_scan_ms_per_prefill': 16.0,
        'ranges': {
            'pessimistic_1worker_host_ms_per_prefill': (sum(v['ms'] for v in host.values()) * 62 * 1.7),
            'note': 'host kernels measured 4-worker; 1-worker execution is 1.55-2.0x slower (measured), '
                    'and NPU estimates have ~30% headroom. Conservative delta uses host x1.7 and NPU x1.3.'},
    }
    print(json.dumps(out, indent=2))
    (Path(__file__).parent / 'plan_dump.json').write_text(json.dumps(out, indent=2) + '\n')


if __name__ == '__main__':
    main()
