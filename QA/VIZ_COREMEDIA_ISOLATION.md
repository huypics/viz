# CoreMedia crash isolation

Baseline `d620966b2343dec5793d5072c0159d930bd924dc`, private branch `feature/viz-43-design`, existing iPhone 18 Pro / iOS 27.2 simulator. Synthetic 30-clip, 20-layer, 180-second fixtures only; no crash report or media is committed.

The existing UI stress harness uses the same scripted swipe path for each mode, but UIKit sampling and deceleration can vary the actual requested times, so it is not an identical deterministic seek sequence. The DEBUG-only fixed-seek driver supplements it with the same 2,000 targets `(index × 71 mod 18000) / 100` at nominal 30 ms intervals. Neither schedule measures visible-frame latency. The debug no-track mode marks the audio layers and source clips muted so `MainTrackEngine` omits their tracks; the zero-volume mode keeps `muted` false and sets their gains to zero, so tracks remain in the composition. The driver records actual audio-track counts. These switches are not present in release builds.

The minimal-player experiment copies the generated composition's track edit lists into a fresh `AVMutableComposition`, retains the audio mix, and uses a standalone AVPlayer with no Viz video composition or EditorModel seek scheduler. This is a narrower control, not an entirely independent media-construction pipeline: the track lists originate from `MainTrackEngine`, and its visible result omits visual composition. Differences in scheduling and visuals prevent treating it as perfectly equivalent to the editor.

Prior evidence and trace interpretation: see `VIZ_436_CRASH_ROOT_CAUSE.md`. The seek scheduler serializes a single in-flight seek with one newest pending target. A completion from item A can run after replacement by B and cause the pending seek to be submitted against the current player item. That lifecycle coupling is observable in code but is not established as the initiating crash condition. There is no evidence yet justifying a production change. Local `.ips` files are not committed.

## UI-driven comparison

Each scenario used the same scripted swipe sequence and a fresh 180 s fixture, two attempts each; intermediate seek requests can vary with deceleration. Normal-audio Viz: **1 crash / 2 runs**. The crashing process produced local `Viz-2026-11-11-200605.ips`, PID 98340, `EXC_BREAKPOINT` on `com.apple.coremedia.audiomentor`, `__DISPATCH_WAIT_FOR_QUEUE__` → `AudioQueueXPC_Bridge::SetParameter` → `subaq_restoreParameters` → `faq_reset`. One normal-audio run passed. No-audio-tracks: **0 crashes / 2 runs**, both passed. Zero-volume with tracks: **0 crashes / 2 runs**, both passed. Log `/tmp/viz-isolation-abc.log`; result bundle `/tmp/Viz435UITests/Logs/Test/Test-VizInteractionUITests-2026.11.11_20-04-24-+0700.xcresult`. Two runs per mode are insufficient to infer a causal relationship or establish safety.

## Fixed-target comparison

The DEBUG driver submitted the same 2,000 predetermined targets per run at nominal 30 ms intervals; two runs in each mode. These are model-driven seeks, not touch gestures, and are a different workload from the UI matrix. All eight runs reached the end without a recorded crash (`/tmp/viz-isolation-fixed.log`):

| Mode | Audio tracks observed | Crashes / runs | What was exercised |
|---|---:|---:|---|
| A: editor pipeline, normal audio | 8 | 0/2 | EditorModel scheduler and Viz video composition |
| B: audio tracks omitted | 0 | 0/2 | Same editor scheduler and video composition |
| C: zero-volume audio tracks retained | 8 | 0/2 | Same editor scheduler and video composition; gains zero |
| D: standalone AVPlayer on copied track edit lists | 8 | 0/2 | Fresh AVFoundation composition, original audio mix, no Viz video composition or EditorModel seek scheduler |

A–C each reported 2,001 requests/submissions/completions, zero observed stale-generation completions and final player time 159.29 s. The extra request is initial positioning. D submitted 2,000 direct AVPlayer seeks and reached player time 159.29 s; completion count and displayed frames were not measured. D's media construction starts from Viz's generated composition, and its scheduler and visual rendering differ, so it is **not a completely independent replacement for a bare-source-player test**. The contrast between UI crash and fixed-target survival is consistent with timing or interaction-path sensitivity, but it does not identify the initiating mechanism or exclude any one subsystem.

The connected iPhone accepted an isolated signed diagnostic app (`studio.viz.videoeditor.isolation`), but its launch was denied because the device was locked (`/tmp/viz-isolation-device-launch.log`). The existing Viz app was not replaced. Hardware execution is unverified unless a subsequent run is recorded below.

A stricter plain-file control was also run twice in the simulator: the generated 180 s track composition was exported first to a temporary flattened MP4 with its audio mix, then a standalone AVPlayer played that file with no Viz AVComposition, video compositor, or EditorModel seek scheduler during the 2,000 fixed seeks. Both runs completed without a crash (`/tmp/viz-isolation-plain.log`), each with one audio track and final player time 159.29 s. The offline preparation still uses Viz's media construction and the flattened encoding and single mixed track differ materially from the editor's eight-track source; it is a control, not proof that composition or encoding is causal.

## Forced seek-completion ordering

A DEBUG-only `-VizDelaySeekCompletion` switch delays the app-side processing of the AVPlayer completion by 500 ms without blocking the main actor. It is not in release builds and does not delay the underlying CoreMedia callback itself. In three `-VizSeekReplacementTest` runs, each with eight sequential item replacements, the diagnostic observed **two old-generation completions** after replacement; each finished with 18 requests, 3 submissions/completions, and final player time 3.25 s. This demonstrates that the old callback can advance the shared scheduler after a replacement, and that the latest target converged in these artificial tests. It did not reproduce the crash or prove that this ordering is safe for all cases. Player time is not displayed-frame evidence. No production generation reset or audio-path change was made.

## Connected iPhone

A separately signed diagnostic app with bundle identifier `studio.viz.videoeditor.isolation` was installed, leaving the existing Viz app and its data separate. The iPhone ran one fixed-target repetition each of A, B, C, and the copied-track D; all reached the end without a recorded crash. Track counts were 8, 0, 8, and 8 respectively; A–C reported 2,001 requests/submissions/completions and zero observed stale completions. The plain-file control also reached 2,000 submissions with one audio track. That run stopped reporting progress at 1,500 until the phone was unlocked and the isolated app was activated again; it subsequently completed. Whether the earlier pause was suspension or another stall was not established, so it is not a continuous-performance pass. An attempted Time Profiler attach reported that it could not find the process. These are small model-driven hardware samples, not touch-driven UI or physical-device stability validation. Logs: `/tmp/viz-isolation-device-A.txt`, `/tmp/viz-isolation-device-matrix.log`, `/tmp/viz-isolation-device-E.txt`.

## Verdict

The audio-thread crash remains **unresolved**. The UI normal-audio cohort reproduced it once in two runs; no-track and zero-volume UI cohorts each completed two runs. Fixed-target runs completed twice per mode without crashes, including the standalone plain-file player. The cohorts differ in gesture/UI path, cadence, player implementation, and in the plain-file case encoding and track structure. These small samples neither isolate a unique initiating condition nor justify a production fix. Next targeted work is to capture time-aligned seek submissions, item identity, audio queue lifecycle, and scheduling around a UI-driven crash, while controlling for user-visible preview and audio. The full 36-case suite and export regressions were intentionally not rerun because no production fix was made.
