#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TEST_DIR="$(mktemp -d "${TMPDIR:-/tmp}/gitbar-tests.XXXXXX")"
trap 'rm -rf "$TEST_DIR"' EXIT
cd "$ROOT"
swiftc Sources/GitBar/ProjectSync.swift tests/ProjectMergeTests.swift -o "$TEST_DIR/merge-tests"
"$TEST_DIR/merge-tests"
swiftc Sources/GitBar/ProjectSync.swift Sources/GitBar/ProjectSyncEngine.swift tests/ProjectSyncEngineTests.swift -o "$TEST_DIR/sync-tests"
"$TEST_DIR/sync-tests"
