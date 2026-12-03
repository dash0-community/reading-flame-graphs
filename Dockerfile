FROM debian:13.8-slim

# perf, a C compiler, and Perl for Brendan Gregg's FlameGraph scripts.
RUN apt-get update \
 && apt-get install -y --no-install-recommends linux-perf gcc libc6-dev libc6-dbg perl ca-certificates curl \
 && rm -rf /var/lib/apt/lists/*

# FlameGraph scripts, pinned to a commit.
ARG FLAMEGRAPH_COMMIT=41fee1f99f9276008b7cd112fca19dc3ea84ac32
RUN mkdir -p /opt/FlameGraph \
 && curl -fsSL "https://codeload.github.com/brendangregg/FlameGraph/tar.gz/${FLAMEGRAPH_COMMIT}" \
  | tar -xz --strip-components=1 -C /opt/FlameGraph
ENV PATH="/opt/FlameGraph:${PATH}"

WORKDIR /demo
COPY app/ app/
COPY scripts/ scripts/

# -O0 keeps every function as its own frame, with a frame pointer. At -O1 and
# above, GCC 14.2 drops the frame pointer in leaf functions, even with
# -mno-omit-leaf-frame-pointer, and perf then skips
# their caller.
RUN gcc -O0 -g -fno-omit-frame-pointer -o /usr/local/bin/checkout app/checkout.c

# The same program with one change: the pattern is compiled once and cached.
# It is installed under the same name, so both profiles have the same root
# frame and their stacks line up in a diff.
RUN mkdir -p /opt/cached/bin \
 && gcc -O0 -g -fno-omit-frame-pointer -DCACHE_PATTERN -o /opt/cached/bin/checkout app/checkout.c

CMD ["scripts/profile.sh"]
