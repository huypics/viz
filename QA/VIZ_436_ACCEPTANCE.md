# Viz 4.3.6 acceptance

The specified simulator is iPhone 18 Pro / iOS 27.2 `DDE8FC55-14EF-48A9-8D90-5BEF422CB461`. Results are simulator-only.

| Area | Status |
|---|---|
| Audio-thread crash | **FAIL:** current baseline reproduced the crash; root cause not established. |
| Current 36-case interaction run | **PASS:** 36/36 including accessibility; the prior 34/36 run had first-reorder and concept-A drag failures that remain unexplained. |
| Accessibility frame | **PASS** on/offscreen, partially clipped and short-sound simulator checks; physical VoiceOver remains **UNVERIFIED**. |
| Audio timing | **PASS** for synthetic model-moved sound and nonzero music/effect overlap in decoded PCM; physical drag export and live synchronization remain **UNVERIFIED**. |
| Reorder cancellation and edge movement | **UNVERIFIED**. |

No physical-device stability or frame-presentation latency claim follows from these results.

The 4.3.6 diagnostic build completed the **36/36** existing interaction cases, including on/offscreen accessibility, in `/tmp/viz436-suite.log` (`/tmp/Viz435UITests/Logs/Test/Test-VizInteractionUITests-2026.11.11_19-30-13-+0700.xcresult`). This does not erase the prior two gesture failures or current-baseline stress crash. Additional partially clipped segment and short-sound geometry cases both passed (`/tmp/viz436-extra-ax.log`); VoiceOver remains unverified. A current synthetic nonzero music/effect overlap was decoded and measured as documented in `VIZ_436_AUDIO_REGRESSION.md`.
