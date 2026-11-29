# Editor audit — 26 November 2026

Environment: dedicated **Viz UI Review**, iPhone 17 Pro simulator, iOS 27.2. Debug app `studio.viz.videoeditor.rewrite.uitest`; every automated journey has a separate UUID namespace. Input: the explicitly selected B612 movie, 720×1280, about 11 MB, 9.3089 seconds. Personal projects and the production app container were not used.

## Fixes

- Export operation now honors MP4/MOV selection instead of hard-coding MP4.
- Untouched, full-length MP4/MOV movies use a background copy after checking the actual constant-frame-rate sample grid, dimensions, duration and absence of edits. Trims, resize, FPS conversion, speed, filters, framing, transitions, audio edits, additional tracks and visible overlays retain the render path. Original compressed audio/video packets remain identical.
- Save picker stages an immutable hard link on the same volume, avoiding another full movie copy on the UI thread.
- Output long-edge sizes corrected: HD 1280, 2K 2560, 4K 3840. A 9:16 project therefore exports 720×1280, 1440×2560 or 2160×3840.
- Clearing text during live editing no longer raises “Invalid overlay”. New text remains a draft until Apply; Cancel leaves no placeholder layer. Text input is capped to the renderer's existing 500-character limit.
- Cancelled/discarded voice recordings release their temporary files; accepted recordings are adopted into project storage.
- Speed preset accessibility labels use one decimal instead of six localized decimals.
- Tool-strip reset uses the content's leading edge instead of a zero-width sentinel.
- Import/export use the dark fullscreen transfer UI with a reduced-motion-aware symbol, real progress and the requested keep-open message. Export cancellation remains accessible; automatic screen sleep is disabled during the operation and restored afterward.
- Photos transfer uses provider/iCloud Progress and cancellation. Cancelled Photos/Files selection does not produce an error alert.
- Independent output inspection caught a 4K export retaining 30 FPS despite a selected 60 FPS. Output composition timing is explicitly detached from source-track timing. High-resolution SDR60 now uses a directly configured H.264 encoder and a bounded two-frame resampler on an explicit 60 Hz clock; the canned H.264 preset capped this case at 30 FPS, while HEVC was too slow in the simulator. The same video composition and audio mix feed the direct encoder. Completed output metadata is validated before Save, and independent verification reads every sample interval.

## Coverage

Nine representative UI journeys passed across the retained result bundles. They cover playback/pause, exact seek, split, undo/redo, pinned Back, horizontal tools, filters, adjustment draft cancellation/apply, framing rotation, speed, source volume, clip fade, duplicate/move/delete clips, text draft cancellation/edit/hide/show, bundled sound preview/import, voice recording, layer collapse/expand, audio mute/mix, project duplicate/delete/reopen, real ordered Photos import of a still and video, native emoji search and adding a heart overlay, cancelling the real Files picker, HD/2K/4K and 30/60 settings, export cancellation/retry and the native Files save picker.

Core integration checks cover video-tail continuity at 1×/2×, timeline export and project persistence, legacy timing and audio-mix decoding, audible synthetic speed changes, seek coalescing and stale-callback isolation, VFR/CFR intervals and paused preview, export cancellation/cleanup/retry, untouched-source eligibility and identical encoded packets, and MP4/MOV container selection. Photo proxy quality and cancellation/retry were checked separately. Openverse CC0 search/download and attribution round-trip passed with 20 live results.

The existing audible-speed test initially failed on the camera movie because it expects a continuous audible tone. It passed with the named synthetic tone/video fixture. Earlier UI failures also exposed obsolete test controls and selectors tied to localized or mutable positional identities; those tests were updated to the current interface and stable project identifiers.

Evidence:

- `/tmp/VizFullAudit-Baseline-20261126.xcresult`
- `/tmp/VizFullAudit-Journeys-20261126.xcresult` (initial failures retained)
- `/tmp/VizFullAudit-Final4-20261126.xcresult` (four combined journeys passed)
- `/tmp/VizFullscreen-20261126.xcresult` (initial fullscreen evidence)
- `/tmp/viz-full-audit-core/corrected-results.json` and per-check logs
- `/tmp/viz-original-export-results.log`
- `/tmp/viz-audit-photo-quality.log`, `/tmp/viz-audit-photo-cancel.log`
- `/tmp/viz-audit-cc0-service.log`
- `/tmp/viz-audit-rendered-verify.log`
- `/tmp/VizDirect60-Final-20261126.xcresult` (fullscreen, real progress, in-flight cancel/retry, completed 4K60)
- `/tmp/viz-audit-4k60-direct-final-verify.log` (559 frames at exact 1/60 s intervals)
- `/tmp/viz-high-fps-integration.log` (4K60, muted source, placed half-gain tone, real progress and in-flight cancellation)
- `/tmp/viz-compare-direct-output.log` (source/output RGB MAE 1.75–2.04 / 255 at beginning, middle and end)
- `/tmp/VizPhotosSticker-Final-20261126.xcresult`
- `/tmp/VizFilesCancel-Final-20261126.xcresult`
- `/tmp/VizEmojiAdd-Verified-20261126.xcresult`

Visual evidence: [fullscreen export](/tmp/viz-direct60-final-attachments/49244DE5-AA65-4A16-862D-2A4799CC511F.png). Captures came from the actual simulator UI tests; the host Device Hub window could not be attached by CUA (`cgWindowNotFound`).

## Measurements and limits

Local B612 import measured approximately **0.14–0.40 s** inside the model; untouched export approximately **0.04–0.06 s** on the simulator, excluding interaction with the iOS save picker. A 4.65 s edited HD/60 movie rendered in about **1.86 s**; a 9.3 s project with text/music/voice rendered in about **2–2.4 s**. Completed **2160×3840 / 60 FPS** export took about **21.08 s** for the 9.3 s source on this simulator, with 559 independently verified frames. These are measured cases, not a guarantee for arbitrary media, iCloud download time or physical-device performance.

On-device speech recognition/model download and translation were not exercised end to end in this pass. External sticker integration is researched separately; it is not live without the application's provider key and a permitted asset-retention arrangement. No account, contract or paid subscription was created.
