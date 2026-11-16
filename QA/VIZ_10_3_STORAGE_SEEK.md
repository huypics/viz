# Round 10.3 storage and seek investigation

## Storage manifest

At the start of this continuation the APFS data volume reported 6.8 GiB available. Without any manual deletion, macOS subsequently reported approximately 17 GiB available; the mechanism of that change was not established. Before the focused matrix, 15 GiB was available. The previous full-suite budget was 2 GiB output allowance and a 4 GiB floor. No cleanup was performed.

| Candidate | Owner / measured size | Decision and recovery implication |
|---|---|---|
| `/tmp/Viz60IsolatedDerived` | nguyenhuy; 1.1 GiB | Retain: shared test build and dependency checkout. Removing it would require a rebuild; prior Release deletion restriction remains respected. |
| `/tmp/Viz60HarnessDerived` | nguyenhuy; 114 MiB | Retain: shared UI harness build. Rebuildable, but the space is not needed now. |
| `/tmp/viz103r-final-suite.xcresult` | nguyenhuy; 26 MiB | Retain: interrupted suite and historic failure evidence. |
| `/tmp/viz103r-journey.xcresult` | nguyenhuy; 14 MiB | Retain: catalog journey evidence. |
| `/tmp/viz103-seek-track.xcresult` | nguyenhuy; 6.2 MiB | Retain: failed inset-coordinate hypothesis and original failure. |
| `/tmp/viz103-exact-matrix.xcresult` | nguyenhuy; 756 KiB | Retain: exact-time matrix evidence. |

These are observations, not authorization to delete other files. Source, Git history, user media and projects, original reference recording, backups and historic QA evidence were not removed.

## Seek investigation

A 172-point slider's full-bounds touch mapping received x=74 points for the direct 43% tap, producing the displayed 78.7 s. UIKit's normalized slider adjustment generated a different touch around x=75 points, producing 79.8 s. An attempted mapping based on UIKit thumb centers (18.5 and 153.5 points) caused the 10% direct tap to seek to zero and failed the existing coordinate matrix and direct-touch test; `/tmp/viz103-seek-track.xcresult` preserves that failure. A full-span-thumb experiment restored direct taps but normalized adjustment still measured 79.8 s; that experiment was removed. The evidence supports a coordinate/automation mismatch but does not prove that every touch or display frame is correct.

A separate exact-time entry now requests an explicit time. On the 183-second fixture, the eight requested values 0, 18.3, 45.75, 78.69, 91.5, 137.25, 164.7 and 183 seconds produced matching model and submitted-time values to 0.001 s in `/tmp/viz103-exact-matrix.xcresult`. A second run, `/tmp/viz103-exact-zoom-matrix.xcresult`, repeated the eight positions while alternating minimum and maximum zoom; fixed-center scrolling and pinch tests passed in that run. On a 6-second project, eight corresponding positions also matched to 0.001 s while alternating zoom (`/tmp/viz103-exact-short.xcresult`). Submitted time is not proof of displayed pixels. The original normalized-slider 43% reproduction is still open; the precision entry is not represented as its root-cause fix. Visible-frame markers, the complete redesign and final-source full regression remain open.

## Look-browser checkpoint

The adjustment panel now offers Original, Mono, Vivid and Soft, defined as explicit brightness/contrast/saturation settings, not legacy LUT replacements. Thumbnail generation decodes one source frame at bounded dimensions, uses the same MetalPetal adjustment function as the compositor, and is started only in Looks mode with cancellation when the mode or sheet is dismissed. Source thumbnails do not yet reflect every clip framing or overlay transform. The legacy LUT license status remains unconfirmed.

`/tmp/viz103-look-smoke.xcresult` preserves an initial failed layout in which a lazily loaded saturation control was offscreen and an undo/redo assertion timed out. Separating Looks and Adjust modes and deferring thumbnail work produced 3/3 passing focused tests in `/tmp/viz103-look-segment2.xcresult`, including rendered thumbnail presence, selection, cancel, save/reopen and export. A test-owned Mono output's independently decoded 0.5-second frame is stored in `round10-3/looks-pass/mono-export-frame.png`; it is visibly grayscale. This does not establish full look parity, wider media geometry, or final-source full regression.
