#!/bin/bash
# Import one explicitly selected local video and exercise the redesigned editor.
# Usage: run_media_review.sh SIMULATOR_ID /absolute/video.mp4 /absolute/new.xcresult
set -euo pipefail
[[ $# -eq 3 ]] || { echo 'Expected simulator ID, video path and new result-bundle path' >&2; exit 2; }
simulator="$1"
video="$2"
result="$3"
[[ -f "$video" && "$video" = /* ]] || { echo 'Video must be an existing absolute path' >&2; exit 2; }
[[ "$result" = /* && ! -e "$result" ]] || { echo 'Result bundle must be a new absolute path' >&2; exit 2; }
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
root="$(cd "$(dirname "$0")/../.." && pwd)"
derived="${VIZ60_REVIEW_DERIVED:-/tmp/VizMediaReviewDerived}"
lock="${TMPDIR:-/tmp}/viz60-ui-${simulator}.lock"
mkdir "$lock" 2>/dev/null || { echo 'Another isolated UI run holds the simulator lock' >&2; exit 1; }
trap 'rmdir "$lock"' EXIT
cd "$root"
xcodebuild -project Viz60.xcodeproj -scheme Viz60 -configuration Debug -destination "platform=iOS Simulator,id=$simulator" -derivedDataPath "$derived" PRODUCT_BUNDLE_IDENTIFIER=studio.viz.videoeditor.rewrite.uitest CODE_SIGNING_ALLOWED=NO build
xcrun simctl install "$simulator" "$derived/Build/Products/Debug-iphonesimulator/Viz60.app"
test_data="$(xcrun simctl get_app_container "$simulator" studio.viz.videoeditor.rewrite.uitest data)"
mkdir -p "$test_data/Documents"
destination="$test_data/Documents/viz-review-input.mp4"
if [[ -e "$destination" ]]; then
    cmp -s "$video" "$destination" || { echo 'Review input already contains a different video; use a fresh test simulator' >&2; exit 1; }
else
    cp "$video" "$destination"
fi
checks=(-only-testing:VizInteractionUITests/Viz60UITests/testReviewMediaWorkspaceJourney)
if [[ "${VIZ60_REVIEW_FULL_AUDIT:-0}" = 1 ]]; then
    for name in testReviewClipEditsAndRenderedExport testReviewTextSoundAndVoiceLayers testReviewOutputSizesCancelAndRetry testReviewProjectDuplicateDeleteAndReopen testLayerToolbarSwipeAndVisibleExportOptions testReviewHomeFilesCancel testReviewEmojiSearchAddsLayer; do
        checks+=("-only-testing:VizInteractionUITests/Viz60UITests/$name")
    done
    # Only opt in after seeding the dedicated Photos library with the review
    # video and the known synthetic SDR photo; never select arbitrary photos.
    if [[ "${VIZ60_REVIEW_PHOTOS_SEEDED:-0}" = 1 ]]; then
        checks+=(-only-testing:VizInteractionUITests/Viz60UITests/testReviewPhotosImportAndSystemSticker)
    fi
fi
xcodebuild -project tests/Viz60/UIHarness/VizUIHarness.xcodeproj -scheme VizInteractionUITests -destination "platform=iOS Simulator,id=$simulator" -derivedDataPath /tmp/VizMediaReviewHarnessDerived -resultBundlePath "$result" -parallel-testing-enabled NO "${checks[@]}" CODE_SIGNING_ALLOWED=NO test
