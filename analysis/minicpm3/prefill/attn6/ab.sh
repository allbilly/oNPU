#!/bin/bash
# interleaved A/B/A/B, min-of-7 x 20 per run, 3 rounds
for round in 1 2 3; do
  for b in "$@"; do
    printf "r%s %-8s " $round $b
    taskset -c 4-7 ./$b bench 0 128 2>/dev/null | grep "ms/call"
  done
  echo
done
