# Round 10.3 recovery checkpoint

Round 10.3 remains open; neither visual acceptance nor release readiness has been granted.

Repository reads and a normal commit recovered without metadata changes. The root cause of prior read stalls remains unconfirmed. An independent patch/index backup and verified all-refs Git bundles are under `/Users/nguyenhuy/Developer/viz103-changes-g1x0ho/`. At backup time status showed only the previously staged changes, no unstaged or untracked files. The shared Git repository has two linked worktrees; neither was moved or deleted.

Production changes include a less obstructed timeline thumbnail, a cyan fixed playhead, lighter import actions, a live adjustment preview with compare/reset, a compositor-backed 90-degree rotation control, and consolidation of timeline zoom into an accessible popover. Screenshot evidence is under `/Users/nguyenhuy/Documents/Viz-60-QA-Evidence/2026-11-16/round10-3/`.

Focused tests: contextual/timeline/pinch 3/3, compact contextual/pinch 2/2, long seek/short trim 3/3, framing persistence/cancel 2/2, adjustment cancel/export 2/2 and rotation persistence/undo/redo/export 1/1 passed in their respective result bundles under `/tmp/viz103r-*.xcresult`. The 43% request in a 183-second timeline measured 79.8 s, versus 78.69 s requested; the existing tolerance passed but precision is still open. Rotation was inspected in the preview and one independently decoded export frame; wider geometry and orientation coverage remains open. The integration catalog journey passed on earlier source `e0db090`, not on the latest layout source.

An initial comparison attempt failed because two automatic buttons in one form row both activated; borderless button styles separated their actions and the original test passed after correction. A rotation prototype initially turned the opposite direction; the compositor direction was corrected and retested. Both failed attempts remain in their original result bundles.

The full suite on `b2cdd31` was interrupted after 22 passing tests and the two historical Icons-view Files-picker failures, before the final layout change. This is not a completed regression and does not validate the latest source. The Files failures remain unresolved. The full picker-to-export journey, crop rectangle, filter browser, comprehensive three-size visual review, acoustic playback, and physical-device testing are not complete.

Free space was 5.8 GiB at this checkpoint, below the prior 6 GiB minimum for the full suite (2 GiB run allowance plus 4 GiB floor). Do not start large builds or full regression until sufficient headroom is available. Existing `/tmp/Viz60IsolatedDerived` is shared build data, and historical/user data must not be deleted to recover space. Next: free space through an authorized, independently verified route; rerun the full suite on the latest production source and finish the remaining design and output-verification gates.
