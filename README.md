<!-- demo:start -->

## Requirements

- Linux with Docker Engine and Docker Compose v2
- Permission to run a privileged container. `perf` needs `perf_event_open`, which Docker's default seccomp profile blocks

Docker Desktop on macOS or Windows runs containers in a VM, where `perf` may not have access to hardware events.

## Run it

```sh
docker compose run --rm profile
```

This builds a small C program, `checkout`, and profiles it with `perf` at 99 Hz for about 35 seconds. The program handles 1,500 simulated requests, and its costs are known in advance:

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

## Notes

- The program is compiled at `-O0` with frame pointers. At `-O1` and above, GCC 14 omits the frame pointer in leaf functions, and `perf` then drops their caller from the stack: `checksum` appears directly under `handle_request`.
- `perf record --all-user` keeps kernel frames out of the graphs.
- `perf script` runs with `-F` and no `period` field, so each sample counts once. Without it, `stackcollapse-perf.pl` weights each sample by its event period, and the graphs count cycles rather than samples.
- `stackcollapse-perf.pl` sorts and merges stacks, which loses time order, so the flame chart is built from `scripts/fold-in-order.sh` instead.

## Clean up

```sh
docker compose down --rmi local
rm -rf out/*
```

<!-- demo:end -->
