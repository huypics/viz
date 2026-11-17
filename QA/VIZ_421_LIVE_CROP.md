# Viz 4.2.1 crop preview

## Implemented

The crop editor samples the selected clip at the current playhead and renders that frame with the selected clip's filter, adjustments and temporary crop/rotation, followed by project-space image, sticker and text layers at the corresponding project time. `ClipFrameCompositor` shares this processing order with the main-track compositor. Draft crop state remains local until Apply; the existing draft transaction owns cancellation and undo. The sampled preview uses a bounded interactive canvas and passes a `CGImage` instead of encoding/decoding PNG for every update. Task cancellation prevents cancelled results from being published.

## Limitations

This remains a **sampled still**, not live video playback or a seekable composed preview. Preview versus export, grading, overlay timing, orientation/mirroring, and legacy-project rendering need independent validation. The custom control is a ratio slider, not draggable freeform boundaries. Two-finger pan and simultaneous pan/zoom require real interaction validation. The canvas uses the existing fit policy and can show black bars. The grid is an editing aid, not proof of output geometry. No 4.2.1 completion claim is made.

The complete 15-test simulator suite and its outcome are recorded in VIZ_421_PERFORMANCE.md. Synthetic fixtures only; no user media is included.

## Simulator evidence

On the final build, all 15 existing XCUITests passed (280.075 s of test execution). `testCropDraftAndPinch` exercised a real simulator pinch, Cancel, Apply, Undo/Redo and reopen; `testCropRatiosAndReset` selected the ratio presets and reset; `testImageCropApplyReopen` exercised an image. The full suite also exercised both timeline auto-scroll directions and text-layer trim. It does not establish two-finger pan or simultaneous pan/zoom.

The synthetic crop screenshot was inspected at `/tmp/viz421-attachments/90B0DE6E-8F5E-4784-B58E-B112E62200E3.png`: the stationary grid, red synthetic source, green overlay and fixture text are visible. This is evidence of compositing at one sampled time, not evidence of video playback, per-clip grading or pixel parity. The screenshot is not committed.
