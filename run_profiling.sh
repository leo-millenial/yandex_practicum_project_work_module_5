#!/bin/bash
set -euo pipefail

WORKDIR=$(cd "$(dirname "$0")" && pwd)
BROKEN_APP="$WORKDIR/broken-app"
ARTIFACTS="$BROKEN_APP/artifacts"
DOCKER_IMAGE=${DOCKER_IMAGE:-rust-debug-env}

mkdir -p "$ARTIFACTS"

echo "=== Building release binary ==="
docker run --rm \
  --privileged \
  -v "$BROKEN_APP:/workspace/broken-app" \
  -w /workspace/broken-app \
  "$DOCKER_IMAGE" \
  bash -c "cargo build --release 2>&1" | tail -3

echo "=== perf record ==="
docker run --rm \
  --privileged \
  -v "$BROKEN_APP:/workspace/broken-app" \
  -w /workspace/broken-app \
  "$DOCKER_IMAGE" \
  bash -c "perf record -g -o /workspace/broken-app/artifacts/perf.data -- ./target/release/demo 2>&1 || true"

echo "=== perf report ==="
docker run --rm \
  --privileged \
  -v "$BROKEN_APP:/workspace/broken-app" \
  -w /workspace/broken-app \
  "$DOCKER_IMAGE" \
  bash -c "perf report -i /workspace/broken-app/artifacts/perf.data --stdio --no-children 2>&1" | head -60 | tee "$ARTIFACTS/perf_report.txt"

echo "=== perf report (with children) ==="
docker run --rm \
  --privileged \
  -v "$BROKEN_APP:/workspace/broken-app" \
  -w /workspace/broken-app \
  "$DOCKER_IMAGE" \
  bash -c "perf report -i /workspace/broken-app/artifacts/perf.data --stdio 2>&1" | head -60 | tee "$ARTIFACTS/perf_report_full.txt"

echo "=== Installing flamegraph tools ==="
docker run --rm \
  -v "$BROKEN_APP:/workspace/broken-app" \
  -w /workspace/broken-app \
  "$DOCKER_IMAGE" \
  bash -c "cd /tmp && curl -sL https://raw.githubusercontent.com/brendangregg/Flamegraph/master/stackcollapse-perf.pl -o stackcollapse-perf.pl && curl -sL https://raw.githubusercontent.com/brendangregg/Flamegraph/master/flamegraph.pl -o flamegraph.pl && chmod +x *.pl"

echo "=== Generating flamegraph ==="
docker run --rm \
  --privileged \
  -v "$BROKEN_APP:/workspace/broken-app" \
  -w /workspace/broken-app \
  "$DOCKER_IMAGE" \
  bash -c "perf script -i /workspace/broken-app/artifacts/perf.data 2>&1 | /tmp/stackcollapse-perf.pl | /tmp/flamegraph.pl > /workspace/broken-app/artifacts/flamegraph.svg 2>&1"

ls -la "$ARTIFACTS/"
echo "Done."
