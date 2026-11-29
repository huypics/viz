# Viz

Viz 6 is a native iOS 18+ video-editing development checkpoint built with SwiftUI, AVFoundation and MetalPetal 1.25.2. Open `Viz60.xcodeproj` and select the `Viz60` scheme. The application identifier is `studio.viz.videoeditor`, matching the earlier Viz application; the display name is Viz. Device builds require a development team and provisioning profile configured in Xcode.

The current editor supports projects, video/photo import, a multitrack timeline, audio mix controls, text/image/GIF overlays, color adjustments, framing, speed, undo/redo, persistence and export. Some legacy features and workflows remain incomplete or insufficiently verified; this is not a release-readiness claim. Existing legacy project data is not migrated automatically. Keep backups of user projects; do not delete old app data to install this checkpoint.

Build for a simulator with Xcode selected:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project Viz60.xcodeproj -scheme Viz60 -configuration Debug -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

Use `Release` instead of `Debug` for the Release simulator build. The isolated UI suite is `tests/Viz60/run_isolated_ui_tests.sh SIMULATOR_UDID /absolute/new-result.xcresult`; it requires the documented dedicated synthetic fixtures and a disposable simulator. It never needs a personal project. See `QA/VIZ_10_2_1_CHECKPOINT.md` and `QA/VIZ_60_ROOT_CAUSE.md` for evidence, remaining defects and test limitations.

`LegacyResources/` preserves earlier fonts, LUTs, audio, stickers and associated notices for recovery and parity investigation. They are **not** members of the Viz 6 target. Several LUT redistribution permissions remain unconfirmed; do not bundle or distribute them until their rights are verified. The prior application remains recoverable at the `backup/viz-4x-pre-6x-20261117` branch. Third-party notices are in `THIRD_PARTY_LICENSES.md` and the source directories.

To review the editor with a specific local video in a separate test app:

```sh
tests/Viz60/run_media_review.sh SIMULATOR_UDID /absolute/video.mp4 /absolute/new-result.xcresult
```

Use a dedicated simulator. This runner copies only the selected video, checks playback, seeking, split/history, export and reopening, and keeps the media out of source control. Test screenshots are retained in the result bundle.

The Sound library also searches CC0 recordings online through Openverse/Freesound, with pagination and a bounded download cache; the bundled collection remains available offline. Creator/source/license metadata is saved with selected online audio. Online search depends on network access and anonymous API limits.

The focused toolbar/export UI check retains the name `testLayerToolbarSwipeAndVisibleExportOptions` in the UI harness. It now verifies the named primary tools, grouped clip actions, persistent context controls and immediately visible export options. Studio layout, layer feedback, larger text and mixed-layer export checks use the `testStudio` prefix; see `QA/STUDIO_REVIEW_20261129.md` for results and screenshots.

For the editor audit journeys with a chosen local video, set `VIZ60_REVIEW_FULL_AUDIT=1` when invoking `tests/Viz60/run_media_review.sh`. The journeys cover history, direct tools, filters/framing/speed/audio, text/voice/music layers, project duplicate/delete/reopen, visible output options, cancellation and completed high-resolution export.

Untouched MP4/MOV export can copy the original without re-encoding after validating geometry, duration, audio edits and the actual CFR sample grid. Edited timelines still render at the selected output settings. HD, 2K and 4K use long edges of 1280, 2560 and 3840 pixels respectively. Import/export now display a dark fullscreen transfer screen with real progress and a keep-open message.

Sticker-provider findings and integration requirements are recorded in `QA/STICKER_SERVICE_RESEARCH_20261126.md`; no unconfigured external sticker service is enabled.

High-resolution SDR 60 FPS uses a directly configured H.264 encoder with explicit frame resampling; rendered output dimensions/FPS are validated before Save. `tests/Viz60/VerifyOutputCadence.swift` independently checks the movie’s dimensions, FPS, every frame interval and decodability.

The optional `VIZ60_REVIEW_PHOTOS_SEEDED=1` adds the real Photos/emoji journey to the full audit; use it only with the documented dedicated photo/video fixtures. Audit evidence and limits are in `QA/EDITOR_AUDIT_20261126.md`.
