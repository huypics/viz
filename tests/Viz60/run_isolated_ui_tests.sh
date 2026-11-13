#!/bin/bash
# Build and run UI tests in a separate application container.
# Usage: run_isolated_ui_tests.sh SIMULATOR_ID RESULT_BUNDLE [xcodebuild test options...]
set -euo pipefail
[[ $# -ge 2 ]] || { echo 'Expected simulator ID and new result-bundle path' >&2; exit 2; }
simulator="$1"; result="$2"; shift 2
[[ ! -e "$result" ]] || { echo 'Result bundle already exists' >&2; exit 2; }
lock="${TMPDIR:-/tmp}/viz60-ui-${simulator}.lock"
mkdir "$lock" 2>/dev/null || { echo 'Another isolated UI run holds the simulator lock' >&2; exit 1; }
trap 'rmdir "$lock"' EXIT
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
root="$(cd "$(dirname "$0")/../.." && pwd)"
derived="${VIZ60_ISOLATED_DERIVED:-/tmp/Viz60IsolatedDerived}"
cd "$root"
if rg -n 'XCUIApplication\(bundleIdentifier: "studio\.viz\.videoeditor\.rewrite"\)' tests/Viz60/UIHarness; then
    echo 'UI tests must not target the user application bundle' >&2
    exit 1
fi
xcodebuild -project Viz60.xcodeproj -scheme Viz60 -configuration Debug -destination "platform=iOS Simulator,id=$simulator" -derivedDataPath "$derived" PRODUCT_BUNDLE_IDENTIFIER=studio.viz.videoeditor.rewrite.uitest CODE_SIGNING_ALLOWED=NO build
xcrun simctl install "$simulator" "$derived/Build/Products/Debug-iphonesimulator/Viz60.app"
# Copy only known, previously generated synthetic fixtures. Never copy projects or media by wildcard.
source_data="$(xcrun simctl get_app_container "$simulator" studio.viz.videoeditor.rewrite data)"
test_data="$(xcrun simctl get_app_container "$simulator" studio.viz.videoeditor.rewrite.uitest data)"
[[ "$source_data" != "$test_data" ]] || { echo 'Refusing to use the user app container for UI tests' >&2; exit 1; }
mkdir -p "$test_data/Documents"
for name in fixture.mp4 timeline-a.mp4 timeline-b.mp4 timeline-audio.wav timeline-stress.mp4 timeline-portrait.mp4 hlg-fixture.mp4 rotated-mirror-fixture.mp4; do
    if [[ -f "$source_data/Documents/$name" ]]; then cp "$source_data/Documents/$name" "$test_data/Documents/$name"; fi
done
xcodebuild -project tests/Viz60/UIHarness/VizUIHarness.xcodeproj -scheme VizInteractionUITests -destination "platform=iOS Simulator,id=$simulator" -derivedDataPath /tmp/Viz60HarnessDerived -resultBundlePath "$result" -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO "$@" test
