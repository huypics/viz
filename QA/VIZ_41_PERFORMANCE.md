# Viz 4.1 performance investigation

Environment: existing iPhone 18 Pro simulator, iOS 27.2, Debug, 10 November 2026. Simulator is not a physical-device CPU/GPU benchmark. No personal recording or simulator media is committed.

## Recording content investigation

Decoded the supplied 18.04-second recording at 0.5-second intervals (36 samples), inspected a contact sheet, and compared adjacent downsampled 60×130 RGBA frames using mean absolute byte difference. The 15.0→15.5s interval had a difference of 20.147/255 and visibly changed from a dark scene to a person while the timeline changed. At 6.5–7.0s a context menu is visible; at 7.5–9s the timeline position changes. The preview remains dark in sampled frames from 0–15s, but contains discernible image content: darkness is not proof of a black render failure. Differences near zero (for example 12.0→12.5s: 0.002) do not establish a freeze because the user or underlying image may be still. The recording lacks touch markers; action onset, exact response delay and causal reproduction cannot be established from these sparse samples. A full frame-by-frame motion/touch comparison and reproduction remain open. The contact sheet stays in `/tmp/viz41-recording-contact.png` and contains personal imagery.

## Measured baseline and after

Five runs of `-VizSeekBenchmark` on the same existing synthetic mixed-media project, submitting 120 requests and polling AVPlayer's current time every 10ms:

| | p50 | nearest-rank p95 (five samples only) |
|---|---:|---:|
| Baseline 4.0 | 12.280 ms | 12.494 ms |
| This change | 12.368 ms | 12.431 ms |

After samples in ms: 10.500, 12.368, 12.431, 12.431, 12.354. This is **player-time convergence**, not request-to-decode, request-to-display, gesture latency or hitch frequency. Five measurements and 10ms polling do not support a speedup claim. No measured CPU, GPU, peak memory, cache effectiveness, or displayed-frame data was obtained.

## Findings and changes

Static audit identified that each main-track rebuild paused the player and immediately marked the preview unavailable, before asynchronous composition preparation had finished. This is a confirmed code path, not a proven cause of the owner's recording. The old player item now stays visible/playing while the replacement is prepared; cancellation prevents obsolete builds from installing. At replacement the current playback state is retained. A short DEBUG simulator test confirmed the old item stayed installed during rebuild, replacement occurred and player time advanced 0.502s in a 0.5s observation. This does not prove zero visual interruption or uninterrupted audio. The previous frame can temporarily show old edits while the next build is pending; displayed-frame correctness needs testing.

Composition building now checks cancellation between media/audio layers and repeated audio insertions, limiting obsolete work at those boundaries. An in-progress system operation or shared still proxy is not interrupted. Filter thumbnail tasks propagate cancellation and do not publish a result when the parent was cancelled; Core Image rendering already in progress cannot be interrupted. No total improvement has been measured for either change.

DEBUG-only os_signpost events cover rebuild requests and seek requests; intervals cover main-track builds, main-track thumbnail preparation, and AVPlayer seek completion. They do not measure gesture-to-screen, actual decode/display, SwiftUI body frequency, cache, memory or black frames. Use signpost-enabled Instruments runs plus explicit display and touch instrumentation next. No GPU or cache policy was changed without evidence.

`xctrace record --template 'Time Profiler' --attach <simulator app pid>` failed with `Cannot find process for provided pid`; Device Hub selection failed with `cgWindowNotFound`. No trace was acquired. Continue with XCUITest and a supported Instruments launch/attach path; neither real interaction nor reproducible stalls were verified here.

## Open high-priority issues

Layer edge auto-scroll, live timing feedback, crop/rotation and several real gestures remain incomplete or unverified. Repeated sheet-open tests, longer clips, many layers, memory pressure, physical-device measurements and full before/after interaction recordings are outstanding. No reliable numeric product-performance score can be assigned with available measurements; 9.5/10 is not established.
