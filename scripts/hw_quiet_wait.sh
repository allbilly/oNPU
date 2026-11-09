#!/usr/bin/env bash
# Block while the Lead owns the hardware for a benchmark.
# Teammates must call this before any CPU-heavy command (tests, compiles, model runs).
# The Lead creates /home/orangepi/oNPU/.hw-lock while a measurement is running.
LOCK=/home/orangepi/oNPU/.hw-lock
waited=0
while [ -e "$LOCK" ]; do
  if [ "$waited" -eq 0 ]; then echo "[hw_quiet_wait] hardware busy - waiting..." >&2; fi
  sleep 5; waited=$((waited+5))
  if [ "$waited" -gt 3600 ]; then echo "[hw_quiet_wait] timeout after 3600s" >&2; exit 1; fi
done
exit 0
