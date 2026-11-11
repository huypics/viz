# Viz 4.3 — editor concepts

These are DEBUG-only, shared-editor layout experiments, not finished designs or validated alternatives. The switcher is the second control in the editor header. A launch argument `-Viz43Concept A|B|C` selects a starting concept for UI testing. Switching does not recreate the editor model or intentionally rebuild AVComposition. All concepts retain the same playback, timeline, selections, sheets and export code.

| Concept | Working layout | Potential benefit | Risk / limitation |
| --- | --- | --- | --- |
| A Canvas First | Large preview, collapsed layers and full-width dock | Largest default video view and familiar controls | Existing editor remains visually close to baseline; deeper timing requires expansion |
| B Timeline First | Expanded, vertically bounded layers, up to 260 pt, same dock | More tracks visible at once | Preview becomes substantially smaller; expansion changes available video area |
| C Focus Mode | Inset rounded timeline, black dock; project tools first, clip tools appear when selected | Fewer default tools, contextual clip work | Still visually and structurally close to A; discoverability and selection changes need user evaluation |

The layouts are not three completely reimagined interfaces. C is a restrained variant of A, not a separate focused Text/Audio/Crop workspace. No claim is made that the absolute no-sharp-corners rule or every sheet has been audited. A weighted score would be speculative because performance, accessibility and user testing are incomplete.

## Research and inference

- Meta [documents Edits](https://about.fb.com/news/2025/04/introducing-edits-streamlined-video-creation-app/) as having a frame-accurate timeline and clip-level editing. This is documentation, not observation of current screen proportions or gesture precedence.
- Apple [documents Photos video trimming](https://support.apple.com/en-gb/guide/iphone/iph1d1344a2d/27/ios/27) through direct timeline handles. Applying direct manipulation in Viz is a design inference.
- VN's [editing guide](https://www.vlognow.me/help/getting-started/editing-101/) documents main-track and ripple behavior. Its exact current layout and touch handling were not measured.
- Apple [layout guidance](https://developer.apple.com/design/human-interface-guidelines/layout) and [design tips](https://developer.apple.com/design/tips/) inform scalable layout and placing controls near the content they affect. No VoiceOver or Dynamic Type audit was conducted here.

**Provisional direction:** Canvas First with an explicit expanded timeline, because it protects preview space while keeping timing accessible. This is a design judgment, not a user preference or proof of better performance. The owner should review the running alternatives before choosing.

Final-build synthetic screenshots inspected: [Canvas First](Viz43/canvas-first.png), [Timeline First](Viz43/timeline-first.png), [Focus Mode](Viz43/focus-mode.png). Focus Mode removes non-contextual clip tools from the initial dock, but does not yet provide distinct dedicated workspaces for Text, Audio and Crop. B's smaller preview and increased layer visibility are apparent; these screenshots do not establish usability or performance.
