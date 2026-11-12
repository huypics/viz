# Viz 6 feature migration and QA

- PASS: separate Debug simulator target builds and launches on existing iPhone 18 Pro / iOS 27.2. No legacy user project data is modified.
- PASS, limited: DEBUG automated synthetic 3-second video import and 0.5–1.5-second export produced a readable MP4; independent AVFoundation inspection measured duration 1.0 s and decoded a 320×180 frame at 0.2 s. Fixture and verifier source: `tests/Viz60`. The fixture has no audio; no pixel comparison was made.
- NOT TESTED: Files picker interaction, actual playback, slider touch behavior, output visual alignment, audio preservation, app interruption, physical hardware, memory and performance.
- NOT IMPLEMENTED: MetalPetal, canonical multitrack timeline, Photos import, images, overlays, text, GIF, music, fades, filters, clip reorder, undo/redo, saved projects, project migration, export controls, HDR, localization, full UI and stress testing. No legacy features are claimed migrated.
- FAIL / historical release blocker: legacy CoreMedia crash remains unresolved. Rewrite crash behavior is NOT TESTED.

The rewrite is a separate incomplete vertical slice. A build and smoke export are not evidence of production readiness or preview/export parity. Do not distribute as a replacement for the legacy application.

## 6.0 workflow follow-up

On the existing iPhone 18 Pro simulator / iOS 27.2, the new isolated UI harness ran one case twice: once with a silent synthetic video and once with a separately generated 440 Hz audio/video fixture. Both runs passed. It uses a DEBUG direct fixture import; XCUITest adjusted both sliders, opened and cancelled the system Files picker, exported and relaunched. The second run also asserted both slider values after reopening. Results: `/tmp/viz60-touch.xcresult` and `/tmp/viz60-audio-touch.xcresult`. It did **not** select an item through the picker or validate a security-scoped provider.

For the audio run, independently reading the exported MP4 produced duration 1.09 s for a requested approximately 0.9485–2.0387 s trim, one video track, one audio track, and 52,320 decoded 16-bit PCM samples, 52,309 nonzero. This confirms decoded audio exists for this simple tone, not exact audio timing, A/V synchronization, preview/export pixel parity or audible playback. The fixture generators and PCM inspection script are under `tests/Viz60`; their temporary media is not tracked.

Imported files and the most recent trim are now stored in the rewrite app's Application Support directory, with a periodic preview stop at the trim end. Old imports are retained, so disk cleanup policy is unfinished. There is no complete project model or undo. Real file selection, repeated imports, invalid media, provider access, cancellation during export, playback range under actual user scrubbing, audio boundary timing, orientation, and frame comparison remain NOT TESTED. MetalPetal and the multitrack engine remain NOT IMPLEMENTED. Do not claim this milestone accepted.
