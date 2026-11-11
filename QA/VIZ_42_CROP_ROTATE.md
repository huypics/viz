# Viz 4.2 Crop & Rotate — partial acceptance

## Implementation

`ClipCrop` stores an optional per-item aspect choice, custom aspect ratio, zoom and normalized pan values. Older project data decodes with no crop and keeps its former rendering path. Legacy single-video projects store the crop at project level without converting their timeline; main-track clips store it independently. Split segments inherit the struct. A crop sheet edits a local draft; Cancel and swipe dismissal discard it, while Apply commits through the existing sheet transaction as one undoable change. Applying an unchanged neutral draft does not rewrite an older clip's rotation behavior.

The sheet samples a bounded source frame on a background task, renders a draft through the shared Core Image crop geometry on a serial worker, and displays a stationary thirds grid. Pinch and two-finger pan use simultaneous UIKit recognizers. The angle slider changes only draft state while open; it does not request an AVComposition rebuild per slider update. The preview shows a sampled **source frame**, not live playback with the project's LUT, adjustments, text, GIFs or overlays. It should not be treated as a full-fidelity composited preview. The final project canvas retains its aspect; a clip crop with a different aspect is fitted into it, leaving black letterbox/pillarbox areas.

Presets are Original, 16:9, 9:16, 1:1, 2:3, 3:2 and Custom. Custom is currently a ratio slider, not freeform draggable crop-boundary handles. Pan and zoom are constrained to the inscribed source area. For cropped stills, an aspect-preserving proxy is used before applying the crop, capped at 4096 pixels on the long side. The crop grid and controls are SwiftUI-only and are not part of the export composition; no separate decoded grid-exclusion test was run.

## Observed tests

- Baseline `35641c9`: all 12 pre-existing XCUITests passed on the specified iPhone 18 Pro simulator before implementation.
- A real UI test changed ratio and slider, pinched from 1× to approximately 1.49×, canceled, then applied a 1.49×/approximately 90° draft and verified it after undo, redo and reopening. The user-interface test did not independently establish two-finger pan or continuous presented-frame latency.
- A separate real UI test opened a generated still-image first clip, selected 1:1, applied and reopened the project with the choice retained.
- Ratio controls and Reset were exercised by XCUITest. Screenshots use synthetic media and are held in local XCTest result bundles, not Git. The sampled screenshot `/tmp/viz42-release-shots/5D010D92-1019-46A6-999F-77F34C88DC24.png` was inspected; its thirds lines are visible at original pixel resolution.
- An intermediate run of all 14 then-existing XCUITests passed after the initial crop implementation. The final source adds a photo UI test and localized labels; final-suite status is recorded below after execution.

## Performance and limitations

A 30-sample simulator benchmark measured serial crop Core Image rendering plus PNG encoding for a 320×180 synthetic source: p50 2.46ms, p95 104.17ms, maximum 640.50ms including cold work. It is not gesture-to-display latency, a GPU profile or an FPS measurement. No comparable before/after crop baseline, main-thread stall trace, memory peak or physical-device GPU data was collected. Slow/cold preview updates therefore remain a performance concern.

Two-finger pan, interrupted gestures, actual playback while cropping, independent clip-to-clip UI interaction, accessibility scaling and five-language visual layouts remain unverified. The source preview does not include filters or overlays. Mirrored/preferred-transform media and legacy-project UI behavior require additional tests. Full acceptance is not met.

## Final-source regression

The final Debug build succeeded with no project-owned compiler warnings (Xcode emitted its App Intents metadata skip warning). The final-source simulator suite executed **15 XCUITests, 0 failures**, including all 12 original timeline tests and three crop UI tests. The video UI test observed pinch zoom 1.49 and rotation approximately 89.9°, then verified both after apply, undo/redo and reopening; the image UI test verified square crop persistence. The final crop screenshot `/tmp/viz42-final-shots/492C061E-54C5-4783-B2DA-D1F08FFC0591.png` was inspected locally. The result bundle is `/tmp/VizUITestDerived/Logs/Test/Test-VizInteractionUITests-2026.11.11_08-43-02-+0700.xcresult`; no screenshots or personal media were added to Git.

The final source includes localized new crop labels for Vietnamese, Japanese, Korean and Simplified Chinese, but no language-specific screenshots or accessibility layout tests were run.
