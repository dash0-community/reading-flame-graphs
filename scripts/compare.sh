#!/bin/sh
# Profile the program before and after one change, on the same workload, and
# compare the two profiles. The baseline runs twice, so the run-to-run
# variation is visible next to the change.
set -eu
out=/out/compare
mkdir -p "$out"
cd "$out"
rm -f ./*.data* ./*.folded ./*.svg

requests=1500

# Same event, same frequency, same request count for every run. Only the
# binary differs: /opt/cached/bin/checkout compiles the pattern once.
record() {
    name=$1; bin=$2
    echo "Recording $name ($bin, $requests requests)..."
    perf record -e cpu-clock -F 99 -g --all-user -o "$name.data" -- "$bin" "$requests" > /dev/null
    perf script -i "$name.data" -F comm,pid,tid,time,event,ip,sym,dso \
      | stackcollapse-perf.pl > "$name.folded"
}

record baseline checkout
record baseline-repeat checkout
record comparison /opt/cached/bin/checkout

# Each profile on its own, for side-by-side viewing.
flamegraph.pl --hash --title "baseline" baseline.folded > baseline.svg
flamegraph.pl --hash --title "comparison: pattern cached" comparison.folded > comparison.svg

# Differential flame graphs. Widths come from the second file, and colors from
# the change in each frame's samples: red grew, blue shrank.
difffolded.pl baseline.folded comparison.folded \
  | flamegraph.pl --title "diff: baseline -> comparison (sample counts)" > diff.svg

# -n scales the baseline's counts so both profiles have the same total. The
# graph then compares shares, not samples.
difffolded.pl -n baseline.folded comparison.folded \
  | flamegraph.pl --title "diff, normalized with -n (shares)" > diff-normalized.svg

# A frame that disappeared has no width in the comparison, so it isn't drawn
# above. Swapping the inputs and negating the colors draws the baseline's
# shape instead, so removed code shows up (blue: will shrink).
difffolded.pl comparison.folded baseline.folded \
  | flamegraph.pl --negate --title "diff on the baseline's shape (negated)" > diff-negated.svg

echo
/demo/scripts/self-time.sh baseline.folded baseline-repeat.folded comparison.folded
echo
echo "Wrote: $(ls "$out" | tr '\n' ' ')"

chown -R "$(stat -c %u:%g /out)" /out
