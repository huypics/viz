# Viz 2.7 editor research

The two user-provided screenshots were directly inspected. The CapCut reference shows a large portrait preview, a separate playback row, a centered timeline line, thumbnails and a horizontally arranged tool strip. The Edits reference shows a large portrait preview, time below it, a vertical timeline line, colored layer rows and a horizontal tool strip. These are observations of those screenshots, not measurements or evidence of current gesture behavior.

| Product | Evidence | Timeline and controls | Unknowns |
| --- | --- | --- | --- |
| CapCut | [Official mobile workflow](https://www.capcut.com/create/capcut-mobile-video-editing-match-highlights); supplied screenshot | Documentation describes selecting a clip, dragging trim edges, splitting at a playhead and holding to reorder. | Exact target sizes, fixed-playhead behavior and gesture precedence were not tested. |
| Instagram Edits | [Meta announcement](https://about.fb.com/news/2025/04/introducing-edits-streamlined-video-creation-app/); supplied screenshot | Meta describes frame-accurate clip editing; screenshot shows separate colored tracks. | Playback and scrolling gestures, dynamic layout and precise dimensions were not tested. |
| VN | [Official multi-track guide](https://vlognow.me/blog/features/multi-track-timeline/) and [editing guide](https://www.vlognow.me/help/getting-started/editing-101/) | VN documents video, audio and overlay tracks and splitting at the timeline position. | Current control positions and gesture conflicts were not directly observed. |
| Apple Photos | [Apple video editing guide](https://support.apple.com/en-lb/104968) | Apple documents trimming by moving both ends of a frame viewer and previewing with Play. | It is a single-video editor, not evidence for multi-track layout. |
| InShot | [Official product site](https://inshot.com/) | The product identifies itself as a video editor. | Current timeline, gesture behavior, layout and adaptive sizes were not verified from an accessible primary demonstration. |

Apple recommends [44-point hit targets](https://developer.apple.com/design/tips/) and fitting content to the screen. Screen-space percentages, timecode layouts, zoom, waveforms, haptics and selection rules are not established by these sources and require hands-on testing.

## Concepts

**A — Preview-integrated transport:** time and Play inside the bottom of the preview; a centered playhead over a scrollable shared timeline; contextual tools below. This uses little vertical space and keeps transport visually connected to video. It requires careful contrast and overlay hit testing. A fixed clock shared by all tracks is moderately complex and requires throttled seeks.

**B — Separate transport shelf:** playback and time below the preview, followed by an expanded timeline. Controls are easier to discover and avoid overlay conflicts, but occupy permanent vertical space and reduce the preview on smaller screens. Implementation is simpler, but the separate shelf conflicts with the requested compact layout.

Choose A for preview prominence, aligned timing and fewer permanent controls. This is a design inference, not proof of superior usability. Validate contrast, narrow landscape video, touch targets, scrolling versus trim/reorder, VoiceOver, and Reduce Motion on actual devices before claiming the interaction is polished.

## Targeted timeline refinement

**Documented:** [CapCut's mobile guide](https://www.capcut.com/create/capcut-mobile-video-editing-match-highlights) describes selecting a clip, dragging its ends, splitting at the playhead and holding to reorder. [Meta's Edits example](https://about.fb.com/news/2025/10/add-sparkle-to-your-diwali-content-with-instagrams-fresh-festive-updates/) describes selecting a timeline clip and scrolling the bottom icons to reach a clip effect. [Meta's product announcement](https://about.fb.com/news/2025/04/introducing-edits-streamlined-video-creation-app/) describes frame-accurate clip-level editing.

**Directly observed:** the user-supplied Edits screenshot shows colored tracks aligned under a vertical marker and a bottom icon strip. The supplied CapCut screenshot shows a thumbnail track, a vertical marker and compact tool labels. The screenshots alone cannot establish how tracks collapse, whether the marker stays fixed while scrolling, disabled-state rules, exact spacing, or which long-press recognizer wins.

**Viz inference:** begin with only the main media track, expose an explicit layer count and expansion control, and put Split in the selected clip's tool strip. This saves vertical space, but hides existing layers until expanded; the count provides a discovery cue. Use one coordinate scale and a shared scrolling container to make layer timing comparable. Edge trim, scrolling, long-press reorder and context-menu arbitration require hands-on validation; the cited sources do not establish a safe implementation of those competing gestures.
