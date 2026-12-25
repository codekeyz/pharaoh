# Benchmarks

The repository contains three small benchmarks:

- `../../spanner/benchmark/lookup.dart` measures static, parameter, composite
  parameter, and missing route lookups.
- `handler.dart` measures Pharaoh dispatch without socket I/O.
- `http.dart` measures loopback HTTP requests with 32 concurrent clients.

Run `melos bootstrap` from the repository root first so Pharaoh uses the local
Spanner package. Compile each benchmark with `dart compile exe` and run the
binary several times. Compare medians on the same machine. The HTTP benchmark
includes client and socket overhead, so small server changes may not be visible
in its requests-per-second result.
