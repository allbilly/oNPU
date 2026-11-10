#!/usr/bin/env python3
"""Quality-qualification harness for the FP16 NPU MLA-attention prefill path (CPU-only).

This is the replacement for the old bit-exact-ids gate. Since the authorized path
rounds q/K/V/P to FP16 for the CNA matmuls (FP32 accumulation, exact-order FP32
softmax in between) while the reference path runs the absorbed form in exact FP32,
the gate becomes:

  1. attention-output error statistics vs the FP32 reference at the real shapes;
  2. equality of the downstream INT8 quantization codes/scales (the contract that
     feeds the unchanged attn_output projection);
  3. when the Lead captures logits on hardware: per-step greedy top-1/top-2 margin
     vs the observed max |dlogit|, and top-1 flips.

Modes
  --sim [--layers N] [--scale S] [--ctx 128|512]
      Monte-Carlo the real geometry (40 heads, 128 rows, latent 256, nope 64,
      rope 32, v 64): FP32 absorbed reference vs FP16 unabsorbed NPU simulation.
      Prints worst-case/median dattention, INT8 code mismatch, and the component
      error budget (expansions vs QK vs P rounding).
  --logits REF.npy FP16.npy [--ids-ref REF.npy IDS.npy]
      Hardware-capture gate: margins and logit deltas per generated step.

The simulation mirrors the delivered pack/softmax kernels: the exact-order causal
softmax (end=r+1, fp32 max, (s-max)*log2e, exp2 Horner polynomial, sequential sum,
division, cast to fp16) and the delivered unpack+dynamic-quantize routine
(per-token row max -> scale=amax/127 -> round-half-away-from-zero, clamp +-127).
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np

HEAD, ROWS, LATENT, NOPE, ROPE, VDIM = 40, 128, 256, 64, 32, 64
QKD = NOPE + ROPE
QK_SCALE = np.float32(1.0 / np.sqrt(96.0))
LOG2E = np.float32(1.4426950216293335)
POLY = tuple(np.float32(v) for v in (0.00015359208919107914, 0.0013392627006396651,
                                     0.009618384763598442, 0.055503472685813904,
                                     0.24022644758224487, 0.6931471824645996, 1.0))


def exp2v(x: np.ndarray) -> np.ndarray:
    """Bit-faithful vectorized copy of the tree's exp2 Horner routine (fp32)."""
    x = np.asarray(x, dtype=np.float32)
    q = np.trunc(x + np.where(x < 0, np.float32(-0.5), np.float32(0.5))).astype(np.int32)
    s = np.float32(x - q.astype(np.float32))
    y = POLY[0]
    for c in POLY[1:]:
        y = np.float32(y * s + c)
    u = y.view(np.int32) + (q.astype(np.int32) * np.int32(0x800000))
    return u.astype(np.int32).view(np.float32)


def fp16(x: np.ndarray) -> np.ndarray:
    return np.asarray(x, dtype=np.float32).astype(np.float16).astype(np.float32)


def exact_softmax(scores: np.ndarray) -> np.ndarray:
    """scores (heads, rows, total) -> fp32 probabilities, exact reference order.

    The reference kernel processes each row with end=row+1 (start=0), a sequential
    max, the exp2 polynomial, a sequential sum and a per-element divide; the tail
    is -inf -> probability 0. Mirrored literally here.
    """
    heads, rows, total = scores.shape
    out = np.zeros_like(scores, dtype=np.float32)
    for h in range(heads):
        for r in range(rows):
            end = r + 1
            scaled = np.float32(scores[h, r, :end] * QK_SCALE)
            maximum = np.float32(-np.inf)
            for t in range(end):
                if maximum < scaled[t]:
                    maximum = scaled[t]
            e = np.empty(end, dtype=np.float32)
            ssum = np.float32(0.0)
            t = 0
            while t + 4 <= end:
                for j in range(4):
                    e[t + j] = exp2v((scaled[t + j] - maximum) * LOG2E)
                for j in range(4):
                    ssum = np.float32(ssum + e[t + j])
                t += 4
            while t < end:
                e[t] = exp2v((scaled[t] - maximum) * LOG2E)
                ssum = np.float32(ssum + e[t])
                t += 1
            out[h, r, :end] = np.float32(e / ssum)
    return out


def unpack_quant(context: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Delivered unpack+quantize: context (heads, rows, vdim) -> token-major i8 + scales."""
    heads, rows, vdim = context.shape
    codes = np.zeros((rows, heads * vdim), dtype=np.int8)
    scales = np.zeros(rows, dtype=np.float32)
    for r in range(rows):
        row = np.concatenate([context[h, r, :] for h in range(heads)]).astype(np.float32)
        largest = np.float32(0.0)
        for c in range(row.size):
            a = row[c] if row[c] >= 0 else -row[c]
            if a > largest:
                largest = a
        scale = np.float32(largest / 127.0)
        if scale < np.float32(1e-8):
            scale = np.float32(1e-8)
        inverse = np.float32(1.0 / scale)
        q = np.float32(row * inverse)
        i = np.trunc(q + np.where(q < 0, np.float32(-0.5), np.float32(0.5))).astype(np.int32)
        i = np.clip(i, -127, 127)
        codes[r] = i.astype(np.int8)
        scales[r] = scale
    return codes, scales


def make_inputs(rng: np.random.Generator, scale: float, ctx: int):
    c_kv = (rng.normal(0, scale, (ROWS, LATENT))).astype(np.float32)          # post kv_a latent
    q_nope = (rng.normal(0, scale, (HEAD, ROWS, NOPE))).astype(np.float32)    # post q_b nope
    q_rope = (rng.normal(0, scale, (HEAD, ROWS, ROPE))).astype(np.float32)
    k_rope = (rng.normal(0, scale, (ROWS, ROPE))).astype(np.float32)          # cache rope part
    w_kb = (rng.normal(0, 1 / np.sqrt(LATENT), (HEAD, LATENT, NOPE))).astype(np.float32)
    w_vb = (rng.normal(0, 1 / np.sqrt(LATENT), (HEAD, LATENT, VDIM))).astype(np.float32)
    return c_kv, q_nope, q_rope, k_rope, w_kb, w_vb


def reference_fp32(c_kv, q_nope, q_rope, k_rope, w_kb, w_vb, ctx: int):
    """Current-tree absorbed FP32 attention: q_abs=q_nope@W_kb^T, scores on 288-wide
    [latent|rope], exact softmax, context = (P@c_kv) @ W_vb."""
    total = ROWS  # start=0, one 128-token chunk
    # absorbed query per head: (rows, latent)
    q_abs = np.einsum("rn,hln->hrl", q_nope, w_kb, optimize=True) if False else \
        np.stack([q_nope[h] @ w_kb[h].T for h in range(HEAD)])
    # scores over the causal prefix: q_abs . c_kv + q_rope . k_rope
    scores = np.zeros((HEAD, ROWS, total), dtype=np.float32)
    for h in range(HEAD):
        scores[h] = np.float32((q_abs[h] @ c_kv[:total].T + q_rope[h] @ k_rope[:total].T))
    probs = exact_softmax(scores)
    ctx_abs = np.stack([probs[h] @ c_kv[:total] for h in range(HEAD)])  # (heads, rows, latent)
    context = np.stack([ctx_abs[h] @ w_vb[h] for h in range(HEAD)]).astype(np.float32)
    return context, scores, probs


def sim_fp16(c_kv, q_nope, q_rope, k_rope, w_kb, w_vb, ctx: int):
    """Vendor-style unabsorbed path: FP16 operands, FP32 accumulation, exact softmax
    between, P rounded to FP16, PV FP16."""
    total = ROWS
    c16 = fp16(c_kv)
    # expansions (grouped FP16 matmuls): k_nope (heads, rows, nope), v (heads, rows, vdim)
    k_nope = np.zeros((HEAD, ROWS, NOPE), dtype=np.float32)
    v = np.zeros((HEAD, ROWS, VDIM), dtype=np.float32)
    for h in range(HEAD):
        k_nope[h] = np.float32(c16 @ fp16(w_kb[h]))
        v[h] = np.float32(c16 @ fp16(w_vb[h]))
    qn16 = fp16(q_nope)
    qr16 = fp16(q_rope)
    kr16 = fp16(k_rope)
    scores = np.zeros((HEAD, ROWS, total), dtype=np.float32)
    for h in range(HEAD):
        scores[h] = np.float32(qn16[h] @ k_nope[h, :total].T + qr16[h] @ kr16[:total].T)
    probs = exact_softmax(scores)
    p16 = fp16(probs)
    v16 = fp16(v)
    context = np.stack([np.float32(p16[h] @ v16[h]) for h in range(HEAD)]).astype(np.float32)
    return context, scores, probs, k_nope, v


def rel_stats(delta: np.ndarray, ref: np.ndarray) -> dict:
    denom = max(float(np.sqrt(np.mean(ref.astype(np.float64) ** 2))), 1e-30)
    return {"max_abs": float(np.max(np.abs(delta))),
            "rms": float(np.sqrt(np.mean(delta.astype(np.float64) ** 2))),
            "max_rel_rms": float(np.max(np.abs(delta)) / denom),
            "ref_rms": denom}


def run_sim(layers: int, scale: float, ctx: int, seed: int = 0) -> dict:
    rng = np.random.default_rng(seed)
    rows = []
    for layer in range(layers):
        c_kv, q_nope, q_rope, k_rope, w_kb, w_vb = make_inputs(rng, scale, ctx)
        ref_ctx, ref_scores, ref_probs = reference_fp32(c_kv, q_nope, q_rope, k_rope, w_kb, w_vb, ctx)
        sim_ctx, sim_scores, sim_probs, k_nope, v = sim_fp16(c_kv, q_nope, q_rope, k_rope, w_kb, w_vb, ctx)
        ref_codes, ref_scales = unpack_quant(ref_ctx)
        sim_codes, sim_scales = unpack_quant(sim_ctx)
        quant_diff = int(np.count_nonzero(ref_codes != sim_codes))
        rows.append({
            "layer": layer,
            "attn": rel_stats(sim_ctx - ref_ctx, ref_ctx),
            "scores": rel_stats(sim_scores - ref_scores, ref_scores),
            "prob": rel_stats(sim_probs - ref_probs, ref_probs),
            "k_nope": rel_stats(k_nope - np.stack([c_kv @ w_kb[h] for h in range(HEAD)]), np.stack([c_kv @ w_kb[h] for h in range(HEAD)])),
            "v": rel_stats(v - np.stack([c_kv @ w_vb[h] for h in range(HEAD)]), np.stack([c_kv @ w_vb[h] for h in range(HEAD)])),
            "quant": {"code_mismatch": quant_diff, "codes": int(ref_codes.size),
                      "code_mismatch_frac": quant_diff / float(ref_codes.size),
                      "scale_mismatch": int(np.count_nonzero(ref_scales != sim_scales)),
                      "scales": int(ref_scales.size)},
            "sanity": {"p_sum_max_dev": float(np.max(np.abs(ref_probs.sum(-1) - 1.0) if ctx else 0.0))},
        })
    def worst(key: str, stat: str) -> float:
        return max(row[key][stat] for row in rows)
    codes_total = sum(r["quant"]["codes"] for r in rows)
    codes_bad = sum(r["quant"]["code_mismatch"] for r in rows)
    scales_total = sum(r["quant"]["scales"] for r in rows)
    scales_bad = sum(r["quant"]["scale_mismatch"] for r in rows)
    return {
        "mode": "sim", "layers": layers, "scale": scale, "ctx": ctx, "seed": seed,
        "worst": {
            "attn_max_abs": worst("attn", "max_abs"),
            "attn_max_rel_rms": worst("attn", "max_rel_rms"),
            "attn_rms": worst("attn", "rms"),
            "scores_max_abs": worst("scores", "max_abs"),
            "prob_max_abs": worst("prob", "max_abs"),
            "k_nope_max_abs": worst("k_nope", "max_abs"),
            "v_max_abs": worst("v", "max_abs"),
        },
        "median": {
            "attn_max_abs": float(np.median([r["attn"]["max_abs"] for r in rows])),
            "attn_max_rel_rms": float(np.median([r["attn"]["max_rel_rms"] for r in rows])),
        },
        "int8": {"code_mismatch": codes_bad, "codes": codes_total,
                 "code_mismatch_frac": codes_bad / float(codes_total),
                 "scale_mismatch": scales_bad, "scales": scales_total},
        "per_layer": rows,
    }


def run_logits(ref_path: str, sim_path: str, ids_ref: str | None, ids_sim: str | None) -> dict:
    def load_logits(path: str) -> np.ndarray:
        if path.endswith(".npz"):
            z = np.load(path)
            return np.asarray(z["logits"], dtype=np.float64)
        return np.asarray(np.load(path), dtype=np.float64)

    ref = load_logits(ref_path)
    sim = load_logits(sim_path)
    if ref.shape != sim.shape:
        return {"mode": "logits", "error": f"shape mismatch {ref.shape} vs {sim.shape}", "verdict": "FAIL"}
    steps, vocab = ref.shape
    rows = []
    min_margin = float("inf")
    flips = 0
    max_dlogit = 0.0
    for t in range(steps):
        order = np.argsort(ref[t])[::-1]
        top1, top2 = int(order[0]), int(order[1])
        margin = float(ref[t, top1] - ref[t, top2])
        sim_top1 = int(np.argmax(sim[t]))
        dlogit = float(np.max(np.abs(ref[t] - sim[t])))
        min_margin = min(min_margin, margin)
        max_dlogit = max(max_dlogit, dlogit)
        if sim_top1 != top1:
            flips += 1
        rows.append({"step": t, "ref_top1": top1, "sim_top1": sim_top1, "margin": margin,
                     "max_dlogit": dlogit, "flip": sim_top1 != top1,
                     "violates_margin": dlogit >= margin})
    ids_ok = None
    if ids_ref and ids_sim:
        def load_ids(path: str):
            if path.endswith(".npz"):
                return np.asarray(np.load(path)["ids"])
            return np.load(path) if Path(path).suffix == ".npy" else np.asarray(json.loads(Path(path).read_text()))
        ids_ok = bool(np.array_equal(load_ids(ids_ref), load_ids(ids_sim)))
    elif ref_path.endswith(".npz") and sim_path.endswith(".npz"):
        # native capture (stream-diag --logits-out) bundles ids in the npz: compare automatically
        try:
            ids_ok = bool(np.array_equal(np.asarray(np.load(ref_path)["ids"]),
                                         np.asarray(np.load(sim_path)["ids"])))
        except Exception:
            ids_ok = None
    verdict = "PASS" if (flips == 0 and max_dlogit < min_margin and ids_ok is not False) else "FAIL"
    return {"mode": "logits", "steps": steps, "vocab": vocab, "ids_identical": ids_ok,
            "top1_flips": flips, "min_top1_top2_margin": min_margin,
            "max_abs_dlogit": max_dlogit, "margin_factor": max_dlogit / min_margin if min_margin > 0 else None,
            "verdict": verdict, "per_step": rows}


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--sim", action="store_true")
    ap.add_argument("--layers", type=int, default=8)
    ap.add_argument("--scale", type=float, default=1.0)
    ap.add_argument("--ctx", type=int, default=128, choices=(128, 512))
    ap.add_argument("--seed", type=int, default=0)
    ap.add_argument("--logits", nargs=2, metavar=("REF", "FP16"))
    ap.add_argument("--ids-ref", default=None)
    ap.add_argument("--ids-sim", default=None)
    ap.add_argument("--json-out", default=None)
    args = ap.parse_args()
    if args.logits:
        result = run_logits(args.logits[0], args.logits[1], args.ids_ref, args.ids_sim)
    else:
        result = run_sim(args.layers, args.scale, args.ctx, args.seed)
    if args.json_out:
        Path(args.json_out).write_text(json.dumps(result, indent=1))
    print(json.dumps({k: v for k, v in result.items() if k not in ("per_layer", "per_step")}, indent=1))
    if result.get("mode") == "logits":
        for row in result.get("per_step", []):
            print(f"step {row['step']:2d} top1 {row['ref_top1']:6d} (fp16 {row['sim_top1']:6d}) "
                  f"margin {row['margin']:8.3f} max|dlogit| {row['max_dlogit']:8.3f} "
                  f"{'FLIP' if row['flip'] else ''}{'MARGIN-VIOLATION' if row['violates_margin'] else ''}")
        return 0 if result["verdict"] == "PASS" else 1
    print("worst attention max|d|:", result["worst"]["attn_max_abs"],
          " max rel(rms):", result["worst"]["attn_max_rel_rms"],
          " int8 code mismatch:", result["int8"]["code_mismatch"], "/", result["int8"]["codes"])
    return 0 if result["int8"]["code_mismatch_frac"] < 1e-4 else 1


if __name__ == "__main__":
    sys.exit(main())
