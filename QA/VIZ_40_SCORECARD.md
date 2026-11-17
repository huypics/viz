# Viz 4.0 evidence scorecard — release gate not met

The following conservative evidence-coverage scores are **not** measured product-quality or user-study ratings. A zero means the required evidence is unavailable, not that a feature is known to be entirely broken. Prior project reports are not substituted for this iteration's missing end-to-end evidence. Owner review is still required.

| Area | Weight | Coverage / 10 | Basis and missing evidence |
|---|---:|---:|---|
| Visual quality | 20% | 2 | Schematic concepts only; no final redesign or inspected current screenshots. |
| Usability | 20% | 2 | Design proposal and mapping test; real touch workflows not validated. |
| Performance | 25% | 0 | Synthetic player-time convergence only; no displayed-frame, hitch, GPU, or comparative timing evidence. |
| Editing correctness | 20% | 2 | Deterministic timing mapping passes; full current export and crop/rotation absent. |
| Stability | 10% | 2 | Debug build and launch succeeded; no long-running or interruption tests. |
| Accessibility | 5% | 0 | No current VoiceOver, Dynamic Type or five-language evaluation. |

Weighted evidence coverage: 2×0.20 + 2×0.20 + 0×0.25 + 2×0.20 + 2×0.10 + 0×0.05 = **1.4 / 10**. This is an explicit record of unverified scope, not a calibrated appraisal of the product. The 9.5 quality gate cannot be claimed.

Known high-priority gaps: crop rendering and responsive rotation, real layer edge auto-scroll and touch validation, full save/reopen/export regression, actual lag reproduction and performance instrumentation. A black-preview sample from the supplied recording has not been diagnosed. No crash is asserted without reproduction.
