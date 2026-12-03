#!/bin/sh
# Print each function's self samples and its share of all samples, for one or
# more folded files side by side. A function's self samples are the samples
# in which it was the frame on top of the stack: the code that was running.
awk '
  FNR == 1 { f++; name[f] = FILENAME; sub(/.*\//, "", name[f]); sub(/\.folded$/, "", name[f]) }
  {
      n = $NF; stack = $0; sub(/ [0-9]+$/, "", stack)
      k = split(stack, fr, ";")
      self[fr[k], f] += n; total[f] += n; seen[fr[k]] = 1
  }
  END {
      printf "%-18s", "function"
      for (i = 1; i <= f; i++) printf "  %18s", name[i]
      printf "\n"
      sorter = "sort -k2,2nr"
      for (fn in seen) {
          keep = 0
          for (i = 1; i <= f; i++) if (self[fn, i] >= 10) keep = 1
          if (!keep) continue
          line = sprintf("%-18s", fn)
          for (i = 1; i <= f; i++)
              line = line sprintf("  %8d (%5.1f%%)", self[fn, i], 100 * self[fn, i] / total[i])
          print line | sorter
      }
      close(sorter)
      printf "%-18s", "all samples"
      for (i = 1; i <= f; i++) printf "  %8d (%5.1f%%)", total[i], 100
      printf "\n"
  }
' "$@"
