# Next session priorities

## P0 — correctness and direct interaction

1. Crop: persist per-clip crop, ratio, translation and zoom; preview and export use the same coordinate mapping. Accept only after video and image exports match reference frames for each ratio, reopening preserves settings, and Cancel/Apply/Undo work.
2. Rotate: provide a stationary grid and lightweight live preview without rebuilding composition per gesture frame; verify ±45° preview/export parity and orientation after reopen.
3. Layer dragging: implement edge auto-scroll and live timing feedback with one undoable commit, stable coordinates and no accidental scrub. Verify real long-press, both trim handles, snapping, cancel, reopen and exported timing.
4. Reproduce the supplied lag recording using real gestures. Measure displayed-frame latency and hitches before and after on the same device/project; do not infer smoothness from player time alone.

## P1 — performance and QA

Profile CPU, GPU, allocations and main-thread stalls before optimization. Reuse rendering contexts, bound caches, cancel obsolete work and coalesce seeks. Measure cache hits, peak memory, seek-to-render latency and export throughput under comparable conditions; verify audio sync and no regressions. Complete real touch-driven import, multi-clip, layer, audio, persistence, export and error recovery tests; explicitly document untested coverage.

## P2 — design and accessibility

Use research in `QA/UX_RESEARCH_VIZ_30.md` to refine the editor with consistent rounded tokens, without copying proprietary assets. Verify contrast, Dynamic Type, VoiceOver and all five languages on actual screens. Validate iPad/Split View using available devices or clearly mark static-only review. No arbitrary quality score substitutes for reproducible evidence.
