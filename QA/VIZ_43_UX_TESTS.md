# Viz 4.3 — interaction QA

The comparison uses only generated synthetic fixture media on iPhone 18 Pro simulator, iOS 27.2, `DDE8FC55-14EF-48A9-8D90-5BEF422CB461`. The three concepts share the same EditorModel and timeline; A and C start collapsed, B starts expanded when launched with the test argument. A DEBUG header menu can change concepts without changing project content.

The initial concept test captured and inspected all three screens and exercised playback, layers and export navigation, but failed its Export assertion because the test used `Export Video` instead of the actual `Export video` accessibility label. The test was corrected; the final run result is recorded below. Those early screenshots are prototypes, not evidence that every requested flow passed.

Not yet verified separately for each concept: tap counts, screen reader behavior and save/reopen/export from the concept-specific workflows. Existing baseline tests cover some of those in the default layout only. Do not treat a shared implementation as proof of each variant's interactions.

The initial failed test also produced `/tmp/viz43-early/9FB17A48-E02B-487B-B5EB-9BBA928EFC33.mp4`. Frames sampled around the A, B and C interaction portions were inspected; the recording ends on the simulator Home screen. It is temporary and not committed. It predates the final Focus Mode tool change and does not establish the corrected export assertion.

The final app build and the original 20 XCUITests plus `testViz43ConceptInteractions` passed 21/21 in 443.493 seconds. That concept test launched each generated project, captured screenshots, tapped Play/Pause, expanded layers and opened/closed Export. It did not execute all ten requested flows. Two additional targeted tests were added after this run to exercise switching and clip tools; their separate outcomes follow below. Result bundle: `/tmp/VizUITestDerived/Logs/Test/Test-VizInteractionUITests-2026.11.11_13-05-12-+0700.xcresult`.

Separate final-app targeted run: `testViz43ClipToolsAcrossConcepts` passed for A, B and C, tapping a main clip, Split, Filters/Cancel and Crop/Apply. `testViz43SwitchingPreservesPlayhead` passed switching A→B→C and checking the timeline accessibility value. Both tests passed (96.321 seconds total). A simulator interaction recording is available at `/tmp/viz43-interactions.mov`; several extracted frames of the three synthetic concepts were inspected. The recording is not committed because it includes the simulator Home screen and unrelated app icons. Frame samples are not performance measurements.

Additional targeted tests passed on the final app build:

- `testViz43LayerDragAcrossConcepts`: text start/end changed A 1.000–3.000→1.633–3.633, B 1.000–3.000→1.633–3.633, C 1.000–3.000→1.628–3.628 seconds. These are single rightward moves; the base suite separately covers both edges in the default layout.
- `testViz43ScrubAcrossConcepts`: a touch swipe changed the timeline accessibility value from 00:00 to 00:05 in A, B and C. This does not measure finger-to-frame latency.
- The `-VizCropMixedTest` export on the final app build passed exact-time square-boundary geometry: 72×72 at both 2.0 and 2.5 seconds in a 72×128 reduction. This is not a full per-concept export/parity validation.

The requested actions were exercised across separate generated-fixture tests, not as one uninterrupted end-to-end session. The owner has not reviewed the concepts, and five-language, VoiceOver, physical-device and iPad QA are unverified.
