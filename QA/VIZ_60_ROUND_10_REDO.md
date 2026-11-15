# Round 10 redo — design and validation notes

## Design diagnosis

- Separate, densely packed editing rows competed with the preview for attention → users had to scan unrelated actions → group actions by the selected item and keep export and history in the header.
- The previous timeline used a movable slider above a separate strip of clips → its visual relationship to clip boundaries was indirect → put all tracks on one scrolling time axis beneath a fixed playhead, while retaining the accessible time control.
- The previous layout placed every clip command on screen even with no selection → disabled controls occupied the main action area → show clip commands only for an active clip and expose overlay actions for the selected layer.
- A drag can move an audio edge outside the visible timeline → subsequent trimming can be unreachable → reveal the edited edge only when it would otherwise fall outside the viewport.

The official App Store listing for Instagram Edits was reviewed for visual hierarchy. This is a study of publicly available screenshots, not a direct interaction review of that app.

## Acceptance and evidence

The new workspace is not accepted. The simulator interaction run `/tmp/viz-redo-context-focused.xcresult` found two regressions in the first contextual-toolbar build: a moved audio edge was offscreen, and a clip-end trim did not change its model. The latter was intermittent in earlier runs. A six-test follow-up against the audio-edge correction passed (`/tmp/viz-redo-audio-visibility.xcresult`), including both original scenarios. Subsequent gesture-priority and layout changes require their own retest; the earlier passing run does not validate those changes.

The previous completed regression, 75 passing and two failing Files-picker Icons-view tests, belongs to the prior production source. It does not validate these changes. Multi-size visual review, the complete mixed-media journey, full final-source regression and physical-device testing remain outstanding.

The centered-time focused test specifies an 80-point drag as 2.0 ± 0.15 seconds at 40 points/second, a matching −80 ± 6 point clip displacement, a return to zero, and 0.8 ± 0.15 seconds after zooming to 100 points/second. Three repetitions passed in `/tmp/viz-redo-trim-priority.xcresult`; those repetitions preceded the later layout changes. The initial three-row viewport caused an existing overlapping-overlay test to attempt to tap an offscreen fourth row (`/tmp/viz-redo-responsive-layout.xcresult`). The test now scrolls the timeline, verifies that the intended row is hittable and checks the selected identity, while retaining the original move and reopen assertions; the focused retest passed in `/tmp/viz-redo-track-scroll.xcresult`. This does not establish all overlay gestures or VoiceOver behavior.

Xcode listed a paired iPhone as a compatible destination on 2026-11-15, but `/tmp/viz-redo-device-build.log` records that the device build requires a development team for the Viz60 target. No device run or signing-configuration change was performed.

The latest workspace candidate was tested on iPhone 17e, iPhone 18 Pro and iPhone 18 Pro Max simulators. Selected/unselected workspace screenshots and focused centered-seek checks were captured, but a complete multi-state visual audit has not been performed. The standard-device run `/tmp/viz-redo-final-focused.xcresult` completed the real-picker three-video/photo/two-audio/four-overlay journey, including 50 handoff assertions, export and reopen. This existing journey omits required crop/speed actions and complete independent output verification. Five AVPlayer buffers compared to decoded export had RGB MAE 0.43–1.49/255 and p95 1–2/255 (`/tmp/viz-redo-player-parity.log`). Four displayed-preview crops had MAE 0.62–1.76/255, p95 3–6/255 and timestamp differences up to 20.7 ms (`/tmp/viz-redo-display-parity.log`); these are sampled results, not comprehensive parity or acoustic evidence.

That focused run failed `testProductionFilterPreviewAndExport`: the single-clip effect switch still read off after a tap. This screen was not modified by the workspace changes; its cause remains unestablished and reproduction is in progress. Do not carry forward a passing full-regression claim.

The complete checkpoint suite subsequently executed 79 tests: 76 passed and three failed (`/tmp/viz-redo-full-suite.xcresult`). The two Icons-view filename failures remained; the VFR supersession test read a localized `1.111` as an invalid integer even though it represented 1,111. The diagnostic now uses a verbatim integer string. A focused 150-request retest passed with 787 supersessions (`/tmp/viz-redo-audio-selected-focused.xcresult`), below the four-digit value that exposed the original formatting defect. The earlier filter-switch failure passed three focused repetitions and the checkpoint suite, but its cause remains unestablished.

Selected audio now has a real mix action, mute toggle and undoable delete, with source media retained for undo. The first integration attempt caused the audio-drag test to fail; composing tap selection simultaneously with the drag was followed by three passing selection/mute/delete/undo/reopen iterations and three passing direct-drag/trim iterations (`/tmp/viz-redo-audio-gesture-retest.xcresult`). This is focused coverage only; the full suite and actual acoustic playback must be checked on the new source.

Checkpoint-only memory sampling: baseline matched 29/30 close markers, slope −3.56 MiB/cycle and peak 604.8 MiB; overlay-heavy matched 30/30, slope −3.21 MiB/cycle and peak 618.1 MiB. These observations do not establish leak freedom or explain prior positive slopes. A separate checkpoint production-picker audio fixture decoded both 1 kHz and 2 kHz markers into one track, with 0/311,936 clipped samples and onset −4.96 ms relative to the video flash (`/tmp/viz-redo-production-audio.log`); acoustic playback was not tested.
