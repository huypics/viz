# Viz 4.3.1 — UX regression

Targeted tests on the required iPhone 18 Pro simulator passed for left and right layer auto-scroll and for opening a selected audio layer's focused controls. The initial continuous journey reached the layer drag but failed: the first attempt targeted an off-screen text layer; a second began a drag that was cancelled. After explicitly selecting the visible newly added text and dragging its center, the journey passed on the prior text-sheet detent. The unselected drag cancellation remains an interaction concern, not a proven fix.

The journey uses generated synthetic media, plays and scrubs, selects and splits a clip, chooses a filter, applies crop, adds text and audio, expands layers, moves the selected text, performs Undo/Redo, reopens the project and opens Export. It does not verify the complete encoded output or audio timing. The final-detent and complete-suite results are recorded below when available.

Five-language layouts, Dynamic Type, VoiceOver, realistic-footage aesthetics and full focus-workspace behavior are not verified. Independent preview/export parity, two-finger pan, audio synchronization, the cold-render outlier and legacy Crop limits remain open.

## Final simulator run — 2026-11-11

On iPhone 18 Pro / iOS 27.2 (DDE8FC55-14EF-48A9-8D90-5BEF422CB461), the final Debug build succeeded. The complete XCUITest suite executed 28 tests: 27 passed and one failed. `testMoveFromThirteenTowardOne` landed at 0.356 s, outside 1.0 ± 0.6 s. A separate repeat landed at 0.261 s and failed again. The full-width viewport changes the travel distance of this timed edge-hold test, but the cause has not been isolated; do not consider this interaction verified. Independent left- and right-edge autoscroll tests, text trimming, and the focused selected-audio test passed.

The final continuous journey passed in 53.936 s including XCTest overhead. It opened a generated project, played, scrubbed, selected and split a clip, applied a filter and crop, added placeholder text and audio, expanded layers, moved selected text, undid/redid, reopened, and opened Export. Audio focus was tested separately; this journey did not type new text or encode/export its resulting project. Earlier unselected-layer drag was cancelled, so that interaction remains a concern.

A separate DEBUG mixed video/image MP4 export check reported square content bounds of 72×72 at 2.0 s and 2.5 s at the clip boundary. This verifies that narrow synthetic case, not general independent preview/export or audio parity. No five-language, Dynamic Type, physical device, waveform, or complete audio synchronization testing was performed. Inspected synthetic fixture screenshots are in `QA/Viz431/`.
