# Root cause: block-dump harness + PACK_CHECK both die with "usage of device CPU disallowed"

Seen in `/tmp/attn_dump_arm.log` (tier-2b block-dump arm, 2026-11-10 18:44) and earlier in the
FP16 gate capture with `ONPU_MLA_NPU_PACK_CHECK=1`:

```
File ".../run_attn_dump_arm.py", line 81, in _np
    return np.array(t.numpy(), ...)
File ".../tinygrad/tensor.py", line 342, in numpy
File ".../tinygrad/engine/jit.py", line 133, in __call__          <-- TinyJit worker/capture
File ".../tinygrad/llm/model.py", line 292, in __call__ -> _run   <-- @function context
File ".../tinygrad/function.py", line 64, in __call__
  with Context(ALLOW_DEVICE_USAGE=getenv("DEVICE_IN_FUNCTION_BUG", 0))
...
AssertionError: usage of device CPU disallowed   (tinygrad/device.py:31)
```

Root cause is **not** the dump logic and **not** the NPU: `Block._run` is a tinygrad
`@function`, so while the model graph is being built inside it,
`ALLOW_DEVICE_USAGE=0` (tinygrad/function.py:61). Any `.numpy()`/device open inside that context
raises `AssertionError: usage of device CPU disallowed`. The FP16 hook itself is fine — it only
calls CPU kernels/builds plans, never `.numpy()`. The debug taps (`run_attn_dump_arm._dump`,
`rockchip_mla_npu_pack._check_finite`) add `.numpy()` and therefore fail exactly there.

**Fix (debug-only, 1 line, precedent already in the tree):** temporarily re-enable device usage
around the debug read, exactly like `tinygrad/llm/kernels/amd.py:34`:

```python
from tinygrad.helpers import Context, ALLOW_DEVICE_USAGE
with Context(ALLOW_DEVICE_USAGE=1):
    arr = np.array(t.numpy(), dtype=np.float32, copy=True)
```

or, for a capture/replay-safe variant, stash the tensors during the block and materialise them
after the (eager/JIT) run has exited the `@function` context. Either works for the block-0/1/61
dump; the earlier "PACK_CHECK is eager-only" conclusion is the same root cause and would also be
fixable with the same wrapper (not needed for the frozen mint — the gate protocol already runs
captures without PACK_CHECK).

Consequence for task-27/tier-2b: the dump arm aborted before writing any block dump
(`/tmp/minicpm3-attn-dump/report.json` only). The skipped-layers localiser arms are unaffected
(they do not read tensors).
