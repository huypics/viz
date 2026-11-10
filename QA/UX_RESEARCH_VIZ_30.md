# Viz 3.0 UX research and audit — 2026-11-10

## Evidence and limits

- **Directly inspected:** the two owner-provided reference screenshots show a large portrait preview, a fixed vertical playhead across aligned tracks, a bottom tool strip, clip handles when selected, and text/audio/media tracks. Screenshots do not establish exact gestures, hit targets, animation, performance, or current behavior in every Edits version.
- **Documented:** Meta describes Edits as a phone-based creation workspace in its [one-year update](https://about.fb.com/news/2026/04/one-year-of-edits-built-for-and-with-creators/). An independent [Edits walkthrough](https://www.kapwing.com/resources/how-to-use-instagram-edits-step-1-pre-order-2/) describes selecting a timeline clip to reveal editing actions. Apple recommends clear [direct gestures](https://developer.apple.com/design/human-interface-guidelines/gestures/) and touch-sized controls in its [design tips](https://developer.apple.com/design/tips/).
- **Not directly tested:** the latest Edits app, its layer-collapse mechanism, exact timeline zoom, scroll coordination, precise sizes, and animation physics. Do not infer those from still screenshots.

## Comparison and decisions

| Viz behavior before this pass | Reference evidence | User problem | Change or next step; acceptance |
|---|---|---|---|
| A full-width Layers row consumed 32pt above the filmstrip. | Owner screenshots show tracks integrated into the timeline; no reference collapse behavior was observed. | Preview loses room and the row is visually heavy. | Use a compact counted control in a fixed leading column. Collapsed shows one track and zero header height; expanded rows retain a shared playhead and 5pt gap. Verify long timelines and touch targeting. |
| Main-track borders were square; selected layer controls already used rounded outlines. | Screenshots show rounded clip affordances, not a reusable radius specification. | Selection looked inconsistent with the rest of Viz. | Round media thumbnails and their outlines with the existing 5pt family. Verify trim handles and drop feedback on short clips. |
| X/Check draft headers existed for core sheets, Text and Sound. Check inherited different tints. | Apple emphasizes consistent controls and legibility; reference images do not establish Viz sheet semantics. | Apply can look like a neutral action. | Tint enabled Check mint; retain disabled treatment. Sticker/Overlay drafts remain unfinished and require data-safe design. |
| Exact AVPlayer seek called on each scroll update. | Reference screenshots cannot establish its rendering architecture. | Repeated seeks may create redundant work; the supplied recording shows seeking and a black preview sample but does not prove root cause. | Coalesce to one outstanding seek and latest pending target. Verify final seek and video playback; profile decoded-frame latency and gesture hitches before calling it smoother. |
| Crop is absent; Rotate rebuilds composition after debounce. | Reference screenshots show canvas selection handles; they do not prove crop implementation details. | Users cannot frame a clip as requested. | Implement a per-clip crop coordinate model, shared renderer and measured gesture preview before enabling a Crop control. Acceptance requires cancellation, persistence and exported-pixel parity. |
| Text/Sound drafts exist; Sticker/Overlay still save immediately. | No complete reference sheet inventory observed. | Users cannot rely on one cancel rule throughout the app. | Extend transaction ownership to remaining editors, including asynchronous imported-media lifetime. Verify swipe dismissal and undo with real UI. |

## Owner recording

The supplied MP4 exists: 18.04 seconds, 1206×2622, reported nominal 59.71 FPS, one video and one audio track. Ten time-spaced decoded frames were inspected: they show the editor, trimming/selection, expanded and collapsed text tracks, and movement from a dark scene to a person. One sample near 2.71s has a black preview. This is **sampled-frame inspection**, not visual playback of the full motion; no hitch duration, dropped-frame count, or cause is established. The source recording remains untouched and is not copied into Git.

## Overall audit status

Home, picker, main editor, expanded layers, speed and export have existing simulator captures; selected new captures were inspected this pass. Filters, text and sound were inspected in earlier Viz 2.9 work. Complete visual and interaction audit of all sheets, accessibility sizes, five languages, iPad, and actual gestures remains open. The rounded token changes in this pass address selected media clips and shared controls; they do not prove that every UI element in the application is rounded.
