#!/bin/bash
set -euo pipefail
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/viz-slice-isolation.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
xcrun swiftc -D DEBUG -parse-as-library \
    "$root/Viz60/Viz60Storage.swift" "$root/Viz60/SliceSessionStore.swift" \
    "$root/tests/Viz60/TestSliceSessionIsolation.swift" -o "$tmp/test"
"$tmp/test"
