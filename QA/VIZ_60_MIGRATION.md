# Viz 6 feature migration and QA

- PASS: separate Debug simulator target builds and launches on existing iPhone 18 Pro / iOS 27.2. No legacy user project data is modified.
- PASS, limited: DEBUG automated synthetic 3-second video import and 0.5–1.5-second export produced a readable MP4; independent AVFoundation inspection measured duration 1.0 s and decoded a 320×180 frame at 0.2 s. Fixture and verifier source: `tests/Viz60`. The fixture has no audio; no pixel comparison was made.
- NOT TESTED: Files picker interaction, actual playback, slider touch behavior, output visual alignment, audio preservation, app interruption, physical hardware, memory and performance.
- NOT IMPLEMENTED: MetalPetal, canonical multitrack timeline, Photos import, images, overlays, text, GIF, music, fades, filters, clip reorder, undo/redo, saved projects, project migration, export controls, HDR, localization, full UI and stress testing. No legacy features are claimed migrated.
- FAIL / historical release blocker: legacy CoreMedia crash remains unresolved. Rewrite crash behavior is NOT TESTED.

The rewrite is a separate incomplete vertical slice. A build and smoke export are not evidence of production readiness or preview/export parity. Do not distribute as a replacement for the legacy application.
