"""Pre-warm the .rkllm page cache and verify the read rate.

Exit 0 = cached (fast), 7 = still cold. A cold checkpoint causes the ~95 s warmup that
contaminated an earlier cohort, so callers must abort on 7.
"""
import os, sys, time
f = sys.argv[1]
t0 = time.perf_counter()
with open(f, 'rb') as fh:
    while fh.read(16 << 20):
        pass
dt = time.perf_counter() - t0
gb = os.path.getsize(f) / 1e9
rate = gb / dt
print(f'  PREWARM {gb:.2f} GB at {rate:.1f} GB/s', flush=True)
raise SystemExit(0 if rate > 2.5 else 7)
