# Viz studio editor

## Goal and acceptance

User approved the studio direction and implementation on 2026-11-29: charcoal surfaces, white labels, restrained mint, a clear timeline and contextual tools. Preserve existing uncommitted work and project data.

- Common tools have visible names and work without horizontal hunting at ordinary phone text sizes.
- Selecting video, text or audio names the editing context and offers a visible Done action.
- Clip actions are grouped by purpose; less frequent actions remain reachable through named menus.
- Adding a supporting layer reveals its timeline track; cancelling a text draft adds nothing.
- Preview, transport, timeline and tool dock have stable, distinct roles.
- Import, split, undo/redo, text apply/cancel, audio, export and project reopening remain functional in an isolated test app.
- Inspect phone, compact phone and tablet layouts, plus larger text; record unverified accessibility checks honestly.

## Plan

Workflow: none. Depth: DEEP, uncertainty. One connected UI task, implemented serially. No model delegation, publishing, commits or media-engine changes.

1. Capture baseline; add a failing UI journey for named tools, context and automatic layer visibility.
2. Rework editor hierarchy, primary tools and menus using existing action handlers.
3. Align project entry and navigation with the same visual system.
4. Build, exercise targeted journeys and inspect screenshots; correct findings.

## Tasks

- [x] Baseline and regression reproducer
- [x] Editor studio layout and context
- [x] Layer visibility and grouped actions
- [x] Project entry visual alignment
- [x] Targeted runtime checks and visual inspection

## Evidence

Baseline source copies: `/tmp/viz-studio-20261129-before/`. Original working tree already contains changes across editor, engine, resources and tests; they are preserved.

Native SwiftUI app. Browser snippets and axe do not apply; use native UI test frames, accessible names and simulator screenshots. VoiceOver, Switch Control and physical-device verification require separate evidence.

### Findings resolved during implementation

- Baseline regression: `/tmp/VizStudioRed.xcresult`, 1 test, 1 expected failure because the editing-context title did not exist.
- Native menu actions expose their visible names rather than the SwiftUI identifiers attached to their source buttons. Tests use the actual native action names.
- Clip identity prefixes are reserved for clips. The new menu uses `timeline.tools.clipMore` so clip-count queries cannot count an action as media.
- A continuous frame/speed/fade journey terminated in `AVPlayerController` KVO teardown. The passive framing preview now uses the existing `AVPlayerLayer` surface instead of instantiating an AVKit controller. The failing journey remains the regression check.
- Rotation checkpoint: SwiftUI geometry is layout authority; XCTest accessibility snapshots during the rotation animation are stale readers. A captured failure showed the old portrait composition mid-rotation. Tests now wait for the actual landscape toolbar bounds before judging reachability; no orientation cache or app delay was added.
- Large-text inspection caught vertically compressed context text and an over-scaled fixed toolbar height. The dock now preserves intrinsic height, timeline metadata stacks, context hints yield space, and tool height fits the actual icon/text content.
- Starting an additional simulator during UI verification caused a temporary load spike. Subsequent device checks run serially with task-owned inactive simulators shut down.


### Final automated evidence

- Build: `/tmp/viz-studio-build8.log`, BUILD SUCCEEDED.
- iPhone 17 Pro: 3 correction journeys + 5 final workflow journeys, all passed.
- iPhone SE (3rd generation): 3 targeted journeys, all passed.
- iPad mini (A17 Pro): 2 final layout/context journeys, all passed.
- Total: 13 successful targeted test executions; final result summaries and source hashes are in `QA/StudioReview20261129/verification.json`.
- Rendered clip output: 480×720, 60 FPS, 281 samples, all frame intervals verified.
- Text/music output: 854×1280, 30 FPS, 280 samples, all frame intervals verified; audio decoded and non-silent.
- Final screenshots and limitations: `QA/STUDIO_REVIEW_20261129.md`.

### Delivered preview

Viz Studio Preview is installed and open on the existing iPhone 18 Pro Max simulator, with a synthetic text/music project paused at 1.000 seconds. No additional simulator was created or downloaded after the user’s constraint. Native playback and seek were observed.
