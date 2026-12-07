<p align="center">
  <a href="https://www.dash0.com/?utm_source=github&utm_medium=demo-repo&utm_campaign=reading-flame-graphs">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset=".github/assets/dash0-logo-dark.svg">
      <img alt="Dash0" src=".github/assets/dash0-logo-light.svg" height="32">
    </picture>
  </a>
</p>

# Reading flame graphs

The companion project for Dash0's
[article on reading flame graphs](https://www.dash0.com/knowledge/what-is-a-flame-graph?utm_source=github&utm_medium=demo-repo&utm_campaign=reading-flame-graphs).
It profiles a small C program whose costs are known in advance, and renders the same profile as a flame graph, an icicle graph, a reversed graph, and a flame chart. It also compares a before-and-after build and records an off-CPU profile, so you can check each reading in the article against the code.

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

## Profile where the program waits

The CPU flame graph shows almost nothing for `wait_for_inventory`, because a CPU profiler only samples threads that are running. To see where that time goes, record an off-CPU profile of the same program:

```sh
docker compose run --rm offcpu
```

This records every scheduler switch into or out of `checkout` while it handles the same 1,500 requests, and weights each stack by how long the thread was off the CPU. It takes about 35 seconds, prints the total off-CPU time, and writes these files to `out/offcpu/`:

| File | What it is |
| ---- | ---------- |
| `offcpu.svg` | The off-CPU flame graph, where width is time spent waiting, in microseconds |
| `offcpu.folded` | The folded stacks behind it |

Almost all of the off-CPU time sits under `wait_for_inventory`, the function that's nearly absent from `out/flamegraph.svg`.

The `offcpu` service builds from `Dockerfile.offcpu`, a Fedora image. Fedora builds glibc with frame pointers, so a stack recorded inside `nanosleep` reaches its caller. With Debian's glibc, the stack stops in libc and `wait_for_inventory` is missing.

## Notes

- A profile is a statistical sample, so your sample counts will differ a little from run to run, and from the figures in the article.

- The program is compiled at `-O0` with frame pointers. At `-O1` and above, GCC 14.2 omits the frame pointer in leaf functions, even with `-fno-omit-frame-pointer -mno-omit-leaf-frame-pointer`, and `perf` then drops their caller from the stack: `compile_pattern` and `checksum` appear directly under `handle_request`.
- `perf record -e cpu-clock` samples on CPU time, so it works on machines without hardware performance counters, such as many VMs.
- `perf record --all-user` keeps kernel frames out of the graphs.
- `perf script` runs with `-F` and no `period` field, so each sample counts once. Without it, `stackcollapse-perf.pl` weights each sample by its event period, and the graphs count the event's period, nanoseconds of CPU time for `cpu-clock`, rather than samples.
- `stackcollapse-perf.pl` sorts and merges stacks, which loses time order, so the flame chart is built from `scripts/fold-in-order.sh` instead.

## Send it to Dash0

The demo runs entirely on your machine and doesn't export telemetry. To profile your own services continuously and explore their flame graphs, see [Explore profiles](https://www.dash0.com/docs/dash0/telemetry/profiling/explore-profiles?utm_source=github&utm_medium=demo-repo&utm_campaign=reading-flame-graphs) in the Dash0 docs.

No Dash0 account yet?
[Start a free trial](https://www.dash0.com/sign-up?utm_source=github&utm_medium=demo-repo&utm_campaign=reading-flame-graphs).

## Clean up

```sh
docker compose down --rmi local
rm -rf out/*
```

<!-- demo:end -->

## About Dash0

[Dash0](https://www.dash0.com/?utm_source=github&utm_medium=demo-repo&utm_campaign=reading-flame-graphs)
is OpenTelemetry-native observability that closes the loop between the code
you ship and how it runs in production. You see logs, metrics and traces
together, find what broke and why, and take the fix back to your code, all
from the same signals.

Find more hands-on guides at
[dash0.com/guides](https://www.dash0.com/guides?utm_source=github&utm_medium=demo-repo&utm_campaign=reading-flame-graphs).

## License

Apache-2.0. See [LICENSE](LICENSE).
