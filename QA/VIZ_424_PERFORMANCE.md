# Viz 4.2.4 — performance evidence

The test `testCropPausedUpdateObservation` repeatedly toggles the crop aspect on the existing simulator and polls a screenshot pixel. In one six-observation run it recorded 172.70, 157.44, 157.15, 143.58, 157.21 and 146.33 ms **after the XCUITest tap call returned** until the screenshot inspection returned a matching pixel. These values include screenshot capture, accessibility and test-process overhead; they exclude the time consumed by the tap call. They are neither input-to-display latency nor evidence of 60 fps, and there is no comparable baseline. No percentile is claimed for six observations.

Sheet-open to first displayed correct frame, source decode, playback startup, live gesture-to-display latency, cold/warm user-visible stalls, CPU/GPU load and peak memory were not measured. The previous 671.857 ms cold rasterization outlier has not been diagnosed; later synthetic CI samples cannot prove it resolved. No performance improvement is claimed for the gesture cancellation change.

The same test, rerun as part of the full suite, observed 152.61, 146.56, 160.49, 156.04, 159.38 and 155.61 ms after tap return. The same limitations apply: screenshot polling is only an upper observation bound from an automation event, not gesture-to-display latency, and these runs do not establish a before/after improvement.
