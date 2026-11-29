# Viz Design System

## Studio workspace — 29 November 2026

This user-approved direction supersedes the icon-only workspace and manually revealed new layers described in the historical entries below.

- One shared palette in `VizDesignMetrics`: charcoal page, slightly lifted editing surface, raised controls, white primary text, explicit gray secondary text and the existing mint accent. Solid secondary-text contrast is 9.39:1 on the page, 8.42:1 on the editing surface and 7.30:1 on raised controls. Media pixels are unchanged.
- The header pairs the Viz Studio wordmark with stable Undo/Redo positions and a labeled Export action. Accessibility text sizes omit the decorative wordmark to protect action space.
- Preview and playback have separate regions; playback never covers the artwork or a selectable overlay. A rounded lower dock contains timeline navigation, a labeled Layers toggle, the current editing context and named tools.
- The primary row has five tools: Media, Text, Sound, Sticker and More. Selecting video reveals Split, Looks, Frame, Volume and More. The clip More menu groups Picture & motion separately from Arrange. Photo duration has a named menu. Audio and overlay rows show only their relevant actions.
- A visible context title identifies Clip 01, Text or Audio, and Done returns to the common tools. The context hint explains direct manipulation without relying on icon recognition.
- Adding supporting tracks reveals them automatically. Selecting an overlay also reveals its timeline track; collapsing layers clears hidden supporting-track selections. Cancelling a draft adds no layer.
- Wide layouts place preview and dock side by side. Short layouts omit the context hint and tighten dock spacing. Larger text can scroll within its toolbar; ordinary phone tool rows fit without searching horizontally.
- Projects have a labeled New project action, visible per-project options, date and clip/duration metadata. Navigation has text labels as well as icons.

Implementation and verification record: `docs/specs/2026-11-29-editor-studio.md` and `QA/STUDIO_REVIEW_20261129.md`.

## Core mobile workflow principles (2026-11-23)

- Projects are the entry point: one obvious Import action creates a project from selected media, then opens that project directly in the editor. Project cards use creation dates instead of names.
- The editor gives the canvas first priority, with playback reachable below it; timeline and clip actions stay in a compact lower work area.
- The playhead stays fixed while the clip strip moves beneath it. Clip trim and reorder remain direct touch gestures; selecting a clip reveals only its useful tools.
- Import preserves Photos selection order across videos and still images. Still images are timeline clips with an editable duration.
- Filter choices use the PICS film-preset names and actual LUT assets. Auto enhancement and Intransitive remain separate photo-only features unless a video implementation is available.
- References: Meta's [Edits announcement](https://about.fb.com/news/2025/04/introducing-edits-streamlined-video-creation-app/) emphasizes project management and frame-accurate clip editing; WIRED's [hands-on](https://www.wired.com/story/how-to-use-instagram-edits-capcut-clone/) describes direct trim/reorder gestures and a less crowded mobile editor. These are interaction principles, not a visual template.

## Viz 2.4 timeline checkpoint

The editor keeps the pure-black canvas and restrained mint selection color. The main media filmstrip uses a 54-point thumbnail height, a 3-point clip gap and a compact 54-point Add control at its trailing edge. Current and total project time are in the timeline header. A selected clip receives a thin mint outline; unselected clips retain a neutral border. Video and photo labels use the same small, black-backed type treatment. The global scrub track sits immediately below the filmstrip and uses a small mint thumb. Clip trim uses the existing Photos-style draggable handles. Additional layer tracks remain collapsed by default. The next design pass needs a fully synchronized multi-track time scale, alignment/drag-handle QA, and five-language visual review.

Viz uses a deliberate dark editing surface, the existing dynamic system mint accent, and native controls. The accent has no fixed HEX because `Color.mint` adapts with the OS. Only the primary action and current selection use mint; secondary controls use dark elevated surfaces.

## Color tokens

| Token | Value | Use |
| --- | --- | --- |
| `backgroundPrimary` | #000000 | Main canvas, including safe areas |
| `backgroundSecondary` | RGB 0.075/0.080/0.092, approx #131417 | Timeline and recessed sections |
| `surfaceElevated` | RGB 0.105/0.112/0.130, approx #1B1D21 | Cards, controls and sheets |
| `surfaceSelected` | RGB 0.060/0.23/0.22, approx #0F3B38 | Selected cards |
| `textPrimary` | #FFFFFF | Headings and important labels |
| `textSecondary` | RGB 0.72/0.75/0.78, approx #B8BFC7 | Supporting labels |
| `textTertiary` | RGB 0.58/0.62/0.66, approx #949EA8 | Low-emphasis labels |
| `disabled` | RGB 0.52/0.55/0.59, approx #858C96 | Disabled state |
| `accent` | Dynamic `Color.mint` | Primary action and selection |
| `accentForeground` | #000000 | Text on mint |
| `border` / `separator` | White at 20% / 13% | Edge and dividers |
| `error` / `warning` | System red / orange | Status |

Calculated WCAG contrast on the solid `surfaceElevated` is approximately 16.94:1 for primary text, 9.14:1 for secondary, 5.0:1 for disabled. Glass, imagery and native controls require visual inspection at runtime.

## Geometry and type

- Spacing: 4, 8, 12, 16, 20, 24, 32 points. Screen and sheet content margin: 16 points.
- Corners: 8 small, 10 thumbnail, 16 button, 18 card, 24 sheet.
- Minimum actionable target: 44 × 44 points. Primary/secondary buttons: 52 points high.
- Screen heading: rounded semibold title 2. Section heading: rounded semibold title 3. Body: system body. Label: semibold subheadline. Caption: system caption. Timecode: monospaced medium caption.
- Dynamic Type uses system text styles; fixed visual tiles may need a separate large-text QA pass.

## Components

`VizButtonStyles` contains Primary, Secondary, SelectionRow, Tertiary, Icon, Destructive and Toolbar styles. SelectionRow supplies a 16-point inner inset so the Font row aligns with neighboring controls. `VizComponents.PanelHeader` and `VizComponents.EmptyState` provide common panel structure. `VizTheme` holds the editor appearance and margin. Native Liquid Glass is reserved for floating controls on iOS 26+; older versions use an elevated opaque surface. Opaque surfaces remain behind editing controls to protect video readability. Reduce Motion and Reduce Transparency should be checked in simulator QA.

## Viz 2.2 editing icons

`VizIcon` maps 16 semantic actions to original **Tabler Outline v3.51.0** SVG assets. They share a 24 × 24 grid, 2-point stroke, template color and at least 44-point button hit areas. The edit strip and its Back, Undo, Redo and Export actions use Tabler. Native playback, pickers and platform affordances retain SF Symbols. Only these 16 SVGs are bundled; `Viz/Tabler-MIT-LICENSE.txt` carries the official notice.

## Viz 2.2 editing surfaces

- The collapsed Layers affordance is 36 points high beneath the base-video strip. Expanded rows have 44-point hit areas and the list is capped at 152 points to protect preview space. Reduce Motion removes the expansion animation.
- Rotation uses a centered -180° to +180° slider with a visible angle and Reset. Black fills exposed corners for non-quarter-turn angles.
- The Sound library uses the same 16-point sheet inset and 48-point search control as the GIF browser. Search filters the 25 actual bundled clips, with no placeholder results.
- Export uses 48-point color choices. HDR is visually disabled because the current compositing/encoding path is SDR only. The initial sheet detent is 620 points so the primary Export action stays visible on the tested iPhone.

## Viz 2.3 refinements

- The root canvas is pure black (`#000000`). Elevated surfaces remain dark gray to distinguish timelines and sheets.
- Back and Export are matching 44-point Tabler floating icon controls. The play button sits inside the video preview; current and total time sit above the filmstrip.
- Home project selection hides the creation actions, and the delete action appears in a safe-area bottom inset. Grid cards retain a 4:5 aspect ratio and 12-point column spacing.
- Expanded layer clips use distinct semantic colors: text `#40C7AD`, sticker/GIF `#E87AA6`, image `#63A3E8`, music `#A382E0`, and sound `#EDAB52`. Unselected fills use 30% opacity; selected fills use 55% with a 2-point outline.
- The Sound browser uses 48-point rows with 44-point preview and add targets. Added audio shows a checkmark, and tapping it again adds another independent instance.
- Export limitations sit in a collapsed Details disclosure below the primary settings. Material limitations remain available without occupying the sheet by default.

## Viz 2.5 timeline and typography

Viz 2.6 centers Undo and Redo in an independent header group. Clip deletion is exposed through a destructive context menu. Gesture precedence with drag reordering still needs touch validation; the old scrubber and timeline geometry have not yet been redesigned.

- The main filmstrip and up to two additional layers make the default three-row timeline. The main track remains visible when the bounded extra-layer area scrolls. A compact Layers control appears only when more than two additional layers exist.
- Media selection reveals mint 11-point trim grips with 44-point transparent hit targets. Video has both edges; a still image exposes its duration at the right edge. Split and Delete are contextual 44-point actions, and Split is visibly disabled outside a valid cut position. There is no permanent Trim tool or timing form.
- Layer labels and Tabler icons sit inside restrained colored segments. Selected layers expose 44-point start and end targets. Movement and resize gestures use a single edit transaction to avoid rebuilding the player on every drag update. A full shared horizontal scroll mechanism remains a follow-up item.
- The preview display container alone has a 5-point radius. The exported video canvas has no radius or corner mask. Play uses a 34-point visible glass control and a 44-point touch target at the preview center. The bottom tool strip reserves its safe-area space during playback so the preview does not resize.
- `VizTypography` uses five native, Dynamic Type-aware styles: title for the Home heading, title 3 for sections, body for reading text, medium subheadline for controls, and caption for metadata/timecode. The styles are close to 28/20/16/14/12 points at the default system size; iOS scales them for accessibility. The monospaced timecode is a caption variant.

## Viz 2.7 editor

The preview contains a 44-point Play/Pause target centered between monospaced current and total times, with equal 12-point side insets and a bottom contrast gradient. The 5-point radius remains display-only. A fixed two-point playhead overlays one shared horizontal media/layer scroll view at 60 points per project second. The selected clip gets a contextual tool strip. The pre-2.7 separate scrubber and separate layer scroll geometry described above have been replaced. Touch gesture precedence and accessibility behavior require further validation.

## Timeline refinement

The collapsed editor displays only the 62-point main track. A Layers control appears only when secondary tracks exist; expanded tracks use 40-point rows, an 8-point gap and a 184-point scroll cap. `VizTimelineLayout` holds these values and the shared time scale. Selected clips show Split in the same 60-point toolbar targets as other tools; the separate close action and Split row have been removed. Empty timeline space is the deselection target. Disabled controls use `VizColors.disabled`. Gesture precedence and the overlapping hit areas of very short clips need real touch testing.

## Viz 2.8 compact tracks and text sheet

`VizTimelineLayout` defines a 58-point main track, 40-point secondary rows and exactly 5 points between visible rows, with the existing 184-point vertical scroll cap. The playback gradient and its 44-point control row meet the preview's bottom edge; the 5-point rounding remains presentation-only. Text controls are organized into Font, Style, Animation and Timing, with advanced adjustments behind disclosure controls. Animation cards are static choices rather than animated previews. Layer long-press movement shows a local offset and is committed on release; auto-scroll and live rendered feedback remain outstanding.

## Viz 2.8 follow-up

The editor preview is bottom-aligned five points above the lower surface. The timeline surface has 18-point top corners only, 12-point horizontal insets and compact vertical padding; the existing toolbar remains below it. Media thumbnails use aspect fit with black letterboxing. Adjust controls use 44-point minimum rows with 12-point inter-row spacing. The text sheet places its add-another action in the navigation bar. System launch uses static aspect-fit artwork; the immediate in-app startup view selects the provided device/orientation variant without a fixed delay.

## Viz 2.9 initial refinement

The standard Filters, Adjust, Speed and Rotate sheets share 44-point Tabler X/Check controls and a centered title; changes use a model draft and are committed as a single undo step. Other sheets have not yet adopted that interaction. The Layers header is 32 points tall, secondary timeline clip corners and outlines are 5 points, and fixed creative tools precede selected-clip tools. Filter previews have equal thumbnails and a small mint selection indicator. Export details are centered beneath the main export action. The full crop/rotation and continuous-speed design remains future work.

## Viz 2.9 follow-up

The shared editing-sheet actions are also used by Text and Sound/Volume. Speed uses a logarithmic 0.1×–10× slider with 1× at its midpoint and a reset action. The crop/rotation interface and remaining editor-sheet adoption are unfinished.

## Viz 3.0 initial timeline refinement

The radius token family now defines 5/8/12/16/24-point values. The main media cell and its selection outline use the same 5-point contour. The Layers affordance is a compact 32-point capsule in a fixed leading timeline column with a 44-point hit region; no column is shown without secondary layers. It does not overlay scrolling track content, and expanded rows continue to use a 5-point gap. Enabled shared sheet Apply icons use the mint accent. Other screens and controls have not been exhaustively audited for shape consistency.

### Viz 4.0 exploration

The provisional canvas-first, expandable-timeline direction and alternatives are documented in [QA/Viz40/CONCEPTS.md](QA/Viz40/CONCEPTS.md). These are schematic proposals; no redesign or validated new visual system is claimed in this iteration.

### Viz 4.3 debug layout experiments

A DEBUG-only header menu exposes Canvas First, Timeline First and Focus Mode around the existing editor components. Timeline First permits a 260-point secondary-track cap and starts expanded in the automated fixture; Focus Mode insets the timeline and shows clip tools after selection while retaining the project dock. This is an experiment, not a complete replacement design or a completed corner/accessibility audit. The default production canvas path remains the selected layout.

## Viz 6 workspace restructuring (2026-11-26)

The editor uses a stable vertical hierarchy: header, aspect-fit video canvas, transport, timeline and contextual tools. The timeline is visible on entry and during playback; expanding Layers adds supporting rows to the same time axis. Playback no longer hides navigation or changes the layout. Media pixels stay on a black well, with opaque charcoal editing surfaces and mint reserved for primary actions and selection.

The main track is 56 points high. Tool cells have a 72-point minimum width and scroll horizontally rather than squeezing every clip action onto one screen. The Split action names its actual behavior. Media, Audio, Sticker, Text and Captions are available without selecting a clip; Audio includes file import and voice recording. The transport and header actions have 44-point targets. Export settings use 44-point choices, a 52-point primary action and an expandable sheet.

Projects use a visible wordmark, page heading, labeled New project action and a separate Files entry. Adaptive cards have 4:5 posters, creation dates, clip counts, durations and visible option menus. The bottom navigation uses one restrained surface, with a selected state that works in both light and dark appearances.

The local media-review runner accepts an explicitly chosen video, stages it in the isolated test app and exercises playback, exact seek, split, undo/redo, export and project reopening. Personal media remains outside tracked source and app resources. Run `tests/Viz60/run_media_review.sh SIMULATOR_ID /absolute/video.mp4 /absolute/new.xcresult` on a dedicated simulator.

## Minimal workspace revision (26 November 2026)

Home shows only the wordmark, one Add menu and project posters with a small creation date. Slogans, section headings, project totals, summary lines, poster duration badges and permanent card menus are removed. Project management remains available by long press. Bottom navigation uses three icons without pill backgrounds or text.

The editor drops its title, timeline heading, empty-layer hint, repeated durations and tool labels. The default tool row exposes Add, Text, Sticker, Sound and Record as icons. A selected clip shows only Deselect, Split/Duration, Filters and More. Less frequent edits live in More. Undo and Redo appear in the transport only when usable. Export options are collapsed.

Sticker opens the native combined emoji/sticker keyboard directly, including iOS search and adaptive image glyph support. Sound opens a searchable, bundled library with preview and add actions. Record is a direct microphone action.

## Editing workflow update (26 November 2026)

Layers is a pinned toggle at the leading edge of the editing toolbar. Secondary tracks start collapsed and are expanded only by this toggle; adding media or opening a layer editor does not expand them implicitly. Collapsing clears hidden supporting-track selections while preserving a selected base-video clip. The main filmstrip remains visible.

Clip, audio and overlay tools sit in one horizontal strip with 60-point cells. Every applicable action is directly available by swiping; selected-layer tools no longer use a More menu. Selection changes reset the strip to its beginning while Layers stays pinned.

Export always displays resolution and frame-rate choices. Successful exports open the native iOS file-save picker; the persistent Share timeline export row is removed.

Sound combines a bundled offline collection with paginated online CC0 results from Openverse/Freesound. Queries are debounced and cached, only CC0 results with a verified license URL and supported HTTPS audio source are accepted, and downloads are bounded and cached. Creator, source and license metadata are saved with imported audio. Openverse attribution and non-endorsement text remain visible in the library.

## Dark theme and video transport (26 November 2026)

Viz now forces a single dark appearance at the scene and application levels. Settings no longer offers System, Light or Dark choices. The deselection Back control is pinned outside the horizontal edit strip, ahead of Layers at the far left whenever a clip, audio or overlay is selected.

Playback is overlaid inside the aspect-fit video bounds: current time at bottom left, Play/Pause at bottom center and total time at bottom right, on a restrained contrast gradient. The separate transport row is removed. Undo and Redo remain in the editor header, keeping the video controls limited to playback and time. These display controls do not affect exported video pixels.

### Fullscreen media transfers

Video/photo import and export cover the editor with one dark transfer screen. A pulsing arrow, one percentage and a horizontal progress bar communicate the operation; the only additional action is Cancel where cancellation is supported. The screen says “Vui lòng không đóng hoặc chuyển sang app khác.” It hides the status bar and prevents automatic screen sleep only while a transfer is active, restoring the setting afterward. Reduced Motion disables the symbol pulse.

Export progress comes from AVFoundation's async state stream, not a simulated timer. Photos import combines the provider/iCloud transfer's Progress with actual validation/install milestones and completed item counts. Files import advances through copy, metadata validation and installation; there is no artificial minimum delay to display the animation.
