#!/bin/bash
# Run against a task-owned simulator with the isolated UI app and synthetic
# long-timeline fixtures already installed. Does not install or erase anything.
set -euo pipefail
[[ $# -eq 2 && "$2" == /* && ! -e "$2" ]] || { echo 'Usage: script SIMULATOR_ID /absolute/new-result.xcresult' >&2; exit 2; }
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
lock="${TMPDIR:-/tmp}/viz60-ui-${1}.lock"
mkdir "$lock" 2>/dev/null || { echo 'Another isolated UI run holds the simulator lock' >&2; exit 1; }
trap 'rmdir "$lock"' EXIT
root="$(cd "$(dirname "$0")/../.." && pwd)"
data="$(xcrun simctl get_app_container "$1" studio.viz.videoeditor.rewrite.uitest data)"
[[ -f "$data/Documents/timeline-stress.mp4" ]] || { echo 'Missing dedicated synthetic long-timeline fixture' >&2; exit 1; }
harness="$(mktemp -d "${TMPDIR:-/tmp}/viz60-ruler-harness.XXXXXX")"
cp "$root/tests/Viz60/UIHarness/Host.swift" "$root/tests/Viz60/UIHarness/Viz60UITests.swift" "$harness/"
ditto "$root/tests/Viz60/UIHarness/VizUIHarness.xcodeproj" "$harness/VizUIHarness.xcodeproj"
printf '\n' >> "$harness/Viz60UITests.swift"
cat "$root/tests/Viz60/PreciseRulerMatrixExtension.swift" >> "$harness/Viz60UITests.swift"
echo "Temporary harness: $harness"
xcodebuild -project "$harness/VizUIHarness.xcodeproj" -scheme VizInteractionUITests \
  -destination "platform=iOS Simulator,id=$1" -derivedDataPath /tmp/Viz103RulerHarnessDerived \
  -resultBundlePath "$2" -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO \
  -only-testing:VizInteractionUITests/Viz60UITests/testRound103PreciseRulerMatrix \
  -only-testing:VizInteractionUITests/Viz60UITests/testRound103PreciseRulerShortProject test
