#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
lock=/Users/johnnyquach/codex-logs/perf_20261226/with_bench_lock.zsh
exec "$lock" /bin/zsh -eu -c '
  swift build --package-path CleanPaste -c release --target CleanPasteMacCore >&2
  bin=$(swift build --package-path CleanPaste -c release --show-bin-path)
  swiftc -swift-version 6 -parse-as-library -O -g -I "$bin/Modules" \
    bench_20261226.swift "$bin"/{ClipCore,CleanPasteMacCore}.build/*.o -o "$bin/bench_20261226"
  exec "$bin/bench_20261226" "$@"
' bench "$@"
