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
- Permission to run a privileged container, because `perf` needs `perf_event_open`

On macOS or Windows, Docker runs containers in a VM, where `perf` may not work.

## Run it

The program, `app/checkout.c`, simulates a checkout service that handles 1,500 requests. Each function does a fixed amount of work, so you can check what the graphs show against the code.

Profile it, which takes about 35 seconds:

```sh
docker compose run --rm profile
```

Then open the SVGs in `out/` in a browser. They're interactive: hover a frame for its sample count, click to zoom, and press Ctrl+F to search.

| File | What it is |
| ---- | ---------- |
| `flamegraph.svg` | The CPU flame graph |
| `icicle.svg` | The same graph upside down |
| `reversed.svg` | The graph built from the leaves up |
| `flamechart.svg` | The same samples in time order |

To compare the program before and after a fix, run:

```sh
docker compose run --rm profile scripts/compare.sh
```

The fix is the `CACHE_PATTERN` block in `validate_cart`, which compiles the pattern once instead of on every request. The script profiles the baseline twice, to show run-to-run noise, and the fixed build once. It prints each function's samples and writes the profiles and differential flame graphs to `out/compare/`. This takes about 95 seconds.

To see where the program waits rather than runs, record an off-CPU profile:

```sh
docker compose run --rm offcpu
```

It writes `out/offcpu/offcpu.svg`, where width is time spent off the CPU. It uses a Fedora image, because Fedora's glibc keeps frame pointers, so stacks from inside `nanosleep` reach `wait_for_inventory`.

## Notes

- Sample counts vary a little between runs, so yours won't match the article's exactly.
- The program is compiled at `-O0`. At higher optimization levels, GCC omits frame pointers in leaf functions, and `perf` drops their callers from the stacks.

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
