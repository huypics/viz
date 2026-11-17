#!/bin/bash
# Run only against the explicitly named simulator; this script never erases it.
# Seed the documented synthetic Photos and Files fixtures before running.
set -euo pipefail
if [[ $# -ne 1 ]]; then
  echo "Usage: $0 /absolute/path/to/new-result.xcresult" >&2
  exit 2
fi
case "$1" in /*) ;; *) echo "Result path must be absolute" >&2; exit 2;; esac
if [[ -e "$1" ]]; then echo "Result path already exists: $1" >&2; exit 2; fi
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
export PATH="$DEVELOPER_DIR/usr/bin:$PATH"
readonly viz_device="${VIZ_SIMULATOR_ID:-DDE8FC55-14EF-48A9-8D90-5BEF422CB461}"
readonly viz_root="$(cd "$(dirname "$0")/../.." && pwd)"
readonly viz_app_derived="${VIZ_APP_DERIVED:-/tmp/Viz60Derived}"
readonly viz_test_derived="${VIZ_TEST_DERIVED:-/tmp/Viz60HarnessDerived}"
cd "$viz_root"
xcrun simctl bootstatus "$viz_device" -b
xcodebuild -project Viz60.xcodeproj -scheme Viz60 -configuration Debug \
  -destination "platform=iOS Simulator,id=$viz_device" -derivedDataPath "$viz_app_derived" \
  CODE_SIGNING_ALLOWED=NO build
xcrun simctl install "$viz_device" "$viz_app_derived/Build/Products/Debug-iphonesimulator/Viz60.app"
xcodebuild -project tests/Viz60/UIHarness/VizUIHarness.xcodeproj -scheme VizInteractionUITests \
  -destination "platform=iOS Simulator,id=$viz_device" -derivedDataPath "$viz_test_derived" \
  -resultBundlePath "$1" -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO test
