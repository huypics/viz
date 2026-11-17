# Viz 4.2.4 — live crop gestures

## Implemented

The existing UIKit pinch and two-finger pan recognizers now restore their own starting zoom or offset when an active recognizer is cancelled or fails. Ended gestures keep their draft changes. The restoration code is guarded by an active flag so a recognizer that never began cannot undo a previous gesture. This is a focused cancellation fix; it does not change the project until Apply.

The DEBUG-only fixture can generate an asymmetric portrait video with a green quadrant and moving yellow marker, without personal media. Three new XCUITests inspect actual screen pixels: the 1:1 aspect switch while paused and playing; 180-degree rotation while paused and playing on the patterned video; and a simulator pinch on the patterned video while paused. Separate observation repetitions test a paused aspect change. The initial pinch test sampled outside its marker and failed; inspecting the simulator recording identified the correct marker location, and the rerun passed. These are specific points/gestures, not full pixel parity or multi-touch coverage.

## Acceptance matrix

| Requirement | Result | Evidence / limit |
| --- | --- | --- |
| Main-track Crop playback | PASS for generated fixture | Existing UI test and 4.2.3 inspected frames |
| Aspect visibly changes while paused/playing | PASS for sampled point | `testCropDraftChangesDisplayedPixels`, 255→0 |
| Rotation visibly changes while paused/playing | PASS for sampled point | `testCropRotationVisibleDuringPlaybackAndPause`, green dominance 254→−254 and 254→−255 |
| Pinch visibly changes paused preview | PASS for one synthetic marker | `testCropPinchChangesDisplayedPixels`, yellow dominance 254→1 |
| Two-finger pan and simultaneous pan/zoom | UNVERIFIED | No supported physical multi-touch automation executed |
| Gesture cancellation/interruption | UNVERIFIED | Rollback implemented; no actual interrupted multi-touch test |
| Rapid changes and no stale frame | UNVERIFIED | No exhaustive frame-order test |
| Apply/Cancel, undo and reopen | PARTIAL | Existing UI crop test exercises basic transaction; rapid/repeated cases unverified |
| Legacy live Crop | UNVERIFIED / NOT IMPLEMENTED | Legacy retains existing sampled-only behavior; export and full persistence not revalidated here |
| Audio synchronization and observer lifetime | UNVERIFIED | No audio-timing measurement or repeated lifecycle stress |

A simulator recording from the initial patterned pinch run was inspected; [before](Viz424/pinch-before.png) and [after](Viz424/pinch-after.png) show the synthetic yellow source marker before it moves out of view. The original test's fixed point was outside the marker and its assertion failed; the point was corrected after reviewing the recording, and the test then passed. Recording (temporary, not committed): `/tmp/viz424-pinch-attachments/8BAE1DC7-6209-45A6-A8D1-22E39745F9A0.mp4`.

Final-source XCUITest result: **20/20 passed** in 385.528 seconds on iPhone 18 Pro simulator `DDE8FC55-14EF-48A9-8D90-5BEF422CB461`; this includes all 16 established tests and four new tests. Result bundle: `/tmp/VizUITestDerived/Logs/Test/Test-VizInteractionUITests-2026.11.11_11-52-15-+0700.xcresult`. Test duration is not frame or gesture latency.
