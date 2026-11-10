#!/usr/bin/env bash
# Canonical post-window validation for the stream-diag MLA-NPU-attention half.
# Writes a self-binding log: test-file sha256 + exact command + tree digest + pytest summary.
#
# Requires an EXPLICIT launch acknowledgement, because the Lead's hardware window is sometimes
# active while /home/orangepi/oNPU/.hw-lock is absent (verifier finding 2026-11-10):
#   WINDOW_CLOSED=1 logs/run_canonical_validation.sh
# only after the Lead's "window closed" message has actually arrived. The .hw-lock check is kept
# as an additional guard.
set -u
TREE=/home/orangepi/tg-exp-mlaproj
PY=/home/orangepi/tinygrad/.venv/bin/python
OUT=/home/orangepi/oNPU/analysis/minicpm3/prefill/attn-npu/wiring/stream/logs/tests.log
TESTF="$TREE/test/runtime/test_rockchip_mla_npu_pack.py"
TEST_SHA=$(sha256sum "$TESTF" | cut -d' ' -f1)
FILES=(
  tinygrad/runtime/support/rockchip_mla_npu_pack.py
  tinygrad/runtime/support/rockchip_mla_npu_pack.c
  tinygrad/llm/kernels/rockchip.py
  tinygrad/runtime/ops_rockchip.py
  tinygrad/llm/kernels/rockchip_replay.py
  test/runtime/test_rockchip_mla_npu_pack.py
  test/runtime/bench_rockchip_mla_npu_pack.py
)
if [ "${WINDOW_CLOSED:-0}" != "1" ]; then
  echo "REFUSING: set WINDOW_CLOSED=1 only after the Lead's 'window closed' message has arrived" >&2; exit 2
fi
if [ -e /home/orangepi/oNPU/.hw-lock ]; then
  echo "REFUSING: hardware window is active (.hw-lock present)" >&2; exit 1
fi
cd "$TREE" || exit 1
# digest = sha256 over the sorted lines of `sha256sum <7 canonical files>` (deterministic either way)
TREE_DIGEST=$(for f in "${FILES[@]}"; do sha256sum "$f"; done | sort | sha256sum | cut -d' ' -f1)
# -n4 rather than the repo default -n12: the pool test starts 5 workers pinned to CPU5-7, so a
# modest xdist count keeps this evidence run clean; correctness is unaffected by parallelism.
CMD="DEV=CPU ROCKCHIP_TEST=0 OPENBLAS_NUM_THREADS=1 PYTHONPATH=$TREE $PY -m pytest -q -n4 test/runtime/test_rockchip_mla_npu_pack.py test/runtime/test_rockchip_grouped.py test/runtime/test_rockchip_dynamic.py test/models/test_mla_npu_projection_prefill.py"
{
  echo "=== stream-diag canonical validation ==="
  echo "date:          $(date -Iseconds)"
  echo "window_ack:    WINDOW_CLOSED=1 (Lead message received; .hw-lock absent)"
  echo "tree:          $TREE"
  echo "tree_digest:   $TREE_DIGEST"
  echo "tree_digest_rule: sha256 of the sorted 'sha256sum' list over the 7 canonical files below"
  for f in "${FILES[@]}"; do echo "  file: $(sha256sum "$f")  ($(stat -c %s "$f") B)"; done
  echo "test_file:     $TESTF"
  echo "test_sha256:   $TEST_SHA  ($(stat -c %s "$TESTF") B)"
  echo "test_file_role: canonical-updated (DEFERRED; mint keeps frozen f457bf81 until Lead approves)"
  echo "manifest_pin_required: $TEST_SHA"
  echo "command:       $CMD"
  echo "--- pytest ---"
} > "$OUT"
eval "$CMD" 2>&1 | tee -a "$OUT"
rc=${PIPESTATUS[0]}
echo "pytest_rc: $rc" | tee -a "$OUT"
{
  echo "--- bench (serial-only; pool effect is measured in-graph by the hardware arm) ---"
} >> "$OUT"
DEV=CPU PYTHONPATH="$TREE" "$PY" test/runtime/bench_rockchip_mla_npu_pack.py 2>&1 | tee -a "$OUT"
exit "$rc"
