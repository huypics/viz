# Viz 4.3.2 gesture audit

## Baseline long drag

On baseline 7b88ba6, the real XCUITest reproduced the failure: a 13–15 s text layer ended at 0.339–2.339 s. The DEBUG gesture trace recorded a 378 pt viewport, a 198 pt initial finger location, 840 pt initial offset, −182 pt finger translation and −577.667 pt observed scroll displacement. At 60 pt/s, 13 + (−182 − 577.667)/60 = 0.339 s. The result matches the recorded finger/content coordinate mapping. The former expected 1.0 ± 0.6 s from a fixed 1.7 s hold, even though viewport width, event timing and edge-scroll distance determine the result. It is not an independently valid exact-position oracle. The revised test asserts actual offset movement and the grab-offset equation within 0.12 s, plus unchanged duration, rather than accepting any earlier position.

The existing Layers button visibly overlapped track content. It now occupies its own compact row only when layers exist. An unselected layer drag used to select persistently at recognition time, which may change the target's children while its gesture is active; selection is now committed after the move while transient highlight appears during it. This is a hypothesized cancellation mechanism; it is not proven by a trace of view identity. Auto-scroll is bounded by both actual scroll geometry and the valid project duration so the add-media cell cannot scroll the playhead beyond the end.

## Targeted interaction results

On the changed build, the geometry-based long-drag test reported start/end 0.311/2.311 s with offsets 840.000 → 260.667 pt. Its recorded offset and finger displacement satisfy the grab-offset assertion. Left-edge and right-edge hold tests passed; the right-edge case also exercises undo, redo and reopening. A newly added unselected-text-layer long press moved the layer and preserved duration. These are individual simulator runs, not a statistical reliability claim. Gesture interruption, reversal within one uninterrupted drag, overlapping layers and stress-scale fixtures remain unverified.
