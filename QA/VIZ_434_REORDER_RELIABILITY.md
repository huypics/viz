# Viz 4.3.4 reorder reliability

Baseline: `8b622009476804e858b49625cd4b20f0867c15c8`, existing iPhone 18 Pro / iOS 27.2 simulator. The clip body combines SwiftUI `.draggable`, `.dropDestination`, and `.contextMenu`; trim handles have separate higher-priority gestures.

Thirty independent `testClipReorderGesture` iterations were run against the baseline, each launching its own generated fixture, performing an adjacent video/image drag, checking order, reopening the saved project, and checking decoded export order. **30/30 passed.** Raw result: `/tmp/Viz434Tests/Logs/Test/Test-VizInteractionUITests-2026.11.11_16-49-44-+0700.xcresult`; log: `/tmp/viz434-reorder-baseline.log`. These successes do not erase the prior documented intermittent unchanged-order failure in `VIZ_433_RELIABILITY.md`. Earlier traces show context-menu content can be constructed even for a successful drop, so its appearance alone does not identify the failure mechanism. The intermittent root cause remains **UNVERIFIED**; no replacement gesture was introduced without a reproducible cause.

The independent 30 single-swap runs do not verify cancellation, reversal, edge auto-scroll for reorder, first drag after trim, or physical touch reliability. Existing failed-repeat evidence remains a release blocker. Local xcresult files can contain machine-specific information and are not committed.

## Reproduced competing interaction and correction

On the instrumented candidate the repeated same-project test stalled on its first drag. A simulator screenshot was captured and visually inspected at `/tmp/viz434-reorder-wait.png`: the native destructive **Delete clip** menu was visibly open. The current fixture's final trace line was `context menu shown`, with no subsequent destination-target or drop callback. XCTest remained waiting for application idle until the run was deliberately interrupted. This is direct evidence of a blocked automated interaction coincident with a competing menu; it does not establish that every earlier intermittent failure shared this mechanism. The screenshot is synthetic and kept local.

The clip-body context menu was removed so the system drag no longer competes with that destructive long press. Deletion remains available as an explicit **Delete clip** button in the selected-clip toolbar and is disabled when the project has only one main-track clip. The existing drop implementation, clip identities, undo transaction and trim recognizers are otherwise unchanged. The same repeated test then executed 10/10 back-and-forth adjacent swaps and reopened its project successfully (`/tmp/viz434-seek-after2.log`). This is one fixture, not 30 independent post-fix fixtures, and does not verify both-edge reorder or cancellation.

## Final-source independent repetition

On the final restored-source build, `testClipReorderGesture` was run with `-test-iterations 30`: **30/30 independent fresh-fixture attempts passed**, each asserting clip ordering, reopening the saved fixture, and checking decoded video/image ordering. Total test time was 800.295 s. Log: `/tmp/viz434-reorder-final30.log`; result bundle: `/tmp/Viz434WorkTests/Logs/Test/Test-VizInteractionUITests-2026.11.11_18-01-20-+0700.xcresult`. This and the 10 successive swaps narrow the observed failure but do not prove the original mechanism, test physical gestures, or verify drag cancellation and edge reorder.
