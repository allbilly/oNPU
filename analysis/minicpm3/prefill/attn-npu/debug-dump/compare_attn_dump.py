#!/usr/bin/env python3
"""Task-27 compare: per-block FP16 NPU attention stages vs the exact FP32 CPU reference.

Usage: python3 compare_attn_dump.py --dir /tmp/minicpm3-attn-dump [--blocks 0,1] [--json-out out.json]

Reports per stage: max|diff|, max relative, RMS relative; per-head and per-row tables for the
final context; the H1-a expansion-orientation check (k_nope vs c_kv@W_kb, v_exp vs c_kv@W_vb^T);
P-vs-exact-softmax(NPU scores) isolation (softmax/mask bug) and scores-vs-absorbed-FP32 isolation
(QK matmul/layout bug); and a HEALTHY / OUTLIER verdict against the fp16-class signature
(relative RMS ~1e-3, no per-head or per-row O(1) outlier).
"""
from __future__ import annotations
import argparse, json
from pathlib import Path

import numpy as np

HEADS, CAP, NOPE, ROPE, VDIM, LATENT = 40, 128, 64, 32, 64, 256
QKD, QK_SCALE = 96, np.float32(1.0 / np.sqrt(96.0))
POLY = tuple(np.float32(v) for v in (0.00015359208919107914, 0.0013392627006396651,
                                     0.009618384763598442, 0.055503472685813904,
                                     0.24022644758224487, 0.6931471824645996, 1.0))
HEALTHY_REL_RMS = 3e-3      # fp16 operand rounding class for the stage comparisons
O1_ABS = 1.0                # an O(1) absolute error on O(1)-scale context values
F16_STAGES = ('qa', 'ka', 'va', 'prob', 'k_nope', 'v_exp')


def load(directory: Path, block: int, tag: str) -> np.ndarray | None:
  path = directory / f'block{block}_{tag}.npy'
  return np.load(path) if path.is_file() else None


def metrics(got: np.ndarray, want: np.ndarray) -> dict[str, float]:
  """max|diff|, relative metrics with a reference-RMS floor (no blow-up on near-zero refs)."""
  got = got.astype(np.float64); want = want.astype(np.float64)
  diff = np.abs(got - want)
  ref_rms = float(np.sqrt(np.mean(want ** 2))) if diff.size else 0.0
  floor = max(ref_rms * 1e-2, 1e-8)
  scale = np.maximum(np.abs(want), floor)
  rms = float(np.sqrt(np.mean(diff ** 2))) if diff.size else 0.0
  return {'max_abs': float(diff.max()) if diff.size else 0.0,
          'max_rel': float((diff / scale).max()) if diff.size else 0.0,
          'rms': rms,
          'rms_ratio': rms / max(ref_rms, 1e-8),
          'rms_rel': float(np.sqrt(np.mean((diff / scale) ** 2))) if diff.size else 0.0,
          'ref_rms': ref_rms}


_FAST_ABS_LIMIT = 0x42fa0000  # 125.0f bits: the shipped kernel switches to its checked slow path


def _exp2_slow(x: np.ndarray) -> np.ndarray:
  """`rockchip_exp2_slow`: checked range/NaN path (|x| >= 125, +-inf, NaN)."""
  x = np.asarray(x, dtype=np.float32)
  nan, inf = x != x, np.isinf(x)
  safe = np.where(inf | nan, np.float32(0.0), x)
  q = np.trunc(safe + np.where(safe < 0, np.float32(-0.5), np.float32(0.5))).astype(np.int32)
  q1 = q >> 1
  s = np.float32(safe - q.astype(np.float32))
  y = POLY[0]
  for c in POLY[1:]: y = np.float32(y * s + c)
  with np.errstate(over='ignore', invalid='ignore', under='ignore'):
    y = np.float32(y * ((q1 + 127) << 23).astype(np.int32).view(np.float32))
    y = np.float32(y * ((q - q1 + 127) << 23).astype(np.int32).view(np.float32))
  y = np.where(x >= np.float32(128.0), np.float32(np.inf), y)
  y = np.where(x < np.float32(-150.0), np.float32(0.0), y)
  return np.where(nan, np.float32(np.nan), y).astype(np.float32)


def exp2v(x: np.ndarray) -> np.ndarray:
  """`rockchip_exp2_vector` semantics: fast path for |x|<125, guarded slow path otherwise.

  The unguarded fast path overflows/wraps for the large block-0 logits (stream-diag observed a
  spurious NaN in prob-vs-exact-softmax); this mirrors the shipped two-path kernel instead.
  """
  x = np.asarray(x, dtype=np.float32)
  mag = (x.copy().view(np.int32) & np.int32(0x7fffffff)).astype(np.int64)
  if x.size and int(mag.max()) >= _FAST_ABS_LIMIT: return _exp2_slow(x)
  q = np.trunc(x + np.where(x < 0, np.float32(-0.5), np.float32(0.5))).astype(np.int32)
  s = np.float32(x - q.astype(np.float32))
  y = POLY[0]
  for c in POLY[1:]: y = np.float32(y * s + c)
  bits = (y.view(np.int32).astype(np.int64) + q.astype(np.int64) * 0x800000).astype(np.uint32)
  return bits.view(np.float32).astype(np.float32)


def exact_softmax_from_npu_scores(scores: np.ndarray, rows: int = CAP) -> np.ndarray:
  """Shipped `mla_qk_softmax_part` order applied to the raw NPU QK scores (start=0)."""
  sc = np.asarray(scores, dtype=np.float32) * QK_SCALE
  out = np.zeros((HEADS, rows, sc.shape[-1]), dtype=np.float32)
  for h in range(HEADS):
    for r in range(rows):
      end = r + 1
      s = np.array(sc[h, r, :end], dtype=np.float32)
      maximum = np.float32(-np.inf)
      for k in range(end):
        if maximum < s[k]: maximum = s[k]
      e = np.empty(end, dtype=np.float32); acc = np.float32(0.0); k = 0
      while k + 4 <= end:
        ev = exp2v((s[k:k + 4] - maximum) * np.float32(1.4426950216293335))
        e[k:k + 4] = ev
        acc = np.float32(acc + ev[0]); acc = np.float32(acc + ev[1])
        acc = np.float32(acc + ev[2]); acc = np.float32(acc + ev[3]); k += 4
      while k < end:
        ev = exp2v(np.full(4, np.float32((s[k] - maximum) * np.float32(1.4426950216293335)), np.float32))
        e[k] = ev[0]; acc = np.float32(acc + ev[0]); k += 1
      out[h, r, :end] = (e / acc).astype(np.float32)
  return out


def _slice_table(g: np.ndarray, w: np.ndarray, count: int) -> list[tuple[int, float, float, float]]:
  """(index, rms_ratio, max_abs, max_abs/rms(ref slice)) per head/row."""
  out = []
  for index in range(count):
    diff = g[index] - w[index]
    ref_rms = float(np.sqrt(np.mean(w[index] ** 2)))
    max_abs = float(np.abs(diff).max())
    out.append((index, float(np.sqrt(np.mean(diff ** 2))) / max(ref_rms, 1e-8), max_abs,
                max_abs / max(ref_rms, 1e-8)))
  return out


def _table_dict(table: list[tuple[int, float, float, float]]) -> dict[int, dict[str, float]]:
  """A1 contract: {head|row: {rms_ratio, max_abs, max_rel_to_slice_rms}}."""
  return {int(index): {'rms_ratio': float(ratio), 'max_abs': float(max_abs),
                       'max_rel_to_slice_rms': float(rel_max)} for index, ratio, max_abs, rel_max in table}


def per_head_table(got: np.ndarray, want: np.ndarray, axis_heads: int) -> dict[int, dict[str, float]]:
  return _table_dict(_slice_table(np.moveaxis(got.astype(np.float64), axis_heads, 0).reshape(HEADS, -1),
                                  np.moveaxis(want.astype(np.float64), axis_heads, 0).reshape(HEADS, -1), HEADS))


def per_row_table(got: np.ndarray, want: np.ndarray) -> dict[int, dict[str, float]]:
  return _table_dict(_slice_table(got.astype(np.float64).reshape(got.shape[0], -1),
                                  want.astype(np.float64).reshape(want.shape[0], -1), got.shape[0]))


def compare_block(directory: Path, block: int) -> dict:
  result: dict = {'block': block, 'verdict': 'HEALTHY', 'decisive': False, 'flags': [], 'stages': {}}
  stage_pairs = [('k_nope', 'ref_k_nope'), ('v_exp', 'ref_v_exp'),
                 ('scores', 'ref_scores'), ('prob', 'ref_prob'), ('ctx', 'ref_ctx_heads'),
                 ('ctx_npu', 'ref_ctx')]
  for got_tag, want_tag in stage_pairs:
    got, want = load(directory, block, got_tag), load(directory, block, want_tag)
    if got is None or want is None:
      result['flags'].append(f'missing {got_tag}/{want_tag}')
      continue
    if got.size != want.size:
      result['flags'].append(f'{got_tag}: shape {got.shape} vs {want.shape}')
      continue
    result['stages'][f'{got_tag}_vs_{want_tag}'] = metrics(got, want)
  # H1-a: expansion orientation + magnitude, per head
  for tag, ref in (('k_nope', 'ref_k_nope'), ('v_exp', 'ref_v_exp')):
    got, want = load(directory, block, tag), load(directory, block, ref)
    if got is not None and want is not None and got.shape == want.shape:
      table = per_head_table(got, want, 0)
      result[f'{tag}_per_head'] = table
      worst_head, worst = max(table.items(), key=lambda kv: kv[1]['rms_ratio'])
      if worst['rms_ratio'] > 5e-2:
        result['decisive'] = True
        result['flags'].append(f'{tag} ORIENTATION/LAYOUT: head {worst_head} rms_ratio {worst["rms_ratio"]:.2e} '
                               f'max_abs {worst["max_abs"]:.2e}')
  # P vs exact softmax of the NPU scores: isolates the softmax/mask implementation
  npu_scores, npu_prob = load(directory, block, 'scores'), load(directory, block, 'prob')
  if npu_scores is not None and npu_prob is not None:
    exact = exact_softmax_from_npu_scores(npu_scores.reshape(HEADS, CAP, -1)).astype(np.float32)
    result['stages']['prob_vs_exact_softmax_of_npu_scores'] = metrics(npu_prob, exact)
    exact_f16 = exact.astype(np.float16).astype(np.float32)
    result['stages']['prob_vs_exact_softmax_fp16_round'] = metrics(npu_prob, exact_f16)
    m = result['stages']['prob_vs_exact_softmax_of_npu_scores']
    diff_rows = np.abs(npu_prob.astype(np.float32) - exact.astype(np.float32)).reshape(HEADS, CAP, -1).max(axis=(0, 2))
    top = np.argsort(diff_rows)[::-1][:5]
    result['prob_vs_softmax_max_abs_by_row'] = [{'row': int(r), 'max_abs': float(diff_rows[r])} for r in top]
    if m['max_abs'] > 2e-2:
      result['decisive'] = True
      result['flags'].append(f"SOFTMAX/MASK: prob vs exact-softmax(NPU scores) max_abs={m['max_abs']:.2e}; "
                             f"worst rows {[t['row'] for t in result['prob_vs_softmax_max_abs_by_row'][:3]]}")
  result.setdefault('decisive', False)
  # Pack/plan layout certification from the dumps alone: scores == qa @ K^T, ctx == prob @ V^T.
  # These hold even when the hook inputs / CPU reference are missing, so they certify the device
  # QK/PV plans and the pack layouts with no additional hardware (stream-diag's A1 device evidence).
  def _deblock_ka(ka: np.ndarray) -> np.ndarray:
    return ka.reshape(HEADS, CAP // 16, 3, 16, 32).transpose(0, 1, 3, 2, 4).reshape(HEADS, CAP, QKD)
  def _deblock_va(va: np.ndarray) -> np.ndarray:
    return va.reshape(HEADS, VDIM // 16, 4, 16, 32).transpose(0, 1, 3, 2, 4).reshape(HEADS, VDIM, CAP)
  qa, ka, va = load(directory, block, 'qa'), load(directory, block, 'ka'), load(directory, block, 'va')
  prob, ctx, npu_scores = load(directory, block, 'prob'), load(directory, block, 'ctx'), load(directory, block, 'scores')
  if qa is not None and ka is not None and npu_scores is not None:
    try:
      recomputed = np.matmul(qa.astype(np.float64), _deblock_ka(ka).astype(np.float64).transpose(0, 2, 1))
      m = metrics(recomputed.astype(np.float32), npu_scores)
      result['stages']['scores_vs_qa_ka_recompute'] = m
      if m['rms_ratio'] > 1e-2:
        result['decisive'] = True
        result['flags'].append(f"QK PLAN/LAYOUT: scores vs qa@deblock(ka)^T rms_ratio={m['rms_ratio']:.2e}")
    except Exception as exc:  # noqa: BLE001
      result['flags'].append(f'scores recompute failed: {exc}')
  if prob is not None and va is not None and ctx is not None:
    try:
      recomputed = np.matmul(prob.astype(np.float64), _deblock_va(va).astype(np.float64).transpose(0, 2, 1))
      m = metrics(recomputed.astype(np.float32), ctx)
      result['stages']['ctx_vs_prob_va_recompute'] = m
      if m['rms_ratio'] > 1e-2:
        result['decisive'] = True
        result['flags'].append(f"PV PLAN/LAYOUT: ctx vs prob@deblock(va)^T rms_ratio={m['rms_ratio']:.2e}")
    except Exception as exc:  # noqa: BLE001
      result['flags'].append(f'ctx recompute failed: {exc}')
  # final context: healthy signature + per-head/per-row outliers
  ctx_npu, ctx_ref = load(directory, block, 'ctx_npu'), load(directory, block, 'ref_ctx')
  if ctx_npu is not None and ctx_ref is not None:
    m = metrics(ctx_npu, ctx_ref)
    result['stages']['ctx_npu_vs_ref_ctx'] = m
    result['ctx_rms'] = m['rms']
    result['ctx_per_head'] = per_head_table(ctx_npu.reshape(CAP, HEADS, VDIM), ctx_ref.reshape(CAP, HEADS, VDIM), 1)
    result['ctx_per_row'] = per_row_table(ctx_npu, ctx_ref)
    heads = np.array([v['rms_ratio'] for v in result['ctx_per_head'].values()])
    rows = np.array([v['rms_ratio'] for v in result['ctx_per_row'].values()])
    if m['max_abs'] > O1_ABS or m['rms_ratio'] > HEALTHY_REL_RMS:
      result['decisive'] = True
      result['flags'].append(f"CONTEXT: max_abs={m['max_abs']:.2e} rms/ref_rms={m['rms_ratio']:.2e} (healthy < {HEALTHY_REL_RMS:.0e})")
    head_ratios = np.array([v['rms_ratio'] for v in result['ctx_per_head'].values()]) if result.get('ctx_per_head') else np.zeros(0)
    row_ratios = np.array([v['rms_ratio'] for v in result['ctx_per_row'].values()]) if result.get('ctx_per_row') else np.zeros(0)
    if head_ratios.size and head_ratios.max() > max(10 * np.median(head_ratios), 5e-2):
      result['decisive'] = True
      result['flags'].append(f'PER-HEAD outlier: worst head rms_ratio {head_ratios.max():.2e} vs median {np.median(head_ratios):.2e}')
    if row_ratios.size and row_ratios.max() > max(10 * np.median(row_ratios), 5e-2):
      result['decisive'] = True
      result['flags'].append(f'PER-ROW outlier: worst row rms_ratio {row_ratios.max():.2e} vs median {np.median(row_ratios):.2e}')
  elif npu_scores is not None:
    result['flags'].append('ctx dumps missing (ctx_npu/ref_ctx)')
  result['verdict'] = 'OUTLIER' if result.get('decisive') else 'HEALTHY'
  return result


def main() -> int:
  ap = argparse.ArgumentParser()
  ap.add_argument('--dir', required=True)
  ap.add_argument('--blocks', default=None, help='comma list; default every block found in the dir')
  ap.add_argument('--json-out', default=None)
  ap.add_argument('--per-table', action='store_true', help='print every per-head/per-row value')
  args = ap.parse_args()
  directory = Path(args.dir)
  if not directory.is_dir(): print(f'missing dump dir {directory}'); return 2
  blocks = sorted({int(p.name.split("_")[0][len("block"):]) for p in directory.glob('block*_meta.json')}) \
    if args.blocks is None else [int(b) for b in args.blocks.split(',') if b.strip()]
  if not blocks: print(f'no block*_meta.json in {directory}'); return 2
  report = {'dir': str(directory), 'blocks': []}
  healthy = True
  for block in blocks:
    result = compare_block(directory, block)
    report['blocks'].append(result)
    print(f'\n=== block {block}: {result["verdict"]}')
    print(f"{'stage':42s} {'max_abs':>10s} {'max_rel':>10s} {'rms':>10s} {'rms/ref_rms':>11s} {'ref_rms':>10s}")
    for name, m in result['stages'].items():
      print(f'{name:42s} {m["max_abs"]:10.2e} {m["max_rel"]:10.2e} {m["rms"]:10.2e} {m["rms_ratio"]:11.2e} {m["ref_rms"]:10.2e}')
    for key in ('k_nope_per_head', 'v_exp_per_head'):
      if key in result:
        worst_head, worst = max(result[key].items(), key=lambda kv: kv[1]['rms_ratio'])
        print(f'{key:42s} worst head {worst_head:2d} rms_ratio={worst["rms_ratio"]:.2e} max_abs={worst["max_abs"]:.2e}')
    if 'ctx_per_head' in result:
      table = sorted(result['ctx_per_head'].items(), key=lambda kv: -kv[1]['rms_ratio'])[:5]
      print('ctx per-head worst:', ', '.join(f'head{h}: rms_ratio {v["rms_ratio"]:.2e}' for h, v in table))
      table = sorted(result['ctx_per_row'].items(), key=lambda kv: -kv[1]['rms_ratio'])[:5]
      print('ctx per-row worst: ', ', '.join(f'row{r}: rms_ratio {v["rms_ratio"]:.2e}' for r, v in table))
      if args.per_table:
        print('  per-head:', [(h, f'{v["rms_ratio"]:.2e}') for h, v in result['ctx_per_head'].items()])
        print('  per-row:', [(r, f'{v["rms_ratio"]:.2e}') for r, v in result['ctx_per_row'].items()])
    if 'prob_vs_softmax_max_abs_by_row' in result:
      print('prob-vs-softmax worst rows:', [(t['row'], f'{t["max_abs"]:.2e}') for t in result['prob_vs_softmax_max_abs_by_row']])
    for flag in result['flags']: print('  FLAG:', flag)
    result['verdict'] = 'OUTLIER' if result.get('decisive') else 'HEALTHY'
    print(f'  block verdict: {result["verdict"]}')
    healthy = healthy and result['verdict'] == 'HEALTHY'
  report['verdict'] = 'HEALTHY' if healthy else 'OUTLIER'
  print(f"\nOVERALL: {report['verdict']}  (healthy signature: fp16-class ~1e-3 rms_rel, no O(1)/per-head outlier)")
  # ---- cross-block summary: wiring bug vs precision-limited compounding ----
  summary, rationale = [], []
  for result in report['blocks']:
    ctx = result['stages'].get('ctx_npu_vs_ref_ctx', {})
    flags = result.get('flags', [])
    row_ratios = [v['rms_ratio'] for v in result.get('ctx_per_row', {}).values()]
    head_ratios = [v['rms_ratio'] for v in result.get('ctx_per_head', {}).values()]
    summary.append({'block': result['block'], 'verdict': result['verdict'],
                    'ctx_rms_ratio': ctx.get('rms_ratio'), 'ctx_max_abs': ctx.get('max_abs'),
                    'ctx_ref_rms': ctx.get('ref_rms'), 'ctx_rms': ctx.get('rms'),
                    'ctx_per_row_max_ratio': float(max(row_ratios)) if row_ratios else None,
                    'ctx_per_row_median_ratio': float(sorted(row_ratios)[len(row_ratios)//2]) if row_ratios else None,
                    'ctx_per_head_max_ratio': float(max(head_ratios)) if head_ratios else None,
                    'ctx_per_head_median_ratio': float(sorted(head_ratios)[len(head_ratios)//2]) if head_ratios else None,
                    'k_nope_max_abs': result['stages'].get('k_nope_vs_ref_k_nope', {}).get('max_abs'),
                    'v_exp_max_abs': result['stages'].get('v_exp_vs_ref_v_exp', {}).get('max_abs'),
                    'scores_max_abs': result['stages'].get('scores_vs_ref_scores', {}).get('max_abs'),
                    'prob_vs_softmax_max_abs': result['stages'].get('prob_vs_exact_softmax_of_npu_scores', {}).get('max_abs'),
                    'flags': flags})
  print('\nCROSS-BLOCK SUMMARY')
  print(f"{'block':>5s} {'verdict':>8s} {'ctx rms/ref':>12s} {'ctx max_abs':>12s} {'k_nope max':>11s} {'v_exp max':>10s} {'scores max':>11s} {'prob/softmax':>13s}")
  for row in summary:
    def fmt(value):
      return 'n/a' if value is None else f'{value:.2e}'
    print(f"{row['block']:5d} {row['verdict']:>8s} {fmt(row['ctx_rms_ratio']):>12s} {fmt(row['ctx_max_abs']):>12s} "
          f"{fmt(row['k_nope_max_abs']):>11s} {fmt(row['v_exp_max_abs']):>10s} {fmt(row['scores_max_abs']):>11s} "
          f"{fmt(row['prob_vs_softmax_max_abs']):>13s}")
  ratios = [(row['block'], row['ctx_rms_ratio']) for row in summary if row['ctx_rms_ratio'] is not None]
  if ratios:
    values = [v for _, v in ratios]
    if max(values) > 5e-2:
      rationale.append(f'per-block ctx error up to {max(values):.2e} (">5e-2") => a wiring/stage bug is present, see stage flags')
    elif max(values) <= HEALTHY_REL_RMS:
      rationale.append(f'all sampled blocks are fp16-class (ctx rms/ref_rms <= {HEALTHY_REL_RMS:.0e}); '
                       'if the model still degenerates this is precision-limited compounding, not a single wiring fault')
    else:
      rationale.append(f'per-block ctx error {min(values):.2e}..{max(values):.2e} is between fp16-class and O(1); inspect the flagged stage')
    if len(ratios) > 1:
      ordered = sorted(ratios)
      first, last = ordered[0][1], ordered[-1][1]
      rationale.append(f'block order test: block {ordered[0][0]} {first:.2e} -> block {ordered[-1][0]} {last:.2e} '
                       + ('(no monotone growth in the sampled blocks)' if last <= 3 * max(first, 1e-9)
                          else '(growth with depth: per-block error is amplified by the run-up)'))
  # block0-vs-latest comparison: constant per-block injection vs growth (compounding)
  with_rows = [(row['block'], row.get('ctx_per_row_max_ratio'), row.get('ctx_per_head_max_ratio'))
               for row in summary if row.get('ctx_per_row_max_ratio') is not None]
  if len(with_rows) > 1:
    first_b, first_row, first_head = with_rows[0]
    last_b, last_row, last_head = with_rows[-1]
    rationale.append(f'per-row/head worst: block {first_b} row {first_row:.2e} head {first_head:.2e} -> '
                     f'block {last_b} row {last_row:.2e} head {last_head:.2e} '
                     + ('(no growth: per-block error is roughly constant)' if last_row <= 3 * max(first_row, 1e-9)
                        else '(growth with depth: per-block error is amplified by the run-up)'))
    print(f"per-row/head worst: block {first_b}: row {first_row:.2e} head {first_head:.2e} ; "
          f"block {last_b}: row {last_row:.2e} head {last_head:.2e}")
  for line in rationale: print('RATIONALE:', line)
  report['cross_block'] = {'blocks': summary, 'rationale': rationale}
  if args.json_out: Path(args.json_out).write_text(json.dumps(report, indent=2, sort_keys=True) + '\n')
  return 0 if healthy else 1


if __name__ == '__main__':
  raise SystemExit(main())
