#!/bin/bash
# Build and run UI tests in a separate application container.
# Usage: run_isolated_ui_tests.sh SIMULATOR_ID RESULT_BUNDLE [xcodebuild test options...]
set -euo pipefail
[[ $# -ge 2 ]] || { echo 'Expected simulator ID and new result-bundle path' >&2; exit 2; }
simulator="$1"; result="$2"; shift 2
[[ ! -e "$result" ]] || { echo 'Result bundle already exists' >&2; exit 2; }
lock="${TMPDIR:-/tmp}/viz60-ui-${simulator}.lock"
mkdir "$lock" 2>/dev/null || { echo 'Another isolated UI run holds the simulator lock' >&2; exit 1; }
fixture_tmp="$(mktemp -d "${TMPDIR:-/tmp}/viz60-test-fixtures.XXXXXX")"
trap 'rm -rf "$fixture_tmp"; rmdir "$lock"' EXIT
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
for name in fixture.mp4 timeline-a.mp4 timeline-b.mp4 timeline-audio.wav timeline-stress.mp4 timeline-portrait.mp4 source-audio-fixture.mp4 hlg-fixture.mp4 rotated-mirror-fixture.mp4; do
    if [[ -f "$source_data/Documents/$name" ]]; then cp "$source_data/Documents/$name" "$test_data/Documents/$name"; fi
done
# A distinct synthetic video with a confusable name exercises exact picker
# identity. Never replace an existing provider file with different bytes.
if [[ $# -eq 0 || "$*" == *testFilesPickerSimilarNameSelectsExactFixture* ]]; then
    marker="$(find "$HOME/Library/Developer/CoreSimulator/Devices/$simulator/data/Containers/Shared/AppGroup" -name viz60-r3-marker-source.mp4 -print -quit)"
    [[ -n "$marker" ]] || { echo 'Seeded synthetic Files provider marker is missing' >&2; exit 1; }
    provider="$(dirname "$marker")"
    source="$provider/viz60-import-C.mp4"
    neighbor="$provider/viz60-picker-fixture-neighbor.mp4"
    [[ -f "$source" ]] || { echo 'Synthetic neighbor source is missing' >&2; exit 1; }
    if [[ -e "$neighbor" ]]; then cmp -s "$source" "$neighbor" || { echo 'Neighbor fixture name collision' >&2; exit 1; }
    else cp "$source" "$neighbor"; fi
fi
# This fixture is copied only from the named synthetic provider asset into
# the dedicated test app, and cannot overwrite different existing content.
if [[ $# -eq 0 || "$*" == *testSourceAudioFixtureControls* || "$*" == *testSplitPreservesSourceAudioGain* || "$*" == *testSplitPreservesSourceFadeBoundaries* || "$*" == *testSplitRejectsUnrepresentableSourceFade* ]]; then
    marker="$(find "$HOME/Library/Developer/CoreSimulator/Devices/$simulator/data/Containers/Shared/AppGroup" -name viz60-r3-marker-source.mp4 -print -quit)"
    [[ -n "$marker" ]] || { echo 'Source-audio synthetic fixture is missing' >&2; exit 1; }
    destination="$test_data/Documents/source-audio-fixture.mp4"
    if [[ -e "$destination" ]]; then cmp -s "$marker" "$destination" || { echo 'Source-audio fixture name collision' >&2; exit 1; }
    else cp "$marker" "$destination"; fi
fi
# The overlay picker tests require generated synthetic Files-provider assets.
# Never overwrite an existing file: verify identical bytes or fail safely.
if [[ $# -eq 0 || "$*" == *testCoveredOverlayActualGesture* || "$*" == *testSelectAndMoveCoveredOverlay* || "$*" == *testFullMixedMediaOverlayJourney* || "$*" == *testTwoCycleOverlayMemory* || "$*" == *testThirtyCycleOverlayMemory* || "$*" == *testRepeatedGIFOverlayPauseScrubPlay* || "$*" == *testPlaybackControlsWithVisibleOverlay* || "$*" == *testOverlayCanvasTransformsPersistAndExport* || "$*" == *testImageAndGIFOverlayReopenExport* || "$*" == *testMultipleOverlayLayersReopenAndExport* || "$*" == *testPartialFrameGIFOverlayExport* || "$*" == *testFiniteLoopGIFOverlayExport* || "$*" == *testStaticOverlayRotationExport* || "$*" == *testStaticOverlayOpacityExport* || "$*" == *testHiddenOverlayReopenExport* || "$*" == *testCorruptOverlayImportPreservesProject* ]]; then
    marker="$(find "$HOME/Library/Developer/CoreSimulator/Devices/$simulator/data/Containers/Shared/AppGroup" -name viz60-r3-marker-source.mp4 -print -quit)"
    [[ -n "$marker" ]] || { echo 'Seeded synthetic Files provider marker is missing' >&2; exit 1; }
    provider="$(dirname "$marker")"
    xcrun swiftc tests/Viz60/GenerateOverlayFixtures.swift -o "$fixture_tmp/generate"
    "$fixture_tmp/generate" "$fixture_tmp"
    python3 tests/Viz60/generate_delta_gif.py "$fixture_tmp/viz-r5-overlay-delta.gif"
    python3 tests/Viz60/generate_delta_gif.py "$fixture_tmp/viz-r5-overlay-finite.gif" 1
    printf 'not an image\n' > "$fixture_tmp/viz-r5-overlay-corrupt.png"
    for name in viz-r5-overlay-static.png viz-r5-overlay-animation.gif viz-r5-overlay-delta.gif viz-r5-overlay-finite.gif viz-r5-overlay-corrupt.png; do
        if [[ -e "$provider/$name" ]]; then cmp -s "$fixture_tmp/$name" "$provider/$name" || { echo "Fixture name already belongs to different content: $name" >&2; exit 1; }
        else cp "$fixture_tmp/$name" "$provider/$name"; fi
    done
fi
xcodebuild -project tests/Viz60/UIHarness/VizUIHarness.xcodeproj -scheme VizInteractionUITests -destination "platform=iOS Simulator,id=$simulator" -derivedDataPath /tmp/Viz60HarnessDerived -resultBundlePath "$result" -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO "$@" test
