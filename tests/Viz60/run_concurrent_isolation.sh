#!/bin/bash
set -euo pipefail
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/viz-isolation-test.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
xcrun swiftc -D DEBUG -parse-as-library \
    "$root/Viz60/Viz60Storage.swift" "$root/Viz60/TimelineProject.swift" \
    "$root/Viz60/TimelineEngine.swift" "$root/Viz60/MediaColorPolicy.swift" \
    "$root/tests/Viz60/ConcurrentIsolationIntegration.swift" -o "$tmp/test"
"$tmp/test"
