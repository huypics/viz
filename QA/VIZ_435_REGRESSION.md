# Viz 4.3.5 regression

Simulator: existing iPhone 18 Pro, iOS 27.2, `DDE8FC55-14EF-48A9-8D90-5BEF422CB461`. Fixtures are generated; local crash reports and personal media are not committed. Results below distinguish actual executed tests from unverified coverage.

## Full interaction run

The final candidate ran 36 UI test cases, including all original 32, both on/offscreen accessibility tests, delete/undo, and repeated reorder. It had **34 passing cases and two failing cases**, with three failed assertions: `testClipReorderGesture` did not change the clip ordering and its subsequent reordered-export precondition failed; `testViz43LayerDragAcrossConcepts` did not move the text in concept A (concepts B and C did move). No `drop` trace for the failed clip IDs and no layer-drag-began trace for the failed text ID were found. The cause of either missed gesture remains unknown. Full log `/tmp/viz435-final-suite.log`; result bundle `/tmp/Viz435UITests/Logs/Test/Test-VizInteractionUITests-2026.11.11_18-58-11-+0700.xcresult`. The two accessibility tests passed and are included in that count.

The repeated adjacent reorder test did pass 10 swaps and reopening in this run, but it does not cancel out the first-attempt failure. Reorder cancellation, edge reordering, and physical-device touch are UNVERIFIED. The exact-time clip-boundary crop export was not independently rerun this session. A successful export test is not assumed from the failed reorder test.

## Waveform evidence from the previous baseline

One synthetic reordered export produced by the prior 4.3.4 repeat run was decoded locally with `afconvert` to 22,050 Hz mono PCM. Against the independently read source music WAV, the 1–3 s waveform correlation was 0.99984 at zero-sample offset; decoded audio ended at 8.726667 s versus 8.727256 s source duration (0.59 ms difference). Subtracting the fitted music signal left a residual correlated 0.99492 with the 0–0.2 s sound-effect source; normalized residual RMS was 0.03444 in 0–0.2 s and 0.00228 in 0.25–0.45 s. These are prior-baseline synthetic zero-start layers, not proof of nonzero/moved layer timing, current-build export parity, or audible synchronization. The decoded file is local `/tmp/viz435-reordered-audio.wav` and is not committed.

A targeted current-build reorder rerun passed and exported video/image frames at 0.5 and 5.5 s with the expected red video and red/blue still colors (`/tmp/viz435-final-followup.log`). Its generated export was decoded independently with `afconvert` to 22,050 Hz mono PCM (`/tmp/viz435-final-audio.wav`). A cross-correlation search over ±256 samples in 4-sample steps found the 1–3 s music at zero sample offset, correlation 0.99984, fitted gain 0.44512. After subtracting fitted music, the 0–0.2 s residual correlated 0.99492 with the independent sound-effect WAV; normalized residual RMS was 0.03444 there versus 0.00228 at 0.25–0.45 s. The decoded audio stream ended at 8.726667 s, versus the music source's 8.727256 s, a 0.59 ms difference. The fixture sources start at zero and use an independently known 0.2 s effect and 8.727256 s music; codec effects are included in these comparisons. This does not validate moved/nonzero audio layer starts, independent end control, playback synchronization, or the failed original full-run reorder.

Targeted follow-up on the same candidate: the reorder/export test passed, and the three concept-layer drags each moved 1.0–3.0 s to 1.628–3.628 s. The same follow-up's 180 s normal-audio stress case crashed, as documented in `VIZ_435_CRASH_INVESTIGATION.md`; the original full-run gesture failures remain failures. Reorder cancellation and edge reorder were not executed.

The DEBUG `-VizCropMixedTest` was launched on the specified simulator after the suite. Its fresh report passed decoded mixed-media square crop bounds at the exact 2.0 s boundary and at 2.5 s: 72×72 at `(0,28)` in 72×128 sampled frames, with expected red video / blue still center samples. This is a specific crop-boundary regression, not full independent preview/export parity.

A separate DEBUG `-VizAudioTimingTest` creates a synthetic project, mutes source clips, retains only the 0.2 s `sfx_pop.wav` sound layer, moves its model start to 3.0 s, and exports through the actual editor exporter. The independent host-side `afconvert` PCM decode (`/tmp/viz435-moved-audio.wav`, 22,050 Hz mono) measured normalized RMS **0.0** over 2.5–2.9 s and **0.054019** over 3.0–3.2 s. The decoded audio stream ended at **3.2 s**; no samples exist after it. Samples at 3.0–3.2 s correlated **0.99552** with the original sound WAV. This confirms this synthetic model-moved sound's exported start/end and waveform; it does not test a physical drag to that time, independently timed music, or live playback synchronization. The fixture owns and deletes only its generated project. The DEBUG fixture was added after the 36-case UI suite and does not alter release rendering code.

| Requirement | Result |
|---|---|
| Baseline paused 180 s normal-audio stress, five runs | **FAIL:** 4 passed, 1 crashed. |
| Final candidate normal-audio 180 s | **FAIL:** one attempted run crashed. |
| Muted-audio paused / normal-audio Play-then-scrub | **PASS once each** on the diagnostic accessibility build; continuous playback and synchronization were not independently measured. |
| Segment frame, offscreen frame, handle identifiers | **PASS** in simulator UI tests; physical VoiceOver and partial clipping remain unverified. |
| Short sound drag, both trim edges, both layer edge auto-scroll directions | **PASS** in targeted tests and in the full run. |
| All original 32 plus both geometry cases, delete/undo and repeated reorder | **FAIL:** 34/36 cases passed, two cases failed (three assertions). Accessibility cases are included. |
| Reorder cancel / reorder at both edges | **UNVERIFIED.** |
| Current synthetic nonzero sound export | **PASS for one 3.0–3.2 s effect fixture**, waveform decoded as above. Music timing after a nonzero move remains unverified. |
| Physical device, live audio sync, repeated opening/closing and seeking, full-duration stall analysis | **UNVERIFIED.** |

Do not treat the targeted rerun successes as replacing the full-run failures. Crash root cause and intermittent reorder/drag failures remain release blockers.
