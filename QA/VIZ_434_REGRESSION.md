# Viz 4.3.4 regression and acceptance

The prescribed simulator is the iPhone 18 Pro / iOS 27.2 `DDE8FC55-14EF-48A9-8D90-5BEF422CB461`. Only generated fixtures were used. The original project and PICS were not modified.

| Criterion | Status and evidence |
|---|---|
| Adjacent reorder on fresh fixture | PASS for 30/30 baseline and 30/30 final-source attempts, including reopen and decoded video/image ordering; the earlier intermittent cause remains bounded rather than proven. |
| Reorder cancellation, edge and reversal | UNVERIFIED. |
| Segment accessibility bounds | FAIL: full-row frame remains; the candidate fix was reverted because it broke the short-layer scroll path. See `VIZ_434_ACCESSIBILITY.md`. |
| VoiceOver and short-layer geometry | UNVERIFIED. |
| Long-press text movement, trims and moved-text export | PASS in the experimental targeted simulator test; final restored row needs regression validation. |
| Original UI suite | PASS, 32/32 on the restored final source with revised dock navigation. The separate new accessibility regression is excluded and remains FAIL. |
| Exact audio timing, all edit-property preservation after reorder | UNVERIFIED. |
| No severe freeze / presented frame freshness | UNVERIFIED without complete time-aligned capture and profiling; two intermediate-build audio-thread crashes were observed. |

A successful build, an AVPlayer time change and a decoded center pixel do not by themselves prove the broader acceptance criteria.

## 180-second stress crashes on intermediate builds

On an intermediate build containing the experimental accessibility change, the 180 s, 30-clip/20-layer fixture lost app connection during repeated flicks. The simulator crash report `/Users/nguyenhuy/Library/Logs/DiagnosticReports/Viz-2026-11-11-171545.ips` identifies PID 83589, `EXC_BAD_ACCESS`/`SIGSEGV` on `com.apple.coremedia.audiomentor`, with `AudioQueueXPC_Bridge::SetParameter` in the triggered stack. No Viz frame appears in the crash stack. This is an actual app-process crash, not a passing infrastructure-only result; the initiating cause and whether it is simulator-specific remain unknown. The fixture had not reached the project end. Do not commit the machine-specific crash report.

With the experimental accessibility change still present, after the exact-tick seek and clip-menu changes, a second 180 s run again lost the application during repeated flicks, before reaching the end. `/Users/nguyenhuy/Library/Logs/DiagnosticReports/Viz-2026-11-11-172202.ips` identifies PID 84586, `EXC_BREAKPOINT`/`SIGTRAP` in `__DISPATCH_WAIT_FOR_QUEUE__` on `com.apple.coremedia.audiomentor`, with `AudioQueueGetProperty` and `faq_reset` in the stack. Both failures involve the simulator CoreMedia audio queue during the same test, but neither crash stack identifies a Viz source line or proves the cause. This reproducible crash is a **FAIL / release blocker**. No claim is made that the deduplication fixes it.

The first final-candidate suite ran 34 tests (the original 32 plus geometry and delete tests) and had four failing cases: the new geometry candidate regressed sound-layer movement, the new delete test double-counted nested identifiers and probed an offscreen control, and two existing workflows swiped the now-longer dock far enough to put Split offscreen. The delete test was corrected to count unique IDs and explicitly scroll to Delete; it passed with undo. The two existing workflows were changed to navigate to Split based on its actual frame and passed targeted reruns with their original editing assertions. These results do not erase the initial failed run. The layer-row candidate was reverted, and the original sound test subsequently passed forward and reverse timing on the restored row (`/tmp/viz434-sound-restored.log`).

The final restored-source original suite passed **32/32** (780.913 s), `/tmp/viz434-final32.log`, result bundle `/tmp/Viz434WorkTests/Logs/Test/Test-VizInteractionUITests-2026.11.11_17-45-25-+0700.xcresult`. The new accessibility test is intentionally failing and was excluded from that 32-test run. The explicit Delete/Undo test passed separately.

On the restored final source, a later C test **passed once**: 30 clips/20 layers, ten alternating swipe pairs and repeated forward swipes reached offset 10,800 pt (180 s at 60 pt/s), `/tmp/viz434-final-stress-c.log`. This does not establish that the two intermediate-build CoreMedia audio-thread crashes are fixed or cannot occur again; the initiating cause is unknown. Longer repeated runs and physical-device validation remain required.
