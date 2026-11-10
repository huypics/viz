# Viz 4.0 editor concepts (preliminary)

The [schematic comparison](editor-concepts.svg) explores three layouts; it is not an interactive or realistic prototype and has not been evaluated by users.

| Concept | Benefit | Risk and cost |
|---|---|---|
| Canvas First | Largest preview, low visual load | Timing tools compete for space and are less discoverable. Moderate implementation. |
| Adaptive Workspace | More room for timing when requested; visual editing can favor the canvas | State transitions can resize content or hide controls unexpectedly. Higher implementation and accessibility testing cost. |
| Contextual Studio | Object-specific actions reduce irrelevant choices | Frequent toolbar changes can impair discoverability and stable muscle memory. Moderate implementation. |

**Provisional direction:** a canvas-first default with an explicitly expandable timeline and a stable project dock followed by contextual actions. This combines A's screen efficiency with intentional adaptation from B without C's wholesale toolbar replacement. It is a proposal, not an implemented redesign or a validated preference. Preserve fixed playhead and avoid layout changes during playback.

## Evidence and inference

* Meta [documents](https://about.fb.com/news/2025/04/introducing-edits-streamlined-video-creation-app/) Edits' video creation and timeline features. Exact current track heights, gesture precedence and layout adaptation were not measured.
* Apple [documents](https://support.apple.com/en-gb/guide/iphone/iph1d1344a2d/27/ios/27) direct video trimming in Photos. Its suitability as a non-destructive editing model for Viz is a design inference.
* VN's [editing introduction](https://www.vlognow.me/help/getting-started/editing-101/) documents editing workflow; this review does not establish exact present-day touch behavior.
* Apple's [gesture guidance](https://developer.apple.com/design/human-interface-guidelines/gestures/) informs discoverability and conflict avoidance; the proposed Viz gestures still require real touch validation.

Current Viz already has a fixed-playhead track and collapsible secondary layers. Crop, live rotation and layer edge auto-scroll remain incomplete per the existing handoff. No current competitive apps were run, so do not interpret the diagrams as observed implementations.
