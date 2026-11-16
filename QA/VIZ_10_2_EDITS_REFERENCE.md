# Round 10.2 — local Edits recording reference

Source: user-provided `ScreenRecording_11-15-2026 19-18-44_1.MP4`, inspected locally without modifying or uploading it. AVFoundation decoded six sampled frames; duration 28.505 s, display dimensions 1206 × 2622, nominal 59.78 fps. Contact sheet and timestamped samples: `Viz-60-QA-Evidence/2026-11-16/round10-2/reference/`.

| Sample | What is visible | Transferable principle for Viz |
|---|---|---|
| 0 s | Editor with portrait preview, playback, centered time line, video thumbnails, an audio waveform and a text layer; audio-related actions below. | Make media prominent and put timeline layers on one time axis; show actions appropriate to the selected item. |
| 5 s | A short video segment is selected with contrasting edge handles; clip-related actions appear below. | Make the selected segment and trim affordances legible without hiding the other tracks. |
| 10 s | The preview and timeline show a different clip near the project end. | Keep the center playhead visually related to the content under it. |
| 15 s | A text element is selected in the preview and its timeline layer is emphasized; text-related actions appear. | Link canvas selection, layer selection and contextual actions. |
| 20 s and 25 s | A selected video clip and its handles remain visible against the thumbnail timeline. | Keep selection and available operations apparent while editing. |

These are sampled screen observations, not proof of the exact gestures or playback behavior between samples. The recording begins and ends in the editor; app launch, Projects home, creation, picker, crop, filter panels, export and navigation back to Projects are not shown in these samples and are **unknown**, not inferred. No Instagram branding or media is reused in Viz.

## Starting issue matrix

| Issue | Evidence / cause | Round 10.2 action | Status |
|---|---|---|---|
| Two Files Icons-view filename activations | 80-test final run at `bd97db8`: both timed out; system-versus-test root cause not established. Named cell, list and two-file import passed. | Preserve original tests; investigate a technically distinct activation method. | OPEN |
| Timeline row clipping | Track/ruler geometry and overlapping row hit frames; corrected in prior round. | Preserve non-overlap and touch regressions when changing layout. | Focused and suite tests passed at `bd97db8` |
| Visible tool discovery and crowded controls | Three-size prior screenshots show separate seek/zoom rows and no persistent overflow cue. | Redesign the workspace and validate real touch and accessibility. | OPEN |
| Projects and complete crop/filter flows | Current app has a single fixed timeline store and launches into a slice editor; no project catalog. | Build safe project-scoped storage and real management/UI flows. | FEATURE GAP |
| Resource ownership and actual audio | RSS slopes pass in last run, but earlier growth and GPU ownership remain unexplained; exported PCM is not acoustic playback. | Retain separate evidence and continue investigation. | OPEN |

A further one-second sampling of the full 28.5-second recording is preserved as `contact-sheet-all.jpg`. Around 13–15 s the displayed text layer and its text toolbar are selected. Around 18 s the preview remains visible while clip thumbnails are presented separately; the following samples return to the timeline. The available sampled frames show the interface transition, but do not establish the precise touch trajectory or committed reorder result. Around 21–24 s the lower tool row changes while the preview and timeline remain in place. Samples at 26–28 s show the end clip selected. These observations do not establish unshown home, picker, crop-panel or export interactions.

## Implementation and focused evidence

The launch screen now includes a catalog of app-owned project directories, with creation, search, recent ordering, rename, independent duplication, explicit deletion confirmation and preview generation for available media. The previous single timeline remains separate and is reachable as “Earlier timeline”; it is not implicitly migrated, changed or deleted. Projects are assembled in an app-owned staging directory and moved into the catalog after their data is written. A missing catalog timeline cannot be silently recreated by the editor. The UI-test catalog lives under the per-test UUID namespace.

The simulator-focused run `/tmp/viz102-staging-focused.xcresult` passed 5/5 cases: project lifecycle, duplicate-media independent editing, quick-trim restoration, pinch zoom with playhead tolerance 0.15 s and invalid-namespace rejection. Independent inspection of the test-owned source and copy found two video files with matching SHA-256 values but distinct inodes; the source first clip remained 0–3 s while the copy was trimmed to 0.2–3 s. This does not cover interrupted staging, concurrent deletion or all media types. The initial rename alert failed on compact and large simulators; its capture showed the system text-edit menu overlapping alert actions. It was replaced with a dedicated sheet; the lifecycle retest passed 3/3 on each size. The original failures are preserved in `/tmp/viz102-final-compact3.xcresult` and `/tmp/viz102-final-large.xcresult`.

The separate real-picker catalog journey `/tmp/viz102-catalog-expanded2.xcresult` passed with three videos, one photo, two independent audio clips, source audio, four overlays, a speed adjustment, direct pan/pinch framing, save/reopen, 50 recorded handoffs and export. Reopening checked the speed and framing controls. The decoded output was 180×320, 11.3388 s against 11.3271 s from saved clip timing; 15 sampled frames were non-black. Four preview crops versus decoded output had MAE 0.66–1.88/255, p95 3–8/255, maximum timestamp error 23.7 ms. This does not prove every clip identity, overlay animation, audio mix or the complete requested journey. An earlier attempt failed after playback naturally reached 100% before XCTest tapped Pause; the failure is preserved in `/tmp/viz102-catalog-journey.xcresult`.

Selected free Hugeicons SVGs are pinned to upstream commit `81a4218a4e9c209285d579d97fd6da75a2cfb48f`; the MIT notice is bundled and recorded in `THIRD_PARTY_LICENSES.md`. Only some controls use the new family. Current screen review remains incomplete; the project list and editor require broader visual and accessibility review. Crop rectangle/rotation, full filter browser, all contextual tools, complete picker-to-export journey, detailed resource ownership, acoustic playback, device verification and two historical Files Icons-view activation failures remain open. Round 10.2 is not accepted and no product-owner approval is implied.

## Final regression attempt and storage

The complete suite was started against production checkpoint `742664f` after Debug/Release simulator builds. After seven completed tests (six passed, one failed), `testCancelExportKeepsProject` failed because it expected the restored quick-trim preview immediately on launch; Projects is now intentionally the launch screen. The run was interrupted to correct the affected navigation assertions. The original media, trim boundaries and subsequent export assertions remain intact; the updated test resumes quick trim explicitly. The corrected cancellation, picker-cancel/trim, HDR rejection and quick-trim restore tests all passed (4/4) in `resume-regression.xcresult`. The interrupted full run is preserved as `initial-full-interrupted.xcresult`; it is not a completed regression.

The predeclared full-run budget was 2 GiB for test output plus a 4 GiB free-space floor, based on prior run sizes. Free space fell from 6.2 GiB to 5.0 GiB. Xcode's supported `clean` command was run only against task-created `/tmp/Viz60HarnessLarge` and `/tmp/Viz60HarnessCompact` derived build directories; available space was 5.6 GiB afterward. No simulator was erased and no project or user data was deleted. A full final-source rerun must not be claimed until adequate capacity is available and it completes. The working source/test checkpoint after updating the navigation assertions has only focused regression evidence, not a complete suite result.
