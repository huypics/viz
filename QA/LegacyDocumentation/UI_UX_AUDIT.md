# Viz UI/UX audit — 10 November 2026

## Baseline observed on iPhone 18 Pro, iOS 27.2

The pre-redesign build succeeded and was launched on simulator `DDE8FC55-14EF-48A9-8D90-5BEF422CB461`. Captures: [Home](QA/Screenshots/before/home.png), [editor](QA/Screenshots/before/editor.png), [Trim](QA/Screenshots/before/trim.png).

| Area | Finding | Change |
| --- | --- | --- |
| Home / recent projects | Oversized vertical gaps and boxed cards reduced gallery density. Duration and date were small. | Reduced header and action spacing; thumbnails now lead each card. |
| Editor | Bottom glass toolbar, three layer rows, timeline heading, and tall playback row competed with the video. | Compact opaque toolbar and timeline; small layer counts; 48-point playback row. |
| Trim | Half-height sheet covered the video; handles coexisted with redundant Start and End increment controls. | Inline strip with two 44-point hit areas, dimmed exclusions, live seek, duration and Done. |
| Filters / adjustments | Filter names could truncate; panels used separate local color values. | Two-line names and shared panel color. |
| Stickers / GIF | Nested browser sheets and source attribution must remain clear. | Existing safe GIPHY browsing retained; dark appearance inherited across all sheets. |
| Music / Sound | Long asset lists may need scrolling; selected layer controls remain below the library. | Retained scrolling and native controls; root appearance ensures readable labels. |
| Export / alerts | Native controls could inherit system light appearance while surrounding views explicitly used dark backgrounds. | Fixed dark appearance at the app root and on the editor/export/GIPHY presentations. |
| Text / Settings | No Text or Settings screen exists in this baseline. | No nonfunctional UI was added for this UI-only milestone. |

## Contrast root cause

Views mixed explicit near-black backgrounds and white foregrounds with native `NavigationStack`, sheet, picker, alert and glass surfaces that inherited the **system** appearance. In light appearance, native text and controls could become dark over the explicit dark canvas. Local `.secondary` and `.white.opacity` colors also lacked a common semantic definition. `VizDesign` now defines semantic dark surfaces and text, and `VizApp` sets a deliberate dark appearance for its full presentation hierarchy.

## Verification status

Post-redesign simulator captures are in `QA/Screenshots/after/`: Home, editor, Trim, Filters, Adjust and Sticker. The inline Trim start and end handles, Undo and Redo were operated on an existing project. A successful simulator build verifies compilation. A static WCAG calculation for the fixed semantic tokens gave primary/secondary/disabled text contrast ratios of **19.53/10.54/5.77:1** on canvas and **16.94/9.14/5.00:1** on panel. This does not measure every system control or video background.

The Sound and Export panels were inspected before their final foreground-color changes; GIPHY search was inspected before its prompt-color fix. The final build compiled, but Device Hub computer-use access subsequently returned `cgWindowNotFound`, so final visual captures of those three screens, their keyboard layouts and dismissal could not be completed. Text and Settings have no current screens. Dynamic Type, VoiceOver, light-system-appearance interaction, all five localization layouts, and every editor flow still need a dedicated accessibility pass.
