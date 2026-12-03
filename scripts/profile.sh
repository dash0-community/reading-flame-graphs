#!/bin/sh
# Profile the checkout program and render it four ways.
set -eu
out=/out
mkdir -p "$out"
cd "$out"
rm -f perf.data* perf.script out.* *.svg

echo "Recording on-CPU stacks (cpu-clock) at 99 Hz..."
# -e cpu-clock samples on CPU time, which works without hardware counters.
# --all-user keeps kernel frames (interrupts, syscalls) out of the stacks, so
# the graphs show only the program's own code.
start=$(date +%s)
perf record -e cpu-clock -F 99 -g --all-user -o perf.data -- checkout 1500
end=$(date +%s)

# Each sample's stack, in recorded order.
# -F without "period" so each sample counts once, rather than weighted by cycles.
perf script -i perf.data -F comm,pid,tid,time,event,ip,sym,dso > perf.script

# Fold identical stacks into one counted line each (the folded format).
stackcollapse-perf.pl perf.script > out.folded
samples=$(awk '{ s += $NF } END { print s }' out.folded)

# A flame graph: stacks merged, sorted alphabetically.
flamegraph.pl --hash --title "checkout: CPU flame graph" out.folded > flamegraph.svg

# Icicle: the same graph drawn upside down.
flamegraph.pl --hash --inverted --title "checkout: icicle graph" out.folded > icicle.svg

# Reversed: stacks rebuilt from the leaf, so a function called from many
# places merges into one frame.
flamegraph.pl --hash --reverse --title "checkout: reversed flame graph" out.folded > reversed.svg

# A flame chart needs the samples in time order, one line per sample.
/demo/scripts/fold-in-order.sh perf.script > out.timeordered
flamegraph.pl --hash --flamechart out.timeordered > flamechart.svg

echo "Wrote: $(ls "$out" | tr '\n' ' ')"
echo "Elapsed: $((end - start)) s. On-CPU samples: ${samples} at 99 Hz, about $((samples / 99)) s of CPU time."

# Hand the files to whoever owns ./out on the host, rather than root.
chown -R "$(stat -c %u:%g "$out")" "$out"
