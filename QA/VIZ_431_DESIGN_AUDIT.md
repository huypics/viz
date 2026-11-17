# Viz 4.3.1 — editor design audit

## Observed in 4.3 screenshots

The canvas-first and focus screenshots use large circular header controls; the separate Layers column shifts the timeline playhead away from the center of the video. The dock exposes a partially cut-off next item without an explicit scroll cue. The expanded timeline-first screenshot devotes much more height to tracks and makes the portrait preview noticeably smaller. Focus Mode is close to Canvas First and its sheets do not constitute complete task-specific workspaces. Synthetic red/blue content is useful for rendering checks but is poor material for judging the product's final visual quality.

## Changes in this iteration

The header uses smaller visible Tabler icons within 44-point hit areas, without the earlier floating-control backgrounds. The Layers count is overlaid on a single full-width timeline surface rather than consuming a separate column; the playhead is centered in the timeline viewport. Existing gesture mapping and scroll geometry remain in use. Dock icons and cells are smaller, with a trailing visual scroll cue. Selected audio layers open a focused path to their existing volume, timing and fade controls, plus project playback; the full catalog remains available. Text initially uses a shorter sheet detent to leave more of the canvas visible. Shared sheet actions retain their accessible 44-point areas and mint Apply.

This is not the requested complete radical redesign. The text sheet is still a sheet rather than an integrated canvas workspace, and the selected-audio view has sliders rather than a waveform or direct timing track. Filters and Adjust remain existing sheets; Crop remains the existing Crop editor. Expanded tracks still reduce available preview height. Rounded geometry, all custom sheets, Dynamic Type and five-language layouts have not been comprehensively audited. The DEBUG concept switcher remains to preserve established tests and comparisons. Owner visual approval has not been obtained.

## Final visual inspection

Inspected synthetic screenshots of the default editor, selected clip, expanded tracks, text sheet, selected-audio controls, Crop, Filters and Export in `QA/Viz431/`. The mint filter slider and centered timeline playhead are visible. The floating layer control can cover the left edge of track content, expanded tracks still reduce preview size, sheet navigation still has prominent native circular chrome, and the audio controls need scrolling. These are not accepted as final aesthetic solutions. No realistic-footage or owner review was performed, so a credible overall numeric design score is not available.
