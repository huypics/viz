# Viz 6 development checkpoint

This is an unfinished development checkpoint, not a release-ready build. Mainline migration source: `68755435a5249ab0f96d2b9b4c676c0a591e3d6b` plus this checkpoint record. Resolve the current main commit with `git rev-parse origin/main`; the actual GitHub merge SHA is only known after the merge.

- Viz 4.x backup: `backup/viz-4x-pre-6x-20261117` at `85e87fbdc482498853ce2745bf782c6279523436`.
- Viz 6 recovery snapshot: `snapshot/viz-60-pre-main-20261117`, commit `c5056026def2b6c5ba89e709e1d3eb9ed50ff121`, also tag `checkpoint/viz-60-pre-main-20261117`.
- Primary local migration checkout: `/Users/nguyenhuy/Developer/Viz60-Main-Migration`. The rewrite worktree remains at `/Users/nguyenhuy/Documents/Viz-60-Native-Editor`.
- Round 10.3 UI/UX work is paused and not accepted. The normalized 43% timeline seek remains inaccurate. Two iOS Files picker Icons-view filename tests are unresolved. Core Video/Metal resource ownership, acoustic playback, physical-device validation, full feature parity and legacy project migration remain open. Old app data is not automatically migrated or deleted.
- The migration source was built for Debug and Release before testing was stopped at the user's direction. Its full simulator run was interrupted: 26 completed tests passed and two historical picker tests failed; this is not a complete regression.
- The integration tree removes the old `Viz/` implementation, `Viz.xcodeproj` and legacy-only test harness; it keeps fonts, LUTs, audio, stickers and licenses in `LegacyResources/` outside the app target, and moves the app icon to the Viz 6 asset catalog. Some LUT rights are unconfirmed.
- Scoped Xcode clean operations reduced two inactive task-owned build directories from about 94 to 82 MiB and from 1.1 GiB to 615 MiB; overall disk free space changed during active builds and cannot be reliably attributed. User media, simulator projects, historical worktrees and unique result bundles were retained. Details: `QA/VIZ_10_2_1_CLEANUP.md`.
- A separate original checkout contains staged and unstaged work. It was left untouched, and checksummed patches were preserved under `/Users/nguyenhuy/Developer/viz-legacy-wip-20261117.Fg6jAh`. See `QA/VIZ_10_2_1_CHECKPOINT.md` before changing it.
