# Viz 4.3.1 — performance

The layout changes do not intentionally recreate an AVPlayer or rebuild an AVComposition when expanding tracks or entering a sheet; this has not been confirmed with a composition-rebuild trace. Timeline thumbnails and rendering remain on their existing paths. No comparable editor-open, sheet-open, drag, scroll, frame-presentation, memory or main-thread measurements were collected in this iteration. XCUITest journey duration is not interaction latency. No FPS, GPU or performance-improvement claim is made.

The earlier 671.857 ms synthetic cold rasterization outlier remains unexplained; the absence of a recurrence in a small number of later synthetic runs does not establish a fix.

## Observations from final run

Six XCTest layer-expansion tap calls took 343.06, 328.89, 332.97, 332.64, 326.58 and 339.43 ms (median 332.80 ms). These are test-process wall times, including synthesized event delivery and idle waits; they are not gesture-to-visible-update latency and there is no matching baseline. The continuous test's 53.936 s includes all automation waits and is not a responsiveness measurement. No frame presentation, peak memory or main-thread stall measurements were captured. Performance non-regression is therefore unverified.
