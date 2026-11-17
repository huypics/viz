# Viz 4.3.3 synthetic stress fixtures

DEBUG-only presets generate owned test media and projects: A has 3 clips, 5 layers, 15 s; B has 12 clips, 10 layers, 60 s; C has 30 clips, 20 layers, 180 s. Each mixes a generated still and repeated generated video, text, a generated GIF, generated image overlays, bundled music and sound effects. B/C deliberately reuse source files and are not a test of many different codecs or high-resolution source decoding. Each test creates and removes only its own project. XCUITest performs ten forward/back fast swipe pairs and records timeline offsets and DEBUG seek counters. Tests do not establish visible frame delivery, audio synchronization or absence of all freezes.

The first valid A/B/C runs each passed ten forward/back filmstrip gesture pairs on 2026-11-11. Their largest measured timeline offsets were respectively 691.333, 696.333 and 601.333 pt, so this run exercised only the early part of each project. A further long-flick phase was added to cover more clip boundaries; results are recorded separately. The first attempt used the center of the expanded layers area rather than the filmstrip and failed movement assertions; it was stopped and its exact generated fixture cleaned up. That attempt does not establish a thumbnail-strip defect.

In the extended pre-fix run, project A could settle at offset 954 pt even though 15 s × 60 pt/s = 900 pt. The extra 54 pt exactly matched the add-media cell: the trailing spacer had not accounted for the cell. The production timeline spacer was corrected and an end-bound assertion added; the add-media control must remain hittable. Post-fix results follow after validation.

## Longer flicks and end correction

The pre-fix extended run passed its then-current movement assertions: A reached 954 pt, B 3654 pt and C 4912.667 pt (81.88 s). A/B each overshot their project end by the 54 pt add-media width; C did not reach its end. The app's trailing spacer now subtracts that width. On the corrected build, all three extended tests passed the unchanged movement checks plus the new end bound: A reached exactly 900 pt and the add-media button was hittable; B reached exactly 3600 pt; C reached 4824 pt (80.4 s). Each run included ten back-and-forth pairs and ten further forward flicks. This covers many boundaries but not the full 180 s, all combinations of layer actions, displayed-frame correctness, or continuous real-time playback.

## Acceptance limits

The generated clips are small synthetic sources and the long project reuses them. Ten pairs are separate fast synthesized drags with XCTest idle waits, not an uninterrupted 20-swipe human gesture or a displayed-frame benchmark. The 180 s case reached 80.4 s after correction, not the project end. Slow precision, seeking while thumbnails are known to still be generating, actual displayed-frame freshness, audio timing and full-duration playback remain unverified.

The synthetic 180 s screenshot captured after the post-fix long-flick run was inspected and is stored as `QA/Viz433/stress-180s.png`. It shows the playhead at approximately 1:20 in a 3:00 project; the visible rows are empty at that moment because the generated segments are placed at other times. This is a static capture and does not demonstrate smoothness or frame freshness during the gesture.

A separate post-fix mixed-media crop export decoded the requested square at the exact 2.0 s clip boundary and at 2.5 s: both measured 72×72 pixels in the test's raster. The previously existing UI reorder/export check passed in three focused instrumented attempts, with distinct video/image colors decoded at 0.5 and 5.5 s. These checks do not validate independent audio-layer timing or all per-clip settings after reorder.

## Acceptance status

- PASS (limited simulator scope): the final 32 original UI tests, three generated fixture sizes with the specified counts/durations and ten forward/back pairs each, timeline end bounds for the tested 15/60 s projects, one decoded reordered mixed-media export, and exact-boundary square crop export.
- FAIL / unresolved: intermittent reorder attempts in the extended run and a separate interrupted original-suite attempt; destination/gesture cause was not isolated. The final single rerun passing does not erase these failures. The layer accessibility element reports row bounds rather than segment bounds.
- UNVERIFIED: no user-visible freeze across all flows, continuous gesture reversal/cancellation, both reorder edges, full 180 s traversal, independent audio timing, settings preservation after reorder, no long-term memory growth, real presented-frame latency, cache-hit rate, real-device performance and controlled before/after performance.
