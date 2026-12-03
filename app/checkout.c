// A single-threaded "checkout service" with known costs, for reading flame graphs.
//
// What the profile should show:
//   - compile_pattern: the hot path. It recompiles a validation pattern on
//     every request, and it is the widest plateau in the graph.
//   - checksum: a helper called from four places. Each call site is narrow,
//     but together they cost about as much as compile_pattern.
//   - wait_for_inventory: sleeps on every request. The thread is off-CPU, so
//     a CPU profile barely sees it, although it takes a large share of the
//     wall-clock time.
//   - load_catalog: runs once at startup, before any request.
//
// Built with -DCACHE_PATTERN, validate_cart compiles the pattern once and
// reuses it. That is the "fix" the before-and-after comparison measures.

#define _POSIX_C_SOURCE 199309L
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define NOINLINE __attribute__((noinline))

static volatile uint64_t sink;
static unsigned char payload[4096];

// Burn CPU in proportion to `units`. Each caller does its own work here, so
// it shows up as self time in the caller's frame.
#define SPIN(units)                                         \
    do {                                                    \
        uint64_t x = sink;                                  \
        for (long i_ = 0; i_ < (long)(units) * 1000; i_++)  \
            x = x * 6364136223846793005ULL + 1442695040888963407ULL; \
        sink = x;                                           \
    } while (0)

NOINLINE static uint64_t checksum(const unsigned char *buf, size_t n, int rounds) {
    uint64_t h = 1469598103934665603ULL;
    for (int r = 0; r < rounds; r++)
        for (size_t i = 0; i < n; i++)
            h = (h ^ buf[i]) * 1099511628211ULL;
    return h;
}

NOINLINE static void parse_headers(void) {
    SPIN(400);
    sink ^= checksum(payload, sizeof payload, 200);
}

NOINLINE static uint64_t compile_pattern(void) {
    // Stands in for compiling a regular expression on every request.
    SPIN(4000);
    return sink;
}

NOINLINE static void validate_cart(void) {
#ifdef CACHE_PATTERN
    static int compiled;
    static uint64_t pattern;
    if (!compiled) {
        pattern = compile_pattern();
        compiled = 1;
    }
    sink ^= pattern;
#else
    sink ^= compile_pattern();
#endif
    SPIN(420);
    sink ^= checksum(payload, sizeof payload, 200);
}

NOINLINE static void apply_discounts(void) {
    SPIN(380);
    sink ^= checksum(payload, sizeof payload, 200);
}

NOINLINE static void wait_for_inventory(void) {
    // Simulates waiting on a downstream service. The thread sleeps, so it is
    // off-CPU and a CPU profiler takes no samples of it.
    struct timespec ts = {0, 8 * 1000 * 1000};
    nanosleep(&ts, NULL);
}

NOINLINE static void write_audit_log(void) {
    SPIN(410);
    sink ^= checksum(payload, sizeof payload, 200);
}

NOINLINE static void handle_request(void) {
    parse_headers();
    validate_cart();
    apply_discounts();
    wait_for_inventory();
    write_audit_log();
}

NOINLINE static void load_catalog(void) {
    // Runs once at startup.
    SPIN(1200000);
}

int main(int argc, char **argv) {
    long requests = argc > 1 ? atol(argv[1]) : 1500;
    for (size_t i = 0; i < sizeof payload; i++)
        payload[i] = (unsigned char)(i * 31);

    load_catalog();
    for (long i = 0; i < requests; i++)
        handle_request();

    printf("handled %ld requests\n", requests);
    return 0;
}
