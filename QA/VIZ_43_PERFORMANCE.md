# Viz 4.3 — performance and screen space

No repeated editor-open, sheet-open, scroll, drag, layout-switch latency or memory measurements have been collected. XCUITest timing is not touch-to-display latency. The experiments alter SwiftUI layout state and do not intentionally call the composition builder solely for a concept switch; the absence of unintended rebuilds has not been profiled.

Initial synthetic simulator screenshots (402×874 pt screen) and accessibility geometry showed collapsed main timeline heights A 58 pt, C 58 pt, and expanded B 283 pt. Approximate visible portrait-video rectangles measured from the screenshots were A 329×586 pt, B 202×361 pt, C 322×575 pt. These correspond to approximately 55%, 21%, and 53% of the entire screen area respectively; values are fixture- and state-specific, include the video control overlay, and are not general device-layout guarantees. The final screenshots and measurements should be checked after the suite.

No FPS, latency improvement, cache benefit, physical-device performance or lack of regressions is claimed. Previous unresolved risks include independent preview/export parity, two-finger pan, audio timing, the cold-render outlier and legacy Crop limitations.
