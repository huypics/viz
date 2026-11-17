# Viz 5.0 acceptance and persistent checklist

Integration branch `integration/viz-50-stabilization`, based on design commit `e23416f`. Experimental audio branch is not integrated. Phase 2 is gated on every Phase 1 criterion below; no release claim is made.

## Phase 1

- [ ] Complete applicable UI suite passes without skipped required coverage.
- [ ] CoreMedia audio-queue crash root cause or demonstrably safe mitigation, repeatedly validated against the 180-second workload.
- [ ] Reliable reorder in both directions, cancellation, undo/redo, reopen and decoded export.
- [ ] Layer drag/trim and playback/scrubbing validated across supported media.
- [ ] Independent video and audio export timing and project persistence validated.
- [ ] Matched performance measurements demonstrate no critical regression.
- [ ] Inventory user-facing features and third-party licensing, including distribution obligations.

Existing evidence: `stabilization/viz-final` reports 54/55 UI tests and a normal-audio 180-second stress crash (1/1 in that suite), with root cause unresolved. Earlier intermittent reorder failures remain unexplained. The 4.4 design branch removed the DEBUG concept switch; tests depending on it need honest adaptation to the single-layout product, not exclusion or weakened assertions. Simulator results do not establish physical-device stability.

## Phase 2 and final regression

- [ ] Start design only after all Phase 1 gates pass.
- [ ] Inspect representative screen captures, accessibility and localization.
- [ ] Repeat engineering and full end-to-end regression on final design.

## Preliminary dependency and engine review

No new SDK has been added or purchased. The existing `ASSET_LICENSES.md` and `APP_STORE_RIGHTS_AUDIT.md` inventory bundled resources and unresolved PICS LUT/recipe redistribution rights; this is not a fresh legal clearance. Native AVFoundation/Core Image remains the current engine, not a claim that it is superior. [MetalPetal](https://github.com/MetalPetal/MetalPetal) is a GPU image/video processing library with simulator support, not a proven replacement for the complete editor or audio engine. [IMG.LY](https://img.ly/products/video-sdk/) describes quote-based platform/component licensing; [Banuba](https://docs.banuba.com/ve-pe-sdk/docs/ios/requirements/) documents a 14-day trial and a separate license. Exact commercial terms, costs, compatibility, migration effort and measured parity for Viz remain unverified. No paid commitment or engine migration is justified by the present evidence.

## Current integration evidence

- The verified stabilization correction `f0a7b79` rejects a same-clip drop instead of reporting a successful no-op. It was cherry-picked without audio experiment changes; it does not purport to fix missed gesture recognition.
- Debug simulator build: **PASS**. After installing the newly built app, the iPhone 18 Pro / iOS 27.2 focused run `/tmp/viz50-final-focused.xcresult` passed **3/3**: ordinary reorder with its decoded-order assertion, same-clip drop, and one 180-second normal-audio scrub stress run. The stress run traversed to the end and reported zero stale-generation callbacks; this is **1/1**, not the requested 20 comparable trials and not evidence the intermittent crash is fixed. It reported 5,545 seek requests and 5,509 submissions/completions in test instrumentation; these are not presented-frame latency measurements. A separate preliminary reorder run used the previously installed build and is not counted as final-source validation.
- CoreMedia: **FAIL / release blocker**. Prior clean-baseline normal-audio stress crashed 1/1 in the documented full suite, and crash causation remains unknown. Current one-run survival does not invalidate that evidence. Audit confirms the previously documented seek-completion/item-generation coupling, but does not establish it as crash cause. No speculative audio changes were made.
- Reorder reliability: **UNVERIFIED** beyond these focused tests. The prior intermittent recognition failure's mechanism, both-edge cancellation and repeated reliability remain open.
- Full current suite, audio synchronization and PCM export, independent comprehensive export geometry, persistence across all features, and matched latency/memory benchmarks: **UNVERIFIED**. No performance gain is claimed. Previous design-only six-test results are documented in `VIZ_44_DESIGN_REVIEW.md`; they are not a substitute for final integration regression.
- Phase 1 gate: **FAIL / INCOMPLETE**. Phase 2 has not been started. Existing Viz 4.4 design is retained as baseline; no new 5.0 redesign or demo is claimed.
