# Viz 4.2.2 — export regression

Fixture: generated 2-second portrait video followed by a generated 320×180 red/blue image, 1:1 crop offset toward the right; exported 720×1280 on the designated iPhone simulator. The spatial reference follows the independently defined FIT geometry: 720×720 centered square, expected nonblack range y=280–999, measured at 1/10 resolution with ±2 px tolerance. Color assertions additionally check the first video is red and the image center is blue. Those color checks alone are not geometry proof.

Before fixing the compositor's boundary selection, exact 2.0 s measured 72×40 and exact 2.5 s 72×72; after, both measured 72×72 with top y=28. Tests set both AVAssetImageGenerator tolerances to zero. Default tolerances were separately observed to resolve a 2.5 s request to actual 2.0 s. Screenshots of decoded synthetic output were examined; no user media was committed.

The independent full ratio/angle/orientation grid, filter intensity and adjustment parity, text/GIF and audio timing, explicit FILL, and legacy project export are not verified by this test. The existing shared-renderer image matrix is not independent ground truth.

An additional host-side inspection of exact-time PNG decodes used no production crop code. The input's 320×180 image is red for x=0–159 and blue for x=160–319. A right-aligned 180×180 crop should retain 20 red source pixels, or approximately 80 of 720 output pixels. At both 2.0 and 2.5 s the decoded center row contained 79 red and 640 blue pixels; the measured nonblack extent was 720×723 at (0,278), including compressed edge pixels. This validates the simple fixture's crop position and square geometry, not the requested full numbered-grid matrix.

To repeat the synthetic export, build and install the Debug app on simulator `DDE8FC55-14EF-48A9-8D90-5BEF422CB461`, then launch `studio.viz.videoeditor` with `-VizCropMixedTest`. Read `Library/Application Support/VizProjects/crop-mixed-test.txt` inside the app's simulator data container. The test creates and deletes its own generated project; it does not import personal media.

## Other executed regressions

On the final build the existing iPhone simulator XCUITest suite passed 15/15 in 285.812 seconds. It covered crop pinch, ratio selection/reset, Apply/Cancel and reopen, both timeline auto-scroll directions, layer drag and text trim. Its moved-text export check sampled before/during/after the layer; it is not a comprehensive audio or GIF export timing test.

`-VizCropVideoTest` passed its red/blue center-color check on a square +45° video export, and sampled a red center in the legacy path; this is not a spatial or complete legacy-compatibility check. `-VizCropMatrixTest` passed its image ratios/angles with mean-channel differences 0.095–0.633/255 against `ClipCropRenderer`; the common production reference makes this a regression check, not independent geometric evidence. Simulator export performance was not measured before and after under comparable conditions.
