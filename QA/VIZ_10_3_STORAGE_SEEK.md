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

## Crop-rectangle checkpoint

The new crop is stored as a normalized rectangle relative to the oriented, framed project canvas; it does not modify original media. The shared compositor crops that rectangle and fits the result to the output canvas. The framing sheet exposes draggable corners and accessible precision sliders, with separate crop and sheet cancellation. Its optional persisted field retains compatibility with projects written before this change.

The predeclared decoded-frame sample criterion was RGB MAE below 12/255. An initial comparison used AVAssetImageGenerator's default time tolerance and failed because the reference and export frames came from different times; that diagnostic failure is preserved in `/tmp/viz103-verify-crop.swift`. With both generators requesting zero tolerance and both reporting 0.5 seconds, nine sampled pixels produced MAE 3.136/255 and maximum channel difference 19.20/255. The script and result are in `round10-3/crop-pass1/`; this is one landscape fixture, not a full geometry or presentation-parity acceptance result. `/tmp/viz103-crop-rect2.xcresult` records 4/4 focused simulator tests passing after the handle layout correction, including drag, crop cancellation, undo/redo, reopen and export. Portrait, mirrored and other canvas cases remain unverified.

## Integrated journey checkpoint

`/tmp/viz103-final-journey.xcresult` contains one passing isolated catalog journey (713.457 s): production pickers imported three videos, a photo and two independent audio tracks; the test applied crop, rotation, speed and a rendered look, manipulated overlays, performed 50 automated handoffs, exported, relaunched and checked saved framing and speed. Its project namespace was `DC9F46FD-9100-49CB-B047-657100AEB5D0` and its project ID was `1C981A3D-9F4A-4610-A1B6-7C9B56120D2E`. Test assertions and screenshots do not prove every displayed frame or audible event.

Independent AVFoundation decoding of the reopened export measured saved duration 11.32705 s versus 11.3388 s exported, a 180×320 canvas, 15 non-black sampled frames and one mixed audio track with 246,176 nonzero of 499,518 PCM samples and zero full-scale clipped samples (`round10-3/journey-inspection.log`). These checks establish duration, sample presence and basic decoding only; they do not establish clip identity, overlay timing, gain envelopes or A/V synchronization. Full media-content acceptance remains open.

## Final-source simulator and device checks

On production/UI commit `d18498afe2d11401a2d627b4512339ce67115054`, Debug and Release simulator builds succeeded. The complete isolated simulator suite ran 90 tests: **88 passed, two failed, zero skipped** (`/tmp/viz103-d18498a-full.xcresult`). Both failures were the unchanged Icons-view filename tests `testFilesPickerFilenameElementTap` and `testFilesPickerFilenameTarget`; each timed out awaiting import completion. Their cause remains unproved. Xcode's post-run diagnostic collection failed because its subprocess could not find `simctl`; the result bundle and log remain available. The old direct and normalized 43% tests both passed their existing three-second tolerance while showing 78.7 s and 79.8 s respectively; this is not one-frame acceptance. A 172-point slider over 183 seconds represents approximately 1.064 seconds per point, so coordinate resolution and intent must be distinguished from a systematic mapping defect. The exact-time entry is a separate precision alternative, not a closure of the original discrepancy.

The catalog journey passed again in the full suite. Its same-run saved project and export were copied before simulator cleanup to `round10-3/final-suite-journey/`. Four corresponding preview crops, excluding the bottom quarter containing playback controls, compared with independently decoded export frames at timestamp differences up to 26.1 ms: MAE 0.67–2.01/255 and p95 3–8/255, within the previously declared MAE ≤12, p95 ≤35 and timestamp ≤36 ms sample thresholds. This is four samples, not whole-frame/whole-timeline acceptance. Fifty GIF handoff screenshots met the existing fixture-specific center-pixel visibility check (`round10-3/final-suite-gif-captures/verification.log`); this does not verify whole frames or sound. The decoded mixed export contained a 440 Hz contribution and 2 kHz markers; the latter's measured onsets were 4 ms early against their expected times, within the predeclared 33.3 ms bound. This does not establish complete gain envelopes, full A/V sync or acoustic output.

Single-process, 30-cycle RSS sampling on final source gave baseline slope −1.762 MiB/cycle and sampled peak 627.36 MiB; overlay-heavy slope −0.260 MiB/cycle and sampled peak 665.5 MiB. Both met the existing <1 MiB/cycle and median-delta ≤32 MiB trend criteria. Raw samples, phase markers and analysis are in `round10-3/testThirtyCycle*`; these results do not explain earlier failing slopes, identify Core Video/Metal owners, or prove leak freedom.

Compact and large iPhone simulators each passed three focused workspace/crop/look tests on this source, alongside standard-size focused checks. The actual crop captures are in `round10-3/crop-three-sizes.png`; this is not a complete three-size screen-state review or owner approval. The connected iPhone 17 Pro was paired with Developer Mode enabled. A separate locally signed Debug test bundle was installed, but launch was denied because the device was locked; the user declined to unlock it. No hardware interaction or performance result is claimed. The iPad was offline. The latest observed free space was approximately 18 GiB; no cleanup was performed.
