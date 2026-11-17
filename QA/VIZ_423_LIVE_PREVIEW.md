# Viz 4.2.3 crop playback

For ordered main-track projects, Crop creates a separate AVPlayer using the existing `MainTrackEngine` composition, audio mix and shared `ClipFrameCompositor`. A lock-protected ephemeral draft supplies crop and rotation for the selected clip to each composition request; it is not saved into the project until Apply. The existing editor player is paused when Crop opens. On dismissal the crop player is paused and its time observer is removed.

The sheet offers Play/Pause and seeking within the selected clip. During playback an AVPlayerLayer is configured to display composited video, including the existing per-clip grade and canvas-space layers; actual frame movement and grading require interaction evidence. Gesture changes update the draft without rebuilding the composition. When paused, the existing sampled composited preview provides feedback; seeks load an exact-time source frame asynchronously. The last sampled frame remains visible while a replacement loads. Playback stops at the selected clip's end: seamless traversal into the next clip from Crop is **not implemented**. Legacy projects without a main track retain the sampled-only crop editor. No claim is made that a pending old AVFoundation frame can never be displayed after a rapid change.

## Gaps

Two-finger pan, simultaneous pan/zoom, interruption, audio synchronization and per-frame visual updates during gestures need real interaction evidence. The exact preview/export geometry and grade/layer parity are not independently established. The sampled and playing pipelines can differ for orientation metadata and legacy projects. A failed player preparation currently leaves playback disabled; it does not provide a detailed recoverable error. The crop sheet is not a complete 4.2.3 implementation.

## Simulator interaction evidence

The final build passed 16/16 XCUITests, including the original 15 and `testCropLivePlaybackAndSeek` on the specified simulator. The new test tapped Play/Pause, adjusted the seek slider, and cancelled the sheet. The two synthetic screenshots were inspected: [early](Viz423/live-early.png) shows a red source frame and green overlay; [later](Viz423/live-later.png) shows the blue source frame after the timed overlay ended, while the transport indicates playback. These are two visual samples, not a frame-rate or audio-timing measurement. The test does not assert frame pixels automatically, and does not verify filter changes during playback or continuous two-finger gestures.

An initial test revealed a blank sampled preview immediately after reaching the end; the implementation now retains the prior sampled image while preparing a replacement. That handoff has not been separately timed or exhaustively tested. The test duration itself is not an interaction-latency measurement.
