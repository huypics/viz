# Viz 4.2.1 performance observations

Simulator: iPhone 18 Pro, iOS 27.2, DDE8FC55-14EF-48A9-8D90-5BEF422CB461. These are diagnostic synthetic 320×180 raster tests, not gesture-to-display latency or a frame-rate measurement. Each run has 30 serial samples; three runs are shown. They do not measure the complete new composited preview.

| Workload | p50 ms (runs) | p95 ms (runs) | maximum ms (runs) |
| --- | --- | --- | --- |
| Before: PNG input, crop, CI PNG output | 3.990, 4.091, 4.108 | 52.778, 12.012, 13.338 | 361.870, 103.834, 112.010 |
| After: predecoded CGImage, crop, CI CGImage output | 1.082, 2.118, 2.075 | 17.134, 15.629, 15.510 | 315.145, 119.443, 111.699 |

The input path changed, so these are not matched end-to-end measurements. No improvement is claimed for cold-start maxima. In separate stage instrumentation the first of three cold samples spent 671.857 ms in `createCGImage`; the other two took 5.611 and 6.267 ms. Lazy Core Image decoding and GPU/context initialization may occur there, so this is not an isolated GPU measurement. First-sample PNG encoding after rasterization was 0.426, 0.225 and 0.232 ms. Warm rasterization p50/p95 across the three runs was 1.017/1.242, 1.944/3.150 and 1.829/2.973 ms; 29 samples per run. Other stages measured CIImage setup, crop graph construction and final PNG encoding, not display publication.

The live editor now avoids PNG serialization during crop updates, reuses its CIContext and serializes render requests through an actor. Cancellation is checked before publishing. Full-composite performance, first correct preview, pan/rotation touch-to-display latency, memory peak and GPU utilization are unmeasured; the serious cold outlier remains unresolved.

The existing simulator UI suite passed 15/15 in 280.075 s of test execution on the final source. Test duration is not a touch-response measurement. Its generated crop screenshot was visually inspected; no continuous recording or frame-presentation timing was captured.
