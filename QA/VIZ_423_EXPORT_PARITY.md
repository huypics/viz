# Viz 4.2.3 preview/export parity

The live main-track crop player and exporter share the timeline composition and `ClipFrameCompositor`; a preview-only draft supplies crop geometry. Shared code alone does not independently prove parity. A comprehensive exact-time moving-grid comparison of the displayed preview and decoded export, including filters, adjustments, overlays, boundaries and audio, remains outstanding. Legacy projects use a separate rendering path.

The Viz 4.2.2 synthetic square-crop boundary regression must be rerun on this build; its results are recorded here when available. Fit remains the existing mode and can show black margins; Fill is not implemented.

On the final build, the existing `-VizCropMixedTest` exported and decoded exact-time frames and reported `2.0s=72x72@0,28`, `2.5s=72x72@0,28` at 1/10 resolution. This preserves the 4.2.2 square-crop boundary regression. It is not a comparison against the actual crop-player display and does not prove the broader parity matrix.
