# Viz 4.2.4 — preview/export

No independent moving-grid preview-versus-export pixel comparison was executed. The DEBUG fixture contains an asymmetric video marker and moving marker, and the UI tests read screen pixels; it is not the complete numbered-grid fixture and does not establish export parity. The preview and exporter share processing code, which is not independent proof of correctness. Filter/adjustment, text/GIF/image-layer position, mirrored/oriented source, audio timing and decoded exact-time frame comparisons remain UNVERIFIED.

The 4.2.2 square crop boundary regression should be rerun on this build; its result will be recorded below. Preview-only crop grid and controls must not be interpreted as exported pixels.

Final-source `-VizCropMixedTest` passed: exact 2.0 s and 2.5 s frames both measured 72×72 at (0,28) in the 72×128 reduction. `-VizCropVideoTest` passed a square +45° red/blue center-color check and a legacy red center sample (720×1280). The latter is not an independent legacy geometry, save/reopen or audio test. The full live preview/export comparison remains UNVERIFIED.
