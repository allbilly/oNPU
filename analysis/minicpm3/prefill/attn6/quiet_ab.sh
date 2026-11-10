#!/bin/bash
# Robust A/B under a shared box: interleave single runs and take the MIN per binary.
# Contention can only slow a run down, so min-of-many approximates the quiet time.
N=${N:-14}
declare -A best
for i in $(seq 1 $N); do
  for b in "$@"; do
    t=$(taskset -c 4-7 ./$b bench 0 128 2>/dev/null | grep -o "[0-9.]* ms/call" | awk '{print $1}')
    cur=${best[$b]}
    if [ -z "$cur" ] || (( $(echo "$t < $cur" | bc -l) )); then best[$b]=$t; fi
  done
done
for b in "$@"; do printf "%-12s min-of-%d = %s ms/call\n" $b $N ${best[$b]}; done
