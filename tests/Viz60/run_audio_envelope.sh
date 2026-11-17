#!/bin/bash
# Usage: run_audio_envelope.sh directory-containing-marker-source.mp4
set -euo pipefail
[[ $# == 1 ]] || { echo 'Expected directory containing marker-source.mp4' >&2; exit 2; }
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
root="$(cd "$(dirname "$0")/../.." && pwd)"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/viz-audio-envelope.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
python3 "$root/tests/Viz60/generate_envelope_tone.py" "$tmp/tone.wav"
python3 "$root/tests/Viz60/generate_envelope_tone.py" "$tmp/second-tone.wav" 3000
xcrun swiftc -parse-as-library "$root/Viz60/TimelineEngine.swift" "$root/Viz60/MediaColorPolicy.swift" "$root/tests/Viz60/AudioEnvelopeIntegration.swift" -o "$tmp/test"
"$tmp/test" "$1" "$tmp/tone.wav" "$tmp/second-tone.wav"
