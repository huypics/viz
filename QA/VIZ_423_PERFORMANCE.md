# Viz 4.2.3 performance

The implementation builds the crop player's composition once on sheet opening and updates a small lock-protected crop draft during gestures; it does not intentionally recreate AVComposition for each change. It reuses the compositor and existing Core Image resources. While playback is active, the paused-frame rasterization task is cancelled instead of running a second CGImage readback for every crop change. This is an architectural observation, not a measured touch-to-display improvement.

The previous 671.857 ms cold createCGImage outlier remains unexplained. Asset-open, first decoded frame, first displayed correct frame, gesture-to-display latency, main-thread stalls, GPU use and peak memory have not been measured for the new player. Do not infer display frame rate or successful cold-hitch elimination from a build, a model update, or AVPlayer currentTime.

## Repeated synthetic stage diagnostic

On the specified simulator, three separate app launches ran the same existing 320×180, 30-sample `-VizCropStageBenchmark` used for the 4.2.1 report. Cold CIImage setup / crop-graph / rasterize / PNG-encode times in ms were respectively:

- 7.375 / 0.013 / 6.963 / 0.225
- 8.135 / 0.013 / 5.769 / 0.227
- 8.024 / 0.014 / 7.163 / 0.233

For the 29 warm samples per run, rasterize p50/p95 was 1.537/2.758, 1.623/2.792, and 1.596/3.521 ms. The earlier 4.2.1 report recorded cold rasterization of 671.857, 5.611 and 6.267 ms across three runs. The outlier did not recur in these three runs; the sample is too small and environment state uncontrolled, so this does not demonstrate the outlier is fixed. This benchmark exercises a still-image CI/PNG diagnostic, not the live player, input decoding, UI publication, audio or displayed-frame latency. The cold cause remains unproven.
