#!/bin/sh
# Fold `perf script` output one sample per line, keeping the recorded order.
# stackcollapse-perf.pl sorts and merges stacks, which loses time order.
awk '
  /^[^ \t]/ { comm = $1; n = 0; next }                # sample header
  /^[ \t]+[0-9a-f]+ / {                                # stack frame, leaf first
      sym = $2; sub(/\+0x[0-9a-f]+$/, "", sym)
      frames[++n] = sym; next
  }
  /^$/ {
      if (n > 0) {
          line = comm
          for (i = n; i >= 1; i--) line = line ";" frames[i]
          print line " 1"
      }
      n = 0
  }
' "$@"
