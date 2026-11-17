# Viz 4.4 design review

Source change: `8a4e60ad82e1b547fb0d23c1c8405b2fd8e80fef`, based directly on `baadd6c46441e6ca2c7ddc6047246667dd939525` on `design/viz-44-premium-editor`. No experimental audio or stabilization branch was imported.

## Design and evidence

The editor now uses one canvas-first layout instead of the DEBUG concept switcher. The dock keeps Text, Sticker, Overlay and Sound in a stable order, and presents clip actions after selection; its controls are more compact. Preview time labels have more edge clearance, the export action uses mint, and the filter/adjust/speed surfaces lose redundant copy. The text sheet has a smaller input and a compact add action. Timeline interaction and rendering engines were not rewritten.

Simulator captures were opened and inspected: [baseline](Viz44/before.png), [editor](Viz44/editor.png), [selected clip](Viz44/selectedClip.png), [expanded layers](Viz44/layers.png), [text](Viz44/text.png), [audio](Viz44/sound.png), [crop](Viz44/crop.png), [filters](Viz44/filters.png), and [adjust](Viz44/adjust.png). The baseline and after images use different synthetic media, so they support a layout comparison only. The new DEBUG-only fixture uses an illustrated landscape rather than photographic footage; it contains no personal media. Some initial simulator captures were partially drawn; the default editor was recaptured after waiting and the incomplete image was replaced. Screenshots of other sheets were taken before the final text-only spacing adjustment.

Visual review remains provisional: the collapsed timeline still reserves a separate strip for its layer control, expanded tracks consume noticeable space, and lower text controls require scrolling. The horizontal dock can show part of the next action, with a scroll affordance. Portrait was inspected; landscape, Dynamic Type and five-language visual layouts were not validated. Owner review is still needed; premium quality is not asserted as achieved.

## Focused interaction validation

On the existing iPhone 18 Pro simulator (iOS 27.2, `DDE8FC55-14EF-48A9-8D90-5BEF422CB461`), the Debug build succeeded and six selected XCUITests passed: crop draft/pinch; non-obstructing Layers control; long-press layer move (including the test's decoded text timing check); scrub and reverse; audio focus; and the continuous editing journey. The latter exercises playback, scrubbing, selection/split, filter and crop, text/audio entry, layers, move, undo/redo, reopen and export navigation as implemented by the harness. Test result: `/tmp/viz44-focused.xcresult`; 6 tests, 0 failures. XCTest durations are not interaction-latency measurements.

The full suite was not run in this bounded pass. Removing the obsolete DEBUG-only A/B/C concept switch means tests that specifically require `editor.concept` or switch concepts must be updated for the single-layout product; they have not been revalidated. Other existing accessibility identifiers and interaction implementations were retained. Full export correctness, actual audio synchronization, reorder reliability, landscape and wider accessibility behavior remain unverified by this pass.

## Release blockers

* **CoreMedia audio-queue crash: P0 / unresolved.** No crash investigation or change was made in this design pass.
* **Clip reorder reliability: unverified.** No gesture rewrite or repeated reorder campaign was performed.
* Preview/export parity, physical-device performance, multi-touch coverage, and broader localization/visual QA remain open from earlier work. No latency or frame-rate improvement is claimed.

This branch is for continued design review, not release. It has not been merged or pushed.
