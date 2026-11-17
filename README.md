# Viz

Viz 6 is a native iOS 18+ video-editing development checkpoint built with SwiftUI, AVFoundation and MetalPetal 1.25.2. Open `Viz60.xcodeproj` and select the `Viz60` scheme. The application identifier is `studio.viz.videoeditor`, matching the earlier Viz application; the display name is Viz. Device builds require a development team and provisioning profile configured in Xcode.

The current editor supports projects, video/photo import, a multitrack timeline, audio mix controls, text/image/GIF overlays, color adjustments, framing, speed, undo/redo, persistence and export. Some legacy features and workflows remain incomplete or insufficiently verified; this is not a release-readiness claim. Existing legacy project data is not migrated automatically. Keep backups of user projects; do not delete old app data to install this checkpoint.

Build for a simulator with Xcode selected:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project Viz60.xcodeproj -scheme Viz60 -configuration Debug -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

Use `Release` instead of `Debug` for the Release simulator build. The isolated UI suite is `tests/Viz60/run_isolated_ui_tests.sh SIMULATOR_UDID /absolute/new-result.xcresult`; it requires the documented dedicated synthetic fixtures and a disposable simulator. It never needs a personal project. See `QA/VIZ_10_2_1_CHECKPOINT.md` and `QA/VIZ_60_ROOT_CAUSE.md` for evidence, remaining defects and test limitations.

`LegacyResources/` preserves earlier fonts, LUTs, audio, stickers and associated notices for recovery and parity investigation. They are **not** members of the Viz 6 target. Several LUT redistribution permissions remain unconfirmed; do not bundle or distribute them until their rights are verified. The prior application remains recoverable at the `backup/viz-4x-pre-6x-20261117` branch. Third-party notices are in `THIRD_PARTY_LICENSES.md` and the source directories.
