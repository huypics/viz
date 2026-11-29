# Viz Studio UI review — 29 November 2026

Scope: editor hierarchy, contextual tools, supporting-track feedback, project entry and shared colors. User approved the studio direction and implementation. Existing media-engine, persistence and export changes in the working tree were preserved.

## Visual audit

| Severity | Issue | Before | Implemented direction | Evidence |
| --- | --- | --- | --- | --- |
| High | Common actions required recognizing unlabeled icons | Icon-only strip | Five named primary actions; named clip actions and grouped secondary menus | `StudioReview20261129/before-editor.png`; final screenshots below |
| High | Selection changed tools without explaining the new context | Back arrow within the tool area | Clip/Text/Audio title and an independent Done action | Context screenshots |
| High | Newly added supporting tracks stayed hidden | Manual Layers expansion required | New tracks and selected overlays reveal their timeline rows | Named-tools and mixed-layer journeys |
| Medium | Preview, playback and editing controls had weak separation | Playback over the video; unstructured lower controls | Separate playback, timeline header and a charcoal editing dock | Portrait and landscape screenshots |
| Medium | Projects and navigation hid useful meaning | Add and navigation icons; management by long press | New project label, visible project options, project metadata and tab names | Project screenshots and duplicate/delete/reopen journey |

The baseline uses a synthetic gradient movie; later screenshots use a 9.33-second motion fixture generated from the repository's existing LUT preview artwork. These compare interface structure, not identical image pixels. No personal media or production project container was used for automated checks.

## Design system

`VizDesignMetrics` is the shared color authority. Charcoal page RGB .035/.043/.047, editing surface .082/.098/.106, raised surface .125/.149/.157, white primary text, secondary RGB .66/.71/.73 and existing dynamic system mint. No new gradient or external icon dependency was introduced. Existing semantic track colors remain.

Calculated solid-color contrasts: white 19.73:1/17.70:1/15.34:1 and secondary text 9.39:1/8.42:1/7.30:1 against page/editing/raised surfaces respectively. This is not a blanket accessibility certification of image backgrounds, system menus or every pre-existing sheet.

Spacing keeps the existing 4/8/12/16/20/24-point vocabulary, with 10-point preview corners, 14-point controls, 24-point dock corners and native capsules. Native text styles remain scalable. Larger text stacks timeline metadata, omits secondary context hints and allows the tool row to scroll. The decorative editor wordmark yields space to actions.

## Verification

| Device | Native layout | Result |
| --- | --- | --- |
| iPhone 17 Pro | 402×874 portrait and 874×402 landscape | PASS: 3 correction journeys + 5 final functional journeys, zero failures in those final runs |
| iPhone SE (3rd generation) | 375×667 portrait and 667×375 landscape | PASS: 3 targeted journeys, zero failures |
| iPad mini (A17 Pro) | 744×1133 portrait and 1133×744 landscape | PASS: 2 final targeted journeys, zero failures |

Final source build: `/tmp/viz-studio-build8.log` (BUILD SUCCEEDED). The final successful runs total 13 test executions. Source hashes and evidence paths: `StudioReview20261129/verification.json`.

Retained development evidence:

- `/tmp/VizStudioRed.xcresult`: 1 test, 1 expected missing-context failure on the baseline.
- `/tmp/VizStudioJourneys1.xcresult`: early selector/count/rotation findings, retained rather than relabeled as passing.
- `/tmp/VizStudioJourneys2.xcresult`: 7 tests, 5 passed and 2 failed; exposed the framing-preview teardown crash and an intermediate rotation snapshot.
- `/tmp/VizStudioCorrections.xcresult`: 3 tests, 0 failures, covering the complete clip-edit/export/reopen sequence, portrait/landscape/audio context, and largest accessibility text.
- `/tmp/VizStudioFinalJourneys.xcresult`: 5 tests, 0 failures: grouped tools/output options, split/history/export/reopen, project duplicate/delete/reopen, text+audio persistence/export, and named tools/context/selected-layer feedback.
- `/tmp/VizStudioCompactFinal.xcresult`: 3 tests, 0 failures: Files cancellation/empty Home, portrait/landscape/audio context, largest accessibility text.
- `/tmp/VizStudioTabletLayoutFinal.xcresult`: 2 tests, 0 failures: tablet portrait/landscape/audio context and named tools/text/selected-layer feedback.
- Independent inspection of the rendered clip: 480×720, 60 FPS, 4.6833 s, 281 samples; every frame interval verified and beginning/middle/end decoded. Output: `/tmp/viz-studio-clip-cadence.log`.
- Independent inspection of mixed-layer export: 854×1280, 30 FPS, 9.3333 s, 280 frames; every interval verified and three frames decoded. Audio decoded to 823,200 PCM samples, 599,591 nonzero. Output: `/tmp/viz-studio-mixed-output-checks.log`.

An initial compact run was cancelled while simulator background initialization caused high host load. The final compact run waited for sustained load below 20 before starting; the cancelled run is not counted as passing.

The first tablet audio/layout test read Layers before asynchronous sound import and sheet dismissal completed. Its corrected test waits for the sound library to close; the final two tablet journeys both passed on the refined portrait layout.

The crash trace terminated inside AVPlayerController media-selection/KVO teardown after repeated sheet edits. The noninteractive framing preview now uses the same AVPlayerLayer surface as the main editor; export and player-item construction were not changed.

## Final screenshots

| View | Native screenshot |
| --- | --- |
| Editor | [Default workspace](StudioReview20261129/studio-default.png) |
| Selected clip | [Clip context](StudioReview20261129/studio-clip-context.png) |
| Selected text | [Text context and visible selected track](StudioReview20261129/studio-text-context.png) |
| Audio | [Audio context](StudioReview20261129/studio-audio-context.png) |
| Clip menu | [Grouped actions](StudioReview20261129/studio-grouped-actions.png) |
| Compact phone | [Landscape](StudioReview20261129/compact-studio-adaptive-landscape.png), [largest text](StudioReview20261129/compact-studio-accessibility-entry.png) |
| Project entry | [Empty Home](StudioReview20261129/compact-studio-empty-projects.png), [project and navigation](StudioReview20261129/compact-studio-projects.png) |
| Tablet | [Portrait](StudioReview20261129/tablet-studio-adaptive-portrait.png), [landscape](StudioReview20261129/tablet-studio-adaptive-landscape.png), [text](StudioReview20261129/tablet-studio-text-context.png) |

## Accessibility and responsive limits

Native SwiftUI adaptation of the UI gate: browser DOM snippets, CSS-pixel breakpoints and axe are not applicable. Native test assertions measure target frames and tool containment, then retained screenshots are inspected. Timeline and large-text tool scrolling are intentional regions.

| Criterion | Evidence / disposition |
| --- | --- |
| 1.3.4 orientation | Native portrait/landscape journey; tests wait for final toolbar geometry rather than judging the rotation animation |
| 1.4.3 contrast | Solid token calculations above; screenshots inspected |
| 1.4.4 resize text | Largest accessibility content-size screenshot and reachable-controls journey |
| 2.5.3 label in name | Visible Media/Text/Sound and Done checked against native accessible controls |
| 2.5.8 targets | Primary tool frames checked at 44×44 points or larger; timeline trim handles retain their existing constrained geometry |
| Selection feedback | Context title, mint track outline and selected accessibility trait for text/image overlay rows |
| Reduced motion | New Layers transition respects Reduce Motion in code; setting was not toggled during testing |
| Keyboard / VoiceOver / Switch Control | Unverified; no manual assistive-technology certification claimed |

Tablet portrait follows the stacked composition; a side-by-side dock is used when the available workspace is wider than its height by at least 15%. This avoids narrowing the preview on a portrait iPad.

Physical devices, all languages, permission flows, legacy-project migration and the full historical UI suite were not verified in this pass. No PR was merged or posted, no release was published and no independent external review was commissioned.

ui-review-gate: modes=audit,responsive,accessibility native-widths=375,402,744,667,874,1133 browser=native-simulator axe=skipped:native-SwiftUI assistive-technology=unverified


## Interactive handoff

Installed the separate **Viz Studio Preview** app (`studio.viz.videoeditor.studio.preview`) on the existing iPhone 18 Pro Max simulator. The original app bundle was not replaced. The preview contains one synthetic 9.33-second project with the repository artwork, bundled music and “A slower morning” text. Native UI inspection confirmed opening, playback and an exact seek to 1.000 seconds; the editor was left paused and ready to use.

The user requested no further simulator downloads/creation; that constraint was honored. Previously completed result bundles and screenshots remain the evidence for the device matrix. The system Photos picker could not be controlled reliably through the native automation bridge, so interactive handoff uses the prepared local sample project.
