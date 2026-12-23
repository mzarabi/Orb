#!/bin/zsh
# Measures a running Vial against its budget (0.3% CPU idle, 40 MB). It counts the CPU time Vial actually
# used over the window (more reliable than top's sampled percentages) and its memory footprint.
# Start Vial first (make install) and leave the popover closed.
pid=$(pgrep -x Vial) || { echo "Vial isn't running"; exit 1; }
seconds=${1:-60}
cputime() { ps -o time= -p $pid | awk -F'[:.]' '{ print $1 * 60 + $2 + $3 / 100 }' }
echo "Measuring Vial (pid $pid) for ${seconds}s…"
before=$(cputime); sleep $seconds; after=$(cputime)
footprint=$(footprint $pid 2>/dev/null | sed -n 's/.*Footprint: \([0-9.]* [KMG]*B\).*/\1/p' | head -1)
awk -v a=$before -v b=$after -v s=$seconds -v m="$footprint" \
    'BEGIN { printf "CPU %.2f%% (budget 0.3%%), memory %s (budget 40 MB)\n", (b - a) / s * 100, m }'
