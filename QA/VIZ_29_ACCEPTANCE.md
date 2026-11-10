# Viz 2.9 acceptance — partial

Tested on the existing iPhone 18 Pro simulator, iOS 27.2, UDID `DDE8FC55-14EF-48A9-8D90-5BEF422CB461`. Debug simulator build: successful; no project-owned compiler warnings or errors. Xcode emitted an App Intents metadata-skip notice.

## Automated model and export checks

- A one-second audio-bearing source was exported as a single main-track clip at 30 FPS. Speed / expected duration / encoded container and video-track duration / decoded audio mean absolute amplitude:
  - 0.1× / 10.0s / 10.0s / 95.81
  - 0.5× / 2.0s / 2.0s / 101.92
  - 1× / 1.0s / 1.0s / 108.13
  - 2× / 0.5s / 0.5s / 96.06
  - 5× / 0.2s / 0.2s / 94.07
  - 10× / 0.1s / 0.1s / 66.22
- The original 5× test with audio produced 0.37s for a 0.2s edit. Setting the main-track export session's time range to the project duration corrected the above fixture. Audio was decoded and non-silent, but this does not establish pitch preservation, synchronization under every composition, or frame-by-frame timing.
- A generated video/video/image timeline was exported with Original and with Saigon Chrome applied to all at 100%; mean absolute decoded pixel differences for representative 24×24 frames were 8.52, 17.75 and 10.82 respectively. Zero-intensity exports matched Original at the sampled frames (0.0 difference). A model test checked cancel, saved state, all-clip undo/redo and later independent clip settings. The filtered export test checked all-clip undo/redo. These are model-driven tests, not UI gestures.
- Text creation/edit cancellation and text-animation Apply/Undo/Redo passed a model test. Sound insertion did not reach persisted state before Apply; Cancel restored the project; Apply/Undo/Redo passed; cancel during a reserved import left the project unchanged. The test does not validate every sheet or media-import failure path.
- The split/reorder/trim model regression exported sampled blue then red source frames and passed undo/redo and persistence. It does not validate touch reordering or trimming.

## UI and performance

The speed, text, sound and filter captures in `QA/Screenshots/viz29-completion/` were opened and inspected. Device Hub reported `cgWindowNotFound`, so real slider, sheet, pinch, pan and timeline gestures were not exercised. The six one-second fixture export times ranged from 0.21s to 2.17s; these are individual runs, not comparable before/after benchmarks. Main-thread, memory, gesture and playback latency profiling remain open.

## Open acceptance criteria

- No unified Crop canvas, ratio presets, crop model, pinch/pan, stationary grid or crop export is implemented. Rotate is still the existing debounced composition preview and has not been revalidated at +45° in this pass.
- Text and Sound/Volume now use drafts, but Sticker, Overlay and other custom editors still have their existing immediate-save behavior. Completed audio copies canceled after import can leave unreferenced project-local copies; the original files are not deleted.
- Apply-to-All preview still shows the selected clip until Apply; the sheet now explains the scope. Touch Apply/Cancel/swipe tests, all crop tests, speed slider gesture tests, long-form multi-clip sync and full real-media end-to-end tests remain unexecuted.
- No pitch-preservation or extreme-speed playback quality claim is made. Added-layer time remapping at repeated extreme speed changes needs broader regression testing. Layer drag auto-scroll/live rendering remains unfinished.

**Viz 2.9 is not accepted or complete.**
