# Viz 4.0 performance investigation

Environment: existing iPhone 18 Pro simulator, iOS 27.2, Debug, Nov 10 2026. Simulator figures are not physical-device or GPU results.

Baseline: five runs of the existing `-VizSeekBenchmark` on the same existing project, each submitting 120 seeks. Player-time convergence was 12.280 ms median, 12.494 ms nearest-rank p95 (samples 12.280, 12.327, 12.257, 12.269, 12.494 ms). This measures the test's 10 ms polling loop and AVPlayer time, not displayed-frame or touch latency. Five samples are inadequate for a robust p95. No before/after hitch, CPU, GPU, memory, or export throughput measurement was obtained.

The supplied 18.04-second recording contains 1,081 presentation timestamps, with median and p95 interval 16.67 ms and no timestamp gaps greater than 100 ms. Recording cadence does not prove app presentation cadence or rule out frozen UI frames. A black preview was sampled previously; its cause and duration remain unverified. Actual interaction motion was not established by this timestamp analysis.

`xctrace` Time Profiler could not attach to the simulator app PID in this environment. Device Hub was unavailable. Thus no profiling trace or causal attribution for reported lag was obtained.

Static inspection found still-image thumbnail source creation and thumbnail decoding occurring inside the main-actor timeline preparation task. This iteration moves that ImageIO work and PNG serialization to a utility detached task, passes only data back to the actor, propagates cancellation, and preserves alpha. `UIImage` creation and other work remain on the main actor. This is a targeted removal of known synchronous work, not a demonstrated overall speedup. Do not claim reduced jank until comparable on-device or simulator hitch traces and touch tests are collected.

Next: instrument time to first preview, signpost individual thumbnail stages, capture main-thread stacks and displayed-frame intervals during reproducible scrubs and drags, then measure the fix with repeated comparable fixtures. Test cancellation and memory pressure. No GPU changes are justified by current measurements.
