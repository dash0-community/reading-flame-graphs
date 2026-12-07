#!/bin/sh
# Profile where the checkout program waits, rather than where it runs.
#
# Records every scheduler switch with its call stack. When the program's thread
# is switched out, its stack shows what it was doing; the time until it is
# switched back in is time spent off the CPU. Folding those stacks, weighted by
# the time blocked, gives an off-CPU flame graph.
set -eu
out=/out/offcpu
mkdir -p "$out"
cd "$out"
rm -f ./*.data* ./*.script ./*.folded ./*.svg

requests=1500

echo "Recording scheduler switches while handling $requests requests..."
# -a: a thread's switch back in is recorded on behalf of the thread it
# replaces, so recording only the program would miss it. The filter keeps only
# switches into or out of checkout.
# Run this in Dockerfile.offcpu's image: its glibc keeps frame pointers, so the
# stack from inside nanosleep reaches wait_for_inventory.
perf record -e sched:sched_switch --filter 'prev_comm == "checkout" || next_comm == "checkout"' \
  -a -g -o offcpu.data -- checkout "$requests" > /dev/null
perf script -i offcpu.data -F comm,pid,tid,time,event,trace,ip,sym,dso > offcpu.script

/demo/scripts/fold-offcpu.pl offcpu.script > offcpu.folded

flamegraph.pl --hash --countname=us --colors=io --title "checkout: off-CPU flame graph" \
  offcpu.folded > offcpu.svg

total=$(awk '{ s += $NF } END { printf "%.1f", s / 1000000 }' offcpu.folded)
echo "Wrote: $(ls "$out" | tr '\n' ' ')"
echo "Off-CPU time: ${total} s"

chown -R "$(stat -c %u:%g /out)" /out
