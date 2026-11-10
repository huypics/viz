# Viz 4.0 test results

- Clean baseline and post-change Debug builds: succeeded for the existing iPhone 18 Pro simulator; zero project-owned compiler warnings observed. Xcode emits an App Intents metadata extraction skip warning.
- Installed and launched the changed app on that simulator. `-VizLayerMappingTest`: PASS for deterministic 1s to 5s movement, bounds and snapping. This is a calculation test, not a touch, drag, export or undo test.
- Still-image thumbnail change: build validated; visual and cancellation behavior are not independently verified by a touch-driven test in this iteration.
- Existing 2.9 acceptance records report synthetic speed and filter-all export checks. They are historical evidence, not a full current export regression.
- No current full crop, rotate, full touch-driven editor workflow, image thumbnail visual inspection, accessibility audit, save/reopen regression or export validation was completed. No performance improvement is claimed.
- Simulator UI automation: Device Hub app selection failed; Time Profiler could not attach. Do not interpret this as proof no other UI testing approach exists. Add XCUITest coverage and inspect screenshots and exported frames next.
- Concept artwork is schematic, not a working app or realistic visual preview.
- Inspected one post-build Home screenshot at `/tmp/viz40-after.png`; it shows the app launched with the project grid. It contains simulator project imagery, is not committed, and does not validate editor screens.
