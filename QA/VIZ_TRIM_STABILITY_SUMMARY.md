# Viz stability and trim investigation

Work on `feature/viz-43-design`, starting at `ddbc2433e8d1313095a031806a0659f6468ebee4`. Simulator: existing iPhone 18 Pro / iOS 27.2, DDE8FC55-14EF-48A9-8D90-5BEF422CB461. No personal recording or crash report is included in this repository.

## Phase 1: audio crash — BLOCKED

The existing UI-driven 180-second normal-audio stress test was repeated twice before editing, against the app already installed in the simulator. One run passed and one failed when the app connection was lost. The local report for PID 4875 is `EXC_BREAKPOINT` in `__DISPATCH_WAIT_FOR_QUEUE__` → `AudioQueueXPC_Bridge::SetParameter` → `subaq_restoreParameters` → `faq_reset`, matching the previously reported CoreMedia audio-thread signature. The installed binary's exact build provenance was not independently established for this pair. `/tmp/viz-trim-crash-before.log` and the local 21:02:07 diagnostic report contain the evidence; the latter is not committed.

The prior controlled UI comparison in `QA/VIZ_COREMEDIA_ISOLATION.md` recorded normal audio 1 crash / 2 runs, no audio tracks 0 / 2 and zero-volume tracks 0 / 2. These small cohorts do not identify the initiating condition. Old item-generation completions were observed in a separate forced-ordering diagnostic, but no causal connection to this crash was established. No audio lifecycle production change is justified by this evidence; the crash remains a release blocker.

## Phases 2–3: editing and trim — PARTIAL

Inspected samples from the owner's supplied recording locally. A selected text layer can be outside its shortened interval while the playhead is beyond the layer. The selection overlay is only an outline; actual text is rendered by the player. When a paused user begins trimming outside a layer's interval, the editor now seeks into the original interval and suppresses playhead-driven timeline scrolling during the gesture. After a successful trim, if a paused playhead falls outside the new interval, it seeks inside it and resynchronizes the timeline. Playing-state preview accuracy, visible frame arrival and rapid-interaction behavior remain unverified.

`LayerTimelineRow` now holds trim bounds locally in global gesture coordinates and commits once on release, rather than repeatedly mutating the project during the drag. It provides a tentative time indicator and discards a canceled draft. The timeline segment's original model bounds remain the baseline until commit. `MainClipCell` commits its trim before clearing its visual offset and uses global drag coordinates. This is not a complete trim redesign: edge auto-scroll while trimming, frame-by-frame finger tracking, rapid reversal, cancellation, all media types and full undo/reopen coverage are not established. There are no measurements of touch-to-display latency.

The final source built successfully with `xcodebuild -project Viz.xcodeproj -scheme Viz -configuration Debug -destination 'platform=iOS Simulator,id=DDE8FC55-14EF-48A9-8D90-5BEF422CB461' -derivedDataPath /tmp/VizDerived CODE_SIGNING_ALLOWED=NO build`. Eight targeted real XCUITests passed on the installed final build: clip reorder/save-reopen/export check; selected layer accessibility geometry; left- and right-edge layer auto-scroll; long-press layer move; scrub and reversal; short-sound accessibility geometry; and both text trim edges. The latter produced start/end 1.333/2.667 s from an initial 1/3 s. The reordered export check sampled synthetic frames at 0.5 and 5.5 s; it does not prove all export or audio behavior. Test log: `/tmp/viz-trim-final-tests.log`.

A simulator interaction recording is local at `/tmp/viz-trim-final.mp4`; selected frames were inspected. It includes simulator home/recent-project screens, so it must not be committed or shared without review. The recording and sparse sampling do not establish smoothness or preview/export parity. The owner's original recording remains outside Git.

## Phase 4: visual polish — NOT STARTED

The requested interaction-stability gate was not established, so unrelated visual changes were deferred. No broad accessibility, Dynamic Type, localization, physical-device, audio export or full-suite pass is claimed. Previous results cannot be substituted for final-source execution.

## Final-source follow-up

The final build's single 180-second normal-audio UI stress attempt also failed: app PID 5806 disappeared during scrubbing. Its local 21:09:10 report again shows `EXC_BREAKPOINT` at `__DISPATCH_WAIT_FOR_QUEUE__` → `AudioQueueXPC_Bridge::SetParameter` → `subaq_restoreParameters` → `faq_reset`. Log: `/tmp/viz-trim-stress-after.log`. This is 1 crash / 1 final-source attempt, not an after-fix comparison; no audio fix was made. A successful targeted test elsewhere does not offset this failure.

The final debug build ran its synthetic `-VizAudioTimingTest` through the exporter. Independent `afconvert` decoding to mono 22,050 Hz 16-bit PCM yielded RMS 0.000000 at 2.5–2.9 s and 0.054019 at 3.0–3.2 s; decoded audio ends at 3.200 s. This is one synthetic sound-effect case, not proof of music, playback synchronization, or post-end silence beyond the end of the stream. The decoded temporary file is `/tmp/viz-trim-audio.wav`.
