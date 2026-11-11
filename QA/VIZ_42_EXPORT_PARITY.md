# Viz 4.2 crop/export evidence

The main-track compositor and crop sheet call `ClipCropRenderer` for cropped clips; the legacy renderer uses the same geometry when a crop exists. The renderer inscribes the requested aspect in the rotated upright input, applies bounded normalized displacement, and fits the result into the existing project canvas. This is intended to avoid exposing empty rotated corners inside the crop, but handling of mirrored and nontrivial preferred transforms has not been verified.

## Executed decoded MP4 checks

- Generated landscape still with a red left half and blue right half: a right-aligned 1:1 crop exported as 1280×720, with center pixel `[1,0,255]` and outer canvas pixel `[0,0,0]`. Model persistence and undo/redo also passed. Black at the outer canvas is deliberate fitting, not a transparent crop corner.
- Generated four-color landscape still: seven aspect choices at 0°, plus 1:1 at +45°, −45°, 90° and 180°, were exported and decoded. 64×36 sampled mean channel differences from an image rendered by the **same** crop function ranged from 0.095 to 0.633 out of 255 (test threshold 12). This demonstrates export/reference agreement on that fixture, not independent proof that the geometry or preview is universally correct.
- Generated portrait two-color video: 1:1/+45° export was 720×1280, with red then blue center samples. A legacy single-video export at +45° had a red first center sample. This checks limited temporal/color behavior, not a full frame-by-frame rotation or mirror comparison.
- Generated mixed portrait-video/landscape-image project: only the image received a right-aligned square crop; decoded video/image center samples were `[255,1,0]` and `[23,2,235]`, and the video clip's crop remained unset. This covers the aspect-preserving cropped-image proxy in one mixed fixture.

No independent ground-truth numbered-grid fixture, mirrored/orientation-metadata source, all-angle/all-ratio video matrix, decoded crop UI preview/export side-by-side comparison, or complete moved GIF/image/audio timing regression was completed. No claim of comprehensive preview/export parity or App Store readiness is made.

## Final-source repeat and existing layer regression

The crop still, portrait/legacy video, mixed video/image and still-ratio/angle matrix checks were rerun successfully on the final installed build. A separate existing synthetic moved-GIF export test also passed: sampled GIF center colors were background before its interval, red/blue within, and background afterward. That test changes the GIF timing through the model, not a touch gesture. Exported image-overlay timing and the start/end timing of music and sound effects remain unverified; the existing test's non-silent audio is not evidence of correct timing.
