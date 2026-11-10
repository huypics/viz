# Viz 3.0 scorecard — evidence-limited, not accepted

Scores are conservative **evidence-coverage estimates**, not a calibrated usability study. Unverified behavior receives no credit. They should not be interpreted as measured product quality.

| Dimension | Weight | Score / 10 | Evidence and limitation |
|---|---:|---:|---|
| Visual design | 20% | 6 | Selected simulator screens inspected; many sheets, languages and devices not reviewed. |
| Usability | 20% | 4 | Layer expand/collapse and Play were exercised through accessibility; real trim, drag and beginner workflow remain unverified. |
| Interaction smoothness | 20% | 0 | No decoded-frame latency, hitch or touch-drag measurements. A synthetic seek completion check is insufficient. |
| Editing correctness | 20% | 3 | Synthetic layered export and prior speed/filter tests exist; crop is missing and full end-to-end export not retested. |
| Reliability and stability | 15% | 3 | Model persistence and short export checks exist; interruptions, missing media and long projects not fully tested this pass. |
| Accessibility | 5% | 2 | Layer and playback accessibility labels worked; Dynamic Type, VoiceOver workflow and five-language layout remain untested. |

Weighted evidence-coverage total = 6×0.20 + 4×0.20 + 0×0.20 + 3×0.20 + 3×0.15 + 2×0.05 = **3.15 / 10**. This is not evidence of a crash or a comprehensive numerical rating; it records the amount and quality of verification available. The 9.5 target is not met.

**Release blockers:** per-clip crop and live rotation absent; several custom sheets lack draft cancellation; layer edge auto-scroll and live drag preview absent; real touch dragging/trimming and long-form synchronization not verified; recording shows a black-preview sample whose cause and duration are unconfirmed. The existing repository history contains tracked simulator screenshots depicting the user's source media; pushing that history would conflict with the requested personal-data exclusion. Do not rewrite it without authorization.
