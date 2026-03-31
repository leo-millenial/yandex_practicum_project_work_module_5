#!/bin/bash
set -euo pipefail

WORKDIR=$(cd "$(dirname "$0")" && pwd)
BROKEN_APP="$WORKDIR/broken-app"
ARTIFACTS="$BROKEN_APP/artifacts"
DOCKER_IMAGE=${DOCKER_IMAGE:-rust-debug-env}

mkdir -p "$ARTIFACTS"

echo "=== Step 1: cargo +nightly miri test ==="
docker run --rm \
  -v "$BROKEN_APP:/workspace/broken-app" \
  -w /workspace/broken-app \
  "$DOCKER_IMAGE" \
  bash -c "cargo +nightly miri test 2>&1" | tee "$ARTIFACTS/miri_output.txt"
MIRI_EXIT=${PIPESTATUS[0]}

echo ""
echo "=== Step 2: valgrind --leak-check=full cargo test ==="
docker run --rm \
  -v "$BROKEN_APP:/workspace/broken-app" \
  -w /workspace/broken-app \
  "$DOCKER_IMAGE" \
  bash -c "cargo build && valgrind --leak-check=full --error-exitcode=1 cargo test --tests 2>&1" | tee "$ARTIFACTS/valgrind_output.txt"
VALGRIND_EXIT=${PIPESTATUS[0]}

echo ""
echo "=== Step 3: ASan (SKIPPED — proc-macro crates incompatible) ==="
SKIP_REASON="ASan/TSan не работают: proc-macro crates (serde_derive, zerocopy, crossbeam-utils) не компилируются с флагами sanitizer"
echo "$SKIP_REASON"
echo "$SKIP_REASON" > "$ARTIFACTS/asan_output.txt"

echo ""
echo "=== Step 4: TSan (SKIPPED — proc-macro crates incompatible) ==="
echo "$SKIP_REASON"
echo "$SKIP_REASON" > "$ARTIFACTS/tsan_output.txt"

echo ""
echo "=== Summary ==="
echo "Miri: exit code $MIRI_EXIT (0=clean, non-zero=issues found)"
echo "Valgrind: exit code $VALGRIND_EXIT (0=clean, non-zero=issues found)"
echo "ASan/TSan: SKIPPED (proc-macro crates incompatible with sanitizers)"
echo "Artifacts saved to: $ARTIFACTS/"
