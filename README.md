<!-- demo:start -->

## Requirements

- Linux with Docker Engine and Docker Compose v2
- Permission to run a privileged container. `perf` needs `perf_event_open`, which Docker's default seccomp profile blocks

Docker Desktop on macOS or Windows runs containers in a VM, where `perf` may not have access to hardware events.

## Run it

```sh
docker compose run --rm profile
```

This builds a small C program, `checkout`, and profiles its CPU time with `perf` at 99 Hz for about 35 seconds. The program handles 1,500 simulated requests, and its costs are known in advance:

| Function | What it does | What the profile shows |
| -------- | ------------ | ---------------------- |
| `compile_pattern` | Recompiles a pattern on every request | The widest single frame, a plateau on top of `validate_cart` |
| `checksum` | A helper called from four functions | Four narrow frames that together cost more than `compile_pattern` |
| `wait_for_inventory` | Sleeps 8 ms on every request | Almost nothing, although it takes about 40% of the run |
| `load_catalog` | Runs once, before any request | A frame to the right of `handle_request`, although it ran first |

When it finishes, open the SVGs in `out/` in a browser. They're interactive: hover a frame for its sample count, click to zoom, and press Ctrl+F to search.

| File | What it is |
| ---- | ---------- |
| `out/flamegraph.svg` | The CPU flame graph |
| `out/icicle.svg` | The same graph upside down (`flamegraph.pl --inverted`) |
| `out/reversed.svg` | Stacks rebuilt from the leaf (`flamegraph.pl --reverse`), so `checksum` becomes one frame |
| `out/flamechart.svg` | The same samples in time order (`flamegraph.pl --flamechart`) |
| `out/out.folded` | The folded stacks behind the graphs, one line per unique stack |

## Things to try

- Search for `checksum` in `out/flamegraph.svg`. The bottom right shows the total for all four frames.
- Compare where `load_catalog` sits in `out/flamegraph.svg` and in `out/flamechart.svg`.
- Change the costs in `app/checkout.c` and run the profile again.

## Compare two profiles

```sh
docker compose run --rm profile scripts/compare.sh
```

This profiles the program three times on the same 1,500 requests, with the same event and sampling rate, and takes about 95 seconds:

1. `baseline`: the program as above
2. `baseline-repeat`: the same build again, to show how much a profile varies between runs
3. `comparison`: a build that compiles the pattern once and caches it (`-DCACHE_PATTERN`), with nothing else changed

It prints each function's self samples and share in each run, and writes these files to `out/compare/`:

| File | What it is |
| ---- | ---------- |
| `baseline.svg`, `comparison.svg` | Each profile on its own |
| `diff.svg` | A differential flame graph in the comparison's shape, colored by the change in sample counts: red grew, blue shrank |
| `diff-normalized.svg` | The same, with `difffolded.pl -n`, which scales the baseline to the comparison's total, so it compares shares |
| `diff-negated.svg` | A differential graph in the baseline's shape, so code that disappeared still shows |
| `*.folded` | The folded stacks of each run |

Things to look for:

- `checksum` didn't change, but its share of the profile rises. Compare its sample counts with the repeat run's.
- In `diff-normalized.svg`, `checksum` turns red. In `diff.svg`, it barely changes color.
- `compile_pattern` is missing from `diff.svg`, because it's gone from the comparison. It appears in `diff-negated.svg`.

## Notes

- The program is compiled at `-O0` with frame pointers. At `-O1` and above, GCC 14.2 omits the frame pointer in leaf functions, even with `-fno-omit-frame-pointer -mno-omit-leaf-frame-pointer`, and `perf` then drops their caller from the stack: `compile_pattern` and `checksum` appear directly under `handle_request`.
- `perf record -e cpu-clock` samples on CPU time, so it works on machines without hardware performance counters, such as many VMs.
- `perf record --all-user` keeps kernel frames out of the graphs.
- `perf script` runs with `-F` and no `period` field, so each sample counts once. Without it, `stackcollapse-perf.pl` weights each sample by its event period, and the graphs count the event's period, nanoseconds of CPU time for `cpu-clock`, rather than samples.
- `stackcollapse-perf.pl` sorts and merges stacks, which loses time order, so the flame chart is built from `scripts/fold-in-order.sh` instead.

## Clean up

```sh
docker compose down --rmi local
rm -rf out/*
```

<!-- demo:end -->
