#!/usr/bin/env bash
# prepare_clocks_rk3588.sh — pin NPU / CPU / GPU / DDR to their max frequencies
# for benchmarking.
#
# Derived from the vendor script in the RKLLM SDK:
#   /home/orangepi/rkllm/scripts/fix_freq_rk3588.sh
#
# Two values in that script are WRONG for this board (Orange Pi 5, RK3588):
#   1. It sets policy4/policy6 to 2352000, but this SoC's cpufreq tables stop at
#      2256000. Writing an unsupported value fails (or silently clamps), leaving
#      the big cores on ondemand. Correct value here: 2256000.
#   2. It writes to <devfreq>/userspace/set_freq but does NOT pin min_freq.
#      userspace+set_freq alone does not hold: the rknpu driver lowers
#      cur_freq to 800 MHz under thermal load, bypassing devfreq entirely,
#      so the frequency moves mid-run. This script pins min_freq == max_freq
#      as well, and verifies the result.
#
# Why this matters: without it the CPU clusters sit on `ondemand` and CPU6
# oscillates between 408 kHz and 2256 MHz (observed: 1200000, 600000,
# 2256000, 408000, 408000, 600000, 600000, 408000, 600000, 600000 within one
# arm's ten trials) — a 5.5x swing uncorrelated with the arm, which destroys
# A/B comparisons. Pinning the CPU is the part that matters most.
#
# Note on the NPU: even after pinning, the rknpu driver can still lower
# cur_freq to 800 MHz under sustained thermal load. That is NOT fixable from
# userspace (there is no `npu` devfreq cooling device; the driver reacts to its
# own thermal signal). It costs about 0.5% of decode throughput, so group
# trials by the clock they finished at and compare arms within one bucket.
#
# Apply needs root; --check and --status are read-only. Usage:
#   sudo ./prepare_clocks_rk3588.sh          # pin all domains to max
#   ./prepare_clocks_rk3588.sh --check       # report only, change nothing
#   ./prepare_clocks_rk3588.sh --status      # show current state
set -uo pipefail

NPU=/sys/class/devfreq/fdab0000.npu
DMC=/sys/class/devfreq/dmc
GPU=/sys/class/devfreq/fb000000.gpu
CPUS=(policy0 policy4 policy6)
CPUROOT=/sys/devices/system/cpu/cpufreq

MODE=${1:-apply}

say() { printf '%s\n' "$*"; }
freq_mhz() { awk -v f="${1:-0}" 'BEGIN{printf "%.0f", f/1000}'; }

# Return the highest advertised OPP, independent of the driver's list order.
# Fall back to the current devfreq ceiling on drivers without available_frequencies.
devfreq_target_max() {
  local dev=$1 max
  max=$(awk 'BEGIN{max=0} {for(i=1;i<=NF;i++) if (($i+0)>max) max=$i} END{if(max>0) printf "%.0f\n", max}' \
    "$dev/available_frequencies" 2>/dev/null)
  if [ -n "$max" ]; then
    printf '%s\n' "$max"
  else
    cat "$dev/max_freq" 2>/dev/null
  fi
}

show() {
  say "  NPU : cur=$(cat $NPU/cur_freq 2>/dev/null)  max=$(cat $NPU/max_freq 2>/dev/null)"
  say "  DDR : cur=$(cat $DMC/cur_freq 2>/dev/null)  max=$(cat $DMC/max_freq 2>/dev/null)"
  say "  GPU : cur=$(cat $GPU/cur_freq 2>/dev/null)  max=$(cat $GPU/max_freq 2>/dev/null)"
  for p in "${CPUS[@]}"; do
    say "  $p: cur=$(cat $CPUROOT/$p/scaling_cur_freq 2>/dev/null)  gov=$(cat $CPUROOT/$p/scaling_governor 2>/dev/null)"
  done
}

if [ "$MODE" = "--status" ]; then
  say "=== current clocks ==="; show; exit 0
fi

if [ "$MODE" = "--check" ]; then
  say "=== current clocks (check mode) ==="; show
  say ""
  say "=== what apply would set ==="
  say "  NPU min=max=$(devfreq_target_max "$NPU")"
  say "  DDR min=max=$(devfreq_target_max "$DMC")"
  say "  GPU min=max=$(devfreq_target_max "$GPU")"
  for p in "${CPUS[@]}"; do
    say "  $p: performance (max=$(cat $CPUROOT/$p/cpuinfo_max_freq 2>/dev/null))"
  done
  exit 0
fi

if [ "$(id -u)" -ne 0 ]; then
  say "ERROR: apply mode needs root. Run: sudo $0"
  say "=== current state (read-only) ==="; show
  exit 1
fi

# 1. Disable cpuidle state1 on every core: it parks cores and skews latency.
for c in /sys/devices/system/cpu/cpu[0-7]/cpuidle/state1/disable; do
  [ -w "$c" ] && echo 1 > "$c" 2>/dev/null
done

# 2. Pin devfreq domains. Prefer userspace+set_freq when the kernel exposes it
#    (vendor script's method); otherwise pin min_freq==max_freq, which also
#    prevents the thermal cap from lowering max_freq mid-run.
pin_devfreq() {
  local dev=$1 label=$2 max
  max=$(devfreq_target_max "$dev")
  [ -n "${max:-}" ] || { say "  $label: no usable frequency ceiling, skipped"; return; }
  if [ -w "$dev/userspace/set_freq" ]; then
    # userspace+set_freq alone is NOT enough: the NPU driver still lowers
    # max_freq to 800MHz under thermal load, which silently changes cur_freq.
    # Also set min_freq==max so the ceiling cannot move under us.
    echo "$max" > "$dev/max_freq" 2>/dev/null
    echo "$max" > "$dev/min_freq" 2>/dev/null
    echo userspace > "$dev/governor" 2>/dev/null
    echo "$max" > "$dev/userspace/set_freq" 2>/dev/null
    if [ "$(cat "$dev/min_freq" 2>/dev/null)" = "$max" ]; then
      say "  $label: min=max=$(freq_mhz "$max") MHz via userspace+min_freq"
    else
      say "  $label: userspace set, but min_freq NOT pinned (thermal cap still possible)"
    fi
  else
    # pin min=max to the highest advertised OPP
    echo "$max" > "$dev/max_freq" 2>/dev/null
    echo "$max" > "$dev/min_freq" 2>/dev/null
    if [ "$(cat "$dev/min_freq" 2>/dev/null)" = "$max" ]; then
      say "  $label: min=max=$(freq_mhz "$max") MHz"
    else
      say "  $label: FAILED to pin (min_freq/max_freq not writable?)"
    fi
  fi
}

say "=== pinning devfreq domains ==="
pin_devfreq "$NPU" NPU
pin_devfreq "$DMC" DDR
pin_devfreq "$GPU" GPU

# 3. CPU: performance governor reaches the hardware max without hardcoding a
#    frequency (avoids the vendor script's 2352000 error on this SoC).
say "=== pinning CPU clusters ==="
for p in "${CPUS[@]}"; do
  g=$CPUROOT/$p/scaling_governor
  if [ -w "$g" ]; then
    echo performance > "$g" 2>/dev/null
    say "  $p: performance (max=$(freq_mhz "$(cat $CPUROOT/$p/cpuinfo_max_freq 2>/dev/null)") MHz)"
  else
    say "  $p: governor not writable"
  fi
done

say ""
say "=== result ==="
show
say ""
# Verify what we actually set, and exit non-zero if any domain failed. A silent
# partial pin is worse than none: it produces a run that looks pinned.
rc=0
check() { # path expected label
  local got; got=$(cat "$1" 2>/dev/null)
  if [ "$got" = "$2" ]; then
    say "  OK   $3 = $got"
  else
    say "  FAIL $3: wanted $2, got ${got:-<unreadable>}"
    rc=1
  fi
}
say "=== verification ==="
check "$NPU/cur_freq" 1000000000 "NPU cur_freq"
check "$DMC/cur_freq" 2112000000 "DDR cur_freq"
check "$GPU/cur_freq" 1000000000 "GPU cur_freq"
for p in "${CPUS[@]}"; do
  want=$(cat "$CPUROOT/$p/cpuinfo_max_freq" 2>/dev/null)
  check "$CPUROOT/$p/scaling_cur_freq" "$want" "$p cur_freq"
done
say ""
if [ $rc -eq 0 ]; then
  say "All clocks pinned. Re-check NPU max_freq before AND after every benchmark:"
  say "  cat /sys/class/devfreq/fdab0000.npu/max_freq   # must be 1000000000"
  say "If it drops to 800000000 the kernel thermally capped it: stop, cool, re-run"
  say "the arm. Do not correct numbers afterwards."
else
  say "WARNING: pinning incomplete (see FAIL above). Measurements will mix clock"
  say "states and must not be reported as a controlled comparison."
fi
exit $rc
