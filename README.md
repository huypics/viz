# Viz

### A native iOS video editor, built for hands-on creators.

Viz is an evolving video-editing project for iPhone and iPad. It brings a multitrack timeline, creative overlays, audio controls, and color tools into a native iOS workflow—so you can shape a story from the first cut to the final export.

> **Development snapshot:** Viz 6 is an active development checkpoint, not a release-ready product. Some older features and workflows are incomplete or have not been fully verified.

## What you can do

- Create and manage editing projects
- Import video and photo media
- Arrange clips on a multitrack timeline
- Mix audio and control clip speed
- Add text, images, and GIF overlays
- Adjust color and framing
- Undo and redo edits
- Save project state and export a finished video

## Built with native iOS tools

Viz is written in **SwiftUI** and uses **AVFoundation** for media workflows, with **MetalPetal 1.25.2** for GPU-accelerated image processing. The goal is a responsive, tactile editing experience that feels at home on iOS while leaving room for deeper creative tools to grow.

## Get started

You’ll need **Xcode** and the iOS 18 or later SDK.

1. Clone or fork this repository.
2. Open `Viz60.xcodeproj`.
3. Select the `Viz60` scheme.
4. Build and run on an iOS Simulator.

Build from the command line:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
xcodebuild \
  -project Viz60.xcodeproj \
  -scheme Viz60 \
  -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO \
  build
```

For a simulator Release build, replace `Debug` with `Release`. Device builds require an Apple development team and a valid provisioning profile in Xcode.

## Quality and project notes

The isolated UI test suite uses dedicated synthetic fixtures and a disposable simulator. It does not require anyone’s personal media or project data:

```sh
tests/Viz60/run_isolated_ui_tests.sh SIMULATOR_UDID /absolute/new-result.xcresult
```

Read [QA/VIZ_10_2_1_CHECKPOINT.md](QA/VIZ_10_2_1_CHECKPOINT.md) and [QA/VIZ_60_ROOT_CAUSE.md](QA/VIZ_60_ROOT_CAUSE.md) for the test evidence, known issues, and limitations.

**Protect your projects:** this checkpoint does not automatically migrate legacy project data. Keep a separate backup of anything important, and do not delete older app data when installing this version.

## Legacy assets and licensing

`LegacyResources/` preserves material from earlier versions for recovery and compatibility research. These files are **not part of the Viz 6 app target**. Redistribution rights for several legacy LUTs are unconfirmed; do not bundle or distribute them unless permission has been verified.

Third-party software notices are documented in [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md). Asset-specific records and restrictions are in [ASSET_LICENSES.md](ASSET_LICENSES.md). Check the applicable license and notices before reusing any code or asset.

## Keep building

Viz is public so developers can explore the code and continue development in their own forks. If you improve a workflow, find a reproducible issue, or have an idea for the editor, open a discussion or issue with the relevant details.

---

**Bundle identifier:** `studio.viz.videoeditor`  
**Platform:** iOS 18+  
**Status:** In development
