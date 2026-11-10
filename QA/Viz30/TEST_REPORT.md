# Viz 3.0 test report

Device: existing iPhone 18 Pro simulator, iOS 27.2, `DDE8FC55-14EF-48A9-8D90-5BEF422CB461`. No simulator or runtime was created, installed, updated or reset.

- Debug build succeeded; see build log in `/tmp/viz30-final.log` for the current session. The Xcode App Intents metadata-skip notice is an external tool notice.
- A generated 2.6s video/video/photo export included multilingual text, an animated GIF, a PICS filter and two audio layers; decoded expected GIF color samples and non-silent audio passed. This is not the full import/edit/export UI workflow.
- Actual accessibility taps collapsed and expanded Layers, and switched Play to Pause. A coordinate drag was attempted but no long-press gesture outcome was established. Trimming, reordering, layer drag and sheet Cancel/Apply remain unverified by touch.
- Synthetic seek benchmark, same existing 2.6s fixture and 120 sequential requests ending at 1.5s: before coalescing, submission 0.000436s and reported player-time convergence 0.01156s; after, 0.000249s and 0.01087s. Each is a single run. AVPlayer's reported time is not a displayed-frame measurement; no latency or smoothness improvement is established.
- The supplied 18.04s owner recording was analyzed as ten sampled still frames, not viewed as continuous motion. An after-interaction simulator recording is stored locally at `QA/Viz30/after-interaction.mp4`; sampled frames show layer toggling and playback, but nominal recording rate and long idle periods make it unsuitable for a before/after hitch comparison. Both recordings contain user content and are excluded from new commits.
- Screenshots in this directory are local, ignored files and were visually inspected where recorded. They include user media; do not push them by default. The earlier commits already contain QA screenshots including user-provided media, so a history-preserving push cannot satisfy the requested exclusion without resolving that history issue.
- Current Git history pattern searches found no obvious assigned provider key, token-prefix or private-key marker. This is not a complete secret or personal-data audit. No remote has been configured and no repository was created or pushed.

## Coverage matrix

| Workflow | This pass |
|---|---|
| Simulator launch, project debug-open, Layers accessibility toggle, playback tap | Executed; screenshots inspected |
| Synthetic video/video/photo, text, GIF, music/sound export | Automated export and sampled decode passed |
| 120-request seek burst | Final player time passed; not a gesture or rendered-frame benchmark |
| Photos/Files import, save to Photos, Share, project duplicate/delete | Not executed |
| Clip trim/reorder/split by touch; layer drag and edge auto-scroll | Not executed; coordinate drag did not establish a long-press interaction |
| Per-clip crop/real-time rotation | Not implemented; not tested |
| All editing sheets, Apply/Cancel/swipe and undo via touch | Not tested comprehensively |
| Portrait/landscape, long projects, missing media, memory pressure, localization, physical device/iPad | Not tested comprehensively |
- The final build's synthetic split/reorder/trim test passed persisted source ranges, undo/redo and decoded blue-then-red exported frame samples. This is not a touch-gesture test.
- Final build player-time seek convergence was 0.01055s for the same 120-request fixture; the previously recorded 0.01087s was an earlier run of the same implementation. Both are single runs and neither measures rendered-frame latency.
- Final inspected views include `layers-final.png`, `selectedClip-final.png` and `speed.png`. The earlier first attempts at `layers.png` and `selectedClip.png` were black launch captures and are not evidence of those screens. A later capture and accessibility test established the intended views.
