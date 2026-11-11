# Viz 4.1.1 interaction QA

Environment: existing iPhone 18 Pro, iOS 27.2 simulator, `DDE8FC55-14EF-48A9-8D90-5BEF422CB461`. No other simulator was created or reset. Device Hub was not retried. A separate XCUITest harness launches the installed Viz app using `XCUIApplication(bundleIdentifier:)` and sends coordinate gestures. Its small host app exists only to provide an Xcode UI-test target.

## Fixture and procedure

A DEBUG launch with `-VizCreateUIFixture` generates a red/blue two-second movie, constructs three 0.4x segments (15 seconds total), and adds one text, one generated two-frame GIF, bundled music and sound. It creates a new project rather than replacing user projects; generated media stays in the simulator container. The project and text IDs are written to `ui-fixture-test.txt` under the app's `Library/Application Support/VizProjects`. Creating a fixture makes it the most recent project. The UI tests launch `-VizUIScreen layers`, which selects the most recent project; prepare a fresh fixture immediately before each independent test. The left-edge reproduction additionally requires the right-edge test first, so its text starts at 13–15 seconds. Tests are stateful and the full suite is not currently a one-command independent test matrix.

Build and install the Debug app, then run:

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcrun simctl launch DDE8FC55-14EF-48A9-8D90-5BEF422CB461 studio.viz.videoeditor -VizCreateUIFixture
xcodebuild -project tests/UIHarness/VizUIHarness.xcodeproj -scheme VizInteractionUITests -destination 'platform=iOS Simulator,id=DDE8FC55-14EF-48A9-8D90-5BEF422CB461' -derivedDataPath /tmp/VizUITestDerived CODE_SIGNING_ALLOWED=NO -only-testing:VizInteractionUITests/EditorInteractionUITests/testRightEdgeAutoScroll test
```

## Results

- UI automation established: `testOpenSyntheticEditor` passed, locating the real editor timeline, playback and Layers controls.
- Real text long-press drag executed: a 45-point drag changed a saved text layer from 1.000–3.000 to 1.648611–3.648611 seconds. Duration was preserved. Initial failed attempts targeted the accessibility element's full 900-point row frame, outside the visible segment; corrected coordinates were based on the viewport. The accessibility frame mismatch remains a usability/testing concern.
- Right edge: a 0.6s press, drag and 2s hold at the right edge moved text from 1–3 to 13–15 seconds. The final-build test passed undo to 1–3, redo to 13–15 and termination/relaunch persistence at 13–15. It does not establish finger tracking smoothness.
- Left edge: repeated test attempts starting at 13–15 seconds with playhead at 14 seconds produced 13–15 unchanged, including a diagnostic build with the context menu temporarily removed. The test remains failing; the cause could be hit testing, coordinate selection, gesture precedence or the auto-scroll implementation. No left-edge PASS is claimed. The diagnostic removal was reverted.
- Trim handles, cancellation, a 1→5→2 sequence, reverse movement, all layer types, touch-driven export and audio playback are unverified.
- Export after the separate successful 1→1.648611 drag: `-VizTextTimingExportTest` duplicated the saved synthetic project and compared actual decoded frames from exports with and without text at 1.448611, 2.648611 and 3.848611 seconds. Mean absolute channel differences were 0.0000, 0.47675 and 0.01166 respectively. This verifies the text's moved timing for that fixture; it is not a full visual/audio regression.

XCTest recordings and attachments live in `/tmp/VizUITestDerived/Logs/Test/*.xcresult` and `/tmp/viz411-*`; some contain simulator Home images and are not committed. The failed left-edge recording was inspected. Xcode emitted `xcrun ... simctl` diagnostics collection warnings after failed tests despite executing test gestures. No user media is included in this harness.

## Implementation limitations

The new 16ms task adjusts scroll offset based on edge proximity and adds accumulated scroll displacement to the local drag. It stops on completion, view disappearance or gesture-state cancellation. The right case was exercised, not the left case or an interruption. There is no verified displayed-frame latency, long-form audio, or comprehensive gesture-cancellation test. Context-menu, trim-handle priority and accessibility behavior require focused regression. Do not declare acceptance until the failing left case is diagnosed and fixed.

Final-build DEBUG `-VizSplitTest` also passed a synthetic split/reorder/persistence and trim undo/redo check; decoded exported samples were blue then red. This is a model/export test, not touch-driven trimming or reordering.

## 4.1.2 update

The previously failing left-edge interaction was reproduced and then passed after correcting the offset segment's hit shape; test fixtures are now created and cleaned independently. Real text, GIF, image, music and short-sound interactions and known remaining gaps are detailed in `QA/VIZ_412_ACCEPTANCE.md`. This update does not retroactively change the 4.1.1 test results above.

Final 4.1.2 target pass: both text edges, a touch-driven text move followed by decoded text export, and right-edge undo/redo/reopening passed on the final build. See `QA/VIZ_412_ACCEPTANCE.md` for the full matrix and unverified cases.
