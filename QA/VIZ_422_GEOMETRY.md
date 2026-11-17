# Viz 4.2.2 — crop boundary geometry

## Reproduction and root cause

On the baseline, a synthetic portrait-video / landscape-still export was checked with a spatial mask on a 72×128 reduction. At the still's first frame (2.0 s), the nonblack bounds were 72×40; at an exact 2.5 s they were 72×72. Expected FIT bounds for a square crop are 72×72 centered at y=28, with a 2-pixel tolerance for compression and sampling. The first version of this regression failed before the fix: `2.0s=72x40@0,44`, `2.5s=72x72@0,28`.

The previous 4.2.1 diagnosis wrongly attributed the un-cropped 2.0 s frame to the whole image clip. Its `AVAssetImageGenerator` used default tolerances and returned actual time 2.0 s for a requested 2.5 s. We independently logged requested and actual times and examined exact-time output. At the boundary, `MainTrackEngine` selected the preceding clip's rendering settings because the comparison added 0.0001 s to each segment end. The frame belonged to the next clip but inherited the previous clip's absent crop. At 2.5 s it used the correct crop.

Instrumentation at 2.5 s showed `request.sourceImage.extent = (0,0,960,540)` and project base canvas 360×640; the active item was the image proxy with a square crop and identity transform. The source fixture is 320×180. The rendered intermediate had a centered 360×360 image in the 360×640 canvas, before output scaling to 720×1280. This observation rules out pre-crop project-canvas letterboxing for this fixture at that timestamp; it does not establish geometry for every orientation or source. The proxy's decoded dimensions, asset-metadata variants and stale-proxy invalidation were not independently traced.

## Change

Clip selection now compares `CMTime` against the segment end using half-open intervals, so a frame exactly at a boundary uses the next segment's crop and grading settings. Existing FIT placement is unchanged: it preserves the whole cropped image and may have black margins. FILL and a Fit/Fill selector are not implemented. No source pixels or crop model are changed.

After the fix, the same decoded test reports `2.0s=72x72@0,28` and `2.5s=72x72@0,28`. Synthetic frames inspected: [before](Viz422/before-boundary.png) (actual timestamp 2.0 s despite a 2.5 s request); [after](Viz422/after-boundary.png) at exact 2.0 s. These generated red/blue fixtures contain no personal media.

## Limitations

This is a focused boundary fix, not proof of full crop/export parity. Independent numbered-grid references, other aspect ratios and rotations, pan/zoom, mirrored and rotated metadata, both orientation combinations, FILL, overlay/filter parity and stale-proxy behavior remain unverified. The sampled crop editor is not live playback. The earlier cold rasterization outlier remains unresolved. No physical-device performance claim is made.

Final-source Debug build succeeded (the Xcode App Intents metadata tool emitted its standard no-dependency warning). All 15 established UI tests passed on the required simulator. No claim is made that the full requested export matrix, FILL, preview parity or performance acceptance is complete.
