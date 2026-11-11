# Trim interaction follow-up

Baseline `35706a2bbef0a91741b04e8cf92dfd44fa338e36`, branch `feature/viz-43-design`; iPhone 18 Pro / iOS 27.2 simulator DDE8FC55-14EF-48A9-8D90-5BEF422CB461. The CoreMedia audio crash documented in `VIZ_TRIM_STABILITY_SUMMARY.md` remains a release blocker; this iteration did not investigate or fix it.

Layer trim feeds the existing measured-geometry edge auto-scroll and adds accumulated scroll displacement to the finger translation. A draft remains local until release. While a layer is trimmed, playback is paused if necessary; the preview seeks inside the overlap of the original and draft time intervals, then playback resumes if it was active. This uses the existing player and seek scheduler; no composition is rebuilt for each draft update. It does not prove that a decoded or displayed frame is immediately current. Video handle movement and commit use the same source-bound clamp; source extension remains permitted where source media exists. An interrupted clip drag clears its transient state.

## Executed checks

- Baseline build and `testTrimBothTextEdges`: PASS, start/end 1.333/2.667 s. Log `/tmp/viz-trim2-before.log`.
- Initial focused run: 4/5 passed; the new clip-handle test failed because the handles were not independently exposed to accessibility. Log `/tmp/viz-trim2-focused.log`. A later focused run also failed that new check because a 44-point accessibility child was mistaken for the full clip; four other cases passed. Log `/tmp/viz-trim2-final-focused.log`. These are retained failures; the clip-handle accessibility limitation remains.
- Corrected coordinate-driven video test: PASS. The union of its thumbnail frames measured 257.33 → 242.00 → 227.33 points after actual start/end drags. Text trim/undo/redo/save/reopen also passed. Log `/tmp/viz-trim2-retest.log`.
- Sustained right-edge layer trim: PASS in two focused runs; the final run moved the synthetic text end from 3.0 to 10.478 s. This does not establish smoothness or left-edge behavior.
- Text trim while playing: the UI test observed a successful trim and the playback control returned to Pause (playing state). It did not validate displayed-frame freshness, actual audio continuity or seek-to-display latency.
- Both ordinary text edges, selected short-sound accessibility geometry and layer long-press movement passed in focused runs. No per-frame AVComposition rebuild was added to the trim path by inspection; this is not an Instruments measurement.

## Visual evidence and limits

Baseline recording `/tmp/viz-trim2-before.mp4`; post-change recordings `/tmp/viz-trim2-final.mp4` and `/tmp/viz-trim2-verified.mp4`. They contain simulator home/recent-project views and remain local, not in Git. Selected consecutive screenshots around the automated trim were inspected. Real XCUITest gestures are captured, but the simulator does not display a touch indicator; the short automated movements and available samples are insufficient to prove continuous finger tracking or the absence of snap-back. The reference footage is not a complete comparable visual acceptance demonstration. Selected samples from the later recording also showed a timecode/frame mismatch during a transition; persistence and cause were not determined.

Left-edge trim auto-scroll, reversal during one gesture, interrupted gesture cancellation, minimum-duration behavior, still-image/audio/GIF/overlay trim, visibly correct playback while dragging and independent preview/export parity remain UNVERIFIED. The current clip trim handles are not independently exposed to XCUITest accessibility. Simulator recordings do not prove physical-device performance.

Short local comparison extracts are `/tmp/viz-trim-comparison-before.mp4` and `/tmp/viz-trim-comparison-after.mp4`. Review of the extracts found partially drawn simulator frames during the recorded interaction; their cause is not established. They do not satisfy the requested clear visual proof of continuous tracking, release, and preview correctness. Neither extract is committed.

## Full final-source suite

The complete simulator XCUITest suite finished with **50/50 tests passed** in 1,715.962 seconds, including the four new trim tests. Result bundle: `/tmp/Viz435UITests/Logs/Test/Test-VizInteractionUITests-2026.11.11_21-39-44-+0700.xcresult`; log: `/tmp/viz-trim2-full.log`. Each long stress variant ran once. One passing run per variant does not resolve the previously reproduced intermittent CoreMedia crash. The two earlier focused-run failures above remain part of the record and are not erased by the later pass.
