#!/usr/bin/env python3
"""Run a command, capture combined output to a log, report exact peak RSS via getrusage."""
import resource, subprocess, sys, time, json

log, meta = sys.argv[1], sys.argv[2]
cmd = sys.argv[3:]

t0 = time.time()
with open(log, "wb") as f:
    p = subprocess.Popen(cmd, stdout=f, stderr=subprocess.STDOUT)
    p.wait()
rc = p.returncode
wall = time.time() - t0
ru = resource.getrusage(resource.RUSAGE_CHILDREN)
rec = {"cmd": cmd, "exit": rc, "wall_s": round(wall, 2),
       "peak_rss_mb": round(ru.ru_maxrss / 1024.0, 1)}
with open(meta, "w") as f:
    json.dump(rec, f, indent=1)
print(json.dumps(rec))
