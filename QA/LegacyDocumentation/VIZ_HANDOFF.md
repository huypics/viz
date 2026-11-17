# Viz development handoff

As inspected: branch `main`, HEAD `b991780`; no remote. The working tree contains pre-existing project configuration and localization edits and staged app-icon assets. Preserve them. This handoff is based on the working tree, not only HEAD.

## Architecture and files

SwiftUI iOS 18+ app: `Viz/VizApp.swift`, `ContentView.swift`, `EditorView.swift`, `EditorModel.swift`. `ProjectModel.swift` and `ProjectStore` persist non-destructive project state and local media. `MainTrackEngine.swift` composes ordered video/image items and provides shared preview/export CI composition; `AudioEngine.swift` handles legacy audio. `FilterEngine.swift`, `LUTLibrary.swift`, PICS additional filters and bundled LUTs implement filters. Text, overlays, owned GIFs, audio and sticker rendering have separate renderer/browser files. `DesignTokens.swift`, `MainClipCell.swift` and `VizIcon.swift` define UI. `SelfTest.swift` contains DEBUG-only simulator fixtures. `Viz.xcodeproj`, `Config/Viz.xcconfig`, `Viz/Assets.xcassets`, string catalogs and bundled fonts are required.

## Verified and unfinished

See `QA/VIZ_29_ACCEPTANCE.md` and `QA/Viz30/TEST_REPORT.md` for precise evidence. Simulator synthetic video/video/image export passed with text, timed GIF, LUT and non-silent added audio. Model tests covered split/reorder/trim, draft cancellation, undo/redo and persistence. Six speeds 0.1x–10x were tested on a one-second audio-bearing clip with expected durations and decoded non-silent audio. Apply-to-All Saigon Chrome changed sampled exported frames on two videos and one image; zero intensity matched the baseline. These are not complete touch-driven or long-form tests; pitch and all frame timestamps remain unverified.

Crop model/gesture/export and immediate rotation preview/grid are missing. Layer long-press edge auto-scroll and live rendering are incomplete; gesture conflicts and short-clip handles need touch testing. Sticker/Overlay and some custom sheets do not have universal draft cancellation. Apply-to-All previews only the selected clip until Apply. Completed canceled audio imports may leave unreferenced project-local copies. A user recording contained a sampled black preview; its cause and duration are unknown. Coalesced seek uses one in-flight and newest pending seek, but real displayed-frame latency and hitch reduction are not measured. No current crash is established by the available evidence.

Export remains subject to simulator codec support, source orientation, SDR/HDR and layer-sync limitations; HDR export is disabled. Original C0088 H.264 High 4:2:2 previously failed simulator decoding; do not claim otherwise without testing. PICS LUT redistribution rights are unconfirmed; see `ASSET_LICENSES.md` and `APP_STORE_RIGHTS_AUDIT.md`. Third-party provider GIF embedding is disabled pending rights. Do not modify PICS.

## Build and tests

Use only existing iPhone 18 Pro iOS 27.2 simulator `DDE8FC55-14EF-48A9-8D90-5BEF422CB461`; do not create, reset or download simulators. Build:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project Viz.xcodeproj -scheme Viz -configuration Debug -destination 'platform=iOS Simulator,id=DDE8FC55-14EF-48A9-8D90-5BEF422CB461' -derivedDataPath /tmp/VizDerived CODE_SIGNING_ALLOWED=NO build
```

After installing the built app using `xcrun simctl install`, DEBUG launch arguments include `-VizSplitTest`, `-VizSeekBenchmark <project-UUID>`, `-VizSpeedMatrixTest <project-UUID>`, `-VizAllFilterExportTest <project-UUID>`, `-VizCreativeDraftTest <project-UUID>` and `-VizLayeredMultiClipTest <project-UUID>`. Reports are written in the app container `Library/Application Support/VizProjects`. Simulator fixture project IDs are local state, not bundled: `412696AD-0399-4E66-8D52-D9CCBCAA6E2F` (synthetic video/video/image) and `FEE4CB17-BA1B-4439-AA96-5276B5F19CAD` (audio-bearing fixture). They may not exist in a future simulator. User source recordings under Downloads must remain untouched and are not in the snapshot.

## Next priorities

See `NEXT_SESSION.md`: implement real per-clip crop with preview/export parity; responsive rotate; reliable layer drag/auto-scroll; profile and reproduce actual gesture latency; complete touch-driven regression before UI expansion. No remote backup should contain the existing Git history or QA screenshots of personal media.

## Viz 4.0 clean branch update

The clean source root is `85e87fbdc482498853ce2745bf782c6279523436`; the private `huypics/viz` remote was empty and received only that sanitized root on `main` and `redesign/viz-4`. Continue development on `redesign/viz-4`; do not import the original repository's personal-media history. This iteration moves still-image timeline thumbnail decoding off the main actor. It does not complete crop, real-time rotation, auto-scroll or end-to-end touch/export validation. See `QA/VIZ_40_PERFORMANCE.md`, `QA/VIZ_40_TEST_RESULTS.md`, and `QA/VIZ_40_SCORECARD.md`. Schematic layout ideas are in `QA/Viz40/CONCEPTS.md`.

## Viz 4.1 performance iteration

See `QA/VIZ_41_PERFORMANCE.md` and `QA/VIZ_41_REGRESSION.md`. Main-track rebuild now retains the existing player until a replacement is ready; cancellation checks and filter thumbnail cancellation were added, plus DEBUG signposts. Synthetic export and player-state tests passed with the limitations documented there. No displayed-frame latency or smoothness improvement is established. Layer edge auto-scroll and actual touch validation remain open.

## Viz 4.1.1 interaction work

A standalone XCUITest harness and DEBUG synthetic 15-second fixture are available; see `QA/VIZ_411_INTERACTION.md`. Real right-edge long-press movement, undo/redo and reopen passed; an independently saved moved-text project also passed decoded export timing comparison. The left-edge gesture test still fails and the harness tests are stateful. Visible latency and performance improvement remain unmeasured. New edits cancel an in-flight player rebuild immediately; stale-preview behavior still needs visual regression.

## Viz 4.1.2 timeline work

See `QA/VIZ_412_ACCEPTANCE.md`: offset layer hit shapes, actual scroll geometry, selection/trim precedence, and short-layer hit regions were revised. Independent XCUITest fixtures and cleanup are in `tests/UIHarness`. Real edge/text/export checks now run; cancellation, non-text exported timing, visible latency and physical-device validation remain open.

## Viz 4.2 crop work

`ClipCropRenderer`, `CropEditor`, and optional per-clip/legacy crop state are implemented. Synthetic crop exports and partial UI interaction checks are documented in `QA/VIZ_42_CROP_ROTATE.md` and `QA/VIZ_42_EXPORT_PARITY.md`. Custom aspect currently uses a slider rather than freeform handles; the crop preview is a sampled ungraded source frame. Mirrored media, two-finger pan, full preview/export parity, non-text layer export timing and crop responsiveness remain release blockers.
